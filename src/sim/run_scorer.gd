class_name RunScorer
extends RefCounted

## Computes Civilization Run Score, converts to Evolution Points (EP),
## awards First-Time Extinction Archive & Chronicle bonuses, and unlocks Steam achievements.

const ACHIEVEMENT_CATALOG: Array = [
	{"id": "ACH_FIRST_SPARK", "title": "First Spark", "desc": "Discover Controlled Fire in the Dawn Age.", "ep": 15},
	{"id": "ACH_ZOOM_OUT", "title": "Beyond the Valley", "desc": "Advance humanity into Age 2 (Agrarian Age).", "ep": 25},
	{"id": "ACH_FROZEN_ASSETS", "title": "Frozen Assets", "desc": "Log an Ice Age / Glaciation extinction in the Archive.", "ep": 15},
	{"id": "ACH_FILTER_SURVIVOR", "title": "Defying the Filter", "desc": "Avert or survive a Great Filter extinction event.", "ep": 30},
	{"id": "ACH_NO_DOWNGRADES", "title": "Honor the Craft", "desc": "Reach Age 2+ without ever downgrading a trained Specialist.", "ep": 25},
	{"id": "ACH_CLASSICAL_DAWN", "title": "Marble & Iron", "desc": "Lead civilization to Age 4 (Classical Age).", "ep": 35},
	{"id": "ACH_INDUSTRIAL_GRID", "title": "Age of Steam & Steel", "desc": "Lead civilization to Age 7 (Industrial Age).", "ep": 45},
	{"id": "ACH_FILTER_ASCENDED", "title": "Hardened Lineage", "desc": "Reach Age 6+ on Filter II (Harsh Earth) or higher.", "ep": 60},
	{"id": "ACH_PLANETARY_EARTH", "title": "Pale Blue Dot", "desc": "Zoom all the way out to Full 3D Planet Earth (Age 9).", "ep": 60},
	{"id": "ACH_INTERPLANETARY", "title": "Orbital Horizon", "desc": "Construct an Orbital Ring and enter Age 11 (Interplanetary).", "ep": 75},
	{"id": "ACH_ALIGNED_MINDS", "title": "Aligned Minds", "desc": "Discover AI Alignment in the Singularity Age.", "ep": 50},
	{"id": "ACH_TRANSCENDENCE", "title": "Beyond Spacetime", "desc": "Complete all 3 Post-Human Megaprojects and Transcend.", "ep": 150},
]

static func score_and_commit_run(
	state: GameState,
	fatal_threat: Dictionary,
	save: SaveManager,
	steam: SteamBridge,
	is_victory: bool = false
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
	state.population._update_peak()
	var peak_pop: int = max(2, state.population.peak_population_actual)
	var pop_score := int(round(100.0 * (log(float(peak_pop)) / log(10.0))))
	var victory_score := 2500 if is_victory else 0

	var total_score := age_score + tech_score + threat_score + pop_score + victory_score
	var base_ep: int = maxi(10, int(floor(float(total_score) / 20.0)))

	# First-Time Extinction Archive bonus (or Transcendence Victory bonus!)
	var new_archive_ep := 0
	var fatal_id := String(fatal_threat.get("id", "transcendence_victory" if is_victory else "unknown_extinction"))
	var is_new_extinction := false
	if not is_victory and not fatal_id.is_empty() and not (fatal_id in save.extinction_archive):
		save.extinction_archive.append(fatal_id)
		new_archive_ep = int(fatal_threat.get("archive_ep", 20))
		is_new_extinction = true
	var victory_ep := 200 if is_victory else 0

	# Check Steam / Run achievements
	var newly_unlocked_achs: Array[String] = []
	var ach_ep := 0
	var checks := [
		{"id": "ACH_FIRST_SPARK", "cond": state.tech_tree.is_discovered("controlled_fire"), "ep": 15},
		{"id": "ACH_ZOOM_OUT", "cond": state.current_age >= 2, "ep": 25},
		{"id": "ACH_FROZEN_ASSETS", "cond": fatal_id in ["glacial_snap", "major_glaciation"], "ep": 15},
		{"id": "ACH_FILTER_SURVIVOR", "cond": state.horizon.filters_averted >= 1, "ep": 30},
		{"id": "ACH_NO_DOWNGRADES", "cond": state.current_age >= 2 and state.population.specialist_downgrades_this_run == 0, "ep": 25},
		{"id": "ACH_CLASSICAL_DAWN", "cond": state.current_age >= 4, "ep": 35},
		{"id": "ACH_INDUSTRIAL_GRID", "cond": state.current_age >= 7, "ep": 45},
		{"id": "ACH_FILTER_ASCENDED", "cond": state.ascension_tier >= 1 and state.current_age >= 6, "ep": 60},
		{"id": "ACH_PLANETARY_EARTH", "cond": state.current_age >= 9, "ep": 60},
		{"id": "ACH_INTERPLANETARY", "cond": state.current_age >= 11, "ep": 75},
		{"id": "ACH_ALIGNED_MINDS", "cond": state.tech_tree.is_discovered("ai_alignment"), "ep": 50},
		{"id": "ACH_TRANSCENDENCE", "cond": is_victory, "ep": 150},
	]
	for chk in checks:
		var aid := String(chk["id"])
		if bool(chk["cond"]) and not (aid in save.steam_achievements):
			save.steam_achievements.append(aid)
			steam.unlock_achievement(aid)
			newly_unlocked_achs.append(aid)
			ach_ep += int(chk["ep"])

	var tech_eff := state.tech_tree.get_aggregate_effects()
	var genome_mods := state.genome.get_modifiers()
	var asc_info := GameState.get_ascension_info(state.ascension_tier)
	var asc_ep_mult := float(asc_info.get("ep_mult", 1.0))
	var ep_mult := (1.0 + float(tech_eff.get("ep_bonus_mult", 0.0)) + float(genome_mods.get("ep_bonus_mult", 0.0))) * asc_ep_mult
	var milestone_ep := state.milestone_ep_earned
	var total_ep_earned := int(round(float(base_ep + new_archive_ep + new_chronicle_ep + ach_ep + milestone_ep + victory_ep) * ep_mult))

	# Merge all threats humanity survived during this run into the persistent Codex archive!
	for sid in state.horizon.survived_threat_ids:
		var s_str := String(sid)
		if not s_str.is_empty() and not (s_str in save.threats_survived_archive):
			save.threats_survived_archive.append(s_str)

	var region_name := String(state.current_region.get("name", "Earth"))
	var fatal_name := "DIMENSIONAL TRANSCENDENCE" if is_victory else String(fatal_threat.get("name", "Extinction"))
	var civ_title := state.soul.get_civilization_title(state.current_age, region_name) if state.soul != null else "Humanity"
	var soul_epitaph := state.soul.build_soul_epitaph(is_victory, state.current_age, region_name, fatal_name) if state.soul != null else String(fatal_threat.get("epitaph", "Humanity faded into silence."))
	var doc_names: Array[String] = []
	if state.soul != null:
		for d in state.soul.get_active_doctrines():
			doc_names.append(String(d["name"]))

	# Unlock higher Great Filter Ascension Tiers on progress/victory!
	var prev_asc := save.highest_ascension_unlocked
	if is_victory or state.current_age >= 10:
		save.highest_ascension_unlocked = maxi(save.highest_ascension_unlocked, 3)
	elif state.current_age >= 6:
		save.highest_ascension_unlocked = maxi(save.highest_ascension_unlocked, 2)
	elif state.current_age >= 3:
		save.highest_ascension_unlocked = maxi(save.highest_ascension_unlocked, 1)
	var newly_unlocked_asc := save.highest_ascension_unlocked if save.highest_ascension_unlocked > prev_asc else -1

	# Commit to SaveManager & Hall of Civilizations Run History (most recent first, max 30!)
	save.evolution_points += total_ep_earned
	save.lifetime_ep += total_ep_earned
	save.total_runs += 1
	save.best_score = max(save.best_score, total_score)
	save.highest_age_reached = max(save.highest_age_reached, state.current_age)
	var region_id := String(state.current_region.get("id", ""))
	save.run_history.push_front({
		"run_number": save.total_runs,
		"civ_title": civ_title,
		"region_id": region_id,
		"region_name": region_name,
		"run_seed": state.run_seed,
		"run_seed_label": state.run_seed_label,
		"is_daily_run": state.is_daily_run,
		"age_reached": state.current_age,
		"turns_survived": state.turn_number,
		"peak_pop": peak_pop,
		"techs_discovered": state.tech_tree.discovered.size(),
		"total_score": total_score,
		"total_ep_earned": total_ep_earned,
		"victory": is_victory,
		"fatal_threat_name": fatal_name,
		"ascension_tier": state.ascension_tier,
		"doctrines": doc_names.duplicate(),
		"epitaph": soul_epitaph,
	})
	while save.run_history.size() > 30:
		save.run_history.pop_back()
	save.save_to_disk()

	return {
		"victory": is_victory,
		"total_score": total_score,
		"age_score": age_score,
		"tech_score": tech_score,
		"threat_score": threat_score,
		"pop_score": pop_score,
		"victory_score": victory_score,
		"victory_ep": victory_ep,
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
		"ascension_tier": state.ascension_tier,
		"ascension_ep_mult": asc_ep_mult,
		"newly_unlocked_ascension": newly_unlocked_asc,
		"threats_survived_count": state.horizon.crises_survived + state.horizon.filters_averted,
		"region_id": region_id,
		"region_name": region_name,
		"run_seed": state.run_seed,
		"run_seed_label": state.run_seed_label,
		"is_daily_run": state.is_daily_run,
		"civ_title": civ_title,
		"active_doctrines": doc_names,
		"fatal_threat_name": fatal_name,
		"epitaph": soul_epitaph,
		"turns_survived": state.turn_number,
		"age_reached": state.current_age,
		"peak_pop": peak_pop,
		"techs_discovered": state.tech_tree.discovered.size(),
	}
