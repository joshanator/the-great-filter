class_name ExtinctionHorizon
extends RefCounted

## Implements the Multi-Threat Extinction Horizon & 6-Vector Choice-Driven Risk Engine.
## Player choices weight which threats appear and accelerate dangerous cascades!

var risk_vectors: Dictionary = {
	"eco": 0,
	"bio": 0,
	"soc": 0,
	"hub": 0,
	"geo": 0,
	"cos": 0,
	"ai": 0,
}

var active_threats: Array = [] # Array of threat instance Dictionaries
var recent_threat_cooldowns: Dictionary = {} # threat_id -> turns remaining before it can respawn
var crises_survived: int = 0
var filters_averted: int = 0
var threats_survived_this_age: int = 0
var survived_threat_ids: Array = [] # Unique threat IDs humanity survived this run (feeds Extinction Archive Codex!)
var ascension_tier: int = 0         # 0=Standard, 1=Filter II, 2=Filter III, 3=Filter IV
var starvation_turns: int = 0

var data: DataLoader
var rng: RandomNumberGenerator


func _init(loader: DataLoader, random_gen: RandomNumberGenerator) -> void:
	data = loader
	rng = random_gen


func reset(region: Dictionary, p_ascension_tier: int = 0) -> void:
	risk_vectors = {"eco": 0, "bio": 0, "soc": 0, "hub": 0, "geo": 0, "cos": 0, "ai": 0}
	var bias: Dictionary = region.get("risk_bias", {})
	for k in bias:
		if risk_vectors.has(k):
			risk_vectors[k] += int(bias[k])
	active_threats.clear()
	recent_threat_cooldowns.clear()
	crises_survived = 0
	filters_averted = 0
	threats_survived_this_age = 0
	survived_threat_ids.clear()
	ascension_tier = clampi(p_ascension_tier, 0, 3)
	starvation_turns = 0


func _record_threat_survival(inst: Dictionary, force_crisis: bool = false) -> void:
	if not force_crisis and String(inst.get("severity", "")) == "FILTER":
		filters_averted += 1
	else:
		crises_survived += 1
	threats_survived_this_age += 1
	var tid := String(inst.get("id", ""))
	if not tid.is_empty() and not (tid in survived_threat_ids):
		survived_threat_ids.append(tid)


func add_risk(delta: Dictionary) -> void:
	for k in delta:
		if risk_vectors.has(k):
			risk_vectors[k] = max(0, int(risk_vectors[k]) + int(delta[k]))


func calm_highest_risk(amount: int = 1, preferred_keys: Array[String] = []) -> Dictionary:
	## Lowers the highest spiking Risk Vector (prioritizing preferred_keys when > 0) and returns {vector, reduced}.
	var best_k := ""
	var best_v := 0
	for pk in preferred_keys:
		var pv := int(risk_vectors.get(pk, 0))
		if pv > best_v:
			best_v = pv
			best_k = pk
	if best_v <= 0:
		for k in risk_vectors:
			var v := int(risk_vectors[k])
			if v > best_v:
				best_v = v
				best_k = String(k)
	if best_k.is_empty() or best_v <= 0:
		return {"vector": "", "reduced": 0}
	var actual := mini(amount, best_v)
	risk_vectors[best_k] = best_v - actual
	return {"vector": best_k, "reduced": actual}


func delay_nearest_threat(turns: int = 1) -> Dictionary:
	## Pushes back the soonest non-active incoming threat ETA by `turns` (max +3 above initial ETA).
	var target: Dictionary = {}
	var best_eta := 999
	for inst in active_threats:
		if bool(inst.get("active", false)):
			continue
		var eta := int(inst.get("true_eta", 99))
		if eta < best_eta:
			best_eta = eta
			target = inst
	if target.is_empty():
		return {"delayed": false, "name": ""}
	target["true_eta"] = int(target["true_eta"]) + turns
	return {"delayed": true, "name": String(target.get("name", "Threat")), "new_eta": int(target["true_eta"])}


func seed_age_threats(age_id: int) -> void:
	# Guarantee 1 Era Great Filter + 1 choice-weighted dynamic threat for the Age
	var filter_pool: Array = []
	var dynamic_pool: Array = []
	for th in data.threats:
		if bool(th.get("dynamic_only", false)):
			continue
		if age_id < int(th.get("age_min", 1)) or age_id > int(th.get("age_max", 12)):
			continue
		if _has_active_threat(String(th["id"])):
			continue
		if bool(th.get("is_great_filter", false)):
			filter_pool.append(th)
		else:
			dynamic_pool.append(th)

	if not filter_pool.is_empty():
		var chosen_filter := _weighted_pick(filter_pool)
		_spawn_threat_instance(chosen_filter)

	if not dynamic_pool.is_empty() and active_threats.size() < 3:
		var chosen_dyn := _weighted_pick(dynamic_pool)
		_spawn_threat_instance(chosen_dyn)


func spawn_next_weighted_threat(age_id: int) -> Dictionary:
	if active_threats.size() >= 3:
		return {}
	var pool: Array = []
	var fallback_pool: Array = []
	for th in data.threats:
		if bool(th.get("dynamic_only", false)):
			continue
		if age_id < int(th.get("age_min", 1)) or age_id > int(th.get("age_max", 12)):
			continue
		var tid := String(th["id"])
		if _has_active_threat(tid):
			continue
		if int(recent_threat_cooldowns.get(tid, 0)) > 0:
			fallback_pool.append(th)
		else:
			pool.append(th)
	if pool.is_empty():
		pool = fallback_pool
	if pool.is_empty():
		return {}
	var picked := _weighted_pick(pool)
	return _spawn_threat_instance(picked)


func update_starvation(food_after_upkeep: int, starved_this_turn: bool = false) -> void:
	if starved_this_turn or food_after_upkeep < 0:
		starvation_turns += 1
		if not _has_active_threat("starvation_cascade"):
			var th := data.get_threat("starvation_cascade")
			if not th.is_empty():
				var inst := _spawn_threat_instance(th)
				inst["true_eta"] = 3
	elif food_after_upkeep > 0:
		starvation_turns = 0
		# Remove starvation threat if food recovered!
		for i in range(active_threats.size() - 1, -1, -1):
			if String(active_threats[i]["id"]) == "starvation_cascade":
				active_threats.remove_at(i)


func get_active_cataclysms() -> Array:
	var out: Array = []
	for inst in active_threats:
		if bool(inst.get("active", false)):
			out.append(inst)
	return out


func get_active_cataclysm_modifiers() -> Dictionary:
	var food_mult := 1.0
	var warmth_pen := 0
	var d_food := 0
	var d_mat := 0
	var count := 0
	for inst in active_threats:
		if not bool(inst.get("active", false)):
			continue
		count += 1
		var ae: Dictionary = inst.get("active_event", {})
		food_mult *= float(ae.get("food_yield_mult", 1.0))
		warmth_pen += int(ae.get("warmth_penalty", 0))
		var dr: Dictionary = ae.get("drain", {})
		d_food += int(dr.get("food", 0))
		d_mat += int(dr.get("materials", 0))
	return {
		"active_count": count,
		"food_yield_mult": clampf(food_mult, 0.15, 1.0),
		"warmth_penalty": warmth_pen,
		"drain_food": d_food,
		"drain_materials": d_mat,
	}


func get_display_window(inst: Dictionary, clarity: float) -> Dictionary:
	if bool(inst.get("active", false)):
		var rem := int(inst.get("turns_remaining", 1))
		return {
			"hidden": false,
			"active": true,
			"label": String(inst["name"]),
			"eta_text": "ACTIVE · %d TURN%s LEFT" % [rem, "S" if rem != 1 else ""],
		}

	# Higher clarity shrinks uncertainty error bars down to exact ETA!
	var true_eta := int(inst["true_eta"])
	var hidden_thresh := float(inst.get("hidden_until_clarity", 0.0))
	if hidden_thresh > 0.0 and clarity < hidden_thresh and true_eta > 4:
		return {
			"hidden": true,
			"active": false,
			"label": "[?] Unknown Geologic Anomaly",
			"eta_text": "ETA: %d–%d turns" % [max(1, true_eta - 4), true_eta + 5],
		}

	var base_spread := int(inst.get("base_spread", 3))
	var spread: int = maxi(0, int(round(float(base_spread) * (1.0 - clampf(clarity, 0.0, 0.95)))))
	var lo: int = maxi(1, true_eta - spread)
	var hi: int = true_eta + spread
	var eta_str := "%d turns" % true_eta if spread == 0 else "%d–%d turns" % [lo, hi]
	return {
		"hidden": false,
		"active": false,
		"label": String(inst["name"]),
		"eta_text": "ETA: " + eta_str,
	}


func get_urgent_threats() -> Array:
	var res: Array = []
	for inst in active_threats:
		if bool(inst.get("active", false)) or int(inst["true_eta"]) <= 5:
			res.append(inst)
	return res


func delay_all_approaching_threats(turns: int) -> int:
	var affected := 0
	for inst in active_threats:
		if String(inst.get("id", "")) == "starvation_cascade":
			continue
		if bool(inst.get("active", false)):
			inst["turns_remaining"] = maxi(1, int(inst.get("turns_remaining", 1)) - 1)
			affected += 1
		else:
			inst["true_eta"] = int(inst.get("true_eta", 1)) + maxi(1, turns)
			affected += 1
	return affected


func apply_countermeasure(card: Dictionary) -> Dictionary:
	var targets: Array = card.get("counter_targets", [])
	var mode := String(card.get("counter_mode", "delay"))
	var delay_turns := int(card.get("delay_turns", 3))

	for i in range(active_threats.size()):
		var inst: Dictionary = active_threats[i]
		if String(inst["id"]) in targets:
			if mode == "neutralize":
				var removed := inst
				active_threats.remove_at(i)
				recent_threat_cooldowns[String(removed["id"])] = 3
				_record_threat_survival(removed)
				return {"ok": true, "action": "neutralized", "threat": removed}
			elif bool(inst.get("active", false)):
				var cut := maxi(1, delay_turns - 1)
				inst["turns_remaining"] = int(inst.get("turns_remaining", 1)) - cut
				if int(inst["turns_remaining"]) <= 0:
					var finished := inst
					active_threats.remove_at(i)
					recent_threat_cooldowns[String(finished["id"])] = 3
					_record_threat_survival(finished)
					return {"ok": true, "action": "ended_early", "threat": finished, "turns": cut}
				return {"ok": true, "action": "shortened", "threat": inst, "turns": cut}
			else:
				inst["true_eta"] = int(inst["true_eta"]) + delay_turns
				return {"ok": true, "action": "delayed", "threat": inst, "turns": delay_turns}
	return {"ok": false, "reason": "No matching active threat on the Extinction Horizon"}


func tick_dawn(current_age: int, context: Dictionary) -> Array:
	# Tick down recently-resolved threat cooldowns so threats don't spam back-to-back!
	var expired_cd: Array[String] = []
	for k in recent_threat_cooldowns:
		var nv := int(recent_threat_cooldowns[k]) - 1
		if nv <= 0:
			expired_cd.append(String(k))
		else:
			recent_threat_cooldowns[k] = nv
	for k in expired_cd:
		recent_threat_cooldowns.erase(k)

	# Ticks all active threats down:
	# - Active multi-turn cataclysms evaluate their per-turn threshold check & countdown turns_remaining!
	# - Approaching threats with active_event ERUPT into active multi-turn cataclysms at ETA <= 0!
	# - Approaching 1-turn threats resolve immediately at ETA <= 0!
	var events: Array = []
	var to_remove: Array[int] = []

	var had_active_cataclysm := false
	for inst_chk in active_threats:
		if bool(inst_chk.get("active", false)):
			had_active_cataclysm = true
			break

	for i in range(active_threats.size()):
		var inst: Dictionary = active_threats[i]
		if bool(inst.get("active", false)):
			var ae: Dictionary = inst.get("active_event", {})
			var passed := _check_threshold(inst, context)
			inst["turns_remaining"] = int(inst.get("turns_remaining", 1)) - 1
			var rem := int(inst["turns_remaining"])

			if not passed:
				var base_ratio := float(ae.get("fail_casualty_ratio", 0.35))
				var resist := 0.0
				if String(inst.get("visual_tag", "")) == "frost":
					resist = float(context.get("cold_resistance", 0.0))
				elif String(inst.get("vector", "")) == "bio":
					resist = float(context.get("bio_resistance", 0.0))
				else:
					resist = float(context.get("disaster_resistance", 0.0))
				var final_ratio := clampf(base_ratio * (1.0 - resist), 0.12, 0.75)
				events.append({
					"threat": inst,
					"outcome": "cataclysm_tick_fail",
					"casualty_ratio": final_ratio,
					"turns_remaining": rem,
					"message": "%s rages! Unmet survival threshold claims lives!" % String(inst["name"]),
				})
			else:
				events.append({
					"threat": inst,
					"outcome": "cataclysm_tick_hold",
					"turns_remaining": rem,
					"message": "%s rages (%d turn%s left) — shelter held, stores depleted!" % [String(inst["name"]), maxi(0, rem), "s" if rem != 1 else ""],
				})

			if rem <= 0:
				to_remove.append(i)
				_record_threat_survival(inst)
				events.append({
					"threat": inst,
					"outcome": "cataclysm_survived",
					"message": "THE STORM BREAKS! Humanity endured %s!" % String(inst["name"]),
				})
			continue

		var tick_amt := 1
		# Choice-driven acceleration: high matching risk vector, Climate Heat, or Unaligned Compute speeds up threats!
		var vec := String(inst.get("vector", "geo"))
		var tid := String(inst.get("id", ""))
		if int(risk_vectors.get(vec, 0)) >= 5 and rng.randf() < 0.30:
			tick_amt = 2
		if tid == "climate_tipping" and int(context.get("climate_heat", 0)) > 6:
			tick_amt = 2
		elif (tid == "unaligned_agi" or tid == "singularity_divergence") and int(context.get("compute", 0)) > int(context.get("ai_alignment", 0)):
			tick_amt = 2
		inst["true_eta"] = int(inst["true_eta"]) - tick_amt

		if int(inst["true_eta"]) <= 0:
			if inst.has("active_event"):
				if had_active_cataclysm:
					# Never overlap two simultaneous multi-turn Cataclysms or stack them with 0 turns of recovery!
					inst["true_eta"] = 2
					continue
				had_active_cataclysm = true
				var ae: Dictionary = inst["active_event"]
				var dur := int(ae.get("duration", 3))
				inst["active"] = true
				inst["true_eta"] = 0
				inst["turns_remaining"] = dur
				inst["duration_total"] = dur
				events.append({
					"threat": inst,
					"outcome": "cataclysm_started",
					"duration": dur,
					"message": "⚠ %s HAS BEGUN! (%d turns: %s)" % [String(inst["name"]), dur, String(ae.get("summary", "Severe depletion!"))],
				})
			else:
				var resolution := _resolve_threat(inst, context)
				events.append(resolution)
				if String(resolution["outcome"]) != "stage_up":
					to_remove.append(i)

	to_remove.reverse()
	for idx in to_remove:
		var removed_th: Dictionary = active_threats[idx]
		var rtid := String(removed_th.get("id", ""))
		if not rtid.is_empty() and rtid != "starvation_cascade":
			recent_threat_cooldowns[rtid] = 3
		active_threats.remove_at(idx)

	# Keep Horizon relentless: maintain 2 threats early and 3 active threats once pressure builds!
	var desired_slots := 3 if (crises_survived + filters_averted) >= 1 else 2
	while active_threats.size() < desired_slots:
		if spawn_next_weighted_threat(current_age).is_empty():
			break

	return events


func get_frost_intensity() -> float:
	var best := 0.0
	for inst in active_threats:
		if String(inst.get("visual_tag", "")) == "frost":
			if bool(inst.get("active", false)):
				return 1.0
			var eta := float(inst["true_eta"])
			if eta <= 7.0:
				best = maxf(best, clampf((8.0 - eta) / 7.0, 0.12, 0.85))
	return best


func get_ash_intensity() -> float:
	var best := 0.0
	for inst in active_threats:
		if String(inst.get("visual_tag", "")) == "ash":
			if bool(inst.get("active", false)):
				return 1.0
			var eta := float(inst["true_eta"])
			best = maxf(best, clampf(1.0 - (eta / 14.0), 0.1, 0.85))
	return best


func _resolve_threat(inst: Dictionary, ctx: Dictionary) -> Dictionary:
	var tid := String(inst["id"])
	var severity := String(inst["severity"])
	var passed := _check_threshold(inst, ctx)

	if tid == "starvation_cascade":
		if int(ctx.get("food", 0)) > 0:
			return {"threat": inst, "outcome": "averted", "casualties": 0, "message": "Food supply restored — Starvation averted!"}
		return {"threat": inst, "outcome": "extinction", "casualties": 999, "message": String(inst.get("epitaph", "Starvation wiped out humanity."))}

	if passed:
		_record_threat_survival(inst)
		return {
			"threat": inst,
			"outcome": "averted",
			"casualties": 0,
			"message": "Survived %s thanks to your preparations!" % String(inst["name"]),
		}

	# Failed threshold!
	if severity == "CASCADE":
		var stage := int(inst.get("stage", 1))
		if stage < 3:
			inst["stage"] = stage + 1
			inst["true_eta"] = 3
			return {
				"threat": inst,
				"outcome": "stage_up",
				"casualties": 0,
				"stage": stage + 1,
				"message": "%s escalated to Stage %d/3! Address it urgently!" % [String(inst["name"]), stage + 1],
			}
		return {
			"threat": inst,
			"outcome": "extinction",
			"casualties": 999,
			"message": String(inst.get("epitaph", "Cascade reached Point of No Return.")),
		}

	if severity == "FILTER":
		return {
			"threat": inst,
			"outcome": "extinction",
			"casualties": 999,
			"message": String(inst.get("epitaph", "A Great Filter ended humanity.")),
		}

	# CRISIS: severe casualties + collateral damage (razes a building, drains Food, injects Burden!)
	var base_ratio := float(inst.get("casualty_ratio", 0.55)) * (1.0 + 0.12 * float(ascension_tier))
	var resist := float(ctx.get("disaster_resistance", 0.0))
	if String(inst.get("vector", "")) == "bio":
		resist += float(ctx.get("bio_resistance", 0.0))
	var final_ratio := clampf(base_ratio * (1.0 - resist), 0.15, 0.92)
	_record_threat_survival(inst, true)
	return {
		"threat": inst,
		"outcome": "survived",
		"casualty_ratio": final_ratio,
		"destroys_building": bool(inst.get("destroys_building", false)),
		"food_drain": int(inst.get("food_drain", 0)),
		"message": "%s struck hard! Heavy casualties and devastation!" % String(inst["name"]),
	}


func get_threshold_status(inst: Dictionary, ctx: Dictionary) -> Dictionary:
	if String(inst.get("id", "")) == "starvation_cascade":
		var food_now := int(ctx.get("food", 0))
		return {
			"has_check": true,
			"passed": food_now > 0,
			"summary": "Food %d / 1" % food_now,
			"current": food_now,
			"target": 1,
			"ratio": clampf(float(food_now), 0.0, 1.0),
		}
	var thresh: Dictionary = inst.get("threshold", {})
	if thresh.is_empty():
		return {"has_check": false, "passed": false, "summary": "", "current": 0, "target": 1, "ratio": 0.0}
	var esc_mult := 1.0 + minf(float(filters_averted) * 0.10, 0.60)
	var ttype := String(thresh.get("type", ""))
	if ttype == "resource":
		var key := String(thresh.get("key", "warmth"))
		var have := int(round(float(ctx.get(key, 0))))
		var per_pop := float(thresh.get("per_pop", 0.0))
		var min_flat := float(thresh.get("min_flat", 0.0))
		var pop := float(ctx.get("total_tokens", 2))
		var needed: float = maxf(min_flat, ceil(pop * per_pop)) * esc_mult
		if key == "warmth":
			needed *= (1.0 - clampf(float(ctx.get("cold_resistance", 0.0)), 0.0, 0.65))
		var need_i := maxi(1, int(ceil(needed)))
		var klabel: String = "Mat" if key == "materials" else key.capitalize()
		return {
			"has_check": true,
			"passed": float(have) >= needed,
			"summary": "%s %d / %d" % [klabel, have, need_i],
			"current": have,
			"target": need_i,
			"ratio": clampf(float(have) / float(need_i), 0.0, 1.0),
		}
	elif ttype == "climate_max":
		var heat := int(ctx.get("climate_heat", 0))
		var max_h := maxi(1, int(thresh.get("max_heat", 6)))
		var ok := heat <= max_h
		var ratio := 1.0 if ok else clampf(float(max_h) / float(maxi(1, heat)), 0.0, 0.85)
		return {
			"has_check": true,
			"passed": ok,
			"summary": "Climate Heat %d / <=%d" % [heat, max_h],
			"current": heat,
			"target": max_h,
			"ratio": ratio,
		}
	elif ttype == "ai_aligned":
		var align := int(ctx.get("ai_alignment", 0))
		var comp := int(ctx.get("compute", 0))
		var min_a := maxi(1, int(thresh.get("min_alignment", 8)))
		var need := maxi(min_a, comp)
		var ok := align >= need
		return {
			"has_check": true,
			"passed": ok,
			"summary": "AI Align %d / %d (Comp %d)" % [align, need, comp],
			"current": align,
			"target": need,
			"ratio": clampf(float(align) / float(need), 0.0, 1.0),
		}
	elif ttype == "defense":
		var dkey := String(thresh.get("key", ""))
		var defenses: Dictionary = ctx.get("defenses", {})
		var have := int(defenses.get(dkey, 0))
		var need := maxi(1, int(thresh.get("amount", 1)))
		var dlabel: String = dkey.replace("_", " ").capitalize()
		match dkey:
			"predator_surge": dlabel = "Predator Def"
			"megadrought", "great_flood": dlabel = "Water Def"
			"supervolcano": dlabel = "Volcanic Def"
			"sea_peoples", "steppe_horde", "imperial_overstretch": dlabel = "Fortification Def"
			"zoonotic_plague", "antonine_plague", "black_death", "columbian_plague", "spanish_flu", "bioweapon", "mirror_plague": dlabel = "Plague Def"
			"coal_smog", "ozone_collapse": dlabel = "Clean Air Def"
			"near_asteroid", "chicxulub_impact", "relativistic_impactor": dlabel = "Asteroid Def"
			"nuclear_winter": dlabel = "Nuclear Def"
			"cyber_blackout": dlabel = "Cyber Def"
			"unaligned_agi": dlabel = "AGI Def"
			"grey_goo": dlabel = "Nanite Def"
			"kessler_cascade": dlabel = "Orbital Def"
			"false_vacuum", "dark_forest_grb": dlabel = "Cosmic Def"
		return {
			"has_check": true,
			"passed": have >= need,
			"summary": "%s %d / %d" % [dlabel, have, need],
			"current": have,
			"target": need,
			"ratio": clampf(float(have) / float(need), 0.0, 1.0),
		}
	elif ttype == "population":
		var have := int(ctx.get("total_tokens", 0))
		var need := maxi(1, int(thresh.get("min_pop", 7)))
		var scale := maxi(1, int(ctx.get("cohort_scale", 1)))
		var have_scaled := have * scale
		var need_scaled := need * scale
		return {
			"has_check": true,
			"passed": have >= need,
			"summary": "Pop %s / %s" % [PopulationManager.format_pop(have_scaled), PopulationManager.format_pop(need_scaled)],
			"current": have_scaled,
			"target": need_scaled,
			"ratio": clampf(float(have) / float(need), 0.0, 1.0),
		}
	elif ttype == "biome_diversity":
		var have := int(ctx.get("built_biomes", 0))
		var need := maxi(1, int(thresh.get("min_biomes", 3)))
		return {
			"has_check": true,
			"passed": have >= need,
			"summary": "Biomes %d / %d" % [have, need],
			"current": have,
			"target": need,
			"ratio": clampf(float(have) / float(need), 0.0, 1.0),
		}
	elif ttype == "tech":
		var discovered: Dictionary = ctx.get("discovered_techs", {})
		var tid := String(thresh.get("tech_id", ""))
		var ok := discovered.has(tid)
		return {
			"has_check": true,
			"passed": ok,
			"summary": "Tech: %s" % tid.replace("_", " ").capitalize(),
			"current": 1 if ok else 0,
			"target": 1,
			"ratio": 1.0 if ok else 0.0,
		}
	return {"has_check": false, "passed": false, "summary": "", "current": 0, "target": 1, "ratio": 0.0}


func _check_threshold(inst: Dictionary, ctx: Dictionary) -> bool:
	return bool(get_threshold_status(inst, ctx)["passed"])


func _weighted_pick(pool: Array) -> Dictionary:
	var total := 0.0
	var weights: Array[float] = []
	for th in pool:
		var w := float(th.get("base_weight", 5))
		var vw: Dictionary = th.get("vector_weights", {})
		for k in vw:
			w += float(risk_vectors.get(k, 0)) * float(vw[k])
		w = max(1.0, w)
		weights.append(w)
		total += w

	var roll := rng.randf() * total
	var acc := 0.0
	for i in range(pool.size()):
		acc += weights[i]
		if roll <= acc:
			return pool[i]
	return pool[pool.size() - 1]


func _spawn_threat_instance(th: Dictionary) -> Dictionary:
	var eta_cut := 0 if ascension_tier <= 0 else (1 if ascension_tier <= 2 else 2)
	var eta_lo := maxi(3, int(th.get("eta_min", 5)) - eta_cut)
	var eta_hi := maxi(eta_lo + 1, int(th.get("eta_max", 9)) - eta_cut)
	var true_eta := rng.randi_range(eta_lo, eta_hi)
	var inst := th.duplicate(true)
	inst["true_eta"] = true_eta
	inst["base_spread"] = maxi(1, int(ceil(float(eta_hi - eta_lo) * 0.6)))
	inst["stage"] = 1
	inst["active"] = false
	inst["turns_remaining"] = 0
	inst["duration_total"] = 0
	active_threats.append(inst)
	return inst


func _has_active_threat(threat_id: String) -> bool:
	for inst in active_threats:
		if String(inst["id"]) == threat_id:
			return true
	return false
