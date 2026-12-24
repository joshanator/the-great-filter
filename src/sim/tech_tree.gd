class_name TechTree
extends RefCounted

## Manages the Branching Historical Tech Tree, Insight progress,
## Genius Breakthrough Walls (spend Geniuses to chip away walls until Inspiration hits!),
## and 2-of-3 Keystone Age Advancement.

var discovered: Dictionary = {}          # tech_id -> {turn: int, discovered_by: String, eureka: bool}
var active_tech_id: String = ""
var progress: Dictionary = {}            # tech_id -> float accumulated insight
var wall_progress: Dictionary = {}       # tech_id -> int breakthroughs chipped so far
var wall_contributors: Dictionary = {}   # tech_id -> Array[String] Genius names who struck this wall
var wall_eureka: Dictionary = {}         # tech_id -> bool whether a discipline-matched Eureka struck this wall
var eureka_count: int = 0
var breakthrough_count: int = 0
var _agg_cache: Dictionary = {}
var _agg_cache_size: int = -1

var data: DataLoader


func _init(loader: DataLoader) -> void:
	data = loader


func invalidate_effects_cache() -> void:
	_agg_cache = {}
	_agg_cache_size = -1


func reset() -> void:
	discovered.clear()
	active_tech_id = ""
	progress.clear()
	wall_progress.clear()
	wall_contributors.clear()
	wall_eureka.clear()
	eureka_count = 0
	breakthrough_count = 0
	invalidate_effects_cache()


func is_discovered(tech_id: String) -> bool:
	return discovered.has(tech_id)


func get_genius_wall(tech_id: String, current_age: int = -1) -> int:
	var t := data.get_tech(tech_id)
	if t.is_empty() or not bool(t.get("requires_genius", false)):
		return 0
	var base_wt := maxi(1, int(t.get("genius_wall", 2)))
	if current_age > 0:
		var age_gap := current_age - int(t.get("age", 1))
		if age_gap >= 2:
			return 0
		elif age_gap == 1:
			return maxi(1, base_wt - 1)
	return base_wt


func get_wall_progress(tech_id: String) -> int:
	return int(wall_progress.get(tech_id, 0))


func is_inspired(tech_id: String, current_age: int = -1) -> bool:
	if is_discovered(tech_id):
		return true
	var wt := get_genius_wall(tech_id, current_age)
	if wt <= 0:
		return true
	return get_wall_progress(tech_id) >= wt


func can_spend_genius_on_wall(tech_id: String, current_age: int) -> Dictionary:
	if is_discovered(tech_id):
		return {"ok": false, "reason": "Already discovered"}
	var t := data.get_tech(tech_id)
	if t.is_empty():
		return {"ok": false, "reason": "Unknown tech"}
	var wt := get_genius_wall(tech_id, current_age)
	if wt <= 0:
		return {"ok": false, "reason": "This tech has no active Breakthrough Wall"}
	if int(t.get("age", 1)) > current_age:
		return {"ok": false, "reason": "Unlocks in Age %d" % int(t.get("age", 1))}
	for pre in t.get("prereqs", []):
		if not is_discovered(String(pre)):
			return {"ok": false, "reason": "Requires prerequisite: %s" % String(data.get_tech(String(pre)).get("name", pre))}
	if is_inspired(tech_id, current_age):
		return {"ok": false, "reason": "Breakthrough Wall already shattered — Inspiration hit!"}
	return {"ok": true, "wall_progress": get_wall_progress(tech_id), "wall_total": wt}


func strike_breakthrough_wall(tech_id: String, genius_name: String, ticks: int, is_match: bool, current_age: int = -1) -> Dictionary:
	var wt := get_genius_wall(tech_id, current_age)
	if wt <= 0:
		return {"ok": false, "reason": "No Breakthrough Wall on this tech"}
	var prev := get_wall_progress(tech_id)
	var now_prog := mini(wt, prev + maxi(1, ticks))
	wall_progress[tech_id] = now_prog
	var contribs: Array = wall_contributors.get(tech_id, [])
	if not genius_name.is_empty() and not (genius_name in contribs):
		contribs.append(genius_name)
	wall_contributors[tech_id] = contribs
	if is_match:
		wall_eureka[tech_id] = true
		eureka_count += 1
	var inspired_now := prev < wt and now_prog >= wt
	return {
		"ok": true,
		"wall_progress": now_prog,
		"wall_total": wt,
		"ticks": now_prog - prev,
		"inspired_now": inspired_now,
		"eureka": is_match,
	}


func can_research_status(tech_id: String, current_age: int) -> Dictionary:
	if is_discovered(tech_id):
		return {"ok": false, "needs_genius": false, "reason": "Already discovered"}
	var t := data.get_tech(tech_id)
	if t.is_empty():
		return {"ok": false, "needs_genius": false, "reason": "Unknown tech"}
	if int(t.get("age", 1)) > current_age:
		return {"ok": false, "needs_genius": false, "reason": "Unlocks in Age %d" % int(t.get("age", 1))}
	for pre in t.get("prereqs", []):
		if not is_discovered(String(pre)):
			return {"ok": false, "needs_genius": false, "reason": "Requires prerequisite: %s" % String(data.get_tech(String(pre)).get("name", pre))}
	var wt := get_genius_wall(tech_id, current_age)
	if wt > 0 and not is_inspired(tech_id, current_age):
		var wp := get_wall_progress(tech_id)
		return {
			"ok": false,
			"needs_genius": true,
			"wall_progress": wp,
			"wall_total": wt,
			"reason": "Breakthrough Wall (%d/%d) — Spend Geniuses on this tech until Inspiration is hit!" % [wp, wt],
		}
	return {"ok": true, "needs_genius": false, "inspired": wt > 0, "reason": ""}


func can_research(tech_id: String, current_age: int) -> bool:
	return bool(can_research_status(tech_id, current_age)["ok"])


func get_available_techs(current_age: int) -> Array:
	var res: Array = []
	for t in data.techs:
		if can_research(String(t["id"]), current_age):
			res.append(t)
	return res


func set_active_tech(tech_id: String, current_age: int) -> bool:
	if not can_research(tech_id, current_age):
		return false
	active_tech_id = tech_id
	return true


func ensure_active_tech(current_age: int) -> void:
	if not active_tech_id.is_empty() and can_research(active_tech_id, current_age):
		return
	var avail := get_available_techs(current_age)
	if avail.is_empty():
		active_tech_id = ""
		return
	# Collect full recursive prerequisite chains of unresearched current-Age Keystones
	# (and Age 12 Victory Megaproject techs) so auto-research cleanly unlocks deep Era paths!
	var goal_ids: Dictionary = {}
	var ks_prereqs: Dictionary = {}
	var stack: Array[String] = []
	if current_age >= 12:
		for mp_tid in ["dyson_engineering", "consciousness_uploading", "dimensional_manifold"]:
			if not is_discovered(mp_tid):
				goal_ids[mp_tid] = true
				stack.append(mp_tid)
	for t_all in data.techs:
		var tid_all := String(t_all["id"])
		if int(t_all.get("age", 1)) == current_age and bool(t_all.get("keystone", false)) and not is_discovered(tid_all):
			if not goal_ids.has(tid_all):
				stack.append(tid_all)
	while not stack.is_empty():
		var cur_tid: String = stack.pop_back()
		var td := data.get_tech(cur_tid)
		for pre in td.get("prereqs", []):
			var pre_s := String(pre)
			if not is_discovered(pre_s) and not ks_prereqs.has(pre_s):
				ks_prereqs[pre_s] = true
				stack.append(pre_s)

	var best_id := String(avail[0]["id"])
	var best_score := -999999
	for t in avail:
		var tid := String(t["id"])
		var tage := int(t.get("age", 1))
		var tier := 100
		if goal_ids.has(tid):
			tier = 500
		elif tage == current_age and bool(t.get("keystone", false)):
			tier = 400
		elif ks_prereqs.has(tid):
			tier = 300
		elif tage == current_age:
			tier = 200
		var score := tier * 1000 - int(t.get("insight_cost", 10))
		if score > best_score:
			best_score = score
			best_id = tid
	active_tech_id = best_id


func add_insight(amount: float, current_age: int, turn_num: int) -> Dictionary:
	ensure_active_tech(current_age)
	if active_tech_id.is_empty():
		return {}
	var t := data.get_tech(active_tech_id)
	# Hard gate: Breakthrough (★) techs cannot be researched until their Breakthrough Wall is broken (Inspiration hit)!
	if not is_inspired(active_tech_id, current_age):
		return {"blocked_needs_genius": true}
	var cur := float(progress.get(active_tech_id, 0.0)) + amount
	progress[active_tech_id] = cur
	var cost := float(t.get("insight_cost", 10))
	if cur >= cost:
		var contribs: Array = wall_contributors.get(active_tech_id, [])
		var by_parts: Array[String] = []
		for cname in contribs:
			by_parts.append(String(cname))
		var by_name := ", ".join(by_parts)
		var had_eureka := bool(wall_eureka.get(active_tech_id, false))
		return _complete_tech(active_tech_id, turn_num, by_name, had_eureka)
	return {}


func force_unlock(tech_id: String, turn_num: int = 0) -> Dictionary:
	if is_discovered(tech_id):
		return {}
	var wt := get_genius_wall(tech_id)
	if wt > 0:
		wall_progress[tech_id] = wt
	return _complete_tech(tech_id, turn_num, "Ancestral Genome", false)


func count_keystones_for_age(age_id: int) -> int:
	var count := 0
	for t in data.techs:
		if int(t.get("age", 1)) == age_id and bool(t.get("keystone", false)) and is_discovered(String(t["id"])):
			count += 1
	return count


func can_advance_age(current_age: int) -> bool:
	var age_data := data.get_age(current_age)
	var req := int(age_data.get("keystones_required", 2))
	var next_age := data.get_age(current_age + 1)
	if next_age.is_empty() or not bool(next_age.get("implemented", true)):
		return false
	return count_keystones_for_age(current_age) >= req


func get_aggregate_effects() -> Dictionary:
	if _agg_cache_size == discovered.size() and not _agg_cache.is_empty():
		return _agg_cache
	var agg := {
		"hearth_warmth_bonus": 0,
		"gatherer_materials_bonus": 0,
		"hand_size_bonus": 0,
		"draw_per_turn": 0,
		"forager_food_bonus": 0,
		"cold_resistance": 0.0,
		"passive_warmth": 0,
		"predator_defense": 0,
		"passive_food": 0,
		"mortality_reduction": 0.0,
		"genius_chance": 0.0,
		"insight_mult": 0.0,
		"horizon_clarity": 0.0,
		"dependent_rate_reduction": 0.0,
		"food_mult": 0.0,
		"plains_food_bonus": 0,
		"river_food_mult": 0.0,
		"unlock_specialist_training": false,
		"passive_materials": 0,
		"disaster_resistance": 0.0,
		"food_storage_cap": 0,
		"soil_recovery_bonus": 0,
		# Age 2–6 Mechanics & Dependent Accommodation Ladder
		"unlock_desert": false,
		"unlock_mountains": false,
		"unlock_oceans": false,
		"trade_bonus": 0,
		"plague_defense": 0,
		"asteroid_defense": 0,
		"nuclear_defense": 0,
		"agi_defense": 0,
		"nanite_defense": 0,
		"cosmic_defense": 0,
		"power_bonus": 0,
		"compute_bonus": 0,
		"alignment_bonus": 0,
		"climate_cooling": 0,
		"ep_bonus_mult": 0.0,
		"dependent_insight": 0,
		"dependent_materials": 0,
		"dependent_upkeep_mult": 0.0,
		"dependent_empowered": false,
		"no_food_upkeep": false,
		# Deep Overhaul Economic, Tempo & Golden Age Multipliers
		"materials_mult": 0.0,
		"ap_bonus": 0,
		"golden_age_rate": 0.0,
		"shop_discount": 0.0,
		"build_cost_discount": 0.0,
	}
	for tid in discovered:
		var t := data.get_tech(tid)
		var eff: Dictionary = t.get("effects", {})
		for k in eff:
			if not agg.has(k):
				continue
			if typeof(agg[k]) == TYPE_BOOL:
				agg[k] = agg[k] or bool(eff[k])
			else:
				agg[k] = agg[k] + eff[k]
	_agg_cache = agg
	_agg_cache_size = discovered.size()
	return _agg_cache


func _complete_tech(tech_id: String, turn_num: int, by_name: String, eureka: bool) -> Dictionary:
	var t := data.get_tech(tech_id)
	discovered[tech_id] = {
		"turn": turn_num,
		"discovered_by": by_name,
		"eureka": eureka,
	}
	invalidate_effects_cache()
	if bool(t.get("requires_genius", false)):
		breakthrough_count += 1
	if active_tech_id == tech_id:
		active_tech_id = ""
	return {"completed_tech": t, "eureka": eureka, "discovered_by": by_name}
