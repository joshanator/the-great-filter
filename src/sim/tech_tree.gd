class_name TechTree
extends RefCounted

## Manages the Branching Historical Tech Tree, Insight progress,
## Living Lead-Researcher Geniuses (with Discipline Synergy & Eureka bonuses — never consumed!),
## and 2-of-3 Keystone Age Advancement.

var discovered: Dictionary = {}          # tech_id -> {turn: int, discovered_by: String, eureka: bool}
var active_tech_id: String = ""
var lead_genius_id: String = ""          # Optional living Named Genius currently leading active research
var progress: Dictionary = {}            # tech_id -> float accumulated insight
var eureka_count: int = 0
var breakthrough_count: int = 0

var data: DataLoader


func _init(loader: DataLoader) -> void:
	data = loader


func reset() -> void:
	discovered.clear()
	active_tech_id = ""
	lead_genius_id = ""
	progress.clear()
	eureka_count = 0
	breakthrough_count = 0


func is_discovered(tech_id: String) -> bool:
	return discovered.has(tech_id)


func can_research_status(tech_id: String, current_age: int, has_genius: bool = true) -> Dictionary:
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
	if bool(t.get("requires_genius", false)) and not has_genius:
		return {
			"ok": false,
			"needs_genius": true,
			"reason": "Requires Inspiration of a Living Named Genius — cannot be researched by ordinary Insight alone!",
		}
	return {"ok": true, "needs_genius": false, "reason": ""}


func can_research(tech_id: String, current_age: int, has_genius: bool = true) -> bool:
	return bool(can_research_status(tech_id, current_age, has_genius)["ok"])


func get_available_techs(current_age: int, has_genius: bool = false) -> Array:
	var res: Array = []
	for t in data.techs:
		if can_research(String(t["id"]), current_age, has_genius):
			res.append(t)
	return res


func set_active_tech(tech_id: String, current_age: int, has_genius: bool = true) -> bool:
	if not can_research(tech_id, current_age, has_genius):
		return false
	active_tech_id = tech_id
	return true


func set_lead_genius(genius_id: String) -> void:
	lead_genius_id = genius_id


func ensure_active_tech(current_age: int, has_genius: bool = false) -> void:
	if not active_tech_id.is_empty() and can_research(active_tech_id, current_age, has_genius):
		return
	var avail := get_available_techs(current_age, has_genius)
	for t in avail:
		if not bool(t.get("requires_genius", false)) or has_genius:
			active_tech_id = String(t["id"])
			return
	active_tech_id = ""


func get_genius_insight_contribution(geniuses: Array, polymath_bonus: float = 0.0) -> Dictionary:
	# Living Geniuses passively generate Insight every turn AND supercharge your Active Research!
	# - Lead Genius on Active Tech: +4 Insight (+8 on Discipline Match = EUREKA SYNERGY!)
	# - Other Living Geniuses: +3 Insight each
	var total_insight := 0
	var lead_obj := {}
	var discipline_match := false
	var active_t := data.get_tech(active_tech_id)

	if not geniuses.is_empty():
		# Auto-pick best matching Genius as Lead if none explicitly assigned
		var found_lead := false
		for g in geniuses:
			if String(g["id"]) == lead_genius_id:
				lead_obj = g
				found_lead = true
				break
		if not found_lead:
			lead_obj = geniuses[0]
			if not active_t.is_empty():
				for g in geniuses:
					if String(g["discipline"]) == String(active_t.get("discipline", "")):
						lead_obj = g
						break
			lead_genius_id = String(lead_obj["id"])

	for g in geniuses:
		if not lead_obj.is_empty() and String(g["id"]) == String(lead_obj["id"]):
			var is_match := (not active_t.is_empty()) and (String(g["discipline"]) == String(active_t.get("discipline", "")))
			discipline_match = is_match
			var base_g := 8 if is_match else 4
			total_insight += int(round(float(base_g) * (1.0 + polymath_bonus)))
		else:
			total_insight += 3

	return {
		"insight": total_insight,
		"lead_genius": lead_obj,
		"discipline_match": discipline_match,
	}


func add_insight(amount: float, current_age: int, turn_num: int, lead_genius: Dictionary = {}, discipline_match: bool = false) -> Dictionary:
	var has_genius := not lead_genius.is_empty()
	ensure_active_tech(current_age, has_genius)
	if active_tech_id.is_empty():
		return {}
	var t := data.get_tech(active_tech_id)
	# Hard gate: Breakthrough (★) techs REQUIRE the inspiration of a Living Named Genius!
	if bool(t.get("requires_genius", false)) and not has_genius:
		return {"blocked_needs_genius": true}
	var speed_mult := 1.0
	if bool(t.get("requires_genius", false)) and has_genius:
		speed_mult = 1.5 if discipline_match else 1.25
	var cur := float(progress.get(active_tech_id, 0.0)) + amount * speed_mult
	progress[active_tech_id] = cur
	var cost := float(t.get("insight_cost", 10))
	if cur >= cost:
		var by_name := String(lead_genius.get("name", ""))
		return _complete_tech(active_tech_id, turn_num, by_name, discipline_match and has_genius)
	return {}


func force_unlock(tech_id: String, turn_num: int = 0) -> Dictionary:
	if is_discovered(tech_id):
		return {}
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
	return agg


func _complete_tech(tech_id: String, turn_num: int, by_name: String, eureka: bool) -> Dictionary:
	var t := data.get_tech(tech_id)
	discovered[tech_id] = {
		"turn": turn_num,
		"discovered_by": by_name,
		"eureka": eureka,
	}
	if bool(t.get("requires_genius", false)):
		breakthrough_count += 1
	if eureka:
		eureka_count += 1
	if active_tech_id == tech_id:
		active_tech_id = ""
	return {"completed_tech": t, "eureka": eureka, "discovered_by": by_name}
