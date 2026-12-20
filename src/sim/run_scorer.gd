class_name RunScorer
extends RefCounted

## Computes Civilization Run Score, converts to Evolution Points (EP),
## awards First-Time Extinction Archive & Chronicle bonuses, and unlocks Steam achievements.

static func score_and_commit_run(
	state: GameState,
	fatal_threat: Dictionary,
	save: SaveManager,
	steam: SteamBridge
) -> Dictionary:
	var age_score := 0
	for a_id in range(1, state.current_age + 1):
		var a := state.data.get_age(a_id)
		age_score += int(a.get("age_score", 100))

	var tech_score := 0
	var new_chronicle_ep := 0
	var new_chronicle_count := 0
	for tid in state.tech_tree.discovered:
		var t := state.data.get_tech(tid)
		tech_score += 90 if bool(t.get("requires_genius", false)) else 40
		if not (tid in save.tech_chronicle):
			save.tech_chronicle.append(tid)
			new_chronicle_ep += 10
			new_chronicle_count += 1
	tech_score += state.tech_tree.eureka_count * 30

	var threat_score := state.horizon.crises_survived * 150 + state.horizon.filters_averted * 400
	var peak_pop: int = max(2, state.population.peak_population_actual)
	var pop_score := int(round(100.0 * (log(float(peak_pop)) / log(10.0))))

	var total_score := age_score + tech_score + threat_score + pop_score
	var base_ep: int = maxi(10, int(floor(float(total_score) / 20.0)))

	# First-Time Extinction Archive bonus!
	var new_archive_ep := 0
	var fatal_id := String(fatal_threat.get("id", "unknown_extinction"))
	var is_new_extinction := false
	if not fatal_id.is_empty() and not (fatal_id in save.extinction_archive):
		save.extinction_archive.append(fatal_id)
		new_archive_ep = int(fatal_threat.get("archive_ep", 20))
		is_new_extinction = true

	# Check Steam / Run achievements
	var newly_unlocked_achs: Array[String] = []
	var ach_ep := 0
	var checks := [
		{"id": "ACH_FIRST_SPARK", "cond": state.tech_tree.is_discovered("controlled_fire"), "ep": 15},
		{"id": "ACH_ZOOM_OUT", "cond": state.current_age >= 2, "ep": 25},
		{"id": "ACH_FROZEN_ASSETS", "cond": fatal_id in ["glacial_snap", "major_glaciation"], "ep": 15},
		{"id": "ACH_FILTER_SURVIVOR", "cond": state.horizon.filters_averted >= 1, "ep": 30},
		{"id": "ACH_NO_DOWNGRADES", "cond": state.current_age >= 2 and state.population.specialist_downgrades_this_run == 0, "ep": 25},
	]
	for chk in checks:
		var aid := String(chk["id"])
		if bool(chk["cond"]) and not (aid in save.steam_achievements):
			save.steam_achievements.append(aid)
			steam.unlock_achievement(aid)
			newly_unlocked_achs.append(aid)
			ach_ep += int(chk["ep"])

	var milestone_ep := state.milestone_ep_earned
	var total_ep_earned := base_ep + new_archive_ep + new_chronicle_ep + ach_ep + milestone_ep

	# Commit to SaveManager
	save.evolution_points += total_ep_earned
	save.lifetime_ep += total_ep_earned
	save.total_runs += 1
	save.best_score = max(save.best_score, total_score)
	save.highest_age_reached = max(save.highest_age_reached, state.current_age)
	save.save_to_disk()

	return {
		"total_score": total_score,
		"age_score": age_score,
		"tech_score": tech_score,
		"threat_score": threat_score,
		"pop_score": pop_score,
		"base_ep": base_ep,
		"new_archive_ep": new_archive_ep,
		"is_new_extinction": is_new_extinction,
		"new_chronicle_ep": new_chronicle_ep,
		"new_chronicle_count": new_chronicle_count,
		"ach_ep": ach_ep,
		"milestone_ep": milestone_ep,
		"milestone_count": state.claimed_milestones.size(),
		"newly_unlocked_achs": newly_unlocked_achs,
		"total_ep_earned": total_ep_earned,
		"fatal_threat_name": String(fatal_threat.get("name", "Extinction")),
		"epitaph": String(fatal_threat.get("epitaph", "Humanity faded into silence.")),
		"turns_survived": state.turn_number,
		"age_reached": state.current_age,
		"peak_pop": peak_pop,
		"techs_discovered": state.tech_tree.discovered.size(),
	}
