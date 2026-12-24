class_name PopulationManager
extends RefCounted

## Manages the 4 Human Classes:
##   1. Normal (workforce backbone — starts with 2: Adam & Eve)
##   2. Specialist (trained from Normal; permanently downgrades to Normal if assigned to a Normal slot!)
##   3. Genius (individually named heroes; never merged into cohorts; burnt on discovery!)
##   4. Dependent (consumes Food; unallocatable early until late-game Accommodation techs!)

const DEPENDENT_CATEGORY_ORDER: Array[String] = ["child", "elder", "disabled", "injured"]
const DEPENDENT_CATEGORY_META: Dictionary = {
	"child": {
		"singular": "Child",
		"plural": "Children",
		"note": "Too young for heavy labor yet",
	},
	"elder": {
		"singular": "Elder",
		"plural": "Elders",
		"note": "Aged beyond hard physical labor",
	},
	"disabled": {
		"singular": "Disabled",
		"plural": "Disabled",
		"note": "Physical or developmental disability (later Accommodation techs empower them)",
	},
	"injured": {
		"singular": "Injured / Chronically Ill",
		"plural": "Injured / Chronically Ill",
		"note": "Recovering from severe injury or chronic illness (later Medicine helps)",
	},
}

var normal_total: int = 2
var specialist_total: int = 0
var dependent_total: int = 0
var dependent_breakdown: Dictionary = {"child": 0, "elder": 0, "disabled": 0, "injured": 0}
var geniuses: Array = [] # Array of {id: String, name: String, discipline: String, assigned_hex: Vector2i}

var cohort_scale: int = 1 # 1 in Age 1, 10 in Age 2, etc.
var peak_population_actual: int = 2
var pop_bank: float = 0.0 # Accumulates net Pop/turn (Births - Mortality): >= +1.0 spawns human, <= -1.0 kills human!
var genius_spark: float = 0.0 # 0..100 deterministic Scholarly Emergence gauge so Geniuses still arise at Housing Cap!
var specialist_downgrades_this_run: int = 0
var _genius_counter: int = 0

var data: DataLoader
var rng: RandomNumberGenerator


func _init(loader: DataLoader, random_gen: RandomNumberGenerator) -> void:
	data = loader
	rng = random_gen


func reset(starting_normals: int = 2) -> void:
	normal_total = starting_normals
	specialist_total = 0
	dependent_total = 0
	dependent_breakdown = {"child": 0, "elder": 0, "disabled": 0, "injured": 0}
	geniuses.clear()
	cohort_scale = 1
	peak_population_actual = starting_normals
	pop_bank = 0.0
	genius_spark = 0.0
	specialist_downgrades_this_run = 0
	_genius_counter = 0


func _roll_dependent_reason() -> String:
	var r := rng.randf() if rng != null else 0.25
	if r < 0.50:
		return "child"
	elif r < 0.70:
		return "elder"
	elif r < 0.90:
		return "disabled"
	return "injured"


func add_dependent(reason: String = "", count: int = 1) -> String:
	var last_reason := ""
	for _i in range(maxi(0, count)):
		var rk := reason if DEPENDENT_CATEGORY_META.has(reason) else _roll_dependent_reason()
		dependent_total += 1
		dependent_breakdown[rk] = int(dependent_breakdown.get(rk, 0)) + 1
		last_reason = rk
	return last_reason


func remove_one_dependent() -> String:
	if dependent_total <= 0:
		return ""
	sync_dependent_breakdown()
	dependent_total -= 1
	var pool: Array[String] = []
	for rk: String in DEPENDENT_CATEGORY_ORDER:
		var c := int(dependent_breakdown.get(rk, 0))
		for _j in range(c):
			pool.append(rk)
	if pool.is_empty():
		return ""
	var chosen := pool[rng.randi_range(0, pool.size() - 1)] if rng != null else pool[0]
	dependent_breakdown[chosen] = maxi(0, int(dependent_breakdown.get(chosen, 0)) - 1)
	return chosen


func sync_dependent_breakdown() -> void:
	# Ensures sum(dependent_breakdown) always strictly equals dependent_total (including legacy saves).
	var clean: Dictionary = {}
	var sum_val := 0
	for rk: String in DEPENDENT_CATEGORY_ORDER:
		var v := maxi(0, int(dependent_breakdown.get(rk, 0)))
		clean[rk] = v
		sum_val += v
	dependent_breakdown = clean
	dependent_total = maxi(0, dependent_total)
	while sum_val < dependent_total:
		var rk := _roll_dependent_reason()
		dependent_breakdown[rk] = int(dependent_breakdown[rk]) + 1
		sum_val += 1
	while sum_val > dependent_total:
		for rk: String in DEPENDENT_CATEGORY_ORDER:
			if sum_val <= dependent_total:
				break
			if int(dependent_breakdown[rk]) > 0:
				dependent_breakdown[rk] = int(dependent_breakdown[rk]) - 1
				sum_val -= 1


func get_dependent_breakdown() -> Dictionary:
	sync_dependent_breakdown()
	return dependent_breakdown.duplicate()


static func get_dependent_label(reason: String, scaled_count: int = 1) -> String:
	var meta: Dictionary = DEPENDENT_CATEGORY_META.get(reason, {})
	if meta.is_empty():
		return reason.capitalize()
	return String(meta["singular"]) if scaled_count == 1 else String(meta["plural"])


func format_dependent_breakdown_lines() -> Array[String]:
	sync_dependent_breakdown()
	var lines: Array[String] = []
	for rk: String in DEPENDENT_CATEGORY_ORDER:
		var cnt := int(dependent_breakdown.get(rk, 0))
		if cnt <= 0:
			continue
		var scaled := cnt * cohort_scale
		var lbl := get_dependent_label(rk, scaled)
		var note := String(DEPENDENT_CATEGORY_META[rk]["note"])
		lines.append("• %s: %s — %s" % [lbl, format_pop(scaled), note])
	return lines


func format_dependent_summary_inline() -> String:
	sync_dependent_breakdown()
	var total_str := format_pop(dependent_total * cohort_scale)
	if dependent_total <= 0:
		return total_str
	var parts: Array[String] = []
	for rk: String in DEPENDENT_CATEGORY_ORDER:
		var cnt := int(dependent_breakdown.get(rk, 0))
		if cnt <= 0:
			continue
		var scaled := cnt * cohort_scale
		parts.append("%s %s" % [format_pop(scaled), get_dependent_label(rk, scaled)])
	if parts.is_empty():
		return total_str
	return "%s (%s)" % [total_str, ", ".join(parts)]


func get_total_tokens() -> int:
	return normal_total + specialist_total + dependent_total + geniuses.size()


func get_non_genius_tokens() -> int:
	return normal_total + specialist_total + dependent_total


func get_able_bodied_tokens() -> int:
	return normal_total + specialist_total


func get_scaled_able_bodied() -> int:
	return get_able_bodied_tokens() * cohort_scale


func get_scaled_population() -> int:
	return get_non_genius_tokens() * cohort_scale


func get_actual_population() -> int:
	return (normal_total + specialist_total + dependent_total) * cohort_scale + geniuses.size()


func get_scaled_housing_cap(hex_map: HexMap, current_age: int = 1) -> int:
	return get_housing_cap(hex_map, current_age) * cohort_scale


func get_assigned_normals(hex_map: HexMap) -> int:
	var count := 0
	for c in hex_map.tiles:
		count += int(hex_map.tiles[c]["staffed_normals"])
	return count


func get_assigned_specialists(hex_map: HexMap) -> int:
	var count := 0
	for c in hex_map.tiles:
		count += int(hex_map.tiles[c]["staffed_specialists"])
	return count


func get_assigned_total(hex_map: HexMap) -> int:
	return get_assigned_normals(hex_map) + get_assigned_specialists(hex_map)


func get_idle_normals(hex_map: HexMap) -> int:
	return max(0, normal_total - get_assigned_normals(hex_map))


func get_idle_specialists(hex_map: HexMap) -> int:
	return max(0, specialist_total - get_assigned_specialists(hex_map))


func get_scaled_idle_normals(hex_map: HexMap) -> int:
	return get_idle_normals(hex_map) * cohort_scale


func get_scaled_idle_specialists(hex_map: HexMap) -> int:
	return get_idle_specialists(hex_map) * cohort_scale


static func format_pop(count: int) -> String:
	var neg := count < 0
	var a := absi(count)
	var out := ""
	if a < 1000:
		out = "%d" % a
	elif a < 1000000:
		out = "%dK" % (a / 1000) if (a % 1000) == 0 else "%.1fK" % (float(a) / 1000.0)
	elif a < 1000000000:
		out = "%dM" % (a / 1000000) if (a % 1000000) == 0 else "%.1fM" % (float(a) / 1000000.0)
	else:
		out = "%dB" % (a / 1000000000) if (a % 1000000000) == 0 else "%.1fB" % (float(a) / 1000000000.0)
	return ("-" + out) if neg else out


static func format_pop_signed(delta: int) -> String:
	if delta > 0:
		return "+" + format_pop(delta)
	if delta < 0:
		return "-" + format_pop(absi(delta))
	return "0"


static func format_pop_rate(tokens_per_turn: float, scale: int = 1) -> String:
	var scaled := tokens_per_turn * float(maxi(1, scale))
	var sign_str := "+" if scaled >= 0.0 else "-"
	var a := absf(scaled)
	if scale <= 1:
		return "%s%.1f" % [sign_str, a]
	if a < 1000.0:
		if absf(a - round(a)) < 0.05:
			return "%s%d" % [sign_str, int(round(a))]
		return "%s%.1f" % [sign_str, a]
	if a < 1000000.0:
		var k := a / 1000.0
		if absf(k - round(k)) < 0.05:
			return "%s%dK" % [sign_str, int(round(k))]
		return "%s%.1fK" % [sign_str, k]
	if a < 1000000000.0:
		var m := a / 1000000.0
		if absf(m - round(m)) < 0.05:
			return "%s%dM" % [sign_str, int(round(m))]
		return "%s%.1fM" % [sign_str, m]
	var b := a / 1000000000.0
	if absf(b - round(b)) < 0.05:
		return "%s%dB" % [sign_str, int(round(b))]
	return "%s%.1fB" % [sign_str, b]


static func format_scale_tag(scale: int) -> String:
	return "×%s" % format_pop(maxi(1, scale))


func format_units(tokens: int) -> String:
	return format_pop(tokens * cohort_scale)


func format_units_signed(tokens: int) -> String:
	return format_pop_signed(tokens * cohort_scale)


func get_unit_noun(tokens: int = 1) -> String:
	if cohort_scale <= 1:
		return "Human" if absi(tokens) == 1 else "Humans"
	return "People"


func get_food_upkeep(food_upkeep_mult: float) -> int:
	# Every human token (Normal, Specialist, Dependent, Genius) consumes 1.5 Food base!
	var raw := float(normal_total + specialist_total + dependent_total + geniuses.size()) * 1.5
	var adjusted: float = raw * maxf(0.45, 1.0 + food_upkeep_mult)
	return maxi(1, int(ceil(adjusted)))


func get_housing_cap(hex_map: HexMap, current_age: int = 1) -> int:
	var cap := 5 # Natural valley base capacity (Ages 1-2)
	if current_age >= 11:
		cap = 24
	elif current_age >= 9:
		cap = 16
	elif current_age >= 7:
		cap = 12
	elif current_age >= 5:
		cap = 9
	elif current_age >= 3:
		cap = 7
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var h_base := int(card.get("housing", card.get("housing_cap", 0)))
		if h_base > 0:
			var raw := h_base * int(t["level"])
			var eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), current_age)
			if eff < 1.0:
				cap += maxi(1, int(floor(float(raw) * eff)))
			else:
				cap += raw
	return cap


func get_max_slots_for_tile(tile: Dictionary, card: Dictionary) -> int:
	var base_slots := int(card.get("slots", 0))
	if base_slots <= 0:
		return 0
	var lvl := maxi(1, int(tile.get("level", 1)))
	if bool(card.get("stackable", false)):
		return base_slots * lvl
	return base_slots


func assign_to_hex(hex_map: HexMap, coord: Vector2i, human_class: String, allow_downgrade: bool = false) -> Dictionary:
	var tile: Dictionary = hex_map.get_tile(coord)
	if tile.is_empty() or String(tile["building_id"]).is_empty():
		return {"ok": false, "reason": "No building on this hex"}

	var card := data.get_card(String(tile["building_id"]))
	var slot_type := String(card.get("slot_type", "none"))
	var max_slots := get_max_slots_for_tile(tile, card)
	if max_slots <= 0 or slot_type == "none":
		return {"ok": false, "reason": "This structure requires no staffing"}

	var filled := int(tile["staffed_normals"]) + int(tile["staffed_specialists"])
	if filled >= max_slots:
		return {"ok": false, "reason": "All %d slots on this hex are filled" % max_slots}

	if human_class == "dependent":
		return {"ok": false, "reason": "Dependents cannot be allocated until later-Age Accommodation advancements!"}

	if human_class == "normal":
		if slot_type == "specialist":
			return {"ok": false, "reason": "Requires a trained Specialist"}
		if get_idle_normals(hex_map) <= 0:
			return {"ok": false, "reason": "No idle Normal humans available"}
		tile["staffed_normals"] = int(tile["staffed_normals"]) + 1
		return {"ok": true, "downgraded": false}

	if human_class == "specialist":
		if get_idle_specialists(hex_map) <= 0:
			return {"ok": false, "reason": "No idle Specialists available"}
		if slot_type == "specialist":
			tile["staffed_specialists"] = int(tile["staffed_specialists"]) + 1
			return {"ok": true, "downgraded": false}
		# Specialist into a Normal slot -> PERMANENT DOWNGRADE!
		if not allow_downgrade:
			return {"ok": false, "needs_downgrade_confirm": true, "reason": "Assigning a Specialist to a Normal slot permanently downgrades them to a Normal human!"}
		specialist_total -= 1
		normal_total += 1
		specialist_downgrades_this_run += 1
		tile["staffed_normals"] = int(tile["staffed_normals"]) + 1
		return {"ok": true, "downgraded": true}

	return {"ok": false, "reason": "Unknown human class"}


func unassign_from_hex(hex_map: HexMap, coord: Vector2i) -> bool:
	var tile: Dictionary = hex_map.get_tile(coord)
	if tile.is_empty():
		return false
	if int(tile["staffed_specialists"]) > 0:
		tile["staffed_specialists"] = int(tile["staffed_specialists"]) - 1
		return true
	if int(tile["staffed_normals"]) > 0:
		tile["staffed_normals"] = int(tile["staffed_normals"]) - 1
		return true
	return false


func clear_all_assignments(hex_map: HexMap) -> void:
	for c in hex_map.tiles:
		hex_map.tiles[c]["staffed_normals"] = 0
		hex_map.tiles[c]["staffed_specialists"] = 0
		hex_map.tiles[c]["staffed_genius_id"] = ""
	for g in geniuses:
		g["assigned_hex"] = Vector2i(999, 999)


var last_auto_staff_roles: Array[String] = []


func _tile_worker_profile(hex_map: HexMap, coord: Vector2i, card: Dictionary) -> Dictionary:
	var yld: Dictionary = card.get("yields", {})
	var f := int(yld.get("food", 0))
	var m := int(yld.get("materials", 0))
	var ins := int(yld.get("insight", 0))
	var w := int(yld.get("warmth", 0))
	var pwr := int(yld.get("power", card.get("power_output", 0)))
	var aln := int(yld.get("alignment", card.get("alignment_output", 0)))
	var cmp := int(yld.get("compute", card.get("compute_output", 0)))
	var adj: Dictionary = card.get("adjacency_bonus", {})
	if not adj.is_empty():
		var req_b := String(adj.get("biome", ""))
		var res_k := String(adj.get("resource", ""))
		var amt := int(adj.get("amount", 0))
		var matched := false
		if req_b == "river" and hex_map.is_freshwater(coord):
			matched = true
		elif String(hex_map.tiles[coord].get("biome", "")) == req_b:
			matched = true
		if matched and amt > 0:
			if res_k == "food":
				f += amt
			elif res_k == "materials":
				m += amt
			elif res_k == "insight":
				ins += amt
			elif res_k == "warmth":
				w += amt
	var feat := String(hex_map.tiles[coord].get("feature", ""))
	if not feat.is_empty() and not HexMap.is_dangerous_feature(feat) and HexMap.is_building_compatible_with_feature(feat, String(card.get("id", ""))):
		var fb: Dictionary = HexMap.get_feature_info(feat).get("yields", {})
		f += int(fb.get("food", 0))
		m += int(fb.get("materials", 0))
		ins += int(fb.get("insight", 0))
		w += int(fb.get("warmth", 0))
	return {
		"food": f,
		"materials": m,
		"insight": ins,
		"warmth": w,
		"power": pwr,
		"alignment": aln,
		"compute": cmp,
		"spec_convert": int(card.get("specialist_convert", 0)),
		"has_defense": not (card.get("threat_defense", {}) as Dictionary).is_empty(),
		"age": int(card.get("age", 1)),
	}


func auto_staff_idle(hex_map: HexMap, priority_ctx: Dictionary = {}) -> int:
	# Survival-aware smart auto-staffing: pre-indexes open built tiles once (O(built * workers) instead of
	# scanning all 92 globe tiles per worker!), dynamically prioritizes Food/Warmth/Power/Alignment deficits,
	# skips retired Food in Age 12 Post-Biological runs, and never auto-downgrades Specialists!
	var assigned := 0
	last_auto_staff_roles.clear()
	var seen_roles: Dictionary = {}

	var cur_age := int(priority_ctx.get("current_age", 1))
	var food_retired := bool(priority_ctx.get("food_retired", false))
	var sim_food_net := int(priority_ctx.get("food_net", 0))
	var food_stored := int(priority_ctx.get("food_stored", 0))
	var starving := (not food_retired) and bool(priority_ctx.get("starving", false))
	var sim_warmth := int(priority_ctx.get("warmth", 0))
	var warmth_target := int(priority_ctx.get("warmth_target", 4 if cur_age <= 3 else 0))
	var sim_power_gap := int(priority_ctx.get("power_gap", 0))
	var sim_align_gap := int(priority_ctx.get("align_gap", 0))

	# Pre-collect built tiles with open slots once (single pass across map!)
	var open_by_role := {"specialist": [], "normal": []}
	var used_norm := 0
	var used_spec := 0
	for c in hex_map.tiles:
		var t: Dictionary = hex_map.tiles[c]
		var sn := int(t["staffed_normals"])
		var ss := int(t["staffed_specialists"])
		used_norm += sn
		used_spec += ss
		var bid := String(t["building_id"])
		if bid.is_empty():
			continue
		var card := data.get_card(bid)
		var stype := String(card.get("slot_type", "none"))
		if stype != "specialist" and stype != "normal":
			continue
		var cap := int(t["level"]) * int(card.get("slots", 1))
		var staffed := sn + ss
		if staffed >= cap:
			continue
		(open_by_role[stype] as Array).append({
			"coord": c,
			"tile": t,
			"cap": cap,
			"staffed": staffed,
			"level": int(t["level"]),
			"prof": _tile_worker_profile(hex_map, c, card),
		})

	var idle_by_role := {
		"specialist": maxi(0, specialist_total - used_spec),
		"normal": maxi(0, normal_total - used_norm),
	}

	for role in ["specialist", "normal"]:
		var avail := int(idle_by_role[role])
		var cands: Array = open_by_role[role]
		while avail > 0 and not cands.is_empty():
			var best_idx := -1
			var best_score := -1e9
			var best_role_tag := ""
			for i in range(cands.size()):
				var entry: Dictionary = cands[i]
				if int(entry["staffed"]) >= int(entry["cap"]):
					continue
				var c: Vector2i = entry["coord"]
				var prof: Dictionary = entry["prof"]
				var f := 0 if food_retired else int(prof["food"])
				var m := int(prof["materials"])
				var ins := int(prof["insight"])
				var w := int(prof["warmth"])
				var pwr := int(prof["power"])
				var aln := int(prof["alignment"])
				var cmp := int(prof["compute"])
				var sc_conv := int(prof["spec_convert"])
				var sc := float(int(prof["age"])) * 6.5
				sc += float(f) * 3.8 + float(m) * 2.8 + float(ins) * 4.4
				if cur_age <= 3:
					sc += float(w) * 2.8
				sc += float(pwr) * 2.5 + float(aln) * 3.6 + float(cmp) * 2.0 + float(sc_conv) * 5.0
				if bool(prof["has_defense"]):
					sc += 4.0
				var tag := "Output"
				if (not food_retired) and (starving or sim_food_net < 1 or (food_stored < 5 and sim_food_net < 2)):
					if f > 0:
						sc += float(f) * 65.0
						tag = "Food"
				if cur_age <= 3 and sim_warmth < warmth_target and w > 0:
					sc += float(w) * 48.0
					if tag == "Output":
						tag = "Warmth"
				if cur_age >= 7 and sim_power_gap > 0 and pwr > 0:
					sc += float(pwr) * 52.0
					if tag == "Output":
						tag = "Power"
				if cur_age >= 10 and sim_align_gap > 0 and aln > 0:
					sc += float(aln) * 58.0
					if tag == "Output":
						tag = "Alignment"
				if tag == "Output":
					if f >= maxi(m, maxi(ins, w)) and f > 0:
						tag = "Food"
					elif ins >= maxi(m, w) and ins > 0:
						tag = "Insight"
					elif w > m and w > 0 and cur_age <= 3:
						tag = "Warmth"
					elif m > 0:
						tag = "Materials"
					elif aln > 0:
						tag = "Alignment"
					elif pwr > 0:
						tag = "Power"
					elif sc_conv > 0:
						tag = "Training"
				sc += float(int(entry["level"])) * 0.4
				sc += float(c.x * 7 + c.y * 13) * 0.0001
				if sc > best_score:
					best_score = sc
					best_idx = i
					best_role_tag = tag
			if best_idx < 0:
				break
			var chosen: Dictionary = cands[best_idx]
			var tile: Dictionary = chosen["tile"]
			var best_prof: Dictionary = chosen["prof"]
			if role == "specialist":
				tile["staffed_specialists"] = int(tile["staffed_specialists"]) + 1
			else:
				tile["staffed_normals"] = int(tile["staffed_normals"]) + 1
			chosen["staffed"] = int(chosen["staffed"]) + 1
			avail -= 1
			assigned += 1
			if not best_role_tag.is_empty() and not seen_roles.has(best_role_tag):
				seen_roles[best_role_tag] = true
				last_auto_staff_roles.append(best_role_tag)
			sim_food_net += 0 if food_retired else int(best_prof.get("food", 0))
			sim_warmth += int(best_prof.get("warmth", 0))
			sim_power_gap = maxi(0, sim_power_gap - int(best_prof.get("power", 0)))
			sim_align_gap = maxi(0, sim_align_gap - int(best_prof.get("alignment", 0)))
	return assigned


func train_specialist(hex_map: HexMap) -> bool:
	if get_idle_normals(hex_map) <= 0:
		return false
	normal_total -= 1
	specialist_total += 1
	return true


func _get_era_genius_bucket(current_age: int) -> String:
	if current_age <= 2:
		return "early"
	elif current_age <= 4:
		return "ancient"
	elif current_age <= 6:
		return "medieval_ren"
	elif current_age <= 8:
		return "industrial_atomic"
	elif current_age <= 10:
		return "info_singularity"
	return "cosmic"


func spawn_genius(preferred_discipline: String = "", current_age: int = 1) -> Dictionary:
	var disc := preferred_discipline
	var allowed_discs: Array[String] = ["Engineering", "Biology", "Society", "Math", "Physics"]
	if current_age >= 8:
		allowed_discs.append("Compute")
	if disc.is_empty() or (not (disc in allowed_discs) and disc != "Compute"):
		disc = allowed_discs[rng.randi_range(0, allowed_discs.size() - 1)]

	var era_key := _get_era_genius_bucket(current_age)
	var era_dict: Dictionary = data.era_genius_names.get(era_key, {})
	var pool: Array = era_dict.get(disc, data.genius_names.get(disc, ["Luminary"]))
	if pool.is_empty():
		pool = ["Luminary"]
	var gname := String(pool[rng.randi_range(0, pool.size() - 1)])
	_genius_counter += 1
	var g := {
		"id": "genius_%d" % _genius_counter,
		"name": gname,
		"discipline": disc,
		"era_age": current_age,
		"assigned_hex": Vector2i(999, 999),
	}
	geniuses.append(g)
	_update_peak()
	return g


func consume_genius(genius_id: String, keep_chance: float = 0.0) -> Dictionary:
	# Returns {found: bool, genius: Dictionary, kept: bool}
	for i in range(geniuses.size()):
		if String(geniuses[i]["id"]) == genius_id:
			var g: Dictionary = geniuses[i]
			if keep_chance > 0.0 and rng.randf() < keep_chance:
				return {"found": true, "genius": g, "kept": true}
			geniuses.remove_at(i)
			return {"found": true, "genius": g, "kept": false}
	return {"found": false, "genius": {}, "kept": false}


static func get_genius_aura_text(discipline: String) -> String:
	match discipline:
		"Engineering": return "Living Aura: +20% Mat & -10% Build Cost"
		"Biology": return "Living Aura: +20% Food & -0.15 Mortality"
		"Physics": return "Living Aura: +20% Insight & +15% Clarity"
		"Math": return "Living Aura: +20% Insight & +15% Golden Age"
		"Society": return "Living Aura: +2 Civic Cohesion & +20% Golden Age"
		"Compute": return "Living Aura: +4 AI Align, +4 Compute & +15% Insight"
	return "Living Aura: +10% Insight"


func get_living_genius_auras() -> Dictionary:
	var auras := {
		"food_mult": 0.0,
		"materials_mult": 0.0,
		"insight_mult": 0.0,
		"build_cost_discount": 0.0,
		"mortality_reduction": 0.0,
		"horizon_clarity": 0.0,
		"golden_age_rate": 0.0,
		"cohesion_bonus": 0,
		"compute_bonus": 0,
		"alignment_bonus": 0,
	}
	for g in geniuses:
		match String(g.get("discipline", "")):
			"Engineering":
				auras["materials_mult"] += 0.20
				auras["build_cost_discount"] += 0.10
			"Biology":
				auras["food_mult"] += 0.20
				auras["mortality_reduction"] += 0.15
			"Physics":
				auras["insight_mult"] += 0.20
				auras["horizon_clarity"] += 0.15
			"Math":
				auras["insight_mult"] += 0.20
				auras["golden_age_rate"] += 0.15
			"Society":
				auras["cohesion_bonus"] += 2
				auras["golden_age_rate"] += 0.20
			"Compute":
				auras["alignment_bonus"] += 4
				auras["compute_bonus"] += 4
				auras["insight_mult"] += 0.15
	return auras


func project_demographics(
	projected_food_after_upkeep: int,
	hex_map: HexMap,
	growth_mult: float,
	mortality_reduction: float,
	cold_exposure: bool = false,
	plague_or_ash: bool = false,
	current_age: int = 1,
	post_biological: bool = false
) -> Dictionary:
	var cap := get_housing_cap(hex_map, current_age)
	var non_genius := normal_total + specialist_total + dependent_total

	# 1. Births per turn (requires Food > 0 and available Housing Cap)
	var births := 0.0
	if projected_food_after_upkeep > 0 and non_genius < cap:
		births = (0.45 + minf(float(projected_food_after_upkeep), 10.0) * 0.045) * (1.0 + growth_mult)
		if cold_exposure:
			births *= 0.55

	# 2. Mortality per turn (base wilderness harshness + overcrowding + exposure + plague/ash + starvation)
	# Consciousness Uploading (post_biological) eliminates baseline biological aging while hazards still apply!
	var base_mort := 0.0 if post_biological else maxf(0.05, 0.25 - mortality_reduction)
	var extra_mort := 0.0
	if non_genius > cap:
		extra_mort += 0.30
	if cold_exposure:
		extra_mort += 0.55
	if plague_or_ash:
		extra_mort += 0.50
	if projected_food_after_upkeep < 0:
		extra_mort += 0.75

	var mortality := base_mort + extra_mort
	var net := births - mortality
	return {
		"births": births,
		"mortality": mortality,
		"net": net,
		"bank": pop_bank,
	}


func get_genius_spark_rate(genius_bonus: float, current_age: int = 1) -> float:
	# Generational & institutional Genius emergence per turn (0..100 scale):
	# ensures thriving empires at Housing Cap still produce Luminaries for Breakthrough Walls!
	var base_era := 6.0 + float(maxi(0, current_age - 1)) * 1.5
	var spec_boost := minf(18.0, float(specialist_total) * 3.0)
	var bonus_boost := maxf(0.0, genius_bonus) * 44.0
	return clampf(base_era + spec_boost + bonus_boost, 6.0, 50.0)


func process_demographics(demo: Dictionary, hex_map: HexMap, dependent_reduction: float, genius_bonus: float, current_age: int = 1, can_emerge_genius: bool = true, preferred_discipline: String = "") -> Dictionary:
	var result := {"born_normal": 0, "born_dependent": 0, "born_dependent_reasons": [] as Array[String], "born_genius": {}, "died_mortality": 0}
	var cap := get_housing_cap(hex_map, current_age)
	pop_bank += float(demo.get("net", 0.0))

	# Positive accumulation -> Births!
	while pop_bank >= 1.0 and (normal_total + specialist_total + dependent_total) < cap:
		pop_bank -= 1.0
		var dep_chance := clampf(0.28 * (1.0 - dependent_reduction), 0.05, 0.40)
		if normal_total >= 2 and rng.randf() < dep_chance:
			var reason := add_dependent("", 1)
			result["born_dependent"] = int(result["born_dependent"]) + 1
			(result["born_dependent_reasons"] as Array[String]).append(reason)
		else:
			normal_total += 1
			result["born_normal"] = int(result["born_normal"]) + 1

		# Check Named Genius spark on birth!
		var g_chance := clampf(0.18 + genius_bonus, 0.05, 0.85)
		if geniuses.size() < 3 and rng.randf() < g_chance:
			var pref := preferred_discipline if (not preferred_discipline.is_empty() and rng.randf() < 0.55) else ""
			result["born_genius"] = spawn_genius(pref, current_age)
			genius_spark = 0.0

	# Deterministic Generational / Scholarly Genius Emergence (works EVEN at full Housing Cap!)
	if (result["born_genius"] as Dictionary).is_empty() and can_emerge_genius and not is_extinct() and geniuses.size() < 3:
		genius_spark += get_genius_spark_rate(genius_bonus, current_age)
		if genius_spark >= 100.0:
			genius_spark -= 100.0
			var pref := preferred_discipline if (not preferred_discipline.is_empty() and rng.randf() < 0.65) else ""
			result["born_genius"] = spawn_genius(pref, current_age)

	# Negative accumulation -> Mortality deaths!
	while pop_bank <= -1.0 and not is_extinct():
		pop_bank += 1.0
		if _kill_one_human(hex_map):
			result["died_mortality"] = int(result["died_mortality"]) + 1

	pop_bank = clampf(pop_bank, -0.99, 0.99)
	_update_peak()
	return result


func _kill_one_human(hex_map: HexMap) -> bool:
	var killed := false
	if dependent_total > 0 and rng.randf() < 0.50:
		remove_one_dependent()
		killed = true
	elif normal_total > 0:
		normal_total -= 1
		killed = true
	elif specialist_total > 0:
		specialist_total -= 1
		killed = true
	elif dependent_total > 0:
		remove_one_dependent()
		killed = true
	if killed:
		_clamp_assignments(hex_map)
		if normal_total + specialist_total + dependent_total <= 0:
			geniuses.clear()
	return killed


func apply_casualties(ratio: float, hex_map: HexMap, min_survivors: int = 0) -> int:
	var total_non_genius := normal_total + specialist_total + dependent_total
	if total_non_genius <= 0:
		return 0
	var losses := int(ceil(float(total_non_genius) * clampf(ratio, 0.0, 1.0)))
	if min_survivors > 0:
		losses = min(losses, max(0, total_non_genius - min_survivors))
	var actual_lost := 0
	for _i in range(losses):
		# Dependents and Normals hit before Specialists
		if dependent_total > 0 and rng.randf() < 0.45:
			remove_one_dependent()
			actual_lost += 1
		elif normal_total > 0:
			normal_total -= 1
			actual_lost += 1
		elif specialist_total > 0:
			specialist_total -= 1
			actual_lost += 1
		elif dependent_total > 0:
			remove_one_dependent()
			actual_lost += 1

	# Clamp assignments on hexes so assigned count never exceeds living totals
	_clamp_assignments(hex_map)
	if normal_total + specialist_total + dependent_total <= 0:
		geniuses.clear()
	return actual_lost


func wipe_all(hex_map: HexMap) -> void:
	normal_total = 0
	specialist_total = 0
	dependent_total = 0
	dependent_breakdown = {"child": 0, "elder": 0, "disabled": 0, "injured": 0}
	geniuses.clear()
	clear_all_assignments(hex_map)


func promote_cohort_scale(new_scale: int) -> void:
	cohort_scale = new_scale
	# Promote smoothly: keep active board count snappy (~4-8 tokens on Age 2 transition)
	normal_total = max(3, normal_total)
	_update_peak()


func is_extinct() -> bool:
	return (normal_total + specialist_total + dependent_total) <= 0


func _clamp_assignments(hex_map: HexMap) -> void:
	while get_assigned_normals(hex_map) > normal_total:
		var removed := false
		for c in hex_map.tiles:
			if int(hex_map.tiles[c]["staffed_normals"]) > 0:
				hex_map.tiles[c]["staffed_normals"] = int(hex_map.tiles[c]["staffed_normals"]) - 1
				removed = true
				break
		if not removed:
			break
	while get_assigned_specialists(hex_map) > specialist_total:
		var removed := false
		for c in hex_map.tiles:
			if int(hex_map.tiles[c]["staffed_specialists"]) > 0:
				hex_map.tiles[c]["staffed_specialists"] = int(hex_map.tiles[c]["staffed_specialists"]) - 1
				removed = true
				break
		if not removed:
			break


func _update_peak() -> void:
	peak_population_actual = max(peak_population_actual, get_actual_population())
