class_name TechTree
extends RefCounted

## Manages Historical Achievements, Insight discovery, Genius burn-on-discovery
## with Discipline Eureka bonuses, and 2-of-3 Keystone Age Advancement.

var discovered: Dictionary = {}          # tech_id -> {turn: int, discovered_by: String, eureka: bool}
var active_tech_id: String = ""
var progress: Dictionary = {}            # tech_id -> float accumulated insight
var eureka_count: int = 0
var breakthrough_count: int = 0

var data: DataLoader


func _init(loader: DataLoader) -> void:
	data = loader


func reset() -> void:
	discovered.clear()
	active_tech_id = ""
	progress.clear()
	eureka_count = 0
	breakthrough_count = 0


func is_discovered(tech_id: String) -> bool:
	return discovered.has(tech_id)


func can_research(tech_id: String, current_age: int) -> bool:
	if is_discovered(tech_id):
		return false
	var t := data.get_tech(tech_id)
	if t.is_empty() or int(t.get("age", 1)) > current_age:
		return false
	for pre in t.get("prereqs", []):
		if not is_discovered(String(pre)):
			return false
	return true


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
	# Prefer non-Genius-required techs first as default auto-research
	for t in avail:
		if not bool(t.get("requires_genius", false)):
			active_tech_id = String(t["id"])
			return
	if not avail.is_empty():
		active_tech_id = String(avail[0]["id"])
	else:
		active_tech_id = ""


func add_insight(amount: float, current_age: int, turn_num: int) -> Dictionary:
	# Returns {completed_tech: Dictionary} if active non-genius tech completes
	ensure_active_tech(current_age)
	if active_tech_id.is_empty():
		return {}
	var t := data.get_tech(active_tech_id)
	var cur := float(progress.get(active_tech_id, 0.0)) + amount
	progress[active_tech_id] = cur
	var cost := float(t.get("insight_cost", 10))
	if cur >= cost and not bool(t.get("requires_genius", false)):
		return _complete_tech(active_tech_id, turn_num, "", false)
	return {}


func burn_genius_for_tech(tech_id: String, genius: Dictionary, current_age: int, turn_num: int, current_insight_pool: float) -> Dictionary:
	# Burning a Genius sparks a Breakthrough (★) or instantly finishes a Foundational tech!
	# Discipline match slashes required Insight cost by 50% and awards a Eureka bonus!
	if not can_research(tech_id, current_age):
		return {"ok": false, "reason": "Prerequisites not met or already discovered"}
	var t := data.get_tech(tech_id)
	var discipline_match := String(genius.get("discipline", "")) == String(t.get("discipline", ""))
	var base_cost := float(t.get("insight_cost", 10))
	var needed := base_cost * (0.5 if discipline_match else 0.75)
	var already_invested := float(progress.get(tech_id, 0.0))
	var remaining: float = maxf(0.0, needed - already_invested)
	if current_insight_pool < remaining:
		return {"ok": false, "reason": "Need %d more Insight (have %d)" % [int(ceil(remaining)), int(floor(current_insight_pool))]}

	var res := _complete_tech(tech_id, turn_num, String(genius.get("name", "Genius")), discipline_match)
	res["ok"] = true
	res["insight_spent"] = remaining
	res["eureka"] = discipline_match
	return res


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
		"forager_food_bonus": 0,
		"cold_resistance": 0.0,
		"passive_warmth": 0,
		"predator_defense": 0,
		"passive_wealth": 0,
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
