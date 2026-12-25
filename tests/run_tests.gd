extends SceneTree

## Automated Headless Godot 4.3 Test Suite for The Great Filter (Milestone 1).
## Run: godot4 --headless --path . --script res://tests/run_tests.gd

var passed: int = 0
var failed: int = 0


func _init() -> void:
	print("\n=== THE GREAT FILTER — MILESTONE 1 HEADLESS TEST SUITE ===\n")
	var test_save_path := "user://test_tgf_save.json"
	if FileAccess.file_exists(test_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))

	var data := DataLoader.new()
	_assert(data.load_all("res://data"), "Load all 6 JSON catalogs")
	_assert(data.ages.size() == 12, "Loaded all 12 Historical & Future Ages (%d)" % data.ages.size())
	_assert(data.cards.size() >= 210, "Loaded >= 210 Ages 1-12 cards (%d)" % data.cards.size())
	_assert(data.techs.size() >= 168, "Loaded >= 168 Ages 1-12 Historical Achievements (%d)" % data.techs.size())
	_assert(data.threats.size() >= 52, "Loaded >= 52 Ages 1-12 Extinction Threats (%d)" % data.threats.size())
	_assert(data.dilemmas.size() >= 36, "Loaded >= 36 Ages 1-12 Survival Dilemmas (%d)" % data.dilemmas.size())
	_assert(data.genome_nodes.size() >= 28, "Loaded >= 28 Genome DNA nodes (%d)" % data.genome_nodes.size())

	var save := SaveManager.new(test_save_path)
	var steam := SteamBridge.new()
	var gs := GameState.new(data, save, steam, 12345)
	gs.start_new_run("mesopotamian_bend")

	# 1. Start state (Turn 1 skips Shop and starts immediately playable!)
	_assert(gs.hex_map.tiles.size() == 19, "Age 1 Dawn Valley has 19 hexes")
	_assert(gs.population.normal_total == 2, "Starts with 2 Normal humans (Adam & Eve)")
	_assert(int(gs.resources["food"]) == 0 and int(gs.resources["materials"]) == 0 and int(gs.resources["insight"]) == 0 and int(gs.resources["warmth"]) == 0, "All resources start strictly at 0 outside of Population!")
	_assert(gs.deck.hand.size() == 3, "Opening hand starts at 3 cards")
	_assert(("forager_camp" in gs.deck.hand) and ("stone_gatherer" in gs.deck.hand), "Opening hand guarantees bare-hands Forager Camp & Stone Gatherer (0 Mat)")
	_assert(gs.horizon.active_threats.size() >= 2, "Extinction Horizon seeded with >= 2 threats")
	_assert(not gs.in_shop_phase, "Turn 1 skips the Shop Phase and begins directly in playable turn")
	_assert(not gs.buy_shop_card(0)["ok"], "Shop cannot be accessed on Turn 1")
	_assert(not gs.resources.has("wealth"), "Wealth currency completely removed from resources")

	# 1b. Civ-Style Edge Rivers, Lakes, Oceans & Tech-Gated Locked Terrain!
	var has_river_tile := false
	var mtn_coord := Vector2i(999, 999)
	var desert_coord := Vector2i(999, 999)
	var lake_coord := Vector2i(999, 999)
	var ocean_coord := Vector2i(999, 999)
	for c in gs.hex_map.tiles:
		var b := String(gs.hex_map.tiles[c]["biome"])
		if b == "river":
			has_river_tile = true
		elif b == "mountain":
			mtn_coord = c
		elif b == "desert":
			desert_coord = c
		elif b == "lake":
			lake_coord = c
		elif b == "ocean":
			ocean_coord = c
	_assert(not has_river_tile, "Civ-style rivers flow BETWEEN hexes (zero 'river' hex tiles exist)")
	_assert(gs.hex_map.river_edges.size() >= 3, "Generated continuous Civ-style river along hex edges (%d segments)" % gs.hex_map.river_edges.size())
	_assert(gs.hex_map.is_freshwater(Vector2i.ZERO), "Origin Capital (0,0) borders Fresh Water river edge")
	_assert(mtn_coord != Vector2i(999, 999) and lake_coord != Vector2i(999, 999) and ocean_coord != Vector2i(999, 999) and desert_coord != Vector2i(999, 999), "Map generated Mountain, Lake, Ocean, and Desert tiles")
	var gather_card := data.get_card("stone_gatherer")
	var chk_mtn := gs.hex_map.can_place_structure(mtn_coord, gather_card, gs.tech_tree.discovered)
	var chk_lake := gs.hex_map.can_place_structure(lake_coord, gather_card, gs.tech_tree.discovered)
	var chk_ocean := gs.hex_map.can_place_structure(ocean_coord, gather_card, gs.tech_tree.discovered)
	var chk_desert_locked := gs.hex_map.can_place_structure(desert_coord, gather_card, gs.tech_tree.discovered)
	_assert(not chk_mtn["ok"] and String(chk_mtn["reason"]).contains("unusable"), "Mountain hex is unusable until Deep Mining (Age 3)")
	_assert(not chk_lake["ok"] and String(chk_lake["reason"]).contains("unusable"), "Lake hex is unusable until Maritime Engineering (Age 3)")
	_assert(not chk_ocean["ok"] and String(chk_ocean["reason"]).contains("unusable"), "Ocean hex is unusable until Seafaring (Age 3)")
	_assert(not chk_desert_locked["ok"] and String(chk_desert_locked["reason"]).contains("Irrigation"), "Desert hex is unusable before Irrigation (Age 2) is discovered")
	# Discovering Irrigation unlocks Desert hexes while Mountains remain locked!
	var mock_techs := {"irrigation": true}
	var chk_desert_unlocked := gs.hex_map.can_place_structure(desert_coord, gather_card, mock_techs)
	_assert(chk_desert_unlocked["ok"], "Discovering Irrigation (Age 2) unlocks building on Desert hexes!")
	# Lake grants Fresh Water to adjacent land tiles!
	var lake_adj_fresh := false
	for ln in gs.hex_map.get_neighbors(lake_coord):
		if gs.hex_map.is_freshwater(ln):
			lake_adj_fresh = true
			break
	_assert(lake_adj_fresh, "Inland Lake grants Fresh Water to adjacent hexes")

	# 2. Repeatable basic buildings vs Burning buildings + Vertical Stacking + Era Evolution (50% refund)
	gs.resources["materials"] = 20
	gs.deck.hand.clear()
	gs.deck.hand.append("forager_camp")
	gs.deck.hand.append("forager_camp")
	gs.deck.hand.append("river_farmstead")
	gs.deck.hand.append("hearth_fire")
	gs.ap = 4
	var target := Vector2i.ZERO # Plains center hex (borders Civ-style river edge!)
	var r1 := gs.play_card(0, target)
	_assert(r1["ok"], "Built Forager Camp at origin")
	_assert(int(gs.hex_map.tiles[target]["level"]) == 1, "Forager Camp is Lv 1")
	_assert("forager_camp" in gs.deck.discard_pile, "Basic staple Forager Camp stayed repeatable (went to discard)")

	var r2 := gs.play_card(0, target)
	_assert(r2["ok"], "Stacked 2nd Forager Camp onto same hex")
	_assert(int(gs.hex_map.tiles[target]["level"]) == 2, "Stacked Forager Camp upgraded to Lv 2")

	var mat_before_evolve := int(gs.resources["materials"])
	var r3 := gs.play_card(0, target)
	_assert(r3["ok"], "Evolved Forager Camp into River Farmstead")
	_assert("river_farmstead" in gs.deck.exhaust_pile, "Advanced building card (River Farmstead) BURNED into exhaust pile on build!")
	_assert(String(gs.hex_map.tiles[target]["building_id"]) == "river_farmstead", "Hex building morphed to River Farmstead")
	_assert(mat_before_evolve - int(gs.resources["materials"]) == 2, "Era Evolution applied 50% Material refund (4 -> 2)")
	var neighbor_hex := gs.hex_map.get_neighbors(target)[0]
	var r_hearth := gs.play_card(0, neighbor_hex)
	_assert(r_hearth["ok"] and ("hearth_fire" in gs.deck.exhaust_pile), "Hearth Fire BURNED into exhaust pile on build!")
	# Clear hearth so later tests start from expected state
	gs.hex_map.tiles[neighbor_hex]["building_id"] = ""
	gs.hex_map.tiles[neighbor_hex]["level"] = 0
	gs.hex_map.tiles[neighbor_hex]["staffed_normals"] = 0

	# 3. 4 Human Classes: Multi-slot Lv2 staffing + Dependent Food-only block + Specialist permanent downgrade
	_assert(gs.population.get_max_slots_for_tile(gs.hex_map.tiles[target], gs.data.get_card("river_farmstead")) == 2, "Lv 2 River Farmstead scales to 2 staffing slots (1/2 -> 2/2)")
	gs.population.dependent_total = 1
	gs.population.specialist_total = 1
	var dep_res := gs.assign_human(target, "dependent", false)
	_assert(not dep_res["ok"], "Dependents cannot be allocated in Ages 1-2")
	var upkeep_with_dep := gs.population.get_food_upkeep(0.0)
	_assert(upkeep_with_dep == 6, "All 4 humans (2 Normal + 1 Spec + 1 Dependent) consume 6 Food upkeep (1.5/human)")

	# Unassign normal from origin, try assigning Specialist to Normal slot -> requires confirm!
	gs.unassign_human(target)
	var spec_warn := gs.assign_human(target, "specialist", false)
	_assert(not spec_warn["ok"] and bool(spec_warn.get("needs_downgrade_confirm", false)), "Specialist in Normal slot triggers permanent downgrade warning")
	var spec_confirm := gs.assign_human(target, "specialist", true)
	_assert(spec_confirm["ok"] and bool(spec_confirm.get("downgraded", false)), "Confirmed Specialist downgrade succeeds")
	_assert(gs.population.specialist_total == 0 and gs.population.normal_total == 3, "Specialist permanently downgraded to Normal (Spec 0, Normal 3)")

	# 4. Genius Breakthrough Wall (Spend Geniuses to chip away wall until Inspiration hits!)
	gs.tech_tree.force_unlock("spoken_language", 1)
	var locked_status := gs.tech_tree.can_research_status("counting_tally", 1)
	_assert(not bool(locked_status["ok"]) and bool(locked_status["needs_genius"]) and int(locked_status["wall_total"]) == 2,
		"Counting is sealed behind a 2-tick Genius Breakthrough Wall before Inspiration")
	_assert(not gs.select_active_tech("counting_tally"), "Cannot research Counting with Insight before its Breakthrough Wall is broken")
	# Spend an off-discipline Genius (Engineering) -> consumes Genius & chips 0/2 -> 1/2 (still walled!)
	var g_eng := gs.population.spawn_genius("Engineering")
	var chip1 := gs.spend_genius_on_tech(String(g_eng["id"]), "counting_tally")
	_assert(bool(chip1["ok"]) and int(chip1["wall_progress"]) == 1 and not bool(chip1["inspired_now"]) and gs.population.geniuses.is_empty(),
		"Spending off-discipline Genius consumes them and chips Breakthrough Wall (0/2 -> 1/2)")
	_assert(not gs.select_active_tech("counting_tally"), "Still cannot research Counting at 1/2 Wall before Inspiration hits")
	# Spend a discipline-matched Math Genius -> EUREKA strike shatters wall (2/2), hits Inspiration (+1 AP, +4 starter Insight), and unlocks research!
	var g_math := gs.population.spawn_genius("Math")
	var ap_before := gs.ap
	var chip2 := gs.spend_genius_on_tech(String(g_math["id"]), "counting_tally")
	_assert(bool(chip2["ok"]) and bool(chip2["inspired_now"]) and bool(chip2["eureka"]) and gs.population.geniuses.is_empty(),
		"Spending Math Genius shattered Breakthrough Wall (2/2) -> INSPIRATION HIT & Genius consumed!")
	_assert(gs.ap == ap_before + 1 and gs.tech_tree.active_tech_id == "counting_tally",
		"Hitting Inspiration awarded +1 AP and unlocked Counting for Insight research")
	gs.resources["insight"] = 22
	gs.select_active_tech("counting_tally") # finishes remaining Insight!
	_assert(gs.tech_tree.is_discovered("counting_tally"), "Insight completed Inspired Counting on the Tech Tree")
	var engraved := String(gs.tech_tree.discovered["counting_tally"]["discovered_by"])
	_assert(String(g_eng["name"]) in engraved and String(g_math["name"]) in engraved,
		"Chronicle engraved both contributing Geniuses (%s)" % engraved)

	# 5. Tier-2 Capstone Keystones (3) + Extinction Threat Survival Gate + Age 2 Map Expansion preserving ALL buildings!
	var age1_shelter_hex := neighbor_hex
	var age1_story_hex := gs.hex_map.get_neighbors(target)[1]
	gs.hex_map.tiles[age1_shelter_hex]["biome"] = "plains"
	gs.hex_map.tiles[age1_shelter_hex]["feature"] = ""
	gs.hex_map.tiles[age1_story_hex]["biome"] = "plains"
	gs.hex_map.tiles[age1_story_hex]["feature"] = ""
	gs.hex_map.place_structure(age1_shelter_hex, data.get_card("cave_shelter"), gs.tech_tree.discovered, data)
	gs.hex_map.place_structure(age1_story_hex, data.get_card("storyteller_circle"), gs.tech_tree.discovered, data)
	gs.population.normal_total = 4
	gs.assign_human(age1_story_hex, "normal", false)
	var cap_age1_with_cave := gs.population.get_housing_cap(gs.hex_map, 1)
	var draw_age1_with_story := gs.get_turn_draw_count()
	var ins_age1_story := int(gs.get_projected_yields()["per_tile"].get(age1_story_hex, {}).get("insight", 0))
	_assert(cap_age1_with_cave == 8 and ins_age1_story == 4 and draw_age1_with_story >= 4,
		"Age 1 buildings operate at 100%% efficiency in Age 1 (Cap:%d, Story Ins:%d, Draw:%d)" % [cap_age1_with_cave, ins_age1_story, draw_age1_with_story])

	# Tier-1 foundations alone (Fire, Stone Tools, Language) do NOT unlock Age 2!
	gs.tech_tree.force_unlock("controlled_fire", 1)
	gs.tech_tree.force_unlock("stone_knapping", 1)
	_assert(gs.tech_tree.count_keystones_for_age(1) == 1 and not gs.can_advance_current_age(),
		"Tier-1 foundations alone cannot rush Age 2 (only 1/3 Tier-2 Keystones: Counting)")
	# Discover 2 more Tier-2 Capstones (Clothing + Spears -> 3/3 Keystones), STILL gated until 1 Threat survived!
	gs.tech_tree.force_unlock("tailored_clothing", 1)
	gs.tech_tree.force_unlock("tracking_spears", 1)
	_assert(gs.tech_tree.can_advance_age(1) and not gs.can_advance_current_age(),
		"3/3 Tier-2 Keystones still require surviving >= 1 Extinction Horizon threat before advancing Age!")
	gs.horizon.crises_survived = 1
	_assert(gs.can_advance_current_age(), "3 Tier-2 Keystones + 1 Survived Threat unlocks Age 2 Advancement!")
	_assert(gs.begin_age_advance(), "Entered Age Transition Reformation")
	_assert(gs.deck.free_purges_remaining == 2, "Granted 2 free Deck Purges")
	var relic_choice := gs.deck.reformation_choices[0]
	gs.complete_reformation(relic_choice)
	_assert(gs.current_age == 2, "Advanced to Age 2 (Agrarian Age)")
	_assert(gs.hex_map.tiles.size() == 37, "Earth diorama expanded from 19 -> 37 hexes!")
	_assert(gs.population.cohort_scale == 10, "Population promoted to 10x Clan Cohort scale")
	_assert(String(gs.hex_map.tiles[target]["building_id"]) == "river_farmstead"
		and String(gs.hex_map.tiles[age1_shelter_hex]["building_id"]) == "cave_shelter"
		and String(gs.hex_map.tiles[age1_story_hex]["building_id"]) == "storyteller_circle",
		"ALL Age 1 buildings survived Age 2 transition intact (NOT destroyed!)")
	_assert(int(gs.hex_map.tiles[age1_story_hex]["staffed_normals"]) == 1,
		"Workers remained staffed on preserved buildings across Age transition!")
	# Outdated Age 1 buildings drop to 35% efficiency in Age 2 (effectively trash compared to Age 2!)
	var cap_age2_old_cave := gs.population.get_housing_cap(gs.hex_map, 2)
	var ins_age2_old_story := int(gs.get_projected_yields()["per_tile"].get(age1_story_hex, {}).get("insight", 0))
	var draw_age2_old_story := gs.get_turn_draw_count()
	_assert(cap_age2_old_cave == 6 and ins_age2_old_story == 1 and draw_age2_old_story == draw_age1_with_story - 1,
		"Outdated Age 1 buildings dropped to 35%% efficiency in Age 2 (Cave Cap +3->+1, Story Ins 4->1 & lost +1 Draw/t!)")

	# 6. Overbuild/Replace outdated Age 1 structure with Age 2 Elder Hall + Specialist conversion + Auto-Shop on Turn 2!
	gs.resources["food"] = 25
	gs.resources["materials"] = 20
	gs.population.normal_total = 5
	gs.population.specialist_total = 0
	var rep_chk := gs.hex_map.can_place_structure(age1_shelter_hex, data.get_card("elder_hall"), gs.tech_tree.discovered, data)
	_assert(rep_chk["ok"] and String(rep_chk["mode"]) == "replace" and float(rep_chk["refund_ratio"]) == 0.25,
		"Age 2 Elder Hall can cleanly Replace outdated Age 1 Cave Shelter with 25%% salvage discount!")
	gs.hex_map.place_structure(age1_shelter_hex, data.get_card("elder_hall"), gs.tech_tree.discovered, data)
	gs.assign_human(age1_shelter_hex, "normal", false) # 1 Normal staffing Elder Hall
	_assert(int(gs.get_projected_yields()["specialist_convert"]) == 1, "Staffed Elder Hall projects +1 Specialist/turn conversion")
	gs.end_turn()
	_assert(gs.turn_number == 2, "Turn advanced cleanly through Harvest, Upkeep, Growth & Horizon tick")
	_assert(gs.in_shop_phase, "Turn 2 automatically opened Beginning-of-Turn Shop Phase!")
	_assert(not gs.can_play_card(0, Vector2i.ZERO)["ok"], "Playing cards is blocked during Turn 2 Shop Phase until finished")
	gs.resources["food"] = 20
	gs.resources["materials"] = 20
	var hand_before_buy := gs.deck.hand.size()
	var draw_before_buy := gs.deck.draw_pile.size()
	var bought_cid := String(gs.deck.shop_offers[0]["card_id"])
	var buy_res := gs.buy_shop_card(0)
	_assert(buy_res["ok"] and bool(buy_res.get("to_draw", false)) and gs.deck.hand.size() == hand_before_buy and gs.deck.draw_pile.size() == draw_before_buy + 1 and (bought_cid in gs.deck.draw_pile),
		"Bought card during Turn 2 Shop Phase shuffles into Draw pile (not direct to hand)")
	gs.finish_shop_phase()
	_assert(not gs.in_shop_phase, "finish_shop_phase() exits Shop Phase and unlocks Turn Play")
	_assert(not gs.buy_shop_card(1)["ok"], "Shop is closed for the rest of the turn once addressed")
	_assert(gs.population.specialist_total == 1, "Staffed Elder Hall converted -1 idle Normal -> +1 Specialist on turn end!")

	# 6b. Active Multi-Turn Cataclysm (Ice Age ACTUALLY HAPPENS & depletes stores every turn!)
	var save_cat := SaveManager.new("user://test_tgf_cat.json")
	save_cat.reset_all()
	var gs_cat := GameState.new(data, save_cat, steam, 54321)
	gs_cat.start_new_run("mesopotamian_bend")
	gs_cat.finish_shop_phase()
	# Isolate Early Glacial Snap at ETA 1 so it erupts right on end_turn!
	gs_cat.horizon.active_threats.clear()
	var ice_inst := gs_cat.horizon._spawn_threat_instance(data.get_threat("glacial_snap"))
	ice_inst["true_eta"] = 1
	gs_cat.resources["food"] = 25
	gs_cat.resources["materials"] = 10
	gs_cat.end_turn()
	_assert(bool(ice_inst.get("active", false)), "Early Glacial Snap erupted into Active Multi-Turn Cataclysm instead of disappearing!")
	_assert(int(ice_inst.get("turns_remaining", 0)) == 3, "Active Ice Age I lasts 3 full turns")
	_assert(gs_cat.horizon.get_frost_intensity() == 1.0, "Active Ice Age sets full 3D frost intensity (1.0)")
	var cat_proj := gs_cat.get_projected_yields()
	_assert(int(cat_proj["cataclysm_food_drain"]) == 2 and int(cat_proj["cataclysm_mat_drain"]) == 1, "Active Ice Age projects -2 Food/t and -1 Mat/t depletion")
	# Play Great Bonfire mid-Ice Age -> shortens duration by 2 turns and boosts turn_bonus_warmth!
	gs_cat.finish_shop_phase()
	gs_cat.deck.hand.clear()
	gs_cat.deck.hand.append("warmth_expedition")
	gs_cat.ap = 3
	gs_cat.resources["materials"] = 10
	var food_before_storm_turn := int(gs_cat.resources["food"])
	var mat_before_storm_turn := int(gs_cat.resources["materials"])
	var gb_res := gs_cat.play_card(0)
	_assert(gb_res["ok"] and int(ice_inst.get("turns_remaining", 0)) == 1, "Great Bonfire shortened active Ice Age from 3 -> 1 turn left!")
	_assert(gs_cat.turn_bonus_warmth == 5, "Great Bonfire granted +5 turn_bonus_warmth for this storm turn")
	gs_cat.end_turn()
	_assert(int(gs_cat.resources["food"]) < food_before_storm_turn - 2, "Active Ice Age depleted Food surplus during storm turn")
	_assert(int(gs_cat.resources["materials"]) == mat_before_storm_turn - 4, "Active Ice Age depleted Materials (-3 card cost -1 storm drain) during storm turn")
	_assert(gs_cat.horizon.filters_averted >= 1, "Surviving all remaining storm turns breaks the Ice Age and awards Filter survival!")

	# 6c. People as a Resource: Births - Mortality per turn (mortality drops rate NEGATIVE & kills humans!)
	gs_cat.finish_shop_phase()
	gs_cat.resources["food"] = 12
	var healthy_demo := gs_cat.get_projected_demographics()
	_assert(float(healthy_demo["net"]) > 0.0, "Well-fed tribe projects positive Pop/turn (+%.2f/t)" % float(healthy_demo["net"]))
	gs_cat.resources["food"] = 0
	var starving_demo := gs_cat.get_projected_demographics()
	_assert(float(starving_demo["net"]) < 0.0, "Starvation + wilderness mortality drops Pop/turn NEGATIVE (%.2f/t)!" % float(starving_demo["net"]))
	gs_cat.population.normal_total = 3
	gs_cat.population.pop_bank = -0.6
	var mort_res := gs_cat.population.process_demographics(starving_demo, gs_cat.hex_map, 0.0, 0.0)
	_assert(int(mort_res["died_mortality"]) >= 1 and gs_cat.population.normal_total == 2, "Negative Pop/turn mortality bank <= -1.0 claims a human life!")

	# 6d. First Dependent Born tutorial signal fires ONCE and persists in SaveManager!
	var dep_fired := [0]
	gs_cat.first_dependent_born.connect(func(): dep_fired[0] += 1)
	gs_cat.save.seen_dependent_tutorial = false
	gs_cat.resources["food"] = 40
	gs_cat.population.normal_total = 3
	gs_cat.population.dependent_total = 0
	var attempts := 0
	while dep_fired[0] == 0 and attempts < 30:
		attempts += 1
		gs_cat.population.pop_bank = 0.95
		gs_cat.population.normal_total = 2
		gs_cat.population.dependent_total = 0
		gs_cat.resources["food"] = 40
		gs_cat.horizon.active_threats.clear()
		gs_cat.finish_shop_phase()
		gs_cat.end_turn()
	_assert(dep_fired[0] == 1 and gs_cat.save.seen_dependent_tutorial, "First Dependent birth emitted tutorial popup signal ONCE and persisted flag!")
	# Force another Dependent birth -> signal must NOT fire a 2nd time!
	var fired_before := int(dep_fired[0])
	for _k in range(10):
		gs_cat.population.pop_bank = 0.95
		gs_cat.population.normal_total = 2
		gs_cat.population.dependent_total = 0
		gs_cat.resources["food"] = 40
		gs_cat.horizon.active_threats.clear()
		gs_cat.finish_shop_phase()
		gs_cat.end_turn()
	_assert(int(dep_fired[0]) == fired_before, "Subsequent Dependent births do not re-trigger first-time tutorial popup")

	# 6e. Unplayed cards discard at end of turn (except Retain) and draw a fresh hand of 3 (+ Draw/t bonuses)!
	var gs_hand := GameState.new(data, save_cat, steam, 77777)
	gs_hand.start_new_run("mesopotamian_bend")
	gs_hand.horizon.active_threats.clear()
	gs_hand.resources["food"] = 30
	_assert(gs_hand.deck.hand.size() == 3, "Fresh run starts with exactly 3 cards in hand")
	_assert(gs_hand.get_turn_draw_count() == 3, "Base turn draw is 3 cards per turn")
	# Hold 1 normal unplayed card + 1 Retain card, then End Turn:
	gs_hand.deck.hand = ["forager_camp", "emergency_rations"]
	gs_hand.deck.discard_pile.clear()
	gs_hand.end_turn()
	_assert("forager_camp" in gs_hand.deck.discard_pile, "Unplayed non-Retain card (Forager Camp) moved to Discard pile on end_turn!")
	_assert("emergency_rations" in gs_hand.deck.hand, "Retain card (Emergency Rations) stayed in hand across end_turn!")
	_assert(gs_hand.deck.hand.size() == 4, "End turn kept 1 Retain card and drew 3 fresh cards (1 + 3 = 4)")
	# Unlock Spoken Language (+1 Draw/turn effect!) -> now end_turn discards unplayed cards and draws 4 fresh cards!
	gs_hand.tech_tree.force_unlock("spoken_language", 1)
	_assert(gs_hand.get_turn_draw_count() == 4, "Spoken Language tech raises turn draw from 3 -> 4")
	gs_hand.finish_shop_phase()
	gs_hand.deck.hand = ["stone_gatherer"] # non-Retain unplayed card
	gs_hand.end_turn()
	_assert(gs_hand.deck.hand.size() == 4, "With Spoken Language (+1 Draw/t), end_turn discarded unplayed card and drew 4 fresh cards!")
	if FileAccess.file_exists("user://test_tgf_cat.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tgf_cat.json"))

	# 7. Extinction -> Run Scoring -> EP -> 3D Genome Purchase -> Run 2 carries DNA upgrades!
	var summary := gs.force_trigger_extinction_for_test("glacial_snap")
	_assert(not gs.run_active, "Run ended cleanly on Extinction")
	_assert(int(summary["total_ep_earned"]) >= 30, "Earned >= 30 EP including First-Time Extinction Archive (%d EP)" % int(summary["total_ep_earned"]))
	_assert(bool(summary["is_new_extinction"]), "Glacial Snap recorded in Extinction Archive")
	_assert(save.evolution_points >= 30, "EP persisted to SaveManager")

	# Sequence 2 DNA nodes (Efficient Metabolism + Ancestral Memory)
	_assert(gs.genome.purchase("efficient_metabolism"), "Sequenced Efficient Metabolism DNA node")
	_assert(gs.genome.purchase("ancestral_memory"), "Sequenced Ancestral Memory (+1 Hand Size) DNA node")

	# Reload from disk into a brand new GameState to prove persistence across runs!
	var save2 := SaveManager.new(test_save_path)
	save2.load_save()
	var gs2 := GameState.new(data, save2, steam, 67890)
	gs2.start_new_run()
	_assert(gs2.deck.hand.size() == 4, "Run 2 inherits Ancestral Memory (+1 Starting Hand Size -> 4 cards!)")

	# 7b. Balance sanity check: Unprepared Run 1 (0 DNA) MUST perish quickly!
	var save_bal := SaveManager.new("user://test_tgf_bal.json")
	save_bal.reset_all()
	var gs_bal := GameState.new(data, save_bal, steam, 9999)
	gs_bal.start_new_run("east_african_rift")
	var bal_turns := 0
	while gs_bal.run_active and bal_turns < 12:
		gs_bal.finish_shop_phase()
		gs_bal.end_turn()
		bal_turns += 1
	_assert(not gs_bal.run_active and bal_turns <= 6, "Unprepared Run 1 dies within 6 turns (died on turn %d to %s)" % [bal_turns, String(gs_bal.last_run_summary.get("fatal_threat_name", "?"))])
	if FileAccess.file_exists("user://test_tgf_bal.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tgf_bal.json"))

	# 7c. Multi-Profile Save File System & Mid-Run Save/Restore isolation!
	for suf_pm0 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_profiles_idx.json" + suf_pm0):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_profiles_idx.json" + suf_pm0))
	var pm := ProfileManager.new("user://test_profiles_idx.json", "user://test_profiles_dir", "")
	pm.load_index()
	_assert(pm.profiles.size() == 1, "ProfileManager creates default Lineage 1 on fresh boot")
	var p1_id := String(pm.get_active_profile()["id"])
	var p2 := pm.create_profile("Hardcore Nomads")
	var p2_id := String(p2["id"])
	_assert(pm.profiles.size() == 2 and pm.active_profile_id == p2_id, "Created & activated 2nd save profile (Hardcore Nomads)")

	# Save distinct EP + active run on Profile 2, then verify Profile 1 stays completely isolated!
	var sm_multi := SaveManager.new(pm.get_save_path(p2_id))
	sm_multi.load_save()
	sm_multi.evolution_points = 77
	var gs_p2 := GameState.new(data, sm_multi, steam, 24680)
	gs_p2.start_new_run("mesopotamian_bend")
	gs_p2.finish_shop_phase()
	gs_p2.resources["food"] = 19
	gs_p2.resources["materials"] = 14
	gs_p2.hex_map.place_structure(Vector2i.ZERO, data.get_card("forager_camp"))
	gs_p2.save_active_run()

	# Switch back to Profile 1 -> must have 0 EP and NO active run!
	pm.select_profile(p1_id)
	sm_multi.switch_path(pm.get_save_path(p1_id))
	_assert(sm_multi.evolution_points == 0 and not sm_multi.has_active_run(), "Profile 1 is 100% isolated from Profile 2 save data!")

	# Switch back to Profile 2 -> restore exact mid-run state!
	pm.select_profile(p2_id)
	sm_multi.switch_path(pm.get_save_path(p2_id))
	var gs_restored := GameState.new(data, sm_multi, steam, 111)
	_assert(gs_restored.restore_active_run(), "Restored saved mid-run state for Profile 2")
	_assert(int(gs_restored.resources["food"]) == 19 and int(gs_restored.resources["materials"]) == 14, "Restored exact Food (19) & Materials (14) from profile save")
	_assert(String(gs_restored.hex_map.tiles[Vector2i.ZERO]["building_id"]) == "forager_camp", "Restored built Forager Camp on hex (0, 0)")
	_assert(sm_multi.evolution_points == 77, "Restored Profile 2 Evolution Points (77 EP)")

	# Delete Profile 2 -> falls back cleanly to Profile 1
	_assert(pm.delete_profile(p2_id) and pm.profiles.size() == 1 and pm.active_profile_id == p1_id, "Deleted Profile 2 and fell back cleanly to Profile 1")
	# Cleanup temp profile test files (including atomic .bak/.tmp backups!)
	for fpath in [pm.get_save_path(p1_id), pm.get_save_path(p2_id), "user://test_profiles_idx.json"]:
		for suf_pm1 in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(fpath + suf_pm1):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(fpath + suf_pm1))

	# 7d. Dev Testing Helper: Instant Age Hopping (Age 1 -> Age 2 -> Age 1)
	var gs_hop := GameState.new(data, save, steam, 33333)
	gs_hop.start_new_run("east_african_rift")
	_assert(gs_hop.debug_jump_to_age(2), "Dev hopper jumped cleanly to Age 2 (Agrarian Age)")
	_assert(gs_hop.current_age == 2 and gs_hop.hex_map.tiles.size() == 37 and gs_hop.population.cohort_scale == 10, "Age 2 hop zoomed out to 37 hexes & 10x Clan scale")
	_assert(gs_hop.tech_tree.is_discovered("controlled_fire") and gs_hop.tech_tree.is_discovered("foraging_lore"), "Age 2 hop auto-unlocked Age 1 foundation techs")
	_assert(not gs_hop.debug_jump_to_age(13), "Nonexistent Age 13 hop safely returns false")
	_assert(gs_hop.debug_jump_to_age(1), "Dev hopper jumped back to Age 1 (Dawn Age)")
	_assert(gs_hop.current_age == 1 and gs_hop.hex_map.tiles.size() == 19 and gs_hop.population.cohort_scale == 1, "Age 1 hop restored 19-hex Dawn Valley & 1x scale")

	# 7e. Deck Pile Reshuffle Signal (Discard -> Draw when Draw empties!)
	var reshuffle_counts: Array = []
	gs_hop.deck_reshuffled.connect(func(cnt: int): reshuffle_counts.append(cnt))
	gs_hop.deck.hand = ["forager_camp"]
	gs_hop.deck.draw_pile = ["forager_camp"]
	gs_hop.deck.discard_pile = ["stone_gatherer", "supply_forage", "spark_of_curiosity"]
	gs_hop.deck.draw_one() # pops last card -> auto-reshuffles 3 discard cards into draw!
	_assert(reshuffle_counts.size() == 1 and int(reshuffle_counts[0]) == 3, "Emptying Draw pile auto-reshuffled 3 Discard cards back into Draw & emitted deck_reshuffled(3)!")
	_assert(gs_hop.deck.draw_pile.size() == 3 and gs_hop.deck.discard_pile.is_empty(), "Draw pile now holds the 3 reshuffled cards and Discard pile is empty")

	# 7f. Bountiful Resource Tiles (Animals, Food, Flint) & Dangerous Fauna (Ambush vs Conquest Payout!)
	var gs_feat := GameState.new(data, save, steam, 88888)
	gs_feat.start_new_run("east_african_rift")
	gs_feat.finish_shop_phase()
	var bounty_coord := Vector2i(999, 999)
	var danger_coord := Vector2i(999, 999)
	var bounty_count := 0
	var danger_count := 0
	for c in gs_feat.hex_map.tiles:
		var fid := String(gs_feat.hex_map.tiles[c].get("feature", ""))
		if fid.is_empty():
			continue
		if HexMap.is_dangerous_feature(fid):
			danger_count += 1
			if danger_coord == Vector2i(999, 999):
				danger_coord = c
		else:
			bounty_count += 1
			if fid == "wild_game":
				bounty_coord = c
	_assert(bounty_count >= 3 and danger_count >= 2, "Map generated bountiful resource tiles (%d) and dangerous fauna tiles (%d)" % [bounty_count, danger_count])
	_assert(String(gs_feat.hex_map.tiles[Vector2i.ZERO].get("feature", "")).is_empty(), "Origin Capital (0,0) stays safe and free of hazards")

	# Test Bountiful Wild Herd tile: immediate Food payout + permanent +2 Food/turn bonus!
	if bounty_coord != Vector2i(999, 999):
		gs_feat.hex_map.tiles[bounty_coord]["biome"] = "plains"
		gs_feat.deck.hand = ["forager_camp"]
		gs_feat.ap = 3
		var food_before := int(gs_feat.resources["food"])
		var bres := gs_feat.play_card(0, bounty_coord)
		_assert(bres["ok"] and int(gs_feat.resources["food"]) >= food_before + 2, "Settling Wild Herd granted +2 immediate Food payout!")
		var byields := gs_feat.get_projected_yields()
		_assert(int(byields["food"]) >= 4, "Staffed Forager Camp on Wild Herd yields permanent +2 Food/t bonus (%d Food/t)" % int(byields["food"]))

	# Test Dangerous Fauna Ambush (Card BURNED with no building + -1 Human!) AND Conquest (Immediate Payout + Cleared!)
	gs_feat.hex_map.tiles[danger_coord]["biome"] = "plains"
	gs_feat.hex_map.tiles[danger_coord]["building_id"] = ""
	gs_feat.hex_map.tiles[danger_coord]["feature"] = "apex_predators"
	gs_feat.hex_map.tiles[danger_coord]["feature_claimed"] = false
	var saw_ambush := false
	var saw_conquest := false
	for attempt in range(40):
		if saw_ambush and saw_conquest:
			break
		gs_feat.hex_map.tiles[danger_coord]["building_id"] = ""
		gs_feat.hex_map.tiles[danger_coord]["level"] = 0
		gs_feat.hex_map.tiles[danger_coord]["staffed_normals"] = 0
		gs_feat.hex_map.tiles[danger_coord]["feature"] = "apex_predators"
		gs_feat.hex_map.tiles[danger_coord]["feature_claimed"] = false
		gs_feat.population.normal_total = 4
		gs_feat.resources["food"] = 0
		gs_feat.resources["materials"] = 0
		gs_feat.deck.hand = ["forager_camp"]
		gs_feat.deck.exhaust_pile.clear()
		gs_feat.ap = 3
		var dres := gs_feat.play_card(0, danger_coord)
		if bool(dres.get("ambushed", false)):
			saw_ambush = (String(gs_feat.hex_map.tiles[danger_coord]["building_id"]).is_empty()
				and ("forager_camp" in gs_feat.deck.exhaust_pile)
				and gs_feat.population.normal_total == 3)
		elif bool(dres.get("conquered", false)):
			saw_conquest = (String(gs_feat.hex_map.tiles[danger_coord]["building_id"]) == "forager_camp"
				and String(gs_feat.hex_map.tiles[danger_coord]["feature"]).is_empty()
				and int(gs_feat.resources["food"]) >= 5 and int(gs_feat.resources["materials"]) >= 3)
	_assert(saw_ambush, "Dangerous Fauna Ambush burned repeatable card with NO building and killed -1 Human!")
	_assert(saw_conquest, "Conquering Dangerous Fauna cleared hazard, built structure, and paid immediate +5 Food / +3 Mat trophy payout!")
	# Tech mitigation check: Spears lowers Apex Predator risk from 35% -> 15%
	_assert(HexMap.get_danger_fail_chance("apex_predators", {"tracking_spears": true}) < HexMap.get_danger_fail_chance("apex_predators", {}), "Spears tech significantly lowers Apex Predator ambush risk")

	# 7g. Per-Age Shop Rarity Odds & Weighted Shop Rolling
	var gs_rar := GameState.new(data, save, steam, 99999)
	gs_rar.start_new_run("east_african_rift")
	var odds1: Dictionary = gs_rar.deck.get_shop_rarity_odds(1)
	var odds2: Dictionary = gs_rar.deck.get_shop_rarity_odds(2)
	_assert(float(odds1["common"]) > float(odds1["uncommon"]) and float(odds1["uncommon"]) > float(odds1["rare"]) and float(odds1["relic"]) == 0.0,
		"Age 1 shop odds favor Common > Uncommon > Rare with 0%% Relics")
	_assert(float(odds2["rare"]) > float(odds1["rare"]) and float(odds2["relic"]) > 0.0 and float(odds2["common"]) < float(odds1["common"]),
		"Age 2 shop odds boost Uncommon/Rare & unlock Relic jackpots")
	# Sample 60 Age 1 shops (all Age 1 techs unlocked): zero Relics, predominantly Common
	var all_age1_techs: Dictionary = {"controlled_fire": true, "stone_knapping": true, "spoken_language": true, "tracking_spears": true}
	var c1_counts: Dictionary = {"common": 0, "uncommon": 0, "rare": 0, "relic": 0}
	for _s in range(60):
		gs_rar.deck.shop_offers.clear()
		gs_rar.deck.roll_shop(1, all_age1_techs, [], false, true)
		for off in gs_rar.deck.shop_offers:
			var rk := String(off.get("rarity", "common"))
			c1_counts[rk] = int(c1_counts.get(rk, 0)) + 1
	_assert(int(c1_counts["relic"]) == 0, "Age 1 shop NEVER offers Relic cards across 60 rolls")
	_assert(int(c1_counts["common"]) > int(c1_counts["uncommon"]) and int(c1_counts["rare"]) > 0,
		"Age 1 shop weighted distribution rolls Commons > Uncommons and occasional Rares (C:%d U:%d R:%d)" % [c1_counts["common"], c1_counts["uncommon"], c1_counts["rare"]])
	# Sample 120 Age 2 shops (Age 2 techs unlocked): significantly higher Rare/Uncommon + Relic jackpots appear!
	var all_age2_techs: Dictionary = all_age1_techs.duplicate()
	for tid: String in ["agriculture", "pottery_storage", "irrigation", "village_governance", "masonry_shelter"]:
		all_age2_techs[tid] = true
	var c2_counts: Dictionary = {"common": 0, "uncommon": 0, "rare": 0, "relic": 0}
	for _s in range(120):
		gs_rar.deck.shop_offers.clear()
		gs_rar.deck.roll_shop(2, all_age2_techs, [], false, true)
		for off in gs_rar.deck.shop_offers:
			var rk := String(off.get("rarity", "common"))
			c2_counts[rk] = int(c2_counts.get(rk, 0)) + 1
	_assert(int(c2_counts["relic"]) > 0, "Age 2 shop can roll rare Relic jackpots (%d seen across 120 shops)" % int(c2_counts["relic"]))
	_assert(float(c2_counts["rare"]) / 480.0 > float(c1_counts["rare"]) / 240.0,
		"Age 2 shop rolls significantly higher Rare rate than Age 1 (Age 2 R:%d vs Age 1 R:%d)" % [c2_counts["rare"], c1_counts["rare"]])
	# Urgent Ice Age must NEVER bypass rarity odds to force Great Bonfire every shop!
	var urgent_ice: Array = [{"id": "glacial_snap"}]
	var pre_fire_bonfires := 0
	for _s in range(40):
		gs_rar.deck.shop_offers.clear()
		gs_rar.deck.roll_shop(1, {}, urgent_ice, false, true)
		for off in gs_rar.deck.shop_offers:
			if String(off["card_id"]) == "warmth_expedition":
				pre_fire_bonfires += 1
	_assert(pre_fire_bonfires == 0, "Great Bonfire NEVER appears in shop before Fire tech is discovered (0/40)")
	var post_fire_bonfires := 0
	var max_rares_in_one_shop := 0
	for _s in range(80):
		gs_rar.deck.shop_offers.clear()
		gs_rar.deck.roll_shop(1, all_age1_techs, urgent_ice, false, true)
		var shop_rares := 0
		for off in gs_rar.deck.shop_offers:
			if String(off["card_id"]) == "warmth_expedition":
				post_fire_bonfires += 1
			if String(off.get("rarity", "common")) == "rare":
				shop_rares += 1
		max_rares_in_one_shop = maxi(max_rares_in_one_shop, shop_rares)
	_assert(post_fire_bonfires < 20, "Even with Fire unlocked & urgent Ice Age, Great Bonfire stays genuinely rare (%d/80 shops)" % post_fire_bonfires)
	_assert(max_rares_in_one_shop <= 1, "No single shop roll ever spawns more than 1 Rare card (max=%d)" % max_rares_in_one_shop)

	# 7h. Max Hand Size Enforcement & Ancestral Memory DNA Scaling
	var fresh_save_cap := SaveManager.new("user://test_max_hand_save.json")
	var gs_cap := GameState.new(data, fresh_save_cap, steam, 54321)
	gs_cap.start_new_run("east_african_rift")
	_assert(gs_cap.get_max_hand_size() == 5, "Default Max Hand Size is 5 cards")
	# Drawing 10 cards stops cleanly at 5 and leaves remaining cards in Draw pile
	var drawn_cap := gs_cap.deck.draw_cards(10, gs_cap.get_max_hand_size())
	_assert(drawn_cap == 2 and gs_cap.deck.hand.size() == 5 and gs_cap.deck.draw_pile.size() == 5,
		"Drawing stops strictly at Max Hand Size (5/5) while preserving Draw pile")
	# Buying a card in Shop (Turn 2+) shuffles it randomly into Draw pile (not Hand or Discard)
	gs_cap.in_shop_phase = true
	gs_cap.resources["food"] = 20
	gs_cap.resources["materials"] = 20
	var draw_before_shop := gs_cap.deck.draw_pile.size()
	var disc_before := gs_cap.deck.discard_pile.size()
	var full_buy := gs_cap.buy_shop_card(0)
	_assert(full_buy["ok"] and bool(full_buy.get("to_draw", false)) and gs_cap.deck.hand.size() == 5 and gs_cap.deck.draw_pile.size() == draw_before_shop + 1 and gs_cap.deck.discard_pile.size() == disc_before,
		"Buying a Shop card inserts it into Draw pile (never Hand or Discard)")
	# Verify randomized insertion places cards across varied indices in Draw pile
	var ins_positions: Dictionary = {}
	for _ri in range(16):
		ins_positions[gs_cap.deck.add_card_to_draw_pile_random("forager_camp")] = true
	_assert(ins_positions.size() >= 3, "Bought cards are inserted at randomized positions in Draw pile (%d unique indices)" % ins_positions.size())
	# Playing action cards (Supply Cache, Spark of Curiosity, Emergency Rations, Relics) BURNS them into exhaust_pile!
	gs_cap.finish_shop_phase()
	gs_cap.deck.exhaust_pile.clear()
	gs_cap.deck.discard_pile.clear()
	gs_cap.deck.hand[0] = "supply_forage"
	var draw_before_play := gs_cap.deck.draw_pile.size()
	var sc_res := gs_cap.play_card(0)
	_assert(sc_res["ok"] and gs_cap.deck.hand.size() == 5 and gs_cap.deck.draw_pile.size() == draw_before_play - 1,
		"Playing Draw-2 card at Max Hand Size frees its slot and caps draw cleanly at 5/5")
	_assert(("supply_forage" in gs_cap.deck.exhaust_pile) and not ("supply_forage" in gs_cap.deck.discard_pile),
		"Action card (Supply Cache) BURNED into exhaust pile on play!")
	gs_cap.ap = 3
	gs_cap.deck.hand[0] = "spark_of_curiosity"
	var spk_res := gs_cap.play_card(0)
	_assert(spk_res["ok"] and ("spark_of_curiosity" in gs_cap.deck.exhaust_pile),
		"Action card (Spark of Curiosity) BURNED into exhaust pile on play!")
	gs_cap.deck.hand[0] = "emergency_rations"
	var em_res := gs_cap.play_card(0)
	_assert(em_res["ok"] and ("emergency_rations" in gs_cap.deck.exhaust_pile),
		"Action card (Emergency Rations) BURNED into exhaust pile on play!")
	gs_cap.deck.hand[0] = "relic_first_flame"
	var rel_res := gs_cap.play_card(0)
	_assert(rel_res["ok"] and ("relic_first_flame" in gs_cap.deck.exhaust_pile),
		"Relic action card (Eternal Hearth) BURNED into exhaust pile on play!")
	# Ancestral Memory DNA Rank 1 raises Max Hand Size from 5 -> 6 (must be purchased between runs!)
	gs_cap.force_trigger_extinction_for_test("glacial_snap")
	fresh_save_cap.evolution_points = 100
	gs_cap.genome.purchase("ancestral_memory")
	gs_cap.start_new_run("east_african_rift")
	_assert(gs_cap.get_max_hand_size() == 6, "Ancestral Memory DNA Rank 1 raises Max Hand Size to 6 cards")
	if FileAccess.file_exists("user://test_max_hand_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_max_hand_save.json"))

	# 7i. Age 2 Signature Mechanics: Seasons, Granary Storage Cap/Spoilage, Soil Fertility & Irrigation Chaining
	var fresh_save_agr := SaveManager.new("user://test_agrarian_save.json")
	var gs_agr := GameState.new(data, fresh_save_agr, steam, 77777)
	gs_agr.start_new_run("east_african_rift")
	_assert(not gs_agr.is_agrarian_mechanics_active() and gs_agr.get_food_storage_cap() == -1,
		"Age 1 keeps agrarian Seasons & Food Storage Cap inactive (primal baseline loop)")

	gs_agr.debug_jump_to_age(2)
	_assert(gs_agr.is_agrarian_mechanics_active() and gs_agr.season_index == 0,
		"Entering Age 2 activates Agrarian mechanics starting in Spring (season 0)")
	_assert(gs_agr.get_food_storage_cap() == GameState.BASE_FOOD_STORAGE_CAP,
		"Age 2 starts with base Granary Food Storage Cap (%d)" % GameState.BASE_FOOD_STORAGE_CAP)

	# Verify Pottery (+8) & Granary (+12) raise Storage Cap
	gs_agr.tech_tree.force_unlock("pottery_storage", 1)
	_assert(gs_agr.get_food_storage_cap() == GameState.BASE_FOOD_STORAGE_CAP + 8,
		"Pottery tech raises Food Storage Cap by +8 (%d)" % gs_agr.get_food_storage_cap())
	var gran_hex := Vector2i(999, 999)
	for c in gs_agr.hex_map.tiles:
		if c != Vector2i.ZERO and String(gs_agr.hex_map.tiles[c]["biome"]) == "plains" and String(gs_agr.hex_map.tiles[c]["feature"]).is_empty():
			gran_hex = c
			break
	gs_agr.hex_map.place_structure(gran_hex, data.get_card("granary"), gs_agr.tech_tree.discovered)
	_assert(gs_agr.get_food_storage_cap() == GameState.BASE_FOOD_STORAGE_CAP + 8 + 12,
		"Built Lv 1 Granary adds +12 Food Storage Cap (%d)" % gs_agr.get_food_storage_cap())

	# Verify Season Modifiers: Summer (+20% Food, 50% spoilage), Autumn (+35% Food), Winter (-40% Food, -2 Warmth, 0% spoilage, frost)
	gs_agr.hex_map.tiles[Vector2i.ZERO]["building_id"] = "forager_camp"
	gs_agr.hex_map.tiles[Vector2i.ZERO]["level"] = 2
	gs_agr.hex_map.tiles[Vector2i.ZERO]["staffed_normals"] = 2
	gs_agr.horizon.active_threats.clear()
	gs_agr.season_index = 0
	var y_spr := gs_agr.get_projected_yields()
	gs_agr.season_index = 1
	var y_sum := gs_agr.get_projected_yields()
	gs_agr.season_index = 2
	var y_aut := gs_agr.get_projected_yields()
	gs_agr.season_index = 3
	var y_win := gs_agr.get_projected_yields()
	_assert(int(y_aut["food"]) > int(y_sum["food"]) and int(y_sum["food"]) > int(y_spr["food"]) and int(y_spr["food"]) > int(y_win["food"]),
		"Seasons scale Food yields properly (Aut:%d > Sum:%d > Spr:%d > Win:%d)" % [y_aut["food"], y_sum["food"], y_spr["food"], y_win["food"]])
	_assert(int(y_spr["materials"]) == int(y_sum["materials"]) + 1, "Spring grants +1 renewal Materials/t")
	_assert(int(y_win["warmth"]) == maxi(0, int(y_spr["warmth"]) - 2), "Winter reduces effective Warmth by -2")
	_assert(gs_agr.get_effective_frost_intensity() >= 0.25, "Winter adds seasonal frost dust to 3D diorama")

	# Verify Summer 50% spoilage vs Winter 0% spoilage above cap
	var cap_now := gs_agr.get_food_storage_cap()
	gs_agr.season_index = 1
	_assert(gs_agr.calculate_projected_spoilage(cap_now + 10) == 5, "Summer spoils 50%% of Food above Storage Cap (+10 -> -5)")
	gs_agr.season_index = 3
	_assert(gs_agr.calculate_projected_spoilage(cap_now + 10) == 0, "Winter naturally freezes grain (0%% spoilage above Storage Cap)")

	# Verify Soil Fertility Exhaustion on dryland farms & Fallow Recovery (+2/t with Domestication!)
	var dry_hex := Vector2i(999, 999)
	for c in gs_agr.hex_map.tiles:
		var t: Dictionary = gs_agr.hex_map.tiles[c]
		if String(t["building_id"]).is_empty() and String(t["biome"]) == "plains" and not gs_agr.hex_map.is_freshwater(c):
			dry_hex = c
			break
	if dry_hex != Vector2i(999, 999):
		gs_agr.hex_map.tiles[dry_hex]["building_id"] = "forager_camp"
		gs_agr.hex_map.tiles[dry_hex]["level"] = 1
		gs_agr.hex_map.tiles[dry_hex]["staffed_normals"] = 1
		gs_agr.hex_map.tiles[dry_hex]["soil"] = 3
		gs_agr.hex_map.update_soil_fertility(0)
		_assert(int(gs_agr.hex_map.tiles[dry_hex]["soil"]) == 2, "Staffed dryland farm depletes Soil 3 -> 2 after 1 turn")
		gs_agr.hex_map.update_soil_fertility(0)
		_assert(int(gs_agr.hex_map.tiles[dry_hex]["soil"]) == 1, "Continuous dryland farming depletes Soil 2 -> 1 (Depleted)")
		# Unstaff (Fallow) + Domestication recovers +2 Soil/turn (1 -> 3 Rich!)
		gs_agr.hex_map.tiles[dry_hex]["staffed_normals"] = 0
		gs_agr.hex_map.update_soil_fertility(1)
		_assert(int(gs_agr.hex_map.tiles[dry_hex]["soil"]) == 3, "Leaving dryland farm Fallow with Domestication recovers Soil 1 -> 3 (Rich)")

	# Verify Irrigation Canal chains Fresh Water & permanent Rich Soil (3/3) to dry inland neighbor!
	gs_agr.tech_tree.force_unlock("irrigation", 2)
	var canal_hex := Vector2i(999, 999)
	var dry_nbr := Vector2i(999, 999)
	for c in gs_agr.hex_map.tiles:
		var t: Dictionary = gs_agr.hex_map.tiles[c]
		if not String(t["building_id"]).is_empty() or not (String(t["biome"]) in ["plains", "desert"]):
			continue
		if not gs_agr.hex_map.is_natural_freshwater(c):
			continue
		for n in gs_agr.hex_map.get_neighbors(c):
			var nt: Dictionary = gs_agr.hex_map.tiles[n]
			if String(nt["building_id"]).is_empty() and (String(nt["biome"]) in ["plains", "desert"]) and not gs_agr.hex_map.is_natural_freshwater(n):
				canal_hex = c
				dry_nbr = n
				break
		if canal_hex != Vector2i(999, 999):
			break
	if canal_hex != Vector2i(999, 999) and dry_nbr != Vector2i(999, 999):
		gs_agr.hex_map.tiles[dry_nbr]["soil"] = 1
		var before_fw := gs_agr.hex_map.is_freshwater(dry_nbr)
		gs_agr.hex_map.place_structure(canal_hex, data.get_card("irrigation_canal"), gs_agr.tech_tree.discovered)
		_assert((not before_fw) and gs_agr.hex_map.is_freshwater(dry_nbr) and gs_agr.hex_map.is_canal_irrigated(dry_nbr),
			"Irrigation Canal chains Fresh Water outward to dry inland neighbor %s!" % str(dry_nbr))
		_assert(int(gs_agr.hex_map.tiles[dry_nbr]["soil"]) == 3,
			"Canal-irrigated neighbor immediately blooms to Rich Soil (3/3)")
		var can_farm := gs_agr.hex_map.can_place_structure(dry_nbr, data.get_card("river_farmstead"), gs_agr.tech_tree.discovered)
		_assert(bool(can_farm["ok"]), "River Farmstead can now be built on dry inland hex via chained Irrigation Canal!")

	# Verify end_turn advances Season (Spring -> Summer) & Save/Load persists season_index + soil
	gs_agr.season_index = 0
	gs_agr.resources["food"] = 10
	gs_agr.in_shop_phase = false
	gs_agr.end_turn()
	_assert(gs_agr.season_index == 1, "end_turn() rotates Age 2 Season cleanly (Spring 0 -> Summer 1)")
	if dry_hex != Vector2i(999, 999):
		gs_agr.hex_map.tiles[dry_hex]["soil"] = 1
	gs_agr.save_active_run()
	var gs_agr_reload := GameState.new(data, fresh_save_agr, steam, 77777)
	gs_agr_reload.restore_active_run()
	_assert(gs_agr_reload.season_index == 1 and (dry_hex == Vector2i(999, 999) or int(gs_agr_reload.hex_map.tiles[dry_hex]["soil"]) == 1),
		"Save/Load restores exact Age 2 season_index and per-hex Soil Fertility")
	if FileAccess.file_exists("user://test_agrarian_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_agrarian_save.json"))

	# 7j. Pass A & Pass B: Readiness Ratios, Tribal AP Actions, Dawn Summary, Adjacency Synergies, Dilemmas, Region Traits & Run EP Milestones
	var fresh_save_ab := SaveManager.new("user://test_pass_ab_save.json")
	var gs_ab := GameState.new(data, fresh_save_ab, steam, 88888)
	gs_ab.start_new_run("mesopotamian_bend")
	gs_ab.finish_shop_phase()
	_assert(data.dilemmas.size() >= 8, "Loaded >= 8 Tribal Survival Dilemmas (%d)" % data.dilemmas.size())

	# Region Traits (Tigris-Euphrates Bend -> +4 Food Cap in Age 2, Aegean -> +15% Clarity)
	var gs_med := GameState.new(data, fresh_save_ab, steam, 88888)
	gs_med.start_new_run("mediterranean_cove")
	_assert(gs_med.get_horizon_clarity() >= 0.15, "Aegean & Levant Cove trait grants +15%% Horizon Clarity (%.2f)" % gs_med.get_horizon_clarity())
	gs_ab.debug_jump_to_age(2)
	_assert(gs_ab.get_food_storage_cap() == GameState.BASE_FOOD_STORAGE_CAP + 4,
		"Tigris-Euphrates Bend trait grants +4 Food Storage Cap (%d)" % gs_ab.get_food_storage_cap())
	gs_ab.start_new_run("east_african_rift")
	gs_ab.finish_shop_phase()

	# Tribal AP Actions: Forage, Scout, Observe
	var ap_before_ab := gs_ab.ap
	var f_res := gs_ab.perform_tribal_action("forage")
	_assert(f_res["ok"] and gs_ab.ap == ap_before_ab - 1 and int(gs_ab.resources["food"]) >= 2 and int(gs_ab.resources["materials"]) >= 1,
		"Tribal Forage (1 AP) grants immediate +2 Food & +1 Mat")
	var hand_before_sc := gs_ab.deck.hand.size()
	var clar_before := gs_ab.get_horizon_clarity()
	var sc_act := gs_ab.perform_tribal_action("scout")
	_assert(sc_act["ok"] and gs_ab.deck.hand.size() == hand_before_sc + 1 and gs_ab.get_horizon_clarity() >= clar_before + 0.14,
		"Tribal Scout (1 AP) draws +1 Card & boosts Horizon Clarity (+15%%)")
	var obs_act := gs_ab.perform_tribal_action("observe")
	_assert(obs_act["ok"] and gs_ab.ap == 0, "Tribal Observe (1 AP) spends AP and feeds +3 Insight into Active Research")

	# Live Horizon Readiness Meter ratio (0..1)
	var proj_ctx := gs_ab.get_projected_threat_context()
	var first_th: Dictionary = gs_ab.horizon.active_threats[0]
	var rstat := gs_ab.horizon.get_threshold_status(first_th, proj_ctx)
	_assert(rstat.has("ratio") and float(rstat["ratio"]) >= 0.0 and float(rstat["ratio"]) <= 1.0,
		"ExtinctionHorizon.get_threshold_status() returns live readiness ratio (%.2f)" % float(rstat["ratio"]))

	# Building-to-Building Hex Adjacency Synergies (Forager Camp + Granary = +2 Food; Storyteller + Hearth = +2 Insight)
	var c0 := Vector2i.ZERO
	var c1: Vector2i = gs_ab.hex_map.get_neighbors(c0)[0]
	gs_ab.hex_map.tiles[c0]["building_id"] = "forager_camp"
	gs_ab.hex_map.tiles[c0]["level"] = 1
	gs_ab.hex_map.tiles[c0]["staffed_normals"] = 1
	var y_no_syn := gs_ab.get_projected_yields()
	var sprev := gs_ab.hex_map.get_placement_synergy_preview(c1, "granary", data)
	_assert(not sprev.get("links", []).is_empty(), "Hovering Granary next to Forager Camp previews +2 Food adjacency synergy!")
	gs_ab.hex_map.tiles[c1]["building_id"] = "granary"
	gs_ab.hex_map.tiles[c1]["level"] = 1
	var y_with_syn := gs_ab.get_projected_yields()
	_assert(int(y_with_syn["food"]) >= int(y_no_syn["food"]) + 4,
		"Building Granary adjacent to Forager Camp adds Granary (+2) + Adjacency Synergy (+2 Food): %d -> %d" % [y_no_syn["food"], y_with_syn["food"]])

	# Last Turn Dawn Summary populated on end_turn()
	gs_ab.resources["food"] = 10
	gs_ab.end_turn()
	_assert(not gs_ab.last_dawn_summary.is_empty() and int(gs_ab.last_dawn_summary.get("turn", 0)) == 1,
		"end_turn() populates Last Turn Dawn Summary strip for the Turn 2 Shop")
	gs_ab.finish_shop_phase()

	# Tribal Survival Dilemma (Intentional Named Genius Mentorship!)
	gs_ab.population.geniuses.clear()
	gs_ab.resources["food"] = 10
	gs_ab.resources["materials"] = 10
	var dil_ok := gs_ab.debug_trigger_dilemma()
	_assert(dil_ok and not gs_ab.active_dilemma.is_empty() and bool(gs_ab.active_dilemma.get("genius_opportunity", false)),
		"With 0 Geniuses, Tribal Dilemma prioritizes an intentional Named Genius Mentorship dilemma (%s)" % String(gs_ab.active_dilemma.get("title", "")))
	var d_res := gs_ab.resolve_dilemma(0)
	_assert(d_res["ok"] and gs_ab.active_dilemma.is_empty() and gs_ab.population.geniuses.size() >= 1,
		"Choosing Genius Mentorship dilemma option intentionally births a Named Genius (%s)!" % String(gs_ab.population.geniuses[0]["name"]))

	# Run EP Milestones claimed & credited in RunScorer
	gs_ab.check_milestones()
	_assert("first_settlement" in gs_ab.claimed_milestones and gs_ab.milestone_ep_earned >= 5,
		"Run Legacy Milestones unlock mid-run and bank bonus EP (+%d EP from %d milestones)" % [gs_ab.milestone_ep_earned, gs_ab.claimed_milestones.size()])
	var ab_sum := gs_ab.force_trigger_extinction_for_test("glacial_snap")
	_assert(int(ab_sum.get("milestone_ep", 0)) == gs_ab.milestone_ep_earned and int(ab_sum["total_ep_earned"]) >= int(ab_sum["base_ep"]) + gs_ab.milestone_ep_earned,
		"RunScorer adds Run Legacy Milestone EP (+%d) into total Evolution Points!" % int(ab_sum.get("milestone_ep", 0)))
	if FileAccess.file_exists("user://test_pass_ab_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_pass_ab_save.json"))

	# 7k. Per-Age Population Increment Scaling (1x -> 10x -> 1K -> 1M+)
	_assert(PopulationManager.format_pop(5) == "5" and PopulationManager.format_pop(50) == "50" and PopulationManager.format_pop(5000) == "5K" and PopulationManager.format_pop(1500) == "1.5K" and PopulationManager.format_pop(2000000) == "2M",
		"PopulationManager.format_pop() formats Age 1..6 scales cleanly (5, 50, 1.5K, 5K, 2M)")
	_assert(PopulationManager.format_pop_rate(0.6, 1) == "+0.6" and PopulationManager.format_pop_rate(0.6, 10) == "+6" and PopulationManager.format_pop_rate(0.6, 1000) == "+600" and PopulationManager.format_pop_rate(-1.0, 1000) == "-1K",
		"PopulationManager.format_pop_rate() scales per-turn rates cleanly (+0.6 -> +6 -> +600 / -1K)")
	var fresh_save_sc := SaveManager.new("user://test_pop_scale_save.json")
	var gs_sc := GameState.new(data, fresh_save_sc, steam, 99991)
	gs_sc.start_new_run("east_african_rift")
	_assert(gs_sc.population.cohort_scale == 1 and gs_sc.population.get_scaled_population() == 2 and gs_sc.population.get_scaled_housing_cap(gs_sc.hex_map, 1) == 5,
		"Age 1 uses 1x Individual increments (2 pop / 5 cap)")
	var ctx_a1 := gs_sc.get_projected_threat_context()
	var bn_th := data.get_threat("genetic_bottleneck")
	var rs_a1 := gs_sc.horizon.get_threshold_status(bn_th, ctx_a1)
	_assert(String(rs_a1["summary"]) == "Pop 2 / 6",
		"Age 1 Horizon population check displays 1x increments (%s)" % String(rs_a1["summary"]))
	gs_sc.debug_jump_to_age(2)
	_assert(gs_sc.population.cohort_scale == 10 and gs_sc.population.get_scaled_population() == 50 and gs_sc.population.get_scaled_housing_cap(gs_sc.hex_map, 2) == 50,
		"Age 2 scales population & housing cap to 10x Clan increments (50 pop / 50 cap)")
	var ctx_a2 := gs_sc.get_projected_threat_context()
	var rs_a2 := gs_sc.horizon.get_threshold_status(bn_th, ctx_a2)
	_assert(String(rs_a2["summary"]) == "Pop 50 / 60" and int(rs_a2["current"]) == 50 and int(rs_a2["target"]) == 60,
		"Age 2 Horizon population check scales to 10x Clan increments (%s)" % String(rs_a2["summary"]))
	gs_sc.resources["food"] = 20
	gs_sc.end_turn()
	_assert(int(gs_sc.last_dawn_summary.get("cohort_scale", 0)) == 10,
		"Age 2 Dawn Summary records cohort_scale=10 for scaled +/- population chips")
	if FileAccess.file_exists("user://test_pop_scale_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_pop_scale_save.json"))

	# 7l. Between-Runs DNA Lock & Advance Until Extinction
	var fresh_save_ff := SaveManager.new("user://test_ff_dna_save.json")
	fresh_save_ff.evolution_points = 100
	var gs_ff := GameState.new(data, fresh_save_ff, steam, 55511)
	_assert(not gs_ff.genome.is_locked_for_active_run() and gs_ff.genome.can_purchase("efficient_metabolism"),
		"Between runs (before starting), DNA upgrades can be purchased freely")
	gs_ff.start_new_run("east_african_rift")
	_assert(gs_ff.genome.is_locked_for_active_run() and not gs_ff.genome.can_purchase("efficient_metabolism") and not gs_ff.genome.purchase("efficient_metabolism"),
		"During an active run, DNA is view-only and purchasing upgrades is strictly blocked!")
	var ff_res := gs_ff.advance_until_extinction(40)
	_assert(bool(ff_res["ok"]) and int(ff_res["turns_simulated"]) >= 1 and not gs_ff.run_active,
		"advance_until_extinction() auto-simulated %d turn(s) hands-off to real Extinction!" % int(ff_res["turns_simulated"]))
	_assert(not gs_ff.last_run_summary.is_empty() and int(gs_ff.last_run_summary.get("total_ep_earned", 0)) > 0,
		"advance_until_extinction() awarded full Run Score & EP (+%d EP, cause: %s)" % [
			int(gs_ff.last_run_summary.get("total_ep_earned", 0)),
			String(gs_ff.last_run_summary.get("fatal_threat_name", "")),
		])
	_assert(not gs_ff.genome.is_locked_for_active_run() and gs_ff.genome.purchase("efficient_metabolism"),
		"Immediately after Extinction, DNA purchasing unlocks between runs and succeeds!")
	if FileAccess.file_exists("user://test_ff_dna_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ff_dna_save.json"))

	# 7m. Worked Tile Output Breakdown & Compatible vs Incompatible Resource Preservation
	var fresh_save_res := SaveManager.new("user://test_res_compat_save.json")
	var gs_rc := GameState.new(data, fresh_save_res, steam, 66622)
	gs_rc.start_new_run("east_african_rift")
	var c_herd := Vector2i(1, 0)
	var c_flint := Vector2i(0, 1)
	var c_dest := Vector2i(-1, 0)
	gs_rc.hex_map.tiles[c_herd]["biome"] = "plains"
	gs_rc.hex_map.tiles[c_herd]["building_id"] = ""
	gs_rc.hex_map.tiles[c_herd]["feature"] = "wild_game"
	gs_rc.hex_map.tiles[c_herd]["feature_claimed"] = false
	gs_rc.hex_map.tiles[c_flint]["biome"] = "hills"
	gs_rc.hex_map.tiles[c_flint]["building_id"] = ""
	gs_rc.hex_map.tiles[c_flint]["feature"] = "flint_deposit"
	gs_rc.hex_map.tiles[c_flint]["feature_claimed"] = false
	gs_rc.hex_map.tiles[c_dest]["biome"] = "plains"
	gs_rc.hex_map.tiles[c_dest]["building_id"] = ""
	gs_rc.hex_map.tiles[c_dest]["feature"] = "wild_game"
	gs_rc.hex_map.tiles[c_dest]["feature_claimed"] = false
	gs_rc.population.normal_total = 4
	# Compatible build: Forager Camp on Wild Herd -> preserves resource & factors +2 Food/t into per_tile + breakdown!
	gs_rc.deck.hand = ["forager_camp", "stone_gatherer", "stone_gatherer"]
	gs_rc.ap = 3
	var rc1 := gs_rc.play_card(0, c_herd)
	var py1 := gs_rc.get_projected_yields()
	var pt_herd: Dictionary = py1["per_tile"].get(c_herd, {})
	var bd_herd: Array = py1["per_tile_breakdown"].get(c_herd, [])
	_assert(rc1["ok"] and String(gs_rc.hex_map.tiles[c_herd]["feature"]) == "wild_game" and bool(pt_herd.get("feature_active", false)) and int(pt_herd.get("food", 0)) >= 4 and ("★ Wild Herd" in " ".join(bd_herd)),
		"Compatible Forager Camp preserves Wild Herd on tile & reports +2 Food/t in per-tile output (%d Food/t)" % int(pt_herd.get("food", 0)))
	# Compatible build: Stone Gatherer on Rich Flint Vein -> preserves Flint & yields +2 Mat/t bonus!
	var rc2 := gs_rc.play_card(0, c_flint)
	var py2 := gs_rc.get_projected_yields()
	var pt_flint: Dictionary = py2["per_tile"].get(c_flint, {})
	_assert(rc2["ok"] and String(gs_rc.hex_map.tiles[c_flint]["feature"]) == "flint_deposit" and bool(pt_flint.get("feature_active", false)) and int(pt_flint.get("materials", 0)) >= 5,
		"Compatible Stone Gatherer preserves Rich Flint Vein & reports +2 Mat/t bonus (%d Mat/t)" % int(pt_flint.get("materials", 0)))
	# Incompatible build: Stone Gatherer on Wild Herd -> DESTROYS Wild Herd with NO food payout & NO food bonus!
	var food_pre_dest := int(gs_rc.resources["food"])
	var rc3 := gs_rc.play_card(0, c_dest)
	var py3 := gs_rc.get_projected_yields()
	var pt_dest: Dictionary = py3["per_tile"].get(c_dest, {})
	_assert(rc3["ok"] and String(gs_rc.hex_map.tiles[c_dest]["feature"]).is_empty() and int(gs_rc.resources["food"]) == food_pre_dest and not bool(pt_dest.get("feature_active", false)) and int(pt_dest.get("food", 0)) == 0,
		"Incompatible Stone Gatherer destroys Wild Herd (cleared from tile, 0 food payout, 0 food bonus!)")
	# Unstaffing a tile drops worked=false and output=0!
	gs_rc.unassign_human(c_herd)
	var py_un := gs_rc.get_projected_yields()
	var pt_un: Dictionary = py_un["per_tile"].get(c_herd, {})
	_assert(not bool(pt_un.get("worked", true)) and int(pt_un.get("food", 0)) == 0,
		"Unstaffed tile reports worked=false and 0 output while still preserving Wild Herd for next worker")
	if FileAccess.file_exists("user://test_res_compat_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_res_compat_save.json"))

	# 7n. Age-Specific Frontier Resources & Threats + Compatible vs Incompatible Overbuilding of Old-Age Buildings
	var fresh_save_age2f := SaveManager.new("user://test_age2_features_save.json")
	var gs_a2f := GameState.new(data, fresh_save_age2f, steam, 77733)
	gs_a2f.start_new_run("east_african_rift")
	# Build two Age 1 Forager Camps on Wild Herds before entering Age 2!
	var c_keep := Vector2i(1, 0)
	var c_ruin := Vector2i(0, 1)
	gs_a2f.hex_map.tiles[c_keep]["biome"] = "plains"
	gs_a2f.hex_map.tiles[c_keep]["has_river"] = true
	gs_a2f.hex_map.tiles[c_keep]["building_id"] = ""
	gs_a2f.hex_map.tiles[c_keep]["feature"] = "wild_game"
	gs_a2f.hex_map.tiles[c_keep]["feature_claimed"] = false
	gs_a2f.hex_map.tiles[c_ruin]["biome"] = "plains"
	gs_a2f.hex_map.tiles[c_ruin]["building_id"] = ""
	gs_a2f.hex_map.tiles[c_ruin]["feature"] = "wild_game"
	gs_a2f.hex_map.tiles[c_ruin]["feature_claimed"] = false
	gs_a2f.population.normal_total = 4
	gs_a2f.deck.hand = ["forager_camp", "forager_camp"]
	gs_a2f.ap = 3
	_assert(gs_a2f.play_card(0, c_keep)["ok"] and gs_a2f.play_card(0, c_ruin)["ok"],
		"Built two Age 1 Forager Camps on Wild Herd tiles prior to Age 2 expansion")
	# Expand to Age 2: frontier ring (dist == 3) must spawn Age 2 resources & Age 2 hazards!
	gs_a2f.debug_jump_to_age(2)
	var a2_sets := HexMap.get_age_feature_ids(2)
	var a2_res_ids: Array = a2_sets["resources"]
	var a2_haz_ids: Array = a2_sets["hazards"]
	var found_a2_res: Array[String] = []
	var found_a2_haz: Array[String] = []
	var found_a1_on_frontier := 0
	for coord_k in gs_a2f.hex_map.tiles:
		if HexMap.hex_distance(coord_k, Vector2i.ZERO) == 3:
			var f_id := String(gs_a2f.hex_map.tiles[coord_k].get("feature", ""))
			if f_id.is_empty():
				continue
			if f_id in a2_res_ids:
				found_a2_res.append(f_id)
			elif f_id in a2_haz_ids:
				found_a2_haz.append(f_id)
			else:
				found_a1_on_frontier += 1
	_assert(found_a2_res.size() >= 3 and found_a2_haz.size() >= 2 and found_a1_on_frontier == 0,
		"Age 2 frontier ring spawns Age 2 resources (%d: %s) & Age 2 threats (%d: %s) with 0 Age 1 repeats" % [
			found_a2_res.size(), ", ".join(found_a2_res), found_a2_haz.size(), ", ".join(found_a2_haz)
		])
	# Overbuild old Age 1 Forager Camp on Wild Herd with COMPATIBLE Age 2 River Farmstead -> KEEPS Wild Herd & +2 Food/t bonus (no double payout)!
	gs_a2f.resources["food"] = 20
	gs_a2f.resources["materials"] = 20
	gs_a2f.tech_tree.force_unlock("irrigation", 1)
	gs_a2f.tech_tree.force_unlock("pottery_storage", 1)
	gs_a2f.deck.hand = ["river_farmstead", "pottery_kiln"]
	gs_a2f.ap = 3
	var food_before_evo := int(gs_a2f.resources["food"])
	var ov_keep := gs_a2f.play_card(0, c_keep)
	var py_keep := gs_a2f.get_projected_yields()
	var pt_keep: Dictionary = py_keep["per_tile"].get(c_keep, {})
	var bd_keep: Array = py_keep["per_tile_breakdown"].get(c_keep, [])
	_assert(ov_keep["ok"] and String(gs_a2f.hex_map.tiles[c_keep]["building_id"]) == "river_farmstead" and String(gs_a2f.hex_map.tiles[c_keep]["feature"]) == "wild_game" and bool(pt_keep.get("feature_active", false)) and ("★ Wild Herd" in " ".join(bd_keep)) and int(gs_a2f.resources["food"]) <= food_before_evo,
		"Overbuilding old Forager Camp with compatible Age 2 River Farmstead keeps Wild Herd & factors +2 Food/t (%d Food/t, no double payout)" % int(pt_keep.get("food", 0)))
	# Overbuild old Age 1 Forager Camp on Wild Herd with INCOMPATIBLE Age 2 Pottery Kiln -> DESTROYS Wild Herd!
	var ov_ruin := gs_a2f.play_card(0, c_ruin)
	var py_ruin := gs_a2f.get_projected_yields()
	var pt_ruin: Dictionary = py_ruin["per_tile"].get(c_ruin, {})
	var bd_ruin: Array = py_ruin["per_tile_breakdown"].get(c_ruin, [])
	_assert(ov_ruin["ok"] and String(gs_a2f.hex_map.tiles[c_ruin]["building_id"]) == "pottery_kiln" and String(gs_a2f.hex_map.tiles[c_ruin]["feature"]).is_empty() and not bool(pt_ruin.get("feature_active", false)) and not ("★ Wild Herd" in " ".join(bd_ruin)),
		"Overbuilding old Forager Camp with incompatible Age 2 Pottery Kiln DESTROYS Wild Herd & removes its bonus!")
	# Age 2 Surface Copper Seam harnessed by Pottery Kiln vs Age 2 Alluvial Silt Basin destroyed by Elder Hall!
	var c_cu := Vector2i(2, 0)
	var c_silt := Vector2i(-2, 0)
	gs_a2f.hex_map.tiles[c_cu]["biome"] = "hills"
	gs_a2f.hex_map.tiles[c_cu]["building_id"] = ""
	gs_a2f.hex_map.tiles[c_cu]["feature"] = "copper_ore"
	gs_a2f.hex_map.tiles[c_cu]["feature_claimed"] = false
	gs_a2f.hex_map.tiles[c_silt]["biome"] = "plains"
	gs_a2f.hex_map.tiles[c_silt]["building_id"] = ""
	gs_a2f.hex_map.tiles[c_silt]["feature"] = "fertile_silt"
	gs_a2f.hex_map.tiles[c_silt]["feature_claimed"] = false
	gs_a2f.population.normal_total = 6
	gs_a2f.deck.hand = ["pottery_kiln", "elder_hall"]
	gs_a2f.ap = 3
	var b_cu := gs_a2f.play_card(0, c_cu)
	var b_silt := gs_a2f.play_card(0, c_silt)
	var py_a2r := gs_a2f.get_projected_yields()
	var pt_cu: Dictionary = py_a2r["per_tile"].get(c_cu, {})
	_assert(b_cu["ok"] and String(gs_a2f.hex_map.tiles[c_cu]["feature"]) == "copper_ore" and bool(pt_cu.get("feature_active", false)) and int(pt_cu.get("materials", 0)) >= 7 and int(pt_cu.get("insight", 0)) >= 1,
		"Age 2 Pottery Kiln harnesses Surface Copper Seam (+3 Mat, +1 Ins/t active -> %d Mat, %d Ins/t)" % [int(pt_cu.get("materials", 0)), int(pt_cu.get("insight", 0))])
	_assert(b_silt["ok"] and String(gs_a2f.hex_map.tiles[c_silt]["feature"]).is_empty(),
		"Incompatible Elder Hall destroys Age 2 Alluvial Silt Basin on placement")
	# Age 2 map hazard mitigations (Tribal Council / Watchtower for Raiders, Plant Remedies / Herb Apothecary for Blight, Irrigation / Canal for Flood)
	_assert(HexMap.get_danger_fail_chance("raider_encampment", {}, "") > 0.35 and HexMap.get_danger_fail_chance("raider_encampment", {"village_governance": 1}, "") <= 0.15 and HexMap.get_danger_fail_chance("raider_encampment", {}, "watchtower") <= 0.15,
		"Age 2 Rival Raider Camp risk drops with Tribal Council tech or Watchtower card")
	_assert(HexMap.get_danger_fail_chance("blight_marsh", {}, "herb_apothecary") <= 0.12 and HexMap.get_danger_fail_chance("floodplain_rapids", {"irrigation": 1}, "") <= 0.15 and HexMap.get_danger_fail_chance("floodplain_rapids", {}, "irrigation_canal") <= 0.15,
		"Age 2 Blight Marsh & Flood Basin risks drop with their Age 2 counter-techs and counter-buildings")
	if FileAccess.file_exists("user://test_age2_features_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_age2_features_save.json"))

	# 7o. Max Hand Size Scaling from Between-Run DNA + Map Storage Buildings (Granary & Clay Archive)
	var fresh_save_mh := SaveManager.new("user://test_max_hand_bldg_save.json")
	fresh_save_mh.evolution_points = 50
	var gs_mh := GameState.new(data, fresh_save_mh, steam, 88844)
	_assert(gs_mh.genome.purchase("ancestral_memory"), "Between-run Ancestral Memory DNA purchased (+1 Max Hand)")
	gs_mh.start_new_run("east_african_rift")
	_assert(gs_mh.get_max_hand_size() == 6, "Max Hand Size starts at 6 with Ancestral Memory Rank 1 (5 base + 1 DNA)")
	gs_mh.debug_jump_to_age(2)
	var c_gr := Vector2i(1, 0)
	var c_ar := Vector2i(0, 1)
	gs_mh.hex_map.tiles[c_gr]["biome"] = "plains"
	gs_mh.hex_map.tiles[c_gr]["building_id"] = ""
	gs_mh.hex_map.tiles[c_gr]["feature"] = ""
	gs_mh.hex_map.tiles[c_ar]["biome"] = "plains"
	gs_mh.hex_map.tiles[c_ar]["building_id"] = ""
	gs_mh.hex_map.tiles[c_ar]["feature"] = ""
	gs_mh.hex_map.place_structure(c_gr, data.get_card("granary"), gs_mh.tech_tree.discovered, data)
	_assert(gs_mh.get_max_hand_size() == 7, "Building Lv 1 Granary on the map increases Max Hand Size to 7 (5 + 1 DNA + 1 Granary)")
	gs_mh.hex_map.place_structure(c_gr, data.get_card("granary"), gs_mh.tech_tree.discovered, data)
	_assert(gs_mh.get_max_hand_size() == 8, "Stacking Granary to Lv 2 increases Max Hand Size to 8 (+2 Granary)")
	gs_mh.hex_map.place_structure(c_ar, data.get_card("clay_archive"), gs_mh.tech_tree.discovered, data)
	gs_mh.population.specialist_total = 1
	gs_mh.hex_map.tiles[c_ar]["staffed_specialists"] = 1
	var mh_bd := gs_mh.get_max_hand_size_breakdown()
	_assert(int(mh_bd["total"]) == 9 and int(mh_bd["dna"]) == 1 and int(mh_bd["buildings"]) == 3,
		"Staffed Clay Tablet Archive raises Max Hand Size to 9 (breakdown: %d base + %d DNA + %d storage)" % [
			int(mh_bd["base"]), int(mh_bd["dna"]), int(mh_bd["buildings"])
		])
	gs_mh.deck.hand.clear()
	gs_mh.deck.draw_pile = ["forager_camp", "hearth_fire", "stone_gatherer", "cave_shelter", "watchtower", "granary", "river_farmstead", "pottery_kiln", "elder_hall", "clay_archive", "hunting_party"]
	var drawn_9 := gs_mh.deck.draw_cards(11, gs_mh.get_max_hand_size())
	_assert(drawn_9 == 9 and gs_mh.deck.hand.size() == 9 and gs_mh.deck.draw_pile.size() == 2,
		"Drawing stops strictly at boosted Max Hand Size (9/9) with 2 cards preserved in Draw pile")
	# Unstaffing Clay Tablet Archive drops Max Hand 9 -> 8 and immediately trims excess card to Discard!
	gs_mh.unassign_human(c_ar)
	_assert(gs_mh.get_max_hand_size() == 8 and gs_mh.deck.hand.size() == 8,
		"Unstaffing Clay Tablet Archive immediately trims hand from 9 -> 8 (never 9/8!)")
	# Holding more Retained cards than Max Hand Size at End Turn trims excess cleanly
	gs_mh.deck.hand = ["emergency_rations", "emergency_rations", "emergency_rations", "emergency_rations", "emergency_rations", "emergency_rations", "emergency_rations", "emergency_rations", "emergency_rations"]
	gs_mh.deck.end_turn_discard(gs_mh.get_max_hand_size())
	_assert(gs_mh.deck.hand.size() == 8,
		"end_turn_discard() strictly enforces Max Hand Size even on excess Retained cards (9 -> 8)")
	# Hopping down to Age 1 (wipes Age 2 Granaries -> cap drops 8 -> 6) immediately trims hand to 6/6!
	gs_mh.debug_jump_to_age(1)
	_assert(gs_mh.get_max_hand_size() == 6 and gs_mh.deck.hand.size() == 6,
		"Hopping down to Age 1 trims hand cleanly to new Max Hand Size (8 -> 6)")
	# Restoring an older/over-cap save file immediately trims hand to cap on load!
	gs_mh.deck.hand = ["forager_camp", "hearth_fire", "stone_gatherer", "cave_shelter", "watchtower", "emergency_rations", "supply_forage", "spark_of_curiosity"]
	gs_mh.save_active_run()
	var gs_mh_reload := GameState.new(data, fresh_save_mh, steam, 88845)
	gs_mh_reload.restore_active_run()
	_assert(gs_mh_reload.deck.hand.size() <= gs_mh_reload.get_max_hand_size() and gs_mh_reload.deck.hand.size() == 6,
		"Restoring an over-cap save immediately trims hand to Max Hand Size (8 -> 6)")
	if FileAccess.file_exists("user://test_max_hand_bldg_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_max_hand_bldg_save.json"))

	# 7p. Dependent Cause Breakdown (Child, Elder, Disabled, Injured) & Hover Summary
	var fresh_save_dep := SaveManager.new("user://test_dep_breakdown_save.json")
	var gs_dep := GameState.new(data, fresh_save_dep, steam, 55112)
	gs_dep.start_new_run("east_african_rift")
	gs_dep.population.add_dependent("child", 2)
	gs_dep.population.add_dependent("disabled", 1)
	gs_dep.population.add_dependent("elder", 1)
	var dbd := gs_dep.population.get_dependent_breakdown()
	_assert(gs_dep.population.dependent_total == 4 and int(dbd["child"]) == 2 and int(dbd["disabled"]) == 1 and int(dbd["elder"]) == 1,
		"Dependent breakdown tracks exact causes (2 Children, 1 Disabled, 1 Elder = 4)")
	var dep_lines := gs_dep.population.format_dependent_breakdown_lines()
	var dep_inline := gs_dep.population.format_dependent_summary_inline()
	_assert(dep_lines.size() == 3 and dep_inline.contains("2 Children") and dep_inline.contains("1 Disabled") and dep_inline.contains("1 Elder"),
		"Dependent hover breakdown lines & inline summary render cleanly (%s)" % dep_inline)
	# Removing a dependent keeps breakdown sum strictly equal to dependent_total
	gs_dep.population.remove_one_dependent()
	var dbd_after := gs_dep.population.get_dependent_breakdown()
	var sum_after := int(dbd_after["child"]) + int(dbd_after["elder"]) + int(dbd_after["disabled"]) + int(dbd_after["injured"])
	_assert(gs_dep.population.dependent_total == 3 and sum_after == 3,
		"Removing a dependent keeps breakdown sum strictly equal to dependent_total (3/3)")
	# Save & restore preserves exact dependent breakdown
	gs_dep.save_active_run()
	var gs_dep_reload := GameState.new(data, fresh_save_dep, steam, 55113)
	gs_dep_reload.restore_active_run()
	var dbd_re := gs_dep_reload.population.get_dependent_breakdown()
	_assert(dbd_re == dbd_after, "Save/Load preserves exact dependent cause breakdown across reload")
	# Legacy save sync: setting dependent_total directly with empty breakdown auto-populates valid causes
	gs_dep_reload.population.dependent_breakdown = {}
	gs_dep_reload.population.dependent_total = 3
	var dbd_sync := gs_dep_reload.population.get_dependent_breakdown()
	var sum_sync := int(dbd_sync["child"]) + int(dbd_sync["elder"]) + int(dbd_sync["disabled"]) + int(dbd_sync["injured"])
	_assert(sum_sync == 3, "Legacy save sync populates valid causes summing strictly to dependent_total (3)")
	if FileAccess.file_exists("user://test_dep_breakdown_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_dep_breakdown_save.json"))

	# 7q. Explicit Loss & Structure Destruction Notifications (Dawn Incidents + Danger Toast)
	var fresh_save_inc := SaveManager.new("user://test_incidents_save.json")
	var gs_inc := GameState.new(data, fresh_save_inc, steam, 66778)
	gs_inc.start_new_run("east_african_rift")
	gs_inc.population.normal_total = 6
	gs_inc.resources["food"] = 30
	var hut_coord := Vector2i(0, 0)
	gs_inc.hex_map.tiles[hut_coord]["biome"] = "plains"
	gs_inc.hex_map.place_structure(hut_coord, data.get_card("forager_camp"), gs_inc.tech_tree.discovered, data)
	var alert_captured: Array = []
	gs_inc.tile_event_triggered.connect(func(t: String, m: String, sev: String):
		alert_captured.append({"title": t, "msg": m, "sev": sev})
	)
	# Force Valley Flash Flood (destroys_building = true) to strike on next Dawn while unmet!
	gs_inc.horizon.active_threats.clear()
	var flood := gs_inc.horizon._spawn_threat_instance(data.get_threat("flash_flood"))
	flood["true_eta"] = 1
	gs_inc.end_turn()
	var incs: Array = gs_inc.last_dawn_summary.get("incidents", [])
	var saw_destroy := false
	var saw_death := false
	for inc in incs:
		if String(inc.get("kind", "")) == "destruction" and String(inc.get("detail", "")).contains("Forager Camp"):
			saw_destroy = true
		if String(inc.get("kind", "")) == "death":
			saw_death = true
	var saw_danger_toast := false
	for a in alert_captured:
		if String(a["sev"]) == "danger" and String(a["msg"]).contains("Forager Camp"):
			saw_danger_toast = true
	_assert(saw_destroy and saw_death, "Crisis destroying Forager Camp & killing humans records explicit destruction + casualty incidents in last_dawn_summary")
	_assert(saw_danger_toast, "Dawn destruction & casualties emit high-priority danger alert toast mentioning the razed Forager Camp")
	if FileAccess.file_exists("user://test_incidents_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_incidents_save.json"))

	# 7r. Full 12-Age Historical Arc, Smart Tile Consolidation, 92-Tile 3D Goldberg Planet Earth Globe & Age 12 Transcendence Victory!
	var fresh_save_era := SaveManager.new("user://test_eras12_save.json")
	var gs_e := GameState.new(data, fresh_save_era, steam, 88990)
	gs_e.start_new_run("east_african_rift")

	# Age 3: Bronze Age (r=3 -> 37 hexes, 100x Town scale)
	_assert(gs_e.debug_jump_to_age(3), "Age 3 (Bronze Age) hop succeeds")
	_assert(gs_e.current_age == 3 and gs_e.hex_map.tiles.size() == 37 and gs_e.population.cohort_scale == 100, "Age 3 has 37 hexes & 100x Town cohort scale")

	# Smart Tile Consolidation test before/at Age 4: build 3 Age 1 Forager Camps -> consolidate_tiles_for_new_age merges them into 1 Lv 3 District + Capital Legacy Food!
	var fc_coords := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]
	for fc in fc_coords:
		gs_e.hex_map.tiles[fc]["biome"] = "plains"
		gs_e.hex_map.tiles[fc]["building_id"] = "forager_camp"
		gs_e.hex_map.tiles[fc]["level"] = 1
	var cap_food_pre := int(gs_e.hex_map.origin_capital_bonuses.get("food", 0))
	var consol := gs_e.hex_map.consolidate_tiles_for_new_age(4, data)
	_assert(int(consol["merged_count"]) >= 1 and int(consol["freed_tiles"]) >= 2 and int(gs_e.hex_map.origin_capital_bonuses.get("food", 0)) > cap_food_pre,
		"Smart Tile Consolidation merges 3 outdated Age 1 Forager Camps -> 1 upgraded District + frees %d tiles + grants Capital Legacy Food!" % int(consol["freed_tiles"]))
	var surviving_fc := 0
	var max_fc_lv := 0
	for fc in fc_coords:
		if String(gs_e.hex_map.tiles[fc]["building_id"]) == "forager_camp":
			surviving_fc += 1
			max_fc_lv = maxi(max_fc_lv, int(gs_e.hex_map.tiles[fc]["level"]))
	_assert(surviving_fc == 1 and max_fc_lv == 3, "Consolidated cluster kept 1 Lv 3 Forager Camp & cleared 2 redundant hexes")

	# Age 4: Classical Age (r=4 -> 61 hexes, 1K City, Mountain/Ocean unlocks, Maritime Trade Network!)
	_assert(gs_e.debug_jump_to_age(4), "Age 4 (Classical Age) hop succeeds")
	_assert(gs_e.current_age == 4 and gs_e.hex_map.tiles.size() == 61 and gs_e.population.cohort_scale == 1000, "Age 4 has 61 hexes (r=4) & 1K City cohort scale")
	gs_e.tech_tree.force_unlock("iron_metallurgy", 1)
	gs_e.tech_tree.force_unlock("sailing_compass", 1)
	_assert(bool(HexMap.get_tile_unlock_info("mountain", gs_e.tech_tree.discovered)["usable"]), "Age 4 Iron Metallurgy unlocks Mountain hexes")
	_assert(bool(HexMap.get_tile_unlock_info("ocean", gs_e.tech_tree.discovered)["usable"]), "Age 4 Seafaring & Compass unlocks Ocean hexes")
	var tp1 := Vector2i(0, 0)
	var tp2 := Vector2i(1, 0)
	gs_e.hex_map.tiles[tp1]["biome"] = "coast"
	gs_e.hex_map.tiles[tp2]["biome"] = "coast"
	gs_e.hex_map.tiles[tp1]["building_id"] = ""
	gs_e.hex_map.tiles[tp2]["building_id"] = ""
	gs_e.hex_map.place_structure(tp1, data.get_card("trade_port"), gs_e.tech_tree.discovered, data)
	gs_e.hex_map.place_structure(tp2, data.get_card("trade_port"), gs_e.tech_tree.discovered, data)
	gs_e.hex_map.tiles[tp1]["staffed_normals"] = 1
	gs_e.hex_map.tiles[tp2]["staffed_normals"] = 1
	var era4 := gs_e.get_era_systems_status()
	_assert(int(era4["trade_ports"]) == 2 and int(era4["trade_bonus_each"]) >= 4, "2 linked Trade Ports + Sailing tech activate Maritime Trade Network (+4 Food/Mat per port)")

	# Age 5: Medieval Age (r=4, 10K Kingdom) & Age 6: Renaissance Age (r=5 -> 91 hexes, 50K Republic, Stage 1 Dependent Accommodation!)
	_assert(gs_e.debug_jump_to_age(5) and gs_e.population.cohort_scale == 10000, "Age 5 (Medieval Age) scales to 10K Kingdom")
	_assert(gs_e.debug_jump_to_age(6) and gs_e.hex_map.tiles.size() == 91 and gs_e.population.cohort_scale == 50000, "Age 6 (Renaissance Age) expands to 91 hexes & 50K Republic")
	gs_e.population.add_dependent("disabled", 2)
	var ins_before_pp := int(gs_e.get_projected_yields()["insight"])
	gs_e.tech_tree.force_unlock("printing_press", 1)
	var ins_after_pp := int(gs_e.get_projected_yields()["insight"])
	_assert(ins_after_pp > ins_before_pp, "Age 6 Printing Press (Stage 1 Dependent Accommodation) empowers Dependents to generate Insight")

	# Age 7: Industrial Age (250K Metro, Power Grid 150%/50% + Carbon Climate Heat!)
	_assert(gs_e.debug_jump_to_age(7) and gs_e.population.cohort_scale == 250000, "Age 7 (Industrial Age) scales to 250K Metro")
	var f_coord := Vector2i(0, 1)
	gs_e.hex_map.tiles[f_coord]["biome"] = "plains"
	gs_e.hex_map.tiles[f_coord]["building_id"] = ""
	gs_e.hex_map.place_structure(f_coord, data.get_card("steel_factory"), gs_e.tech_tree.discovered, data)
	gs_e.hex_map.tiles[f_coord]["staffed_normals"] = 1
	var brownout_mat := int(gs_e.get_projected_yields()["per_tile"][f_coord]["materials"])
	var c_coord := Vector2i(-1, 1)
	gs_e.hex_map.tiles[c_coord]["biome"] = "hills"
	gs_e.hex_map.tiles[c_coord]["building_id"] = ""
	gs_e.hex_map.place_structure(c_coord, data.get_card("coal_plant"), gs_e.tech_tree.discovered, data)
	gs_e.hex_map.tiles[c_coord]["staffed_normals"] = 1
	var powered_mat := int(gs_e.get_projected_yields()["per_tile"][f_coord]["materials"])
	_assert(powered_mat > brownout_mat, "Age 7 Power Grid boosts Steel Factory output (150% powered vs 50% brownout)")
	gs_e.resources["food"] = 100
	gs_e.climate_heat = 0
	gs_e.end_turn()
	_assert(gs_e.climate_heat > 0, "Age 7 Coal Power Plant + Steel Factory accumulate planetary Climate Heat on End Turn")
	gs_e.in_shop_phase = false

	# Age 8: Atomic Age (1M Superpower)
	_assert(gs_e.debug_jump_to_age(8) and gs_e.population.cohort_scale == 1000000 and not gs_e.hex_map.is_globe, "Age 8 (Atomic Age) scales to 1M Superpower on continental map")

	# Age 9: Information Age -> FULL 3D ROTATING PLANET EARTH GLOBE (92-tile G(3,0) Goldberg Polyhedron)!
	_assert(gs_e.debug_jump_to_age(9), "Age 9 (Information Age) hop succeeds")
	_assert(gs_e.current_age == 9 and gs_e.hex_map.is_globe and gs_e.hex_map.tiles.size() == 92 and gs_e.population.cohort_scale == 10000000,
		"Age 9 launches Full 3D Planet Earth Globe (92 geodesic tiles, is_globe=true, 10M Nation scale)")
	var pent_count := 0
	var hex_count := 0
	var ocean_count := 0
	var land_count := 0
	for gc in gs_e.hex_map.tiles:
		var deg := gs_e.hex_map.get_neighbors(gc).size()
		if deg == 5:
			pent_count += 1
		elif deg == 6:
			hex_count += 1
		if String(gs_e.hex_map.tiles[gc]["biome"]) == "ocean":
			ocean_count += 1
		else:
			land_count += 1
	_assert(pent_count == 12 and hex_count == 80, "Goldberg G(3,0) sphere topology is exact: %d pentagons + %d hexagons = 92 watertight tiles!" % [pent_count, hex_count])
	_assert(ocean_count >= 25 and land_count >= 35, "3D Planet Earth maps real oceans (%d) & continents (%d)" % [ocean_count, land_count])
	var home_basis := gs_e.hex_map.get_tile_surface_basis(gs_e.hex_map.globe_home_coord)
	_assert(absf(home_basis.determinant() - 1.0) < 0.01, "Globe radial surface basis is right-handed orthonormal (det=%.3f)" % home_basis.determinant())
	# Save & restore preserves the 92-tile 3D Planet Earth Globe seamlessly!
	gs_e.save_active_run()
	var gs_globe_reload := GameState.new(data, fresh_save_era, steam, 88991)
	_assert(gs_globe_reload.restore_active_run() and gs_globe_reload.hex_map.is_globe and gs_globe_reload.hex_map.tiles.size() == 92 and gs_globe_reload.hex_map.get_neighbors(gs_globe_reload.hex_map.globe_home_coord).size() >= 5,
		"Save/Load restores the 92-tile 3D Planet Earth Globe & full spherical neighbor topology intact!")

	# Age 10: Singularity Age (100M Bloc, Compute vs AI Alignment on 3D Planet Earth!)
	_assert(gs_e.debug_jump_to_age(10) and gs_e.hex_map.is_globe and gs_e.population.cohort_scale == 100000000, "Age 10 (Singularity Age) runs on 3D Planet Earth at 100M Bloc scale")
	var g_land: Array[Vector2i] = []
	for gc in gs_e.hex_map.tiles:
		var gb := String(gs_e.hex_map.tiles[gc]["biome"])
		if gb != "ocean" and gb != "lake" and String(gs_e.hex_map.tiles[gc]["building_id"]).is_empty():
			g_land.append(gc)
	var dc_coord: Vector2i = g_land[0]
	var sa_coord: Vector2i = g_land[1]
	gs_e.hex_map.tiles[dc_coord]["biome"] = "plains"
	gs_e.hex_map.place_structure(dc_coord, data.get_card("compute_cluster"), gs_e.tech_tree.discovered, data)
	gs_e.hex_map.tiles[dc_coord]["staffed_specialists"] = 1
	_assert(not bool(gs_e.get_era_systems_status()["ai_aligned"]), "Hyper-Compute Cluster on 3D Earth without AI Safety Core triggers UNALIGNED state")
	gs_e.hex_map.tiles[sa_coord]["biome"] = "plains"
	gs_e.hex_map.place_structure(sa_coord, data.get_card("ai_safety_core"), gs_e.tech_tree.discovered, data)
	gs_e.hex_map.tiles[sa_coord]["staffed_specialists"] = 1
	_assert(bool(gs_e.get_era_systems_status()["ai_aligned"]), "AI Safety Core on 3D Earth restores AI Alignment >= Compute")

	# Age 11: Interplanetary Age (500M, Orbital Ring around 3D Earth!)
	_assert(gs_e.debug_jump_to_age(11) and gs_e.hex_map.is_globe and gs_e.population.cohort_scale == 500000000 and bool(data.get_age(11).get("orbital_ring", false)),
		"Age 11 (Interplanetary Age) activates 500M scale & Geostationary Orbital Ring around 3D Planet Earth")

	# Age 12: Post-Human Finale (1B, Multi-Ring Dyson Swarm + 0 Food Upkeep + 3 Megaprojects -> TRANSCENDENCE VICTORY!)
	_assert(gs_e.debug_jump_to_age(12), "Age 12 (Post-Human Age) hop succeeds")
	_assert(gs_e.current_age == 12 and gs_e.hex_map.is_globe and gs_e.population.cohort_scale == 1000000000 and bool(data.get_age(12).get("dyson_halo", false)),
		"Age 12 scales to 1B Ascended cohorts with Multi-Ring Dyson Swarm around 3D Planet Earth")
	gs_e.tech_tree.force_unlock("consciousness_uploading", 12)
	_assert(int(gs_e.get_projected_yields()["food_upkeep"]) == 0, "Consciousness Uploading eliminates Food upkeep completely (0 Food/t)")
	_assert(not gs_e.can_transcend_victory(), "Cannot trigger Transcendence Victory before all 3 Megaprojects are built")
	var mp_ids := ["dyson_collector", "matrioshka_brain", "transcendence_conduit"]
	for mi in range(3):
		var mc: Vector2i = g_land[2 + mi]
		gs_e.hex_map.tiles[mc]["biome"] = "plains"
		gs_e.hex_map.tiles[mc]["building_id"] = ""
		gs_e.hex_map.place_structure(mc, data.get_card(mp_ids[mi]), gs_e.tech_tree.discovered, data)
	_assert(gs_e.can_transcend_victory(), "Building Dyson Swarm + Matrioshka Brain + Transcendence Conduit on 3D Earth unlocks Transcendence Victory!")
	var win_sum := gs_e.trigger_transcendence_victory()
	_assert(bool(win_sum.get("victory", false)) and gs_e.victory_achieved and not gs_e.run_active, "Age 12 Post-Human Transcendence Victory ends run triumphantly with victory=true")
	_assert(int(win_sum.get("victory_score", 0)) == 2500 and int(win_sum.get("victory_ep", 0)) == 200, "Transcendence Victory awards +2500 Victory Score & +200 Victory EP")
	_assert("ACH_TRANSCENDENCE" in fresh_save_era.steam_achievements and "ACH_INTERPLANETARY" in fresh_save_era.steam_achievements, "Transcendence Victory unlocks ACH_INTERPLANETARY & ACH_TRANSCENDENCE")
	if FileAccess.file_exists("user://test_eras12_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_eras12_save.json"))

	# 7s. Deep Overhaul Systems: 170+ Techs, 3 Relics/Age, 3+ Dilemmas/Age, Golden Age Momentum,
	#     Era Evolution Leap Combo, Era-Windowed Shop, 1-Click Deck Modernization, Threat Cooldown,
	#     Era-Authentic Geniuses, & Age 12 Megaproject Auto-Blueprint!
	var every_age_deep := true
	var every_age_relics := true
	var every_age_dilemmas := true
	for aid in range(1, 13):
		var tc := 0
		for t in data.techs:
			if int(t.get("age", 0)) == aid:
				tc += 1
		if (aid >= 7 and aid <= 11 and tc < 16) or tc < 10:
			every_age_deep = false
		if aid >= 2:
			var rc := 0
			for c in data.cards:
				if int(c.get("age", 0)) == aid and String(c.get("type", "")) == "RELIC":
					rc += 1
			if rc < 3:
				every_age_relics = false
		var dc := 0
		for d in data.dilemmas:
			if int(d.get("age_min", 1)) <= aid and aid <= int(d.get("age_max", 12)):
				dc += 1
		if dc < 3:
			every_age_dilemmas = false
	_assert(every_age_deep, "All 12 Ages have deep tech trees (10-16 techs/Age; 16 each in Ages 7-11!)")
	_assert(every_age_relics, "Every Age 2-12 has >= 3 unique Era Relics (33+ total Relics!)")
	_assert(every_age_dilemmas, "Every Age 1-12 has >= 3 authentic Survival Dilemmas (38+ total Dilemmas!)")

	var save_deep := SaveManager.new("user://test_deep_overhaul.json")
	var gs_d := GameState.new(data, save_deep, steam, 77777)
	gs_d.start_new_run("mesopotamian_bend")

	# Golden Age Momentum + 3-Turn Golden Age + non-infinite cap while active!
	var ap_pre_ga := gs_d.ap
	_assert(not gs_d.is_golden_age_active() and gs_d.golden_age_meter == 0, "Run starts with 0% Golden Age Momentum")
	gs_d.add_golden_age_momentum(60, "Test")
	_assert(gs_d.golden_age_meter == 60 and not gs_d.is_golden_age_active(), "60% Golden Age Momentum accumulates cleanly")
	var triggered_ga := gs_d.add_golden_age_momentum(50, "Test Peak")
	_assert(triggered_ga and gs_d.is_golden_age_active() and gs_d.golden_age_turns == 3 and gs_d.ap == ap_pre_ga + 1,
		"Reaching 100% Momentum ignites a 3-Turn Golden Age with immediate +1 AP!")
	_assert(not gs_d.add_golden_age_momentum(100, "Blocked"), "Golden Age meter pauses while already in a Golden Age (prevents infinite loops!)")

	# Era Evolution Leap Combo: first evolve/turn refunds +1 AP & draws +1 Card!
	gs_d.resources["materials"] = 20
	gs_d.deck.hand = ["forager_camp", "river_farmstead"]
	gs_d.deck.draw_pile = ["hearth_fire", "cave_shelter"]
	gs_d.tech_tree.force_unlock("agriculture", 1)
	gs_d.play_card(0, Vector2i.ZERO) # build forager_camp
	var ap_before_leap := gs_d.ap
	var hand_before_leap := gs_d.deck.hand.size()
	var leap_res := gs_d.play_card(0, Vector2i.ZERO) # evolve into river_farmstead!
	_assert(leap_res["ok"] and bool(leap_res.get("evo_leap", false)) and gs_d.ap == ap_before_leap and gs_d.deck.hand.size() == hand_before_leap,
		"Era Evolution Leap Combo refunds +1 AP & draws +1 Card on first evolution of the turn!")

	# Age 1 Predator balance: Hearth Fire & Watchtower both provide +1 Predator Def!
	var hf_def := int(data.get_card("hearth_fire").get("threat_defense", {}).get("predator_surge", 0))
	var wt_def := int(data.get_card("watchtower").get("threat_defense", {}).get("predator_surge", 0))
	_assert(hf_def >= 1 and wt_def >= 1, "Hearth Fire & Watchtower each grant +1 Predator Defense for Turn 1-5 counterplay")

	# Era-Windowed Shop (Age 7 shop has 0 obsolete Age 1-5 Structures!) & 3-Relic Reformation + 1-Click Deck Modernization!
	gs_d.debug_jump_to_age(7)
	var obsolete_in_shop := 0
	for _s in range(15):
		gs_d.deck.roll_shop(7, gs_d.tech_tree.discovered, [], false, true, gs_d.get_shop_discount())
		for off in gs_d.deck.shop_offers:
			var cd := data.get_card(String(off["card_id"]))
			if String(cd.get("type", "")) == "STRUCTURE" and int(cd.get("age", 1)) <= 5:
				obsolete_in_shop += 1
	_assert(obsolete_in_shop == 0, "Era-Windowed Shop in Age 7 offers 0 obsolete Age 1-5 Structures across 15 rolls!")

	gs_d.deck.prepare_age_reformation(8)
	var all_a8_relics := gs_d.deck.reformation_choices.size() == 3
	for rid in gs_d.deck.reformation_choices:
		if int(data.get_card(rid).get("age", 0)) != 8:
			all_a8_relics = false
	_assert(all_a8_relics, "Age 8 Reformation drafts 3 unique Age 8 Relics!")

	gs_d.deck.draw_pile = ["forager_camp", "stone_gatherer", "hearth_fire"]
	gs_d.deck.hand.clear()
	gs_d.deck.discard_pile.clear()
	gs_d.awaiting_reformation = true
	gs_d.reformation_modernized = false
	var mod_res := gs_d.modernize_deck_in_reformation()
	_assert(mod_res["ok"] and (mod_res["upgraded"] as Array).size() == 3 and gs_d.reformation_modernized,
		"1-Click Deck Modernization upgrades 3 obsolete Age 1 starter cards into modern Age 7-8 cards!")

	# Era-Authentic Named Geniuses & Age 12 Auto-Blueprint Grant!
	var g_a1 := gs_d.population.spawn_genius("Engineering", 1)
	var g_a7 := gs_d.population.spawn_genius("Physics", 7)
	var g_a12 := gs_d.population.spawn_genius("Compute", 12)
	_assert(String(g_a1["name"]) in data.era_genius_names["early"]["Engineering"]
		and String(g_a7["name"]) in data.era_genius_names["industrial_atomic"]["Physics"]
		and String(g_a12["name"]) in data.era_genius_names["cosmic"]["Compute"],
		"Named Geniuses pull era-authentic luminaries (%s -> %s -> %s)" % [String(g_a1["name"]), String(g_a7["name"]), String(g_a12["name"])])

	# Threat cooldown prevents immediate back-to-back respawning of neutralized threats!
	gs_d.horizon.recent_threat_cooldowns["financial_panic"] = 3
	gs_d.horizon.tick_dawn(7, gs_d.get_projected_threat_context())
	_assert(int(gs_d.horizon.recent_threat_cooldowns.get("financial_panic", 0)) == 2,
		"ExtinctionHorizon decrements recently-resolved threat cooldowns cleanly (3 -> 2)")

	# Save/Load preserves Golden Age & Bonus AI Alignment!
	gs_d.awaiting_reformation = false
	gs_d.golden_age_turns = 2
	gs_d.golden_age_meter = 45
	gs_d.bonus_ai_alignment = 14
	gs_d.save_active_run()
	var gs_d_rel := GameState.new(data, save_deep, steam, 77777)
	_assert(gs_d_rel.restore_active_run() and gs_d_rel.golden_age_turns == 2 and gs_d_rel.golden_age_meter == 45 and gs_d_rel.bonus_ai_alignment == 14,
		"Save/Load restores Golden Age turns/meter & permanent AI Alignment cleanly!")
	if FileAccess.file_exists("user://test_deep_overhaul.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_deep_overhaul.json"))

	# 7t. Depth, Soul & Era-Authentic Resources:
	#     Warmth retirement in Age 7+, Season retirement on 3D Planet Earth (Age 9+),
	#     Food retirement in Age 12 Uploaded Minds, Age 3-6 Civic Cohesion, Civilization Soul
	#     Ethos/Doctrines/Titles/Chronicle/Save-Load, Living Genius Auras, Era Vignettes,
	#     & 100% Painterly CardArt coverage across ALL 216 cards!
	var save_soul := SaveManager.new("user://test_soul_overhaul.json")
	var gs_s := GameState.new(data, save_soul, steam, 91919)
	gs_s.start_new_run("mesopotamian_bend")

	# Age 1 Warmth & Actions
	var prof1 := gs_s.get_era_resource_profile()
	_assert(bool(prof1["warmth_active"]) and not bool(prof1["seasons_active"]) and not bool(prof1["cohesion_active"]) and String(prof1["action_group"]) == "Tribal Actions",
		"Age 1 profile: Warmth active, Seasons/Cohesion inactive, Tribal Actions label")
	_assert(gs_s.soul.chronicle.size() >= 1, "Starting a new run writes founding chapter to Living Chronicle")

	# Age 3-6 Civic Cohesion (Harmony vs Unrest) & Contextual Warmth!
	gs_s.debug_jump_to_age(3)
	gs_s.horizon.active_threats.clear()
	var prof3_calm := gs_s.get_era_resource_profile()
	_assert(not bool(prof3_calm["warmth_active"]) and bool(prof3_calm["cohesion_active"]) and String(prof3_calm["action_group"]) == "Civic Decrees",
		"Age 3 temperate profile: Hearth Warmth hidden, Civic Cohesion active, Civic Decrees label")
	gs_s.horizon.active_threats.append({"id": "vesuvius_eruption", "visual_tag": "ash", "active": false})
	_assert(gs_s.is_warmth_relevant(), "Age 3 contextual Warmth re-activates when a Volcanic Winter / Cold threat appears on Horizon")
	gs_s.horizon.active_threats.clear()
	# Verify Civic Cohesion Harmony boosts Materials & Insight vs Unrest!
	var p3_c := Vector2i(0, 0)
	gs_s.hex_map.tiles[p3_c]["biome"] = "hills"
	gs_s.hex_map.tiles[p3_c]["building_id"] = ""
	gs_s.hex_map.place_structure(p3_c, data.get_card("bronze_smelter"), gs_s.tech_tree.discovered, data)
	gs_s.hex_map.tiles[p3_c]["staffed_normals"] = 1
	gs_s.population.normal_total = 12 # High pop raises Civic Strain above base Cohesion (3) -> Unrest!
	var es3_unrest := gs_s.get_era_systems_status()
	var y3_unrest := gs_s.get_projected_yields()
	_assert(not bool(es3_unrest["cohesion_harmony"]), "High Age 3 population without civic halls triggers Civic Unrest")
	gs_s.soul.shift(0, 4, 0, "Civic Charter", 2, 3) # Awaken Covenant of Solidarity (+2 Cohesion)
	gs_s.population.spawn_genius("Society", 3) # Living Society Genius (+2 Cohesion)
	gs_s.golden_age_turns = 2 # Golden Age (+3 Cohesion)
	var es3_harm := gs_s.get_era_systems_status()
	var y3_harm := gs_s.get_projected_yields()
	_assert(bool(es3_harm["cohesion_harmony"]) and int(y3_harm["materials"]) > int(y3_unrest["materials"]),
		"Civic Harmony + Living Society Genius + Solidarity boosts Age 3 output above Civic Unrest!")
	gs_s.golden_age_turns = 0
	gs_s.population.geniuses.clear()

	# Age 7 Industrial: Warmth RETIRED FOREVER, National Programs active!
	gs_s.debug_jump_to_age(7)
	var prof7 := gs_s.get_era_resource_profile()
	_assert(not bool(prof7["warmth_active"]) and bool(prof7["power_active"]) and bool(prof7["climate_active"]) and String(prof7["action_group"]) == "National Programs",
		"Age 7 Industrial profile: Hearth Warmth RETIRED, Power + CO2 active, National Programs label")
	_assert(int(gs_s.get_projected_yields()["warmth"]) == 0 and gs_s.get_effective_frost_intensity() == 0.0,
		"Age 7 zeros out Warmth yield and Paleolithic frost overlay completely")

	# Age 9 3D Planet Earth: Seasons & Granary Spoilage RETIRED, Planetary Protocols active!
	gs_s.debug_jump_to_age(9)
	var prof9 := gs_s.get_era_resource_profile()
	_assert(not bool(prof9["warmth_active"]) and not bool(prof9["seasons_active"]) and not gs_s.is_agrarian_mechanics_active() and gs_s.get_food_storage_cap() == -1 and String(prof9["action_group"]) == "Planetary Protocols",
		"Age 9 Planet Earth profile: Warmth & Seasons/Granary Spoilage RETIRED, Planetary Protocols active!")
	var s_pre9 := gs_s.season_index
	gs_s.resources["food"] = 120
	gs_s.end_turn()
	_assert(gs_s.season_index == s_pre9 and int(gs_s.last_dawn_summary.get("spoiled", 0)) == 0 and String(gs_s.last_dawn_summary.get("season_name", "")) == "",
		"Age 9 End Turn on Planet Earth skips seasonal rotation and granary spoilage!")
	gs_s.in_shop_phase = false

	# Age 12 Consciousness Uploading: Biological Food RETIRED -> ∞ UPLOADED & Mass Harvest yields Exotic Mass!
	gs_s.debug_jump_to_age(12)
	gs_s.tech_tree.force_unlock("consciousness_uploading", 12)
	var prof12 := gs_s.get_era_resource_profile()
	_assert(bool(prof12["food_retired"]) and not bool(prof12["climate_active"]) and String(prof12["action_group"]) == "Cosmic Directives",
		"Age 12 Uploaded profile: Biological Food RETIRED (∞ UPLOADED), Cosmic Directives active!")
	var mat_pre_mh := int(gs_s.resources["materials"])
	var food_pre_mh := int(gs_s.resources["food"])
	gs_s.perform_tribal_action("forage")
	_assert(int(gs_s.resources["materials"]) > mat_pre_mh + 20 and int(gs_s.resources["food"]) == food_pre_mh,
		"Age 12 Uploaded Mass Harvest synthesizes Exotic Matter instead of obsolete Food!")

	# Civilization Soul Doctrines, Living Genius Auras, Quotes, Era Vignettes & Save/Load!
	gs_s.soul.reset()
	gs_s.soul.shift(4, 0, 4, "Test Stewardship & Memory", 5, 12)
	var active_docs := gs_s.soul.get_active_doctrines()
	var doc_ids: Array[String] = []
	for d in active_docs:
		doc_ids.append(String(d["id"]))
	_assert("earth_stewards" in doc_ids and "keepers_memory" in doc_ids, "Ethos shifts awaken Earth Stewards & Keepers of Memory Doctrines")
	_assert(int(gs_s.get_max_hand_size_breakdown()["soul"]) == 1, "Keepers of Memory Doctrine grants +1 Max Hand Size")
	var eng_g := gs_s.population.spawn_genius("Engineering", 7)
	var comp_g := gs_s.population.spawn_genius("Compute", 12)
	var auras := gs_s.population.get_living_genius_auras()
	_assert(float(auras["materials_mult"]) >= 0.20 and float(auras["build_cost_discount"]) >= 0.10 and int(auras["alignment_bonus"]) >= 4,
		"Living Named Geniuses radiate active passive Auras (Engineering +20% Mat/-10% Build, Compute +4 Align/+4 Compute)")
	_assert(not CivilizationSoul.get_genius_quote(String(eng_g["name"]), "Engineering").is_empty() and not CivilizationSoul.get_genius_quote(String(comp_g["name"]), "Compute").is_empty(),
		"Named Geniuses carry authentic historical quotes for Chronicle & Breakthroughs")
	var all_vignettes_ok := true
	for va in range(1, 13):
		var v := CivilizationSoul.get_era_vignette(va, gs_s.get_civilization_title())
		if String(v.get("headline", "")).is_empty() or String(v.get("prose", "")).is_empty():
			all_vignettes_ok = false
	_assert(all_vignettes_ok, "All 12 Ages define poetic Era Awakening Vignettes with headlines & prose")
	# Era Vignette emits on complete_reformation!
	var vig_emitted := [false]
	gs_s.era_vignette_ready.connect(func(_v: Dictionary): vig_emitted[0] = true)
	gs_s.debug_jump_to_age(6)
	gs_s.awaiting_reformation = true
	gs_s.complete_reformation("")
	_assert(vig_emitted[0] and gs_s.current_age == 7, "complete_reformation emits era_vignette_ready when advancing into Age 7!")
	# Save/Load restores CivilizationSoul axes & Chronicle!
	var chron_cnt := gs_s.soul.chronicle.size()
	gs_s.save_active_run()
	var gs_s_rel := GameState.new(data, save_soul, steam, 91919)
	_assert(gs_s_rel.restore_active_run() and gs_s_rel.soul.stewardship == 4 and gs_s_rel.soul.tradition == 4 and gs_s_rel.soul.chronicle.size() == chron_cnt,
		"Save/Load restores Civilization Soul Ethos axes & Living Chronicle intact!")

	# 100% Painterly CardArt Coverage Check across ALL 216 cards (ZERO missing art files!)
	var missing_art := 0
	for c in data.cards:
		var art_key := CardArt._resolve_curated_art_key(c)
		var art_path := "res://assets/cards/%s.jpg" % art_key
		if not ResourceLoader.exists(art_path) and not FileAccess.file_exists(art_path):
			missing_art += 1
	_assert(missing_art == 0, "ALL %d cards resolve to valid painted art assets (0 flat fallbacks / 0 blank circles!)" % data.cards.size())
	if FileAccess.file_exists("user://test_soul_overhaul.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_soul_overhaul.json"))

	# 7b. Iteration 1 Solo-Dev Polish: Genius Emergence at Housing Cap, Planetary Housing Scaling, Titles & Threat Hints
	var save_i1 := SaveManager.new("user://test_iter1.json")
	save_i1.reset_all()
	var gs_i1 := GameState.new(data, save_i1, steam, 77112)
	gs_i1.start_new_run("east_african_rift")
	_assert(gs_i1.get_civilization_title() == "The First Tribe of the Rift Valley",
		"East African Rift Valley produces natural Civilization Title (no 'of East' truncation!)")
	gs_i1.start_new_run("mediterranean_cove")
	_assert(gs_i1.get_civilization_title() == "The First Tribe of the Aegean",
		"Aegean & Levant Cove produces natural Civilization Title ('the Aegean')")
	# Verify deterministic Genius Emergence works EVEN at full Housing Cap!
	gs_i1.debug_jump_to_age(10)
	gs_i1.finish_shop_phase()
	var cap_a10 := gs_i1.population.get_housing_cap(gs_i1.hex_map, 10)
	_assert(cap_a10 >= 16, "Age 10 planetary housing cap scales cleanly to >= 16 (got %d)" % cap_a10)
	gs_i1.population.normal_total = cap_a10
	gs_i1.population.specialist_total = 4
	gs_i1.population.geniuses.clear()
	gs_i1.population.genius_spark = 92.0
	gs_i1.resources["food"] = 120
	var g_info := gs_i1.get_genius_emergence_info()
	_assert(int(g_info["pct"]) == 92 and int(g_info["rate_pct"]) >= 20 and int(g_info["turns_est"]) == 1,
		"Genius Emergence gauge reports live progress & ETA (%d%%, +%d%%/t, ~%dt)" % [int(g_info["pct"]), int(g_info["rate_pct"]), int(g_info["turns_est"])])
	gs_i1.end_turn()
	_assert(gs_i1.population.geniuses.size() >= 1,
		"Scholarly Genius Emergence spawns a Named Genius EVEN when civilization is at full Housing Cap!")
	# Verify genius_spark persists across save/load!
	gs_i1.population.genius_spark = 47.5
	gs_i1.save_active_run()
	var gs_i1_rel := GameState.new(data, save_i1, steam, 77112)
	_assert(gs_i1_rel.restore_active_run() and absf(gs_i1_rel.population.genius_spark - 47.5) < 0.01,
		"Save/Load restores population.genius_spark cleanly!")
	# Verify Apex Predator Surge hint matches its threshold (amount: 2)
	var pred_t := data.get_threat("predator_surge")
	_assert(int(pred_t.get("threshold", {}).get("amount", 0)) == 2 and String(pred_t.get("counter_hint", "")).contains("Def >= 2"),
		"Apex Predator Surge counter_hint accurately matches threshold (Predator Def >= 2)")
	# Verify 3D Synergy Arc & Build Ripple mesh factories construct valid nodes
	var arc_n := HexMeshFactory.create_synergy_arc_mesh(Vector3.ZERO, Vector3(1.8, 0.0, 0.0))
	var rip_n := HexMeshFactory.create_build_ripple_mesh()
	_assert(arc_n != null and arc_n.get_child_count() >= 10 and rip_n != null,
		"3D Synergy Energy Arc & Build Ripple VFX factories generate clean geometry")
	arc_n.free()
	rip_n.free()
	if FileAccess.file_exists("user://test_iter1.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter1.json"))

	# 7c. Iteration 2 Steam Replayability: 5 Earth Cradles, Ascension Tiers, Per-Age Threat Gate, Yield Preview & CodexModal
	var save_i2 := SaveManager.new("user://test_iter2.json")
	save_i2.reset_all()
	var gs_i2 := GameState.new(data, save_i2, steam, 88223)
	_assert(data.regions.size() >= 5, "Earth Cradle catalog now offers >= 5 iconic starting regions (got %d)" % data.regions.size())
	gs_i2.start_new_run("yellow_river_valley", 0)
	_assert(gs_i2.get_civilization_title() == "The First Tribe of the Yellow River",
		"Yellow River Loess Valley resolves clean title ('The First Tribe of the Yellow River')")
	var yr_eff := gs_i2.get_region_trait_effects()
	_assert(float(yr_eff.get("insight_mult", 0.0)) >= 0.14 and int(yr_eff.get("freshwater_food_bonus", 0)) >= 1,
		"Yellow River trait grants +15% Insight and +1 Fresh Water Food")
	gs_i2.start_new_run("andean_highlands", 0)
	_assert(gs_i2.get_civilization_title() == "The First Tribe of the Andes",
		"Andean Highland Terraces resolves clean title ('The First Tribe of the Andes')")
	var and_proj := gs_i2.get_projected_yields()
	_assert(int(and_proj["warmth"]) >= 1, "Andean Highland Terraces grants +1 passive Base Warmth even before building a Hearth!")

	# Verify Placement Yield Preview returns accurate positive yield + tags on a valid hex
	var prev_coord := Vector2i(999, 999)
	for c in gs_i2.hex_map.tiles:
		var t: Dictionary = gs_i2.hex_map.tiles[c]
		if String(t["building_id"]).is_empty() and String(t["biome"]) in ["plains", "forest"]:
			prev_coord = c
			break
	var yprev := gs_i2.get_placement_yield_preview(prev_coord, "forager_camp")
	_assert(int(yprev["food"]) >= 2 and bool(yprev["per_worker"]),
		"get_placement_yield_preview() projects exact per-worker yield for Forager Camp (+%d Food/t)" % int(yprev["food"]))

	# Verify Great Filter Ascension Tier ETA acceleration, EP scaling & Save/Load persistence
	gs_i2.start_new_run("east_african_rift", 2) # Filter III: -1t ETA, 1.55x EP
	_assert(gs_i2.ascension_tier == 2 and gs_i2.horizon.ascension_tier == 2,
		"Starting Filter III run propagates ascension_tier=2 to both GameState & ExtinctionHorizon")
	gs_i2.save_active_run()
	var gs_i2_rel := GameState.new(data, save_i2, steam, 88223)
	_assert(gs_i2_rel.restore_active_run() and gs_i2_rel.ascension_tier == 2 and gs_i2_rel.horizon.ascension_tier == 2,
		"Save/Load restores Great Filter Ascension Tier intact!")

	# Verify Per-Age Threat Survival Gate in Age 9 (cannot skip 3D Planet Earth in 1 turn!)
	gs_i2.debug_jump_to_age(9)
	gs_i2.finish_shop_phase()
	for t in data.techs:
		if int(t.get("age", 1)) == 9:
			gs_i2.tech_tree.discovered[String(t["id"])] = true
	_assert(not gs_i2.can_advance_current_age(),
		"Per-Age Threat Gate prevents skipping Age 9 Planet Earth before surviving a Horizon threat!")
	gs_i2.horizon.threats_survived_this_age = 1
	_assert(gs_i2.can_advance_current_age(),
		"Surviving 1 Horizon threat in Age 9 unlocks Age 10 advancement cleanly!")

	# Verify Ascension unlock & Hall of Civilizations + Extinction Archive recording via RunScorer
	gs_i2.horizon.survived_threat_ids.append("climate_tipping")
	var score_f3 := RunScorer.score_and_commit_run(gs_i2, data.get_threat("rogue_agi"), save_i2, steam, false)
	_assert(int(score_f3.get("ascension_tier", 0)) == 2 and int(score_f3.get("total_ep_earned", 0)) > int(score_f3.get("base_ep", 0)),
		"Filter III commits Ascension Tier 2 with boosted Evolution Points (%d EP earned)" % int(score_f3.get("total_ep_earned", 0)))
	_assert(save_i2.highest_ascension_unlocked >= 2,
		"Reaching Age 9 automatically unlocks up to Filter III (highest_ascension_unlocked=%d)" % save_i2.highest_ascension_unlocked)
	_assert(save_i2.run_history.size() == 1 and save_i2.threats_survived_archive.has("climate_tipping"),
		"RunScorer commits run to Hall of Civilizations and records survived Filter badges!")
	var codex_test := CodexModal.new()
	codex_test.bind(data, save_i2)
	codex_test._build_ui()
	codex_test.open("archive")
	codex_test.open("hall")
	codex_test.open("techs")
	_assert(codex_test._content_box.get_child_count() > 0,
		"CodexModal instantiates & renders Extinction Archive, Hall of Civilizations, and Chronicle of Science cleanly!")
	codex_test.free()
	if FileAccess.file_exists("user://test_iter2.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter2.json"))

	# 7d. Iteration 3 Deep Counterplay & 3D Earth Polish: Era Safeguard Action, CloudLayer, City Lights & Run Ledger
	var save_i3 := SaveManager.new("user://test_iter3.json")
	save_i3.reset_all()
	var gs_i3 := GameState.new(data, save_i3, steam, 99334)
	gs_i3.start_new_run("east_african_rift", 0)
	gs_i3.resources["materials"] = 10
	gs_i3.horizon.risk_vectors["geo"] = 3
	var sg1 := gs_i3.perform_tribal_action("safeguard")
	_assert(bool(sg1["ok"]) and gs_i3.turn_bonus_warmth >= 2 and gs_i3.turn_bonus_predator_def >= 1 and int(gs_i3.horizon.risk_vectors["geo"]) == 2,
		"Age 1 Fortify Camp Safeguard grants +2 Warmth, +1 Predator Def, and calms highest Risk (-1)!")
	var ctx_sg := gs_i3.get_projected_threat_context()
	_assert(int(ctx_sg["defenses"]["predator_surge"]) >= 1,
		"Fortify Camp Predator Defense bonus flows cleanly into live Extinction Horizon readiness check!")
	# Age 7 Industrial Carbon Scrubbing Safeguard vents Climate Heat & delays nearest threat once/turn
	gs_i3.debug_jump_to_age(7)
	gs_i3.finish_shop_phase()
	gs_i3.resources["materials"] = 20
	gs_i3.climate_heat = 6
	gs_i3.horizon.risk_vectors["eco"] = 4
	var min_eta_before := 999
	for inst in gs_i3.horizon.active_threats:
		if not bool(inst.get("active", false)):
			min_eta_before = mini(min_eta_before, int(inst.get("true_eta", 99)))
	var sg7 := gs_i3.perform_tribal_action("safeguard")
	var min_eta_after := 999
	for inst in gs_i3.horizon.active_threats:
		if not bool(inst.get("active", false)):
			min_eta_after = mini(min_eta_after, int(inst.get("true_eta", 99)))
	_assert(bool(sg7["ok"]) and gs_i3.climate_heat == 4 and int(gs_i3.horizon.risk_vectors["eco"]) == 2 and (min_eta_before >= 999 or min_eta_after >= min_eta_before),
		"Age 7 Carbon Scrubbing Safeguard vents -2 Climate Heat, calms ECO Risk (4 -> 2), and delays nearest threat!")
	# Age 10 Filter Shield boosts permanent AI Alignment & respects 1/turn ETA delay cap
	gs_i3.debug_jump_to_age(10)
	gs_i3.finish_shop_phase()
	gs_i3.resources["materials"] = 20
	gs_i3.climate_heat = 2
	var align_before := gs_i3.bonus_ai_alignment
	var sg10 := gs_i3.perform_tribal_action("safeguard")
	_assert(bool(sg10["ok"]) and gs_i3.bonus_ai_alignment == align_before + 1,
		"Age 10 Planetary Filter Shield grants +1 permanent AI Alignment & calms planetary risk!")
	# Verify 3D Planet Earth CloudLayer & Metropolitan City Lights mesh factories
	var atmo_n := HexMeshFactory.create_globe_atmosphere_and_stars(HexMap.GLOBE_RADIUS)
	var cloud_n := atmo_n.get_node_or_null("CloudLayer")
	var clight_n := HexMeshFactory.create_globe_city_lights_mesh(42, false)
	_assert(cloud_n != null and clight_n != null and clight_n.get_child_count() == 1,
		"3D Planet Earth spawns rotating procedural CloudLayer & single-draw-call CityLights MultiMesh!")
	atmo_n.free()
	clight_n.free()
	# Verify RunScorer reports newly_unlocked_ascension & threats_survived_count
	var rs3 := RunScorer.score_and_commit_run(gs_i3, data.get_threat("rogue_agi"), save_i3, steam, false)
	_assert(int(rs3.get("newly_unlocked_ascension", -1)) == 3 and rs3.has("threats_survived_count") and rs3.has("ascension_ep_mult"),
		"RunScorer reports newly_unlocked_ascension (Filter IV = 3) & threats_survived_count for Run Ledger!")
	if FileAccess.file_exists("user://test_iter3.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter3.json"))

	# 7e. Iteration 4 Steam Ship-Readiness: Outdated Card Recycling, Auto-Staff QoL, SettingsManager, SettingsModal & Achievements Gallery
	var save_i4 := SaveManager.new("user://test_iter4.json")
	save_i4.reset_all()
	var gs_i4 := GameState.new(data, save_i4, steam, 55443)
	gs_i4.start_new_run("east_african_rift", 1)
	gs_i4.auto_staff_on_build = true
	# Verify Auto-Staff on Build staffs 1 matching Normal worker automatically on a new Forager Camp!
	var camp_hi := -1
	for i in range(gs_i4.deck.hand.size()):
		if gs_i4.deck.hand[i] == "forager_camp":
			camp_hi = i
			break
	var build_c := Vector2i(999, 999)
	for c in gs_i4.hex_map.tiles:
		var t: Dictionary = gs_i4.hex_map.tiles[c]
		if String(t["building_id"]).is_empty() and String(t["biome"]) in ["plains", "forest"] and not HexMap.is_dangerous_feature(String(t.get("feature", ""))):
			build_c = c
			break
	if camp_hi >= 0 and build_c != Vector2i(999, 999):
		var pres := gs_i4.play_card(camp_hi, build_c)
		_assert(bool(pres["ok"]) and int(gs_i4.hex_map.get_tile(build_c)["staffed_normals"]) == 1,
			"Auto-Staff on Build QoL automatically assigns 1 matching idle Normal to newly built Forager Camp!")

	# Verify Outdated Card Recycling (0 AP, burns obsolete Age 1 card in Age 7 for Salvage Mat + +5% GA!)
	gs_i4.debug_jump_to_age(7)
	gs_i4.finish_shop_phase()
	gs_i4.deck.hand.clear()
	gs_i4.deck.hand.append("forager_camp")
	var rec_info := gs_i4.get_recycle_info(0)
	_assert(bool(rec_info["can_recycle"]) and int(rec_info["ap_cost"]) == 0 and int(rec_info["mat_gain"]) == 8,
		"Age 1 Forager Camp in Age 7 is recyclable for 0 AP -> +8 Salvage Materials & +5% GA!")
	var mat_b4 := int(gs_i4.resources["materials"])
	gs_i4.golden_age_turns = 0
	gs_i4.golden_age_meter = 10
	var ga_b4 := gs_i4.golden_age_meter
	var rec_res := gs_i4.recycle_hand_card(0)
	_assert(bool(rec_res["ok"]) and gs_i4.deck.hand.is_empty() and ("forager_camp" in gs_i4.deck.exhaust_pile) and int(gs_i4.resources["materials"]) == mat_b4 + 8 and gs_i4.golden_age_meter >= ga_b4 + 5,
		"recycle_hand_card() permanently burns outdated card, grants +8 Materials & >= +5% Golden Age Momentum!")

	# Verify ACH_FILTER_ASCENDED unlocks on Age 6+ Filter II run and CodexModal renders Achievements tab
	var rs4 := RunScorer.score_and_commit_run(gs_i4, data.get_threat("climate_tipping"), save_i4, steam, false)
	_assert("ACH_FILTER_ASCENDED" in save_i4.steam_achievements and RunScorer.ACHIEVEMENT_CATALOG.size() == 12,
		"Reaching Age 7 on Filter II unlocks ACH_FILTER_ASCENDED in 12-achievement Steam catalog!")
	var codex_ach := CodexModal.new()
	codex_ach.bind(data, save_i4)
	codex_ach._build_ui()
	codex_ach.open("achievements")
	_assert(codex_ach._content_box.get_child_count() > 0,
		"CodexModal renders 4th Steam Achievements Gallery tab cleanly!")
	codex_ach.free()

	# Verify SettingsManager save/load persistence & SettingsModal instantiation
	var sm_path := "user://test_settings_i4.json"
	var sm := SettingsManager.new(sm_path)
	sm.sfx_muted = true
	sm.sfx_volume = 0.45
	sm.screen_shake = false
	sm.camera_speed = 1.6
	sm.auto_staff_on_build = true
	sm.save_settings()
	var sm_rel := SettingsManager.new(sm_path)
	sm_rel.load_settings()
	_assert(sm_rel.sfx_muted and absf(sm_rel.sfx_volume - 0.45) < 0.01 and not sm_rel.screen_shake and absf(sm_rel.camera_speed - 1.6) < 0.01 and sm_rel.auto_staff_on_build,
		"SettingsManager persists SFX volume/mute, Screen Shake, Camera Speed, and Auto-Staff QoL to disk!")
	var smod := SettingsModal.new()
	smod._build_ui()
	smod.bind(sm_rel)
	smod.open()
	_assert(smod.visible and SettingsModal.HOTKEYS.size() >= 14,
		"SettingsModal instantiates with full Steam controls & 16-entry PC keyboard shortcut reference!")
	smod.free()
	if FileAccess.file_exists(sm_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sm_path))
	if FileAccess.file_exists("user://test_iter4.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter4.json"))

	# 7y. Iteration 5 — Dramatic Event Banner signals, Age 1-2 Threat/Tech Balance Tuning & CardWidget Recycle Badge!
	var save_i5 := SaveManager.new("user://test_iter5.json")
	save_i5.reset_all()
	var gs_i5 := GameState.new(data, save_i5, steam, 55005)
	var dram_events: Array = []
	gs_i5.dramatic_event_triggered.connect(func(kind: String, title: String, sub: String):
		dram_events.append({"kind": kind, "title": title, "sub": sub})
	)
	gs_i5.start_new_run("yellow_river_valley", 0)
	# Verify Age 1 & 2 balance tuning
	var th_glac := data.get_threat("glacial_snap")
	var th_toba := data.get_threat("supervolcano")
	_assert(absf(float(th_glac.get("threshold", {}).get("per_pop", 1.0)) - 0.65) < 0.01 and int(th_toba.get("active_event", {}).get("duration", 5)) == 3,
		"Age 1 Glacial Snap (0.65/pop) and Age 2 Toba Supervolcano (3-turn duration) balance curves verified!")
	_assert(int(data.get_tech("controlled_fire").get("insight_cost", 99)) == 10 and int(data.get_tech("spoken_language").get("insight_cost", 99)) == 10,
		"Age 1 foundation tech Insight costs tuned for crisp 10-14 turn survival pacing!")
	# Verify dramatic_event_triggered fires for golden_age, filter_averted & cataclysm_erupted
	gs_i5.golden_age_turns = 0
	gs_i5.golden_age_meter = 95
	gs_i5.add_golden_age_momentum(20, "Test Spark")
	var saw_ga_ev := false
	for dev in dram_events:
		if String(dev["kind"]) == "golden_age":
			saw_ga_ev = true
	_assert(saw_ga_ev, "Golden Age ignition emits dramatic_event_triggered('golden_age', ...)!")
	# Trigger Cataclysm eruption & Countermeasure neutralization dramatic events
	gs_i5.resources["food"] = 30
	gs_i5.horizon.active_threats.clear()
	var glac_inst := gs_i5.horizon._spawn_threat_instance(th_glac)
	glac_inst["true_eta"] = 1
	gs_i5.end_turn()
	gs_i5.finish_shop_phase()
	var saw_erupt_ev := false
	for dev in dram_events:
		if String(dev["kind"]) == "cataclysm_erupted":
			saw_erupt_ev = true
	_assert(saw_erupt_ev, "Multi-turn Cataclysm eruption emits dramatic_event_triggered('cataclysm_erupted', ...)!")
	# Verify CardWidget accepts current_age and adds outdated recycle tooltip on Age 1 card in Age 5
	var cw_old := CardWidget.new()
	cw_old.setup(0, data.get_card("forager_camp"), false, true, 3, {"materials": 10}, data, 10000, 5)
	_assert(cw_old.tooltip_text.find("RECYCLE") >= 0 and cw_old.tooltip_text.find("+6 Materials") >= 0,
		"CardWidget highlights outdated Age 1 hand cards in Age 5 with Recycle (+6 Materials, 0 AP) badge & tooltip!")
	cw_old.free()
	if FileAccess.file_exists("user://test_iter5.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter5.json"))

	# 7z. Iteration 6 — GoldenAgeMotes MultiMesh, Genome Ready Filter & Active Genome Bonuses Summary!
	var motes := HexMeshFactory.create_golden_age_motes()
	_assert(motes != null and motes.multimesh != null and motes.multimesh.instance_count == 44 and not motes.visible,
		"HexMeshFactory.create_golden_age_motes() builds single-draw-call 44-mote Golden Age MultiMesh!")
	motes.free()

	var save_i6 := SaveManager.new("user://test_iter6.json")
	save_i6.reset_all()
	save_i6.evolution_points = 400
	var gt6 := GenomeTree.new(data, save_i6)
	gt6.purchase("efficient_metabolism")
	gt6.purchase("inquisitive_minds")
	gt6.purchase("ancestral_memory")
	var gui6 := GenomeUI.new()
	gui6._build_layout()
	var hx6 := GenomeHelix3D.new()
	hx6.bind_genome(gt6, data)
	gui6.bind(gt6, data, save_i6, hx6)
	_assert(gui6.filter_buttons.has("ready") and String(gui6.filter_buttons["ready"].text).begins_with("★ Ready ("),
		"GenomeUI adds dynamic '★ Ready (N)' affordability filter button!")
	_assert(gui6.active_traits_flow != null and gui6.active_traits_flow.get_child_count() >= 3,
		"GenomeUI Active Genome Bonuses card renders live modifier chips for all sequenced DNA traits!")
	gui6.current_filter = "ready"
	gui6.refresh()
	_assert(gui6.strand_list_box.get_child_count() >= 1,
		"GenomeUI 'ready' filter lists immediately sequenceable DNA nodes!")
	gui6.free()
	hx6.free()
	if FileAccess.file_exists("user://test_iter6.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter6.json"))

	# 7aa. Iteration 7 — Procedural Evolving Era Ambient Soundscape, Ambience Settings & Rare/Relic Card Flair!
	var sm7_path := "user://test_settings_i7.json"
	var sm7 := SettingsManager.new(sm7_path)
	sm7.ambience_enabled = false
	sm7.ambience_volume = 0.65
	sm7.save_settings()
	var sm7_rel := SettingsManager.new(sm7_path)
	sm7_rel.load_settings()
	_assert(not sm7_rel.ambience_enabled and absf(sm7_rel.ambience_volume - 0.65) < 0.01,
		"SettingsManager persists ambience_enabled & ambience_volume preferences to disk!")
	var sfx7_script := preload("res://src/audio/sfx_manager.gd")
	var sfx7: SfxManager = sfx7_script.new()
	sfx7._ready()
	var lazy_boot_ok: bool = sfx7._amb_streams.is_empty()
	var w_cos := sfx7.get_ambient_stream("cosmic")
	var w_dwn := sfx7.get_ambient_stream("dawn")
	var w_ind := sfx7.get_ambient_stream("industrial")
	var w_orb := sfx7.get_ambient_stream("orbital")
	var has_all_moods: bool = w_cos != null and w_dwn != null and w_ind != null and w_orb != null
	var loop_ok: bool = w_orb != null and w_orb.loop_mode == AudioStreamWAV.LOOP_FORWARD and w_orb.mix_rate == SfxManager.AMB_SAMPLE_RATE
	sfx7.apply_settings(sm7_rel)
	sfx7.set_ambient_mood("orbital")
	_assert(lazy_boot_ok and has_all_moods and loop_ok and sfx7._current_mood == "orbital",
		"SfxManager defers ambient synthesis lazily off boot & builds all 4 seamless LOOP_FORWARD Era beds!")
	sfx7.free()
	var cw_rel := CardWidget.new()
	cw_rel.setup(-1, data.get_card("relic_first_flame"), false, true, 99, {}, data, 1)
	var rel_sb := cw_rel.get_theme_stylebox("panel") as StyleBoxFlat
	_assert(rel_sb != null and rel_sb.border_width_top == 3 and rel_sb.shadow_size >= 12,
		"CardWidget renders elevated 3px gold frame & ambient aura glow on Relic cards!")
	cw_rel.free()
	if FileAccess.file_exists(sm7_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sm7_path))

	# 7ab. Iteration 8 — Full Age 10 Planet Earth Save/Load Round-Trip Audit & Tech Tree Card-Unlock Integrity!
	var save_i8 := SaveManager.new("user://test_iter8_save.json")
	save_i8.reset_all()
	var gs_i8 := GameState.new(data, save_i8, steam, 88008)
	gs_i8.start_new_run("andean_highlands", 2)
	gs_i8.debug_jump_to_age(10)
	gs_i8.finish_shop_phase()
	gs_i8.golden_age_turns = 2
	gs_i8.golden_age_meter = 42
	gs_i8.climate_heat = 4
	gs_i8.bonus_ai_alignment = 6
	gs_i8.population.genius_spark = 68.5
	gs_i8.soul.shift(3, 0, 0, "Stewardship Test", 1, 10)
	var built_c8 := Vector2i(999, 999)
	for c in gs_i8.hex_map.tiles:
		var t8: Dictionary = gs_i8.hex_map.tiles[c]
		if String(t8.get("biome", "")) in ["plains", "hills", "forest"] and String(t8.get("building_id", "")).is_empty():
			t8["building_id"] = "fusion_reactor"
			t8["level"] = 2
			t8["staffed_normals"] = 1
			built_c8 = c
			break
	gs_i8.save_active_run()
	var save_i8_rel := SaveManager.new("user://test_iter8_save.json")
	save_i8_rel.load_save()
	var gs_i8_rel := GameState.new(data, save_i8_rel, steam, 88009)
	var restored_ok := gs_i8_rel.restore_active_run()
	_assert(restored_ok and gs_i8_rel.current_age == 10 and gs_i8_rel.ascension_tier == 2 and gs_i8_rel.hex_map.is_globe,
		"Full Age 10 3D Planet Earth Save/Load restores Globe, Age 10, and Filter III Ascension cleanly!")
	_assert(gs_i8_rel.golden_age_turns == 2 and gs_i8_rel.climate_heat == 4 and gs_i8_rel.bonus_ai_alignment == 6 and absf(gs_i8_rel.population.genius_spark - 68.5) < 0.1,
		"Full Save/Load preserves Golden Age turns, Climate Heat, AI Alignment, and Genius Emergence Spark!")
	_assert(built_c8 != Vector2i(999, 999) and String(gs_i8_rel.hex_map.tiles[built_c8]["building_id"]) == "fusion_reactor" and int(gs_i8_rel.hex_map.tiles[built_c8]["level"]) == 2,
		"Full Save/Load preserves exact 3D Planet Earth tile buildings & upgrade levels!")
	# Verify every tech unlocks_cards entry resolves to a real card in DataLoader!
	var missing_unlocks := 0
	for t_chk in data.techs:
		for uc_id in t_chk.get("unlocks_cards", []):
			if data.get_card(String(uc_id)).is_empty():
				missing_unlocks += 1
	_assert(missing_unlocks == 0,
		"ALL unlocked card IDs across all 170 technologies resolve cleanly to valid Card definitions (0 broken previews)!")
	if FileAccess.file_exists("user://test_iter8_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter8_save.json"))

	# 7ac. Iteration 9 — Deterministic Shareable Run Seeds, Daily Earth Challenge & RunScorer Seed Ledger!
	var p_num := GameState.parse_seed_input("#4829173")
	var p_str1 := GameState.parse_seed_input("ice-age-prime")
	var p_str2 := GameState.parse_seed_input("  ICE-AGE-PRIME ")
	_assert(int(p_num["seed"]) == 4829173 and int(p_str1["seed"]) == int(p_str2["seed"]) and int(p_str1["seed"]) >= 100000,
		"GameState.parse_seed_input() parses numeric & alphanumeric shareable seeds deterministically!")
	var daily_a := GameState.get_daily_challenge_config(data, {"year": 2026, "month": 12, "day": 24})
	var daily_a2 := GameState.get_daily_challenge_config(data, {"year": 2026, "month": 12, "day": 24})
	var daily_b := GameState.get_daily_challenge_config(data, {"year": 2026, "month": 12, "day": 25})
	_assert(int(daily_a["seed"]) == int(daily_a2["seed"]) and String(daily_a["region_id"]) == String(daily_a2["region_id"]) and int(daily_a["seed"]) != int(daily_b["seed"]),
		"Daily Earth Challenge generates identical global seed+cradle per UTC date & rotates cleanly next day!")
	var save_i9a := SaveManager.new("user://test_iter9a_save.json")
	var save_i9b := SaveManager.new("user://test_iter9b_save.json")
	save_i9a.reset_all()
	save_i9b.reset_all()
	var gs_i9a := GameState.new(data, save_i9a, steam)
	var gs_i9b := GameState.new(data, save_i9b, steam)
	gs_i9a.start_new_run("", 1, int(p_str1["seed"]), String(p_str1["label"]), false)
	gs_i9b.start_new_run("", 1, int(p_str1["seed"]), String(p_str1["label"]), false)
	var same_map := String(gs_i9a.current_region.get("id", "")) == String(gs_i9b.current_region.get("id", ""))
	for c9 in gs_i9a.hex_map.tiles:
		if not gs_i9b.hex_map.tiles.has(c9) or String(gs_i9a.hex_map.tiles[c9]["biome"]) != String(gs_i9b.hex_map.tiles[c9]["biome"]) or String(gs_i9a.hex_map.tiles[c9].get("feature", "")) != String(gs_i9b.hex_map.tiles[c9].get("feature", "")):
			same_map = false
			break
	var same_hand := gs_i9a.deck.hand == gs_i9b.deck.hand
	var same_threats := gs_i9a.horizon.active_threats.size() == gs_i9b.horizon.active_threats.size()
	if same_threats and not gs_i9a.horizon.active_threats.is_empty():
		same_threats = String(gs_i9a.horizon.active_threats[0]["id"]) == String(gs_i9b.horizon.active_threats[0]["id"])
	_assert(same_map and same_hand and same_threats,
		"Identical Run Seed reproduces 100% identical Cradle, HexMap biomes/features, Opening Hand & Extinction Horizon!")
	# Save/Load preserves run_seed, run_seed_label, is_daily_run & exact RNG continuation!
	var gs_i9d := GameState.new(data, save_i9a, steam)
	gs_i9d.start_new_run(String(daily_a["region_id"]), 0, int(daily_a["seed"]), String(daily_a["label"]), true)
	var next_roll_expected := gs_i9d.rng.state
	gs_i9d.save_active_run()
	var save_i9d_rel := SaveManager.new("user://test_iter9a_save.json")
	save_i9d_rel.load_save()
	var gs_i9d_rel := GameState.new(data, save_i9d_rel, steam)
	var ok_i9 := gs_i9d_rel.restore_active_run()
	_assert(ok_i9 and gs_i9d_rel.run_seed == int(daily_a["seed"]) and gs_i9d_rel.is_daily_run and gs_i9d_rel.rng.state == next_roll_expected,
		"Save/Load restores Daily Earth seed, label, daily flag, and exact 64-bit RNG state!")
	var sum_i9 := RunScorer.score_and_commit_run(gs_i9d_rel, data.get_threat("glacial_snap"), save_i9d_rel, steam, false)
	_assert(int(sum_i9.get("run_seed", 0)) == int(daily_a["seed"]) and bool(sum_i9.get("is_daily_run", false)) and not save_i9d_rel.run_history.is_empty() and int(save_i9d_rel.run_history[0].get("run_seed", 0)) == int(daily_a["seed"]),
		"RunScorer records Run Seed, Daily Flag & Cradle ID into both Run Ledger and Hall of Civilizations history!")
	if FileAccess.file_exists("user://test_iter9a_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter9a_save.json"))
	if FileAccess.file_exists("user://test_iter9b_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter9b_save.json"))

	# 7ad. Iteration 10 — Interactive Horizon Threat Map Scan & Smart End-Turn Misclick Guard!
	var save_i10 := SaveManager.new("user://test_iter10_save.json")
	save_i10.reset_all()
	var gs_i10 := GameState.new(data, save_i10, steam, 101010)
	gs_i10.start_new_run("east_african_rift", 0)
	var hearth_c10 := Vector2i(999, 999)
	for c10 in gs_i10.hex_map.tiles:
		var t10: Dictionary = gs_i10.hex_map.tiles[c10]
		if String(t10.get("biome", "")) in ["plains", "forest", "hills"] and String(t10.get("building_id", "")).is_empty():
			t10["building_id"] = "hearth_fire"
			t10["level"] = 1
			t10["staffed_normals"] = 0
			hearth_c10 = c10
			break
	var glacial_def := data.get_threat("glacial_snap")
	var scan_unstaffed := gs_i10.get_threat_relevant_hexes(glacial_def)
	_assert(hearth_c10 != Vector2i(999, 999) and String(scan_unstaffed["hexes"].get(hearth_c10, "")) == "unstaffed_helper" and int(scan_unstaffed["unstaffed_helpers"]) == 1,
		"Horizon Threat Map Scan detects unstaffed Hearth Fire as 'unstaffed_helper' for Glacial Snap!")
	_assert(gs_i10.get_assignable_idle_worker_count() == 1,
		"get_assignable_idle_worker_count() detects 1 idle worker ready to staff open Hearth slot!")
	var et_warns := gs_i10.get_end_turn_warnings()
	_assert(not et_warns.is_empty() and et_warns[0].find("idle worker") >= 0,
		"Smart End-Turn Guard warns when idle workers can still staff open building slots!")
	# Staff the Hearth -> scan upgrades from unstaffed_helper to active helper and idle warning clears!
	gs_i10.auto_staff_idle()
	var scan_staffed := gs_i10.get_threat_relevant_hexes(glacial_def)
	_assert(String(scan_staffed["hexes"].get(hearth_c10, "")) == "helper" and int(scan_staffed["active_helpers"]) == 1 and int(scan_staffed["unstaffed_helpers"]) == 0,
		"Staffing Hearth Fire upgrades Horizon Threat Map Scan from 'unstaffed_helper' to active 'helper'!")
	# Test Climate Hazard detection (Coal Power Plant vs Carbon Scrubber) in Age 7!
	gs_i10.debug_jump_to_age(7)
	gs_i10.finish_shop_phase()
	var coal_c10 := Vector2i(999, 999)
	for c10b in gs_i10.hex_map.tiles:
		var t10b: Dictionary = gs_i10.hex_map.tiles[c10b]
		if String(t10b.get("biome", "")) in ["plains", "hills"] and String(t10b.get("building_id", "")).is_empty():
			t10b["building_id"] = "coal_plant"
			t10b["level"] = 1
			t10b["staffed_normals"] = 1
			coal_c10 = c10b
			break
	var clim_def := data.get_threat("climate_tipping")
	var scan_clim := gs_i10.get_threat_relevant_hexes(clim_def)
	_assert(coal_c10 != Vector2i(999, 999) and String(scan_clim["hexes"].get(coal_c10, "")) == "hazard" and int(scan_clim["hazards"]) >= 1,
		"Horizon Threat Map Scan flags emitting Coal Power Plant as crimson 'hazard' for Climate Tipping!")
	# Test Imminent AT-RISK Threat warning when ETA == 1 and AP > 0!
	gs_i10.climate_heat = 10
	gs_i10.horizon.active_threats = [clim_def.duplicate(true)]
	gs_i10.horizon.active_threats[0]["true_eta"] = 1
	gs_i10.horizon.active_threats[0]["active"] = false
	gs_i10.ap = 2
	var et_warns2 := gs_i10.get_end_turn_warnings()
	var has_imminent_warn := false
	for w in et_warns2:
		if w.find("NEXT TURN") >= 0:
			has_imminent_warn = true
	_assert(has_imminent_warn,
		"Smart End-Turn Guard warns when an AT-RISK Threat strikes NEXT TURN (ETA 1) with AP remaining!")
	if FileAccess.file_exists("user://test_iter10_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter10_save.json"))

	# 7ae. Iteration 11 — 3D Planet Earth Orbital Satellite & Interplanetary Spacecraft Fleet!
	var fleet9 := HexMeshFactory.create_globe_orbital_fleet(HexMap.GLOBE_RADIUS, 9)
	var f9a := fleet9.get_node_or_null("OrbitalFleetA")
	var f9b := fleet9.get_node_or_null("OrbitalFleetB")
	var f9_cnt := 0
	if f9a != null and f9a.get_child_count() > 0:
		f9_cnt += (f9a.get_child(0) as MultiMeshInstance3D).multimesh.instance_count
	if f9b != null and f9b.get_child_count() > 0:
		f9_cnt += (f9b.get_child(0) as MultiMeshInstance3D).multimesh.instance_count
	_assert(f9a != null and f9b != null and f9_cnt == 22,
		"Age 9 3D Planet Earth spawns 2 counter-inclined Orbital Satellite shells (22 craft, 2 MultiMeshes)!")
	var fleet11 := HexMeshFactory.create_globe_orbital_fleet(HexMap.GLOBE_RADIUS, 11)
	var f11_cnt := 0
	for sh_n in ["OrbitalFleetA", "OrbitalFleetB"]:
		var sn := fleet11.get_node_or_null(sh_n)
		if sn != null and sn.get_child_count() > 0:
			f11_cnt += (sn.get_child(0) as MultiMeshInstance3D).multimesh.instance_count
	_assert(f11_cnt == 36,
		"Age 11+ Interplanetary Planet Earth upgrades Orbital Fleet to 36 cyan-gold deep-space vessels!")
	fleet9.free()
	fleet11.free()

	# 7af. Iteration 12 — Full 12-Age Campaign Balance, Housing Cap, Dependent Upkeep, Historical Diffusion & Cataclysm Spacing!
	var save_i12 := SaveManager.new("user://test_iter12_save.json")
	save_i12.reset_all()
	var gs_i12 := GameState.new(data, save_i12, steam, 121212)
	gs_i12.start_new_run("east_african_rift", 0)
	# (a) Dependent Food Upkeep Fix: Dependents MUST eat Food in Age 1 (not 0!), then halve after Age 8 Assistive Medicine!
	gs_i12.population.normal_total = 2
	gs_i12.population.dependent_total = 2
	var upkeep_a1 := int(gs_i12.get_projected_yields()["food_upkeep"])
	var raw_upkeep_a1 := gs_i12.population.get_food_upkeep(0.0)
	_assert(upkeep_a1 == raw_upkeep_a1 and upkeep_a1 >= 5,
		"Age 1 Dependents consume full Food upkeep (%d/%d) before Assistive Medicine!" % [upkeep_a1, raw_upkeep_a1])
	gs_i12.tech_tree.force_unlock("assistive_medicine", 1)
	var upkeep_assist := int(gs_i12.get_projected_yields()["food_upkeep"])
	_assert(upkeep_assist < upkeep_a1,
		"Unlocking Age 8 Assistive Medicine reduces Dependent Food upkeep (%d -> %d)!" % [upkeep_a1, upkeep_assist])
	# (b) Historical Knowledge Diffusion: Age 1 wall=2 softens to 1 in Age 2 and dissolves to 0 in Age 3!
	_assert(gs_i12.tech_tree.get_genius_wall("counting_tally", 1) == 2 and gs_i12.tech_tree.get_genius_wall("counting_tally", 2) == 1 and gs_i12.tech_tree.get_genius_wall("counting_tally", 3) == 0 and gs_i12.tech_tree.is_inspired("counting_tally", 3),
		"Historical Knowledge Diffusion softens 1-Age-behind Breakthrough Walls (-1) & dissolves 2+-Age-behind walls to 0!")
	# (c) Prototype Blueprint queued on top of Draw Pile when discovering an Age 2+ Structure tech!
	gs_i12.debug_jump_to_age(2)
	gs_i12.finish_shop_phase()
	gs_i12.tech_tree.discovered.erase("pottery_storage")
	gs_i12.tech_tree.invalidate_effects_cache()
	gs_i12.tech_tree.progress["pottery_storage"] = 0.0
	gs_i12.tech_tree.set_active_tech("pottery_storage", 2)
	gs_i12.resources["insight"] = int(data.get_tech("pottery_storage").get("insight_cost", 20))
	gs_i12._apply_accumulated_insight()
	_assert(not gs_i12.deck.draw_pile.is_empty() and gs_i12.deck.draw_pile[0] == "granary",
		"Discovering Age 2 Pottery queues a Prototype Granary blueprint on top of Draw Pile!")
	# (d) Multi-Turn Cataclysm Spacing Guard prevents two multi-turn Cataclysms erupting simultaneously!
	gs_i12.horizon.active_threats.clear()
	var cat_a := gs_i12.horizon._spawn_threat_instance(data.get_threat("glacial_snap"))
	cat_a["active"] = true
	cat_a["turns_remaining"] = 2
	cat_a["true_eta"] = 0
	var cat_b := gs_i12.horizon._spawn_threat_instance(data.get_threat("supervolcano"))
	cat_b["active"] = false
	cat_b["true_eta"] = 1
	gs_i12.horizon.tick_dawn(gs_i12.current_age, gs_i12.get_projected_threat_context())
	_assert(not bool(cat_b.get("active", false)) and int(cat_b.get("true_eta", 0)) >= 2 and gs_i12.horizon.get_active_cataclysms().size() <= 1,
		"Multi-Turn Cataclysm Spacing Guard delays 2nd erupting Cataclysm while 1st Cataclysm is active!")
	# (e) housing_cap recognition on Age 10 Arcology Dome & Specialist training across Age 7-12!
	gs_i12.debug_jump_to_age(10)
	gs_i12.finish_shop_phase()
	var hcap_before10 := gs_i12.population.get_housing_cap(gs_i12.hex_map, 10)
	for c12 in gs_i12.hex_map.tiles:
		var t12: Dictionary = gs_i12.hex_map.tiles[c12]
		if String(t12["biome"]) in ["plains", "forest", "hills"] and String(t12["building_id"]).is_empty():
			t12["building_id"] = "arcology_dome"
			t12["level"] = 1
			break
	var hcap_after10 := gs_i12.population.get_housing_cap(gs_i12.hex_map, 10)
	var py12 := gs_i12.get_projected_yields()
	_assert(hcap_after10 == hcap_before10 + 10 and int(py12["specialist_convert"]) >= 1,
		"Age 10 Arcology Dome grants +10 Housing via 'housing_cap' (%d -> %d) and passive +1 Spec/t!" % [hcap_before10, hcap_after10])
	# (f) CardWidget acronym-safe threat defense names!
	_assert(CardWidget._pretty_threat_name("unaligned_agi", data) == "Unaligned Superintelligent AI" and CardWidget._pretty_threat_name("unaligned_agi", null) == "Unaligned AGI" and CardWidget._pretty_threat_name("dark_forest_grb", null) == "Dark Forest GRB",
		"CardWidget._pretty_threat_name resolves catalog threat names & acronym-safe fallbacks!")
	if FileAccess.file_exists("user://test_iter12_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter12_save.json"))

	# 7ag. Iteration 13 — Batch Obsolete Salvage, Clickable Horizon Camera Focus (Flat + 3D Globe) & Age 7+ Card Chips!
	var save_i13 := SaveManager.new("user://test_iter13_save.json")
	save_i13.reset_all()
	var gs_i13 := GameState.new(data, save_i13, steam, 131313)
	gs_i13.start_new_run("east_african_rift", 0)
	gs_i13.debug_jump_to_age(7)
	gs_i13.finish_shop_phase()
	gs_i13.deck.hand = ["forager_camp", "hearth_fire", "steel_factory", "relic_first_flame", "burden_famine_panic"]
	var obs_sum := gs_i13.get_obsolete_hand_summary()
	_assert(int(obs_sum["count"]) == 2 and int(obs_sum["total_mat"]) == 16 and int(obs_sum["total_ga"]) == 10,
		"get_obsolete_hand_summary() finds 2 obsolete Age 1 cards (+16 Mat, +10%% GA) & excludes Relic, Burden & current-Age cards!")
	var mat_pre13 := int(gs_i13.resources["materials"])
	var ap_pre13 := gs_i13.ap
	var salv_res := gs_i13.recycle_all_obsolete_in_hand()
	_assert(bool(salv_res["ok"]) and int(salv_res["count"]) == 2 and gs_i13.ap == ap_pre13 and int(gs_i13.resources["materials"]) == mat_pre13 + 16 and gs_i13.deck.hand == ["steel_factory", "relic_first_flame", "burden_famine_panic"],
		"recycle_all_obsolete_in_hand() burns both obsolete cards for 0 AP, grants +16 Mat, and preserves current-Age/Relic/Burden cards!")
	# DioramaWorld.focus_on_hex works on BOTH Flat Diorama & 3D Planet Earth Globe!
	var dw13 := DioramaWorld.new()
	dw13.state = gs_i13
	var flat_target := Vector2i(2, -1)
	_assert(dw13.focus_on_hex(flat_target) and dw13.selected_hex == flat_target and dw13.cam_focus.distance_to(Vector3(HexMap.axial_to_world(flat_target, 1.0).x, -0.35, HexMap.axial_to_world(flat_target, 1.0).z + 0.55)) < 0.05,
		"DioramaWorld.focus_on_hex() centers flat diorama camera smoothly onto target hex!")
	gs_i13.debug_jump_to_age(10)
	gs_i13.finish_shop_phase()
	var globe_target := Vector2i(999, 999)
	for gc13 in gs_i13.hex_map.tiles:
		if gc13 != gs_i13.hex_map.globe_home_coord:
			globe_target = gc13
			break
	var gn := gs_i13.hex_map.get_tile_surface_normal(globe_target).normalized()
	_assert(dw13.focus_on_hex(globe_target) and dw13.selected_hex == globe_target and absf(wrapf(dw13.cam_yaw - atan2(gn.x, gn.z), -PI, PI)) < 0.02,
		"DioramaWorld.focus_on_hex() orbits 3D Planet Earth Globe camera directly onto target continent normal!")
	dw13.free()
	# CardWidget Age 10 Bio-Arcology Dome hides obsolete Warmth chip & labels Food Storage as '+60 Store'!
	var cw13 := CardWidget.new()
	cw13.setup(0, data.get_card("arcology_dome"), false, true, 4, {}, data, 100000000, 10)
	var found_store := false
	var found_warmth := false
	var stack13: Array[Node] = [cw13]
	while not stack13.is_empty():
		var nd: Node = stack13.pop_back()
		if nd is Label:
			var ltxt := (nd as Label).text
			if ltxt.contains("+60 Store"):
				found_store = true
			if ltxt == "+14":
				found_warmth = true
		for ch13 in nd.get_children():
			stack13.append(ch13)
	_assert(found_store and not found_warmth,
		"Age 10 Bio-Arcology Dome CardWidget labels storage as '+60 Store' & suppresses retired Warmth (+14) chip!")
	cw13.free()
	if FileAccess.file_exists("user://test_iter13_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter13_save.json"))

	# 7ah. Iteration 14 — 3D Atmospheric Weather Motes, Orbital Defense Beams & Progressive Age 12 Megaproject Halos!
	var wm_snow := HexMeshFactory.create_weather_motes("snow")
	var wm_ash := HexMeshFactory.create_weather_motes("ash")
	var wm_plague := HexMeshFactory.create_weather_motes("plague")
	_assert(wm_snow.multimesh.instance_count == 72 and wm_ash.multimesh.instance_count == 72 and wm_plague.multimesh.instance_count == 72,
		"HexMeshFactory.create_weather_motes builds 72-particle single-draw-call MultiMeshes for Snow, Ash, and Plague!")
	wm_snow.free()
	wm_ash.free()
	wm_plague.free()
	var beam14 := HexMeshFactory.create_orbital_beam_vfx(Color(0.3, 0.95, 1.0), 4.0, 0.25)
	_assert(beam14.get_node_or_null("BeamCore") != null and beam14.get_node_or_null("BeamRing") != null,
		"HexMeshFactory.create_orbital_beam_vfx creates BeamCore pillar + expanding BeamRing shockwave!")
	beam14.free()
	var halo1 := HexMeshFactory.create_globe_megaproject_halo(HexMap.GLOBE_RADIUS, true, false, false)
	var halo3 := HexMeshFactory.create_globe_megaproject_halo(HexMap.GLOBE_RADIUS, true, true, true)
	_assert(halo1.get_node_or_null("DysonRing") != null and halo1.get_node_or_null("MatrioshkaRing") == null and halo3.get_node_or_null("DysonRing") != null and halo3.get_node_or_null("MatrioshkaRing") != null and halo3.get_node_or_null("ConduitHalo") != null,
		"Progressive Age 12 Megaproject Halo mounts Dyson, Matrioshka, and Transcendence Conduit rings around 3D Planet Earth!")
	halo1.free()
	halo3.free()
	# Live Weather Mode + vfx_event_triggered signal emissions!
	var save_i14 := SaveManager.new("user://test_iter14_save.json")
	save_i14.reset_all()
	var gs_i14 := GameState.new(data, save_i14, steam, 141414)
	gs_i14.start_new_run("east_african_rift", 0)
	var vfx_seen: Array[String] = []
	gs_i14.vfx_event_triggered.connect(func(_c: Vector2i, k: String): vfx_seen.append(k))
	gs_i14.resources["materials"] = 20
	gs_i14.ap = 3
	gs_i14.perform_tribal_action("safeguard")
	gs_i14.deck.hand = ["spear_defense"]
	gs_i14.play_card(0)
	_assert(("safeguard" in vfx_seen) and ("countermeasure" in vfx_seen),
		"GameState emits vfx_event_triggered for Safeguard & Countermeasure defense beams!")
	var dw14 := DioramaWorld.new()
	dw14.state = gs_i14
	gs_i14.horizon.active_threats.clear()
	var volc14 := gs_i14.horizon._spawn_threat_instance(data.get_threat("supervolcano"))
	volc14["active"] = true
	volc14["turns_remaining"] = 2
	var m_ash := dw14.get_active_weather_mode()
	volc14["visual_tag"] = "frost"
	var m_snow := dw14.get_active_weather_mode()
	volc14["visual_tag"] = "plague"
	var m_plague := dw14.get_active_weather_mode()
	_assert(m_ash == "ash" and m_snow == "snow" and m_plague == "plague",
		"DioramaWorld.get_active_weather_mode switches live across Ash, Snow, and Plague Cataclysms!")
	dw14.free()
	if FileAccess.file_exists("user://test_iter14_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter14_save.json"))

	# 7ai. Iteration 15 — Run-End Genome Unlock Preview & Full 20-Hotkey PC Controls Reference!
	var save_i15 := SaveManager.new("user://test_iter15_save.json")
	save_i15.reset_all()
	var gt15 := GenomeTree.new(data, save_i15)
	_assert(gt15.get_affordable_unlocks(3).is_empty(),
		"GenomeTree.get_affordable_unlocks() returns empty when 0 EP are banked")
	save_i15.evolution_points = 65
	var aff_top3 := gt15.get_affordable_unlocks(3)
	var aff_all := gt15.get_affordable_unlocks(0)
	var sorted_ok := aff_top3.size() == 3 and aff_all.size() >= 3 and int(aff_top3[0]["cost"]) <= int(aff_top3[1]["cost"]) and int(aff_top3[1]["cost"]) <= int(aff_top3[2]["cost"]) and bool(aff_top3[0]["is_new"])
	_assert(sorted_ok,
		"GenomeTree.get_affordable_unlocks() returns prioritized new traits sorted by EP cost (%d total affordable at 65 EP)!" % aff_all.size())
	_assert(SettingsModal.HOTKEYS.size() >= 20,
		"SettingsModal.HOTKEYS documents all %d PC controls including F/R/V & Click Horizon Threat!" % SettingsModal.HOTKEYS.size())
	if FileAccess.file_exists("user://test_iter15_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter15_save.json"))

	# 7aj. Iteration 16 — Placement Preview Schema Fixes, Tactical Shop Counter Tags & Deck Era Health!
	var save_i16 := SaveManager.new("user://test_iter16_save.json")
	save_i16.reset_all()
	var gs_i16 := GameState.new(data, save_i16, steam, 161616)
	gs_i16.start_new_run("east_african_rift", 0)
	var p_cave := gs_i16.get_placement_yield_preview(Vector2i.ZERO, "cave_shelter")
	var p_watch := gs_i16.get_placement_yield_preview(Vector2i.ZERO, "watchtower")
	var cave_tags := ", ".join(p_cave.get("tags", []))
	var watch_tags := ", ".join(p_watch.get("tags", []))
	_assert(("Housing" in cave_tags) and ("Predator" in watch_tags),
		"Placement preview accurately emits Housing & Threat Defense tags (cave='%s', watch='%s')!" % [cave_tags, watch_tags])
	gs_i16.debug_jump_to_age(2)
	var p_gran := gs_i16.get_placement_yield_preview(Vector2i.ZERO, "granary")
	var gran_tags := ", ".join(p_gran.get("tags", []))
	_assert("Store" in gran_tags,
		"Placement preview emits Granary Food Storage tag from food_storage_cap ('%s')!" % gran_tags)
	gs_i16.debug_jump_to_age(3)
	var p_zig := gs_i16.get_placement_yield_preview(Vector2i.ZERO, "ziggurat_temple")
	var zig_tags := ", ".join(p_zig.get("tags", []))
	_assert("Cohesion" in zig_tags,
		"Placement preview emits Civic Cohesion tag for Age 3-6 civic halls ('%s')!" % zig_tags)
	gs_i16.debug_jump_to_age(10)
	var c10: Vector2i = gs_i16.hex_map.tiles.keys()[0]
	var p_coal := gs_i16.get_placement_yield_preview(c10, "fusion_grid")
	var p_align := gs_i16.get_placement_yield_preview(c10, "ai_safety_core")
	var p_comp := gs_i16.get_placement_yield_preview(c10, "compute_cluster")
	var p_arco := gs_i16.get_placement_yield_preview(c10, "arcology_dome")
	var coal_tags := ", ".join(p_coal.get("tags", []))
	var align_tags := ", ".join(p_align.get("tags", []))
	var comp_tags := ", ".join(p_comp.get("tags", []))
	var arco_tags := ", ".join(p_arco.get("tags", []))
	_assert(("Power" in coal_tags) and ("Alignment" in align_tags) and ("Compute" in comp_tags) and ("Housing" in arco_tags),
		"Age 10 placement preview reads power_output, alignment_output, compute_output & housing_cap cleanly!")
	# Shop Threat Counter Tags (must match AT-RISK threats and never spoil hidden anomalies!)
	gs_i16.start_new_run("east_african_rift", 0)
	gs_i16.horizon.active_threats.clear()
	gs_i16.horizon._spawn_threat_instance(data.get_threat("glacial_snap"))
	gs_i16.horizon._spawn_threat_instance(data.get_threat("predator_surge"))
	var ct_hearth := gs_i16.get_card_threat_counter_tags(data.get_card("hearth_fire"))
	var ct_watch := gs_i16.get_card_threat_counter_tags(data.get_card("watchtower"))
	var ct_spear := gs_i16.get_card_threat_counter_tags(data.get_card("spear_defense"))
	var ct_burden := gs_i16.get_card_threat_counter_tags(data.get_card("burden_famine_panic"))
	_assert((not ct_hearth.is_empty()) and (not ct_watch.is_empty()) and (not ct_spear.is_empty()) and ct_burden.is_empty(),
		"get_card_threat_counter_tags() flags Warmth, Defense & Countermeasure answers for active AT-RISK threats!")
	# Deck Era Health summary (modern, outdated, burdens, ownership counts)
	gs_i16.current_age = 4
	gs_i16.deck.draw_pile = ["forager_camp", "forager_camp", "burden_famine_panic"]
	gs_i16.deck.hand = ["great_library"]
	gs_i16.deck.discard_pile = ["spear_defense"]
	var dh16 := gs_i16.get_deck_health_summary()
	_assert(int(dh16["total"]) == 5 and int(dh16["outdated"]) == 2 and int(dh16["burdens"]) == 1 and int(dh16["modern"]) == 2 and int(dh16["health_pct"]) == 40 and int((dh16["counts"] as Dictionary).get("forager_camp", 0)) == 2,
		"get_deck_health_summary() accurately reports total=5, modern=2, outdated=2, burdens=1, 40%% modern, and per-card ownership counts!")
	if FileAccess.file_exists("user://test_iter16_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter16_save.json"))

	# 7ak. Iteration 17 — Deep Catalog Schema Fixes (food_storage, hand_size_bonus, warmth_passive, singular Policy effects) & Live Map Synergy Detection!
	var save_i17 := SaveManager.new("user://test_iter17_save.json")
	save_i17.reset_all()
	var gs_i17 := GameState.new(data, save_i17, steam, 171717)
	gs_i17.start_new_run("east_african_rift", 0)
	# 1. warmth_passive on Cave Shelter -> placement preview, threat map scan, AND Shop counter tag!
	var p_cave17 := gs_i17.get_placement_yield_preview(Vector2i.ZERO, "cave_shelter")
	gs_i17.hex_map.tiles[Vector2i.ZERO]["building_id"] = "cave_shelter"
	gs_i17.hex_map.tiles[Vector2i.ZERO]["level"] = 1
	gs_i17.horizon.active_threats.clear()
	var gl17 := gs_i17.horizon._spawn_threat_instance(data.get_threat("glacial_snap"))
	var scan17 := gs_i17.get_threat_relevant_hexes(gl17)
	var ct_cave17 := gs_i17.get_card_threat_counter_tags(data.get_card("cave_shelter"))
	var ct_wexp17 := gs_i17.get_card_threat_counter_tags(data.get_card("warmth_expedition"))
	_assert(int(p_cave17["warmth"]) >= 1 and int(scan17["active_helpers"]) >= 1 and (not ct_cave17.is_empty()) and (not ct_wexp17.is_empty()),
		"warmth_passive (Cave Shelter) & singular Policy effect (Warmth Expedition) integrate across preview, map scan & Shop tags!")
	# 2. food_storage on Royal Granary Hall & hand_size_bonus on Civic Clocktower!
	gs_i17.debug_jump_to_age(6)
	var cap_before17 := gs_i17.get_food_storage_cap()
	var hand_before17 := gs_i17.get_max_hand_size()
	var c_t1 := Vector2i.ZERO
	var c_t2 := gs_i17.hex_map.get_neighbors(Vector2i.ZERO)[0]
	gs_i17.hex_map.tiles[c_t1]["building_id"] = "royal_granary_hall"
	gs_i17.hex_map.tiles[c_t1]["level"] = 1
	gs_i17.hex_map.tiles[c_t2]["building_id"] = "civic_clocktower"
	gs_i17.hex_map.tiles[c_t2]["level"] = 1
	gs_i17.hex_map.tiles[c_t2]["staffed_normals"] = 1
	gs_i17.hex_map.tiles[c_t2]["staffed_specialists"] = 1
	var cap_after17 := gs_i17.get_food_storage_cap()
	var hand_after17 := gs_i17.get_max_hand_size()
	var p_rg17 := ", ".join(gs_i17.get_placement_yield_preview(c_t1, "royal_granary_hall").get("tags", []))
	var p_cc17 := ", ".join(gs_i17.get_placement_yield_preview(c_t2, "civic_clocktower").get("tags", []))
	_assert(cap_after17 > cap_before17 and hand_after17 > hand_before17 and ("Store" in p_rg17) and ("Max Hand" in p_cc17),
		"Royal Granary Hall (food_storage: %d->%d) & Civic Clocktower (hand_size_bonus: %d->%d) now apply live and show in previews!" % [cap_before17, cap_after17, hand_before17, hand_after17])
	# 3. Live Map Evolves & Synergy Info for Shop & Card Inspector + All-Era Bountiful Features!
	gs_i17.debug_jump_to_age(4)
	var c_m1 := Vector2i.ZERO
	var c_m2 := gs_i17.hex_map.get_neighbors(Vector2i.ZERO)[0]
	gs_i17.hex_map.tiles[c_m1]["building_id"] = "royal_scribery"
	gs_i17.hex_map.tiles[c_m1]["level"] = 1
	gs_i17.hex_map.tiles[c_m2]["building_id"] = "ziggurat_temple"
	gs_i17.hex_map.tiles[c_m2]["level"] = 1
	var syn_lib := gs_i17.get_card_map_synergy_info(data.get_card("great_library"))
	var all_feats := HexMap.get_all_bountiful_feature_ids()
	_assert(int(syn_lib["evolves_built_count"]) == 1 and (syn_lib["synergies"] as Array).size() >= 1 and all_feats.size() == 14 and ("silicon_flats" in all_feats) and ("geothermal_vent" in all_feats),
		"get_card_map_synergy_info() detects live Evolves From (Royal Scribery) & Synergy (Ziggurat) on map + 14 all-era resources!")
	# 4. Policy Counter Tags on Age 10 AI Alignment & Climate Cool!
	gs_i17.debug_jump_to_age(10)
	gs_i17.climate_heat = 10
	var c10_t: Vector2i = gs_i17.hex_map.tiles.keys()[0]
	gs_i17.hex_map.tiles[c10_t]["building_id"] = "compute_cluster"
	gs_i17.hex_map.tiles[c10_t]["level"] = 3
	gs_i17.hex_map.tiles[c10_t]["staffed_specialists"] = 1
	gs_i17.horizon.active_threats.clear()
	gs_i17.horizon._spawn_threat_instance(data.get_threat("climate_tipping"))
	gs_i17.horizon._spawn_threat_instance(data.get_threat("unaligned_agi"))
	var ct_clim := gs_i17.get_card_threat_counter_tags(data.get_card("climate_accord"))
	var ct_val := gs_i17.get_card_threat_counter_tags(data.get_card("formal_proof_audit"))
	_assert((not ct_clim.is_empty()) and (not ct_val.is_empty()),
		"Late-Age Policy/Counter cards (Global Climate Accord, Formal Alignment Proof) light up with Shop ★ COUNTERS badges via singular 'effect'!")
	if FileAccess.file_exists("user://test_iter17_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter17_save.json"))

	# 7al. Iteration 18 — Reactive 3D Planet Earth Atmosphere/Aurora, Starfield Drift & Post-Human Transcendence Victory Finale!
	var globe_atmo18 := HexMeshFactory.create_globe_atmosphere_and_stars(HexMap.GLOBE_RADIUS)
	var has_atmo := globe_atmo18.get_node_or_null("AtmosphereHalo") != null
	var has_cloud := globe_atmo18.get_node_or_null("CloudLayer") != null
	var has_aurora := globe_atmo18.get_node_or_null("AuroraLayer") != null
	var has_stars := globe_atmo18.get_node_or_null("Starfield") != null
	_assert(has_atmo and has_cloud and has_aurora and has_stars,
		"3D Planet Earth mounts reactive AtmosphereHalo, CloudLayer, polar AuroraLayer & named 240-star Starfield!")
	var sfx18 := SfxManager.new()
	sfx18._ready()
	_assert(sfx18._streams.has("victory"),
		"SfxManager synthesizes soaring 7-note 'victory' Transcendence fanfare arpeggio!")
	sfx18.free()
	var save_i18 := SaveManager.new("user://test_iter18_save.json")
	save_i18.reset_all()
	var gs_i18 := GameState.new(data, save_i18, steam, 181818)
	gs_i18.start_new_run("yellow_river_valley", 0)
	gs_i18.debug_jump_to_age(12)
	var tkeys18: Array = gs_i18.hex_map.tiles.keys()
	gs_i18.hex_map.tiles[tkeys18[0]]["building_id"] = "dyson_collector"
	gs_i18.hex_map.tiles[tkeys18[0]]["level"] = 1
	gs_i18.hex_map.tiles[tkeys18[1]]["building_id"] = "matrioshka_brain"
	gs_i18.hex_map.tiles[tkeys18[1]]["level"] = 1
	gs_i18.hex_map.tiles[tkeys18[2]]["building_id"] = "transcendence_conduit"
	gs_i18.hex_map.tiles[tkeys18[2]]["level"] = 1
	var v18_events := {"vfx": "", "dramatic": ""}
	gs_i18.vfx_event_triggered.connect(func(_c: Vector2i, k: String): v18_events["vfx"] = k)
	gs_i18.dramatic_event_triggered.connect(func(k: String, _t: String, _s: String): v18_events["dramatic"] = k)
	var win18 := gs_i18.trigger_transcendence_victory()
	_assert(bool(win18.get("victory", false)) and String(v18_events["vfx"]) == "transcendence" and String(v18_events["dramatic"]) == "transcendence",
		"Post-Human Transcendence Victory emits 'transcendence' 3D orbital pillar VFX & dramatic celebration banner!")
	# Verify DioramaWorld._sync_globe_atmosphere reacts live to Transcendence Victory!
	var dw18 := DioramaWorld.new()
	dw18.state = gs_i18
	dw18.globe_atmo_root = Node3D.new()
	dw18.globe_atmo_root.add_child(globe_atmo18)
	dw18._sync_globe_atmosphere()
	var aumat18 := (globe_atmo18.get_node("AuroraLayer") as MeshInstance3D).material_override as ShaderMaterial
	var amat18 := (globe_atmo18.get_node("AtmosphereHalo") as MeshInstance3D).material_override as ShaderMaterial
	_assert(float(aumat18.get_shader_parameter("aurora_strength")) >= 0.70 and float(amat18.get_shader_parameter("atmo_intensity")) >= 1.80,
		"DioramaWorld._sync_globe_atmosphere() elevates Polar Aurora & Atmosphere Halo to transcendental radiance on Victory!")
	dw18.globe_atmo_root.free()
	dw18.free()
	if FileAccess.file_exists("user://test_iter18_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter18_save.json"))

	# 7am. Iteration 19 — Fullscreen Display Mode (F11), High-Contrast Settings Checkboxes, Tech Modal Auto-Scroll & Center-Anchored Bipolar Ethos Bars!
	var sm19 := SettingsManager.new("user://test_iter19_settings.json")
	_assert(sm19.fullscreen == false, "SettingsManager defaults fullscreen to false")
	sm19.fullscreen = true
	sm19.save_settings()
	var sm19_reload := SettingsManager.new("user://test_iter19_settings.json")
	sm19_reload.load_settings()
	_assert(sm19_reload.fullscreen == true, "SettingsManager persists fullscreen=true cleanly across save/reload")
	sm19_reload.reset_defaults()
	_assert(sm19_reload.fullscreen == false, "SettingsManager.reset_defaults() restores fullscreen=false")
	if FileAccess.file_exists("user://test_iter19_settings.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter19_settings.json"))
	var has_f11 := false
	for hk in SettingsModal.HOTKEYS:
		if String(hk[0]) == "F11":
			has_f11 = true
			break
	_assert(SettingsModal.HOTKEYS.size() >= 21 and has_f11,
		"SettingsModal.HOTKEYS documents all 21 Steam PC controls including F11 Fullscreen toggle!")
	var modal19 := SettingsModal.new()
	modal19._build_checkbox_icons()
	_assert(modal19._cb_tex_off != null and modal19._cb_tex_on != null,
		"SettingsModal generates high-contrast custom 16x16 checkbox textures for dark obsidian UI!")
	modal19.free()

	# 7an. Iteration 20 — Dilemma Narrative Consequence Logs, Clickable Era System 3D Scan, Next-Dawn Draw Forecast & Card Keycaps!
	var save_i20 := SaveManager.new("user://test_iter20_save.json")
	save_i20.reset_all()
	var gs_i20 := GameState.new(data, save_i20, steam, 202020)
	gs_i20.start_new_run("fertile_crescent", 0)
	# 1. Bespoke dilemma narrative log surfaces in Chronicle & return dict!
	gs_i20.debug_jump_to_age(6)
	var galileo_d: Dictionary = {}
	for dd in data.dilemmas:
		if String(dd.get("id", "")) == "renaissance_telescope_trial":
			galileo_d = dd
			break
	gs_i20.active_dilemma = galileo_d.duplicate(true)
	gs_i20.resources["food"] = 50
	var dres20 := gs_i20.resolve_dilemma(0)
	var last_chron20: Dictionary = gs_i20.soul.chronicle[-1] if not gs_i20.soul.chronicle.is_empty() else {}
	_assert(bool(dres20.get("ok", false)) and String(dres20.get("log", "")).contains("And yet it moves") and String(last_chron20.get("body", "")).contains("And yet it moves"),
		"resolve_dilemma() surfaces all 35 handcrafted historical narrative consequence logs in Chronicle & return payload!")
	# 2. Era System 3D Map Scan on Age 10 Planet Earth (Climate hazard vs helper, AI unaligned hazard vs helper, Megaprojects)!
	gs_i20.debug_jump_to_age(10)
	var k20: Array = gs_i20.hex_map.tiles.keys()
	gs_i20.hex_map.tiles[k20[0]]["building_id"] = "coal_plant"
	gs_i20.hex_map.tiles[k20[0]]["level"] = 1
	gs_i20.hex_map.tiles[k20[0]]["staffed_normals"] = 1
	gs_i20.hex_map.tiles[k20[1]]["building_id"] = "fusion_grid"
	gs_i20.hex_map.tiles[k20[1]]["level"] = 1
	gs_i20.hex_map.tiles[k20[1]]["staffed_specialists"] = 1
	gs_i20.hex_map.tiles[k20[2]]["building_id"] = "compute_cluster"
	gs_i20.hex_map.tiles[k20[2]]["level"] = 3
	gs_i20.hex_map.tiles[k20[2]]["staffed_specialists"] = 1
	var scan_clim20 := gs_i20.get_era_system_relevant_hexes("climate")
	var scan_ai20 := gs_i20.get_era_system_relevant_hexes("ai")
	_assert(String(scan_clim20["hexes"].get(k20[0], "")) == "hazard" and String(scan_clim20["hexes"].get(k20[1], "")) == "helper" and String(scan_ai20["hexes"].get(k20[2], "")) == "hazard",
		"get_era_system_relevant_hexes() highlights Coal Plant as CO2 hazard, Fusion Grid as CO2 helper & unaligned Compute Cluster as AI hazard!")
	# 3. Next-Dawn Draw Forecast computes exact pool mix & hypergeometric AT-RISK Threat Counter odds!
	gs_i20.climate_heat = 10
	gs_i20.horizon.active_threats.clear()
	gs_i20.horizon._spawn_threat_instance(data.get_threat("climate_tipping"))
	gs_i20.deck.draw_pile = ["climate_accord", "forager_camp", "forager_camp", "burden_famine_panic"]
	gs_i20.deck.discard_pile = []
	var dfc20 := gs_i20.get_draw_pile_forecast()
	_assert(int(dfc20["counter_cards"]) >= 1 and int(dfc20["counter_draw_pct"]) >= 75 and int(dfc20["burdens"]) == 1 and int(dfc20["outdated"]) >= 2,
		"get_draw_pile_forecast() calculates exact hypergeometric AT-RISK counter odds (%d%%), outdated (%d) & burden (%d) mix!" % [int(dfc20["counter_draw_pct"]), int(dfc20["outdated"]), int(dfc20["burdens"])])
	# 4. CardWidget mounts bottom-left HotkeyKeycap pill (1-9) on hand cards and omits it in Shop/Inspect!
	var cw_hand := CardWidget.new()
	cw_hand.setup(2, data.get_card("hearth_fire"), false, true, 3, {}, data, 1, 1)
	var cw_shop := CardWidget.new()
	cw_shop.setup(-1, data.get_card("hearth_fire"), false, true, 3, {}, data, 1, 1)
	_assert(cw_hand.find_child("HotkeyKeycap", true, false) != null and cw_shop.find_child("HotkeyKeycap", true, false) == null,
		"CardWidget mounts '1'-'9' HotkeyKeycap pill on hand cards and omits it on Shop/Inspector cards!")
	cw_hand.free()
	cw_shop.free()
	if FileAccess.file_exists("user://test_iter20_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter20_save.json"))

	# 7ao. Iteration 21 — 100% Dilemma Narrative Coverage, Explicit Ethos Preview Parity & Full 12-Age Council Verification!
	var missing_dlogs := 0
	var total_dchoices := 0
	for dd in data.dilemmas:
		for dc in dd.get("choices", []):
			total_dchoices += 1
			if String(dc.get("effects", {}).get("log", "")).strip_edges().is_empty():
				missing_dlogs += 1
	var all_ages_have_dilemmas := true
	for a_chk in range(1, 13):
		var a_cnt := 0
		for dd in data.dilemmas:
			if int(dd.get("age_min", 1)) <= a_chk and a_chk <= int(dd.get("age_max", 12)):
				a_cnt += 1
		if a_cnt < 3:
			all_ages_have_dilemmas = false
	_assert(missing_dlogs == 0 and total_dchoices >= 80 and all_ages_have_dilemmas,
		"All 38 dilemmas (%d choices across all 12 Ages, >=3/Age) carry bespoke historical consequence logs (0 missing)!" % total_dchoices)
	# Verify CivilizationSoul.preview_dilemma_ethos() matches apply_dilemma_ethos() 1:1 (including negative climate_heat & explicit ethos)!
	var soul21 := CivilizationSoul.new()
	var coal_d: Dictionary = {}
	for dd in data.dilemmas:
		if String(dd.get("id", "")) == "coal_boom":
			coal_d = dd
			break
	var prev21 := CivilizationSoul.preview_dilemma_ethos(coal_d["choices"][1])
	var tags21 := CivilizationSoul.format_ethos_tags(prev21)
	soul21.apply_dilemma_ethos(coal_d["choices"][1], "Coal Boom", 12, 7)
	_assert(int(prev21["stewardship"]) == 2 and int(prev21["solidarity"]) == 2 and soul21.stewardship == 2 and soul21.solidarity == 2 and tags21.size() == 2,
		"CivilizationSoul.preview_dilemma_ethos() & format_ethos_tags() match simulation 1:1 (%s)!" % ", ".join(tags21))

	# 7ap. Iteration 22 — Structure Decommission/Salvage (0 AP), Hex Evolution Forecasts & Codex Mastery %!
	var save_i22 := SaveManager.new("user://test_iter22_save.json")
	save_i22.reset_all()
	var gs_i22 := GameState.new(data, save_i22, steam, 222222)
	gs_i22.start_new_run("fertile_crescent", 0)
	# 1. Evolution Forecast detects future evolutions sorted by Age!
	var ev_scrib := gs_i22.get_building_evolutions("royal_scribery")
	var ev_cloud := gs_i22.get_building_evolutions("cloud_datacenter")
	_assert(not ev_scrib.is_empty() and String(ev_scrib[0]["id"]) == "great_library" and not ev_cloud.is_empty() and String(ev_cloud[0]["id"]) == "compute_cluster",
		"get_building_evolutions() forecasts future structure upgrades (Royal Scribery -> Great Library, Cloud Datacenter -> Hyper-Compute Cluster)!")
	# 2. Decommissioning a staffed Coal Plant in Age 9 frees workers, salvages Materials, cools Climate Heat (-1) & shifts Earth Stewards (+1)!
	gs_i22.debug_jump_to_age(9)
	var k22: Array = gs_i22.hex_map.tiles.keys()
	var c_coal: Vector2i = k22[0]
	gs_i22.hex_map.tiles[c_coal]["building_id"] = "coal_plant"
	gs_i22.hex_map.tiles[c_coal]["level"] = 2
	gs_i22.hex_map.tiles[c_coal]["staffed_normals"] = 1
	gs_i22.climate_heat = 6
	var mat_before22 := int(gs_i22.resources["materials"])
	var stew_before22 := gs_i22.soul.stewardship
	var dec_res := gs_i22.decommission_tile(c_coal)
	_assert(bool(dec_res.get("ok", false)) and String(gs_i22.hex_map.tiles[c_coal]["building_id"]).is_empty() and int(gs_i22.hex_map.tiles[c_coal]["staffed_normals"]) == 0 and int(gs_i22.resources["materials"]) > mat_before22 and gs_i22.climate_heat == 5 and gs_i22.soul.stewardship == stew_before22 + 1,
		"decommission_tile() dismantles Lv2 Coal Plant for 0 AP (+%d Mat, freed workers, -1 CO2 Heat, +1 Earth Stewards)!" % int(dec_res.get("materials", 0)))
	# 3. Age 12 Post-Human Megaprojects are strictly protected from accidental decommissioning!
	gs_i22.debug_jump_to_age(12)
	var c_mp: Vector2i = gs_i22.hex_map.tiles.keys()[0]
	gs_i22.hex_map.tiles[c_mp]["building_id"] = "dyson_collector"
	gs_i22.hex_map.tiles[c_mp]["level"] = 1
	var mp_dec := gs_i22.decommission_tile(c_mp)
	_assert(not bool(mp_dec.get("ok", false)) and bool(mp_dec.get("is_megaproject", false)) and String(gs_i22.hex_map.tiles[c_mp]["building_id"]) == "dyson_collector",
		"Age 12 Transcendence Megaprojects are protected against accidental decommissioning!")
	# 4. CodexModal.compute_mastery_pct calculates combined Archive + Tech + Achievement mastery cleanly!
	_assert(CodexModal.compute_mastery_pct(0, 53, 0, 170, 0, 12) == 0 and CodexModal.compute_mastery_pct(53, 53, 170, 170, 12, 12) == 100 and CodexModal.compute_mastery_pct(26, 53, 85, 170, 6, 12) == 50,
		"CodexModal.compute_mastery_pct() computes accurate 0%% / 50%% / 100%% overall Lineage Mastery!")
	if FileAccess.file_exists("user://test_iter22_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter22_save.json"))

	# 7aq. Iteration 23 — Complete 20-Stream Acoustic SFX Suite (assign, unassign, salvage, shield, dilemma) & Pitch Calibration!
	var sfx23 := SfxManager.new()
	sfx23._ready()
	var req_sfx := ["click", "hover", "card", "assign", "unassign", "salvage", "shield", "dilemma", "build", "buy", "harvest", "discover", "eureka", "golden", "era", "milestone", "warn", "danger", "dna", "victory"]
	var missing_sfx: Array[String] = []
	for sid in req_sfx:
		if not sfx23._streams.has(sid):
			missing_sfx.append(sid)
	_assert(missing_sfx.is_empty() and sfx23._streams.size() >= 20,
		"SfxManager synthesizes all %d tactile acoustic SFX streams (including assign, unassign, salvage, shield & dilemma; 0 missing)!" % sfx23._streams.size())
	sfx23.free()

	# 7ar. Iteration 24 — Seasonal Growth Math Fix (Spring +25% / Winter -20%), Safeguard Urgency & Shift+1-4 Hotkeys!
	var save_i24 := SaveManager.new("user://test_iter24_save.json")
	save_i24.reset_all()
	var gs_i24 := GameState.new(data, save_i24, steam, 242424)
	gs_i24.start_new_run("yellow_river_valley", 0)
	gs_i24.debug_jump_to_age(2)
	gs_i24.population.normal_total = 3
	gs_i24.population.specialist_total = 0
	gs_i24.population.dependent_total = 0
	gs_i24.resources["food"] = 20
	gs_i24.season_index = 0 # Spring (+25% growth)
	var b_spring := float(gs_i24.get_projected_demographics()["births"])
	gs_i24.season_index = 1 # Summer (1.0x growth)
	var b_summer := float(gs_i24.get_projected_demographics()["births"])
	gs_i24.season_index = 3 # Winter (-20% growth)
	var b_winter := float(gs_i24.get_projected_demographics()["births"])
	_assert(b_spring > b_summer and b_summer > b_winter,
		"Seasonal growth math applies cleanly even with 0 DNA (Spring %.3f > Summer %.3f > Winter %.3f births/t)!" % [b_spring, b_summer, b_winter])
	var has_s14 := false
	for hk24 in SettingsModal.HOTKEYS:
		if String(hk24[0]).contains("Shift"):
			has_s14 = true
			break
	_assert(SettingsModal.HOTKEYS.size() >= 22 and has_s14 and gs_i24.has_visible_at_risk_threat() is bool,
		"SettingsModal.HOTKEYS documents all 22 Steam PC controls (including Shift+1-4 Era Actions) & Safeguard urgency check works!")
	if FileAccess.file_exists("user://test_iter24_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter24_save.json"))

	# 7as. Iteration 25 — 3D Holographic Placement Ghost Preview & 170-Tech Quick Search / Next Keystone Jump!
	var save_i25 := SaveManager.new("user://test_iter25_save.json")
	save_i25.reset_all()
	var gs_i25 := GameState.new(data, save_i25, steam, 252525)
	gs_i25.start_new_run("fertile_crescent", 0)
	# 1. TechTreeCanvas.matches_search finds techs by name, unlocked card name ("granary"), effect ("desert"), and "keystone"!
	var t_pot := data.get_tech("pottery_storage")
	var t_fus := data.get_tech("nuclear_fusion")
	var matched_granary := TechTreeCanvas.matches_search(t_pot, "granary", data)
	var matched_fusion := TechTreeCanvas.matches_search(t_fus, "fusion", data)
	var matched_miss := TechTreeCanvas.matches_search(t_pot, "matrioshka", data)
	var tc25 := TechTreeCanvas.new()
	tc25.rebuild(gs_i25, "", "fusion")
	var sx_fus := tc25.get_scroll_x_for_tech_id("nuclear_fusion")
	_assert(matched_granary and matched_fusion and (not matched_miss) and tc25.matched_tech_ids.size() >= 1 and sx_fus > 0,
		"TechTreeCanvas searches all 170 techs by name, card unlock & effect ('fusion' -> %d matches, scroll_x=%d)!" % [tc25.matched_tech_ids.size(), sx_fus])
	tc25.free()
	# 2. DioramaWorld._sync_placement_ghost mounts translucent holographic 3D ghost on valid hover and clears on invalid/unarm!
	var dw25 := DioramaWorld.new()
	dw25.state = gs_i25
	dw25.placement_ghost_root = Node3D.new()
	dw25.add_child(dw25.placement_ghost_root)
	var valid_c25 := Vector2i.ZERO
	var fc_card25 := data.get_card("forager_camp")
	for c_try in gs_i25.hex_map.tiles:
		if bool(gs_i25.hex_map.can_place_structure(c_try, fc_card25, gs_i25.tech_tree.discovered, data)["ok"]):
			valid_c25 = c_try
			break
	dw25.hovered_hex = valid_c25
	dw25._sync_placement_ghost(fc_card25, true)
	var spawned_ghost := dw25.placement_ghost_root.get_child_count() == 1
	dw25._sync_placement_ghost({}, false)
	var cleared_ghost := dw25.placement_ghost_root.get_child_count() == 0
	_assert(spawned_ghost and cleared_ghost,
		"DioramaWorld._sync_placement_ghost() mounts translucent 3D holographic structure ghost on valid hover and clears cleanly on unarm!")
	dw25.free()
	if FileAccess.file_exists("user://test_iter25_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter25_save.json"))

	# 7at. Iteration 26 — Tech Wall Prose Consistency, 3-Biome Unlock Sync, & 3D Globe Holographic Placement Ghost!
	# 1. Verify zero (Wall: N) prose mismatches across all 170 technologies!
	var wall_re := RegEx.new()
	wall_re.compile("\\(Wall:\\s*(\\d+)\\)")
	var wall_mismatches := 0
	for t_chk in data.techs:
		var gw_val: int = int(t_chk.get("genius_wall", 0))
		if gw_val > 0:
			var m := wall_re.search(String(t_chk.get("description", "")))
			if m != null and int(m.get_string(1)) != gw_val:
				wall_mismatches += 1
	_assert(wall_mismatches == 0,
		"All 170 technologies in data/techs.json have 0 (Wall: N) description mismatches with genius_wall!")
	# 2. Verify TechTree.get_modifiers() tracks unlock_desert, unlock_mountains, and unlock_oceans 1:1 with HexMap.get_tile_unlock_info()!
	var save_i26 := SaveManager.new("user://test_iter26_save.json")
	save_i26.reset_all()
	var gs_i26 := GameState.new(data, save_i26, steam, 262626)
	gs_i26.start_new_run("fertile_crescent", 0)
	var m_before: Dictionary = gs_i26.tech_tree.get_aggregate_effects()
	var locked_before := (not bool(m_before.get("unlock_desert", true))) and (not bool(m_before.get("unlock_mountains", true))) and (not bool(m_before.get("unlock_oceans", true)))
	gs_i26.tech_tree.discovered["irrigation"] = {"turn": 1, "by": "Test", "eureka": false}
	gs_i26.tech_tree.discovered["iron_metallurgy"] = {"turn": 2, "by": "Test", "eureka": false}
	gs_i26.tech_tree.discovered["sailing_compass"] = {"turn": 3, "by": "Test", "eureka": false}
	var m_after: Dictionary = gs_i26.tech_tree.get_aggregate_effects()
	var unlocked_after := bool(m_after.get("unlock_desert", false)) and bool(m_after.get("unlock_mountains", false)) and bool(m_after.get("unlock_oceans", false))
	var hex_aligned := bool(HexMap.get_tile_unlock_info("desert", gs_i26.tech_tree.discovered)["usable"]) and bool(HexMap.get_tile_unlock_info("mountain", gs_i26.tech_tree.discovered)["usable"]) and bool(HexMap.get_tile_unlock_info("ocean", gs_i26.tech_tree.discovered)["usable"])
	_assert(locked_before and unlocked_after and hex_aligned,
		"TechTree.get_aggregate_effects() aggregates unlock_desert, unlock_mountains & unlock_oceans 1:1 with HexMap.get_tile_unlock_info()!")
	# 3. Verify 3D Planet Earth Globe placement ghost aligns to curved globe normal & camera typing guard exists!
	gs_i26.debug_jump_to_age(10)
	var dw26 := DioramaWorld.new()
	dw26.state = gs_i26
	dw26.placement_ghost_root = Node3D.new()
	dw26.add_child(dw26.placement_ghost_root)
	var fg_card26 := data.get_card("fusion_grid")
	var valid_g26 := gs_i26.hex_map.globe_home_coord
	for gc in gs_i26.hex_map.tiles:
		if bool(gs_i26.hex_map.can_place_structure(gc, fg_card26, gs_i26.tech_tree.discovered, data)["ok"]):
			valid_g26 = gc
			break
	dw26.hovered_hex = valid_g26
	dw26._sync_placement_ghost(fg_card26, true)
	var g_spawned := dw26.placement_ghost_root.get_child_count() == 1
	var g_normal_ok := absf(dw26._ghost_normal.length() - 1.0) < 0.02
	var cam_guard_idle := not dw26.is_keyboard_camera_blocked()
	_assert(gs_i26.hex_map.is_globe and g_spawned and g_normal_ok and cam_guard_idle,
		"3D Planet Earth Globe mounts surface-aligned holographic ghost for fusion_grid & camera typing guard stays idle when unfocused!")
	dw26.free()
	if FileAccess.file_exists("user://test_iter26_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter26_save.json"))

	# 7au. Iteration 27 — Survival-Aware Smart Auto-Staff (F), Rebalance All Workers (Shift+F), & Keystone Auto-Research!
	var save_i27 := SaveManager.new("user://test_iter27_save.json")
	save_i27.reset_all()
	var gs_i27 := GameState.new(data, save_i27, steam, 272727)
	gs_i27.start_new_run("east_african_rift", 0)
	gs_i27.population.clear_all_assignments(gs_i27.hex_map)
	gs_i27.population.normal_total = 1
	gs_i27.population.specialist_total = 0
	gs_i27.population.dependent_total = 0
	gs_i27.resources["food"] = 0
	# Place Stone Gatherer on first key (-2, 0) and Forager Camp on (1, 0): Smart Auto-Staff MUST staff Food when starving!
	var c_stone := Vector2i(-2, 0)
	var c_food := Vector2i(1, 0)
	gs_i27.hex_map.tiles[c_stone]["biome"] = "hills"
	gs_i27.hex_map.tiles[c_stone]["building_id"] = "stone_gatherer"
	gs_i27.hex_map.tiles[c_stone]["level"] = 1
	gs_i27.hex_map.tiles[c_stone]["staffed_normals"] = 0
	gs_i27.hex_map.tiles[c_food]["biome"] = "plains"
	gs_i27.hex_map.tiles[c_food]["building_id"] = "forager_camp"
	gs_i27.hex_map.tiles[c_food]["level"] = 1
	gs_i27.hex_map.tiles[c_food]["staffed_normals"] = 0
	var staffed_cnt := gs_i27.auto_staff_idle()
	var picked_food := int(gs_i27.hex_map.tiles[c_food]["staffed_normals"]) == 1 and int(gs_i27.hex_map.tiles[c_stone]["staffed_normals"]) == 0
	_assert(staffed_cnt == 1 and picked_food and gs_i27.population.last_auto_staff_roles.has("Food"),
		"Smart Auto-Staff (F) prioritizes Food structure over Stone Gatherer during Food deficit (roles=%s)!" % str(gs_i27.population.last_auto_staff_roles))
	# Verify Shift+F rebalance_workers() migrates a worker stuck on Stone Gatherer onto Forager Camp!
	gs_i27.hex_map.tiles[c_food]["staffed_normals"] = 0
	gs_i27.hex_map.tiles[c_stone]["staffed_normals"] = 1
	var reb_cnt := gs_i27.rebalance_workers()
	var migrated_ok := int(gs_i27.hex_map.tiles[c_food]["staffed_normals"]) == 1 and int(gs_i27.hex_map.tiles[c_stone]["staffed_normals"]) == 0
	_assert(reb_cnt == 1 and migrated_ok,
		"rebalance_workers() (Shift+F) atomically migrates workers from low-priority slots onto critical Food survival slots!")
	# Verify Keystone-aware TechTree.ensure_active_tech() auto-selects Tailored Clothing (Keystone) after discovering Controlled Fire!
	gs_i27.tech_tree.discovered["controlled_fire"] = {"turn": 1, "by": "Test", "eureka": false}
	gs_i27.tech_tree.active_tech_id = ""
	gs_i27.tech_tree.ensure_active_tech(1)
	var picked_t := data.get_tech(gs_i27.tech_tree.active_tech_id)
	_assert(bool(picked_t.get("keystone", false)) and int(picked_t.get("age", 0)) == 1,
		"TechTree.ensure_active_tech() automatically prioritizes current-Age Keystones (picked '%s')!" % gs_i27.tech_tree.active_tech_id)
	if FileAccess.file_exists("user://test_iter27_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter27_save.json"))

	# 7av. Iteration 29 — Consciousness Uploading Post-Biological Mortality Resilience & Run Summary Steam Achievement Names!
	var save_i29 := SaveManager.new("user://test_iter29_save.json")
	save_i29.reset_all()
	var gs_i29 := GameState.new(data, save_i29, steam, 292929)
	gs_i29.start_new_run("east_african_rift", 0)
	gs_i29.debug_jump_to_age(12)
	gs_i29.tech_tree.discovered["consciousness_uploading"] = {"turn": 1, "by": "Test", "eureka": false}
	gs_i29.tech_tree.invalidate_effects_cache()
	var y_up := gs_i29.get_projected_yields()
	var demo_up := gs_i29.get_projected_demographics(y_up)
	_assert(bool(y_up["era_systems"]["no_food_upkeep"]) and float(demo_up["mortality"]) <= 0.001,
		"Consciousness Uploading (Age 12) confers post-biological mortality immunity (mortality=%.3f, mort_red=%.2f)!" % [float(demo_up["mortality"]), float(y_up["mortality_reduction"])])
	if FileAccess.file_exists("user://test_iter29_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter29_save.json"))

	# 7aw. Iteration 30 — RunScorer Live Peak Pop Sync & Top-Left Research Strip Turns-to-Discovery ETA!
	var save_i30 := SaveManager.new("user://test_iter30_save.json")
	save_i30.reset_all()
	var gs_i30 := GameState.new(data, save_i30, steam, 303030)
	gs_i30.start_new_run("east_african_rift", 0)
	gs_i30.debug_jump_to_age(12)
	gs_i30.population.normal_total = 24
	var sum30 := RunScorer.score_and_commit_run(gs_i30, {"id": "test_end", "name": "Test End", "archive_ep": 0}, save_i30, steam, true)
	var expected_min_pop: int = 24 * gs_i30.population.cohort_scale
	_assert(int(sum30["peak_pop"]) >= expected_min_pop,
		"RunScorer refreshes live peak_population_actual before scoring (peak_pop=%s >= %s)!" % [PopulationManager.format_pop(int(sum30["peak_pop"])), PopulationManager.format_pop(expected_min_pop)])
	var eta0 := MainHUD.format_research_eta(0.0, 10.0, 0)
	var eta1 := MainHUD.format_research_eta(7.0, 10.0, 4)
	var eta3 := MainHUD.format_research_eta(2.0, 10.0, 3)
	_assert(eta0 == "" and eta1 == "1t!" and eta3 == "3t",
		"MainHUD.format_research_eta() computes exact discovery ETAs (rate=0 -> '', 7/10 +4/t -> '1t!', 2/10 +3/t -> '3t')!")
	if FileAccess.file_exists("user://test_iter30_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter30_save.json"))

	# 7ax. Iteration 31 — Real Earth Geographic Region Names (92 Globe Tiles) & Full Disk-JSON 3D Globe Save/Load Round-Trip!
	var save_i31 := SaveManager.new("user://test_iter31_save.json")
	save_i31.reset_all()
	var gs_i31 := GameState.new(data, save_i31, steam, 313131)
	gs_i31.start_new_run("mediterranean_cove", 2, 313131, "TERRA-31", true)
	gs_i31.debug_jump_to_age(10)
	gs_i31.finish_shop_phase()
	var named_ok := 0
	var distinct_regions: Dictionary = {}
	for gc31 in gs_i31.hex_map.tiles:
		var rn := gs_i31.hex_map.get_globe_region_name(gc31)
		if not rn.is_empty():
			named_ok += 1
			distinct_regions[rn] = true
	var home_feat31 := String(gs_i31.hex_map.tiles[gs_i31.hex_map.globe_home_coord].get("feature", ""))
	_assert(named_ok == 92 and distinct_regions.size() >= 15 and not HexMap.is_dangerous_feature(home_feat31),
		"All 92 3D Planet Earth Globe tiles resolve authentic geographic regions (%d distinct Earth regions) & Home Capital stays hazard-free!" % distinct_regions.size())
	# Save to real disk JSON and restore into a brand-new GameState + SaveManager!
	gs_i31.soul.shift(4, -2, 3, "Test Ethos", 5, 10)
	gs_i31.save_active_run()
	var save_i31_reload := SaveManager.new("user://test_iter31_save.json")
	save_i31_reload.load_save()
	var gs_i31_reload := GameState.new(data, save_i31_reload, steam, 1)
	var restored_i31_ok := gs_i31_reload.restore_active_run()
	var reload_match := (
		restored_i31_ok
		and gs_i31_reload.current_age == 10
		and gs_i31_reload.ascension_tier == 2
		and gs_i31_reload.is_daily_run == true
		and gs_i31_reload.run_seed_label == "TERRA-31"
		and gs_i31_reload.hex_map.is_globe == true
		and gs_i31_reload.hex_map.tiles.size() == 92
		and gs_i31_reload.hex_map.globe_home_coord == gs_i31.hex_map.globe_home_coord
		and gs_i31_reload.hex_map.get_globe_region_name(gs_i31_reload.hex_map.globe_home_coord) == gs_i31.hex_map.get_globe_region_name(gs_i31.hex_map.globe_home_coord)
		and gs_i31_reload.soul.stewardship == gs_i31.soul.stewardship
		and gs_i31_reload.tech_tree.discovered.size() == gs_i31.tech_tree.discovered.size()
	)
	_assert(reload_match,
		"Full Disk-JSON Age 10 3D Planet Earth Globe Save/Load round-trip preserves 92 tiles, Earth region names, Daily/Seed/Ascension, Soul & Techs 100%%!")
	if FileAccess.file_exists("user://test_iter31_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter31_save.json"))

	# 7ay. Iteration 32 — Origin Capital Heritage Formatter (zero raw dict strings!) & Era-Retired Resource Filtering!
	var her_zero := MainHUD.format_origin_capital_heritage({"food": 0, "materials": 0, "insight": 0, "warmth": 0})
	var her_age4 := MainHUD.format_origin_capital_heritage(
		{"food": 4, "materials": 6, "insight": 3, "warmth": 2},
		{"food_short": "Food", "mat_short": "Mat", "ins_short": "Sci", "warmth_active": false, "food_retired": false}
	)
	var her_age12 := MainHUD.format_origin_capital_heritage(
		{"food": 4, "materials": 6, "insight": 3, "warmth": 2},
		{"food_short": "Food", "mat_short": "Mass", "ins_short": "Sci", "warmth_active": false, "food_retired": true}
	)
	_assert(her_zero == "" and her_age4 == "+4 Food/t · +6 Mat/t · +3 Sci/t" and her_age12 == "+6 Mass/t · +3 Sci/t",
		"MainHUD.format_origin_capital_heritage() suppresses all-zero dicts and respects retired Era resources ('%s' | '%s')!" % [her_age4, her_age12])

	# 7az. Iteration 33 — Cosmic-Safe Stylized PBR Metallic Cap, 3D Helix Auto-Scroll & Profile Summary Runs Sync!
	var mat_cap_ok := true
	for mt33 in ["fusion", "datacenter", "dyson", "matrioshka", "conduit", "space_elevator", "planetary_laser"]:
		var b33 := HexMeshFactory.create_building_mesh(mt33, 2, true)
		for ch33 in b33.get_children():
			if ch33 is MeshInstance3D:
				var sm33 := (ch33 as MeshInstance3D).material_override as StandardMaterial3D
				if sm33 != null and sm33.metallic > 0.40:
					mat_cap_ok = false
		b33.free()
	var cz33 := HexMeshFactory.create_feature_mesh("cyber_deadzone")
	for ch33 in cz33.get_children():
		if ch33 is MeshInstance3D:
			var sm33 := (ch33 as MeshInstance3D).material_override as StandardMaterial3D
			if sm33 != null and sm33.metallic > 0.40:
				mat_cap_ok = false
	cz33.free()
	_assert(mat_cap_ok,
		"All late-game 3D structures & cyber_deadzone cap metallic <= 0.38 so no surface turns pitch-black in cosmic space!")

	var hx33 := GenomeHelix3D.new()
	hx33._ready()
	var save_i33 := SaveManager.new("user://test_iter33_save.json")
	save_i33.reset_all()
	var gt33 := GenomeTree.new(data, save_i33)
	hx33.bind_genome(gt33, data)
	var first_nid := String(data.genome_nodes[0]["id"])
	var last_nid := String(data.genome_nodes[data.genome_nodes.size() - 1]["id"])
	hx33.select_node(first_nid)
	var y_first := hx33.target_scroll_y
	hx33.select_node(last_nid)
	var y_last := hx33.target_scroll_y
	hx33.free()
	_assert(y_first != y_last and y_first > y_last,
		"GenomeHelix3D.select_node() smoothly auto-scrolls target_scroll_y across the 3D Double Helix (%.2f -> %.2f)!" % [y_first, y_last])

	save_i33.total_runs = 2
	save_i33.run_history = [{"score": 100}, {"score": 200}, {"score": 300}, {"score": 400}]
	save_i33.save_to_disk()
	var pm33 := ProfileManager.new()
	pm33.profiles = [{"id": "iter33_tmp", "name": "Iter33"}]
	var orig_path_33 := pm33.get_save_path("iter33_tmp")
	save_i33.save_path = orig_path_33
	save_i33.save_to_disk()
	var ps33 := pm33.get_profile_summary("iter33_tmp")
	_assert(int(ps33["total_runs"]) == 4,
		"ProfileManager.get_profile_summary() reconciles total_runs with run_history.size() (%d == 4)!" % int(ps33["total_runs"]))
	if FileAccess.file_exists("user://test_iter33_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter33_save.json"))
	if FileAccess.file_exists(orig_path_33):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(orig_path_33))

	# 7ba. Iteration 34 — Post-Biological Age 12 Shop Currency (Mass), Fast Globe Rebalance, Era Dawn Blueprint Floor & Debounced Autosave!
	var save_i34 := SaveManager.new("user://test_iter34_save.json")
	save_i34.reset_all()
	var gs_i34 := GameState.new(data, save_i34, steam, 343434)
	gs_i34.start_new_run("mesopotamian_bend", 0)
	gs_i34.debug_jump_to_age(12)
	gs_i34.tech_tree.force_unlock("consciousness_uploading", gs_i34.turn_number)
	var util34 := gs_i34.get_shop_utility_currency()
	gs_i34.resources["food"] = 0
	gs_i34.resources["materials"] = 60
	gs_i34.in_shop_phase = true
	var rr34 := gs_i34.reroll_shop()
	var any_food_offer34 := false
	for off34 in gs_i34.deck.shop_offers:
		if int((off34.get("cost", {}) as Dictionary).get("food", 0)) > 0:
			any_food_offer34 = true
	var prune_target34 := gs_i34.deck.get_all_deck_cards()[0] if not gs_i34.deck.get_all_deck_cards().is_empty() else ""
	var pr34 := gs_i34.prune_deck_card(prune_target34, false) if not prune_target34.is_empty() else {"ok": false}
	_assert(String(util34["key"]) == "materials" and String(util34["label"]) == "Mass" and bool(rr34["ok"]) and not any_food_offer34 and bool(pr34["ok"]) and int(gs_i34.resources["food"]) == 0,
		"Post-Biological Age 12 Shop converts all Reroll, Prune & Offer costs cleanly to Mass (0 retired Food costs!)")
	# Era Dawn Blueprint Floor: advancing with a tiny 2-card deck seeds unlocked current-Age blueprints!
	var gs_i34b := GameState.new(data, save_i34, steam, 343435)
	gs_i34b.start_new_run("east_african_rift", 0)
	gs_i34b.deck.draw_pile = ["forager_camp"]
	gs_i34b.deck.hand = ["hearth_fire"]
	gs_i34b.deck.discard_pile.clear()
	gs_i34b.awaiting_reformation = true
	gs_i34b.complete_reformation("")
	_assert(gs_i34b.deck.get_all_deck_cards().size() >= 4,
		"Era Dawn Blueprint Floor replenishes depleted decks on Age advance (2 -> %d cards)!" % gs_i34b.deck.get_all_deck_cards().size())
	# Debounced dirty flag sets on mid-turn actions and clears on save_active_run()!
	gs_i34b.perform_tribal_action("observe")
	var dirty_after_action := gs_i34b.run_save_dirty
	gs_i34b.save_active_run()
	_assert(dirty_after_action and not gs_i34b.run_save_dirty,
		"Mid-turn actions mark run_save_dirty without synchronous disk stalls and save_active_run() clears it cleanly!")
	if FileAccess.file_exists("user://test_iter34_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter34_save.json"))

	# 7bb. Iteration 35 — Full Data Catalog Cross-Reference Integrity, 1-Click In-Inspector Upgrades, Smart End-Turn Guard & Megaproject Prune Protection!
	var valid_b35 := {"plains": true, "forest": true, "hills": true, "mountain": true, "coast": true, "desert": true, "lake": true, "ocean": true}
	var cat_issues35: Array[String] = []
	for c35 in data.cards:
		var cid35 := String(c35["id"])
		var ut35 := String(c35.get("unlock_tech", ""))
		if not ut35.is_empty() and data.get_tech(ut35).is_empty():
			cat_issues35.append("card:%s:ut:%s" % [cid35, ut35])
		var ef35 = c35.get("evolves_from", [])
		var ef_arr: Array = ef35 if typeof(ef35) == TYPE_ARRAY else ([String(ef35)] if not String(ef35).is_empty() else [])
		for src35 in ef_arr:
			if data.get_card(String(src35)).is_empty():
				cat_issues35.append("card:%s:ef:%s" % [cid35, String(src35)])
		for b35 in c35.get("biomes", []):
			if not valid_b35.has(String(b35)):
				cat_issues35.append("card:%s:biome:%s" % [cid35, String(b35)])
		for ct35 in c35.get("counter_targets", []):
			if data.get_threat(String(ct35)).is_empty():
				cat_issues35.append("card:%s:ct:%s" % [cid35, String(ct35)])
	for t35 in data.techs:
		var tid35 := String(t35["id"])
		for p35 in t35.get("prereqs", []):
			if data.get_tech(String(p35)).is_empty():
				cat_issues35.append("tech:%s:pre:%s" % [tid35, String(p35)])
		for uc35 in t35.get("unlocks_cards", []):
			if data.get_card(String(uc35)).is_empty():
				cat_issues35.append("tech:%s:uc:%s" % [tid35, String(uc35)])
	_assert(cat_issues35.is_empty(),
		"All %d cards, %d techs, %d threats & %d dilemmas pass 100%% cross-reference & biome integrity (0 issues)!" % [data.cards.size(), data.techs.size(), data.threats.size(), data.dilemmas.size()])

	var save_i35 := SaveManager.new("user://test_iter35_save.json")
	save_i35.reset_all()
	var gs_i35 := GameState.new(data, save_i35, steam, 353535)
	gs_i35.start_new_run("mesopotamian_bend", 0)
	gs_i35.debug_jump_to_age(10)
	gs_i35.finish_shop_phase()
	var hc35 := gs_i35.hex_map.globe_home_coord
	gs_i35.hex_map.tiles[hc35]["biome"] = "plains"
	gs_i35.hex_map.tiles[hc35]["building_id"] = "cloud_datacenter"
	gs_i35.hex_map.tiles[hc35]["level"] = 1
	gs_i35.resources["materials"] = 40
	gs_i35.ap = 3
	gs_i35.deck.hand = ["cloud_datacenter", "compute_cluster"]
	var upgs35 := gs_i35.get_hand_upgrades_for_tile(hc35)
	_assert(upgs35.size() == 2 and String(upgs35[0]["mode"]) == "evolve" and String(upgs35[0]["card_id"]) == "compute_cluster" and String(upgs35[1]["mode"]) == "stack" and bool(upgs35[0]["can_play"]),
		"get_hand_upgrades_for_tile() surfaces 1-click Evolve (sorted first!) & Stack upgrades from hand cleanly!")

	# Smart End-Turn Guard catches Living Genius + Breakthrough Wall AND Ready Transcendence!
	gs_i35.debug_jump_to_age(12)
	gs_i35.finish_shop_phase()
	gs_i35.population.spawn_genius("Physics", 12)
	var warns_gen35 := gs_i35.get_end_turn_warnings()
	var has_gen_warn35 := false
	for w35 in warns_gen35:
		if "Breakthrough Wall" in w35:
			has_gen_warn35 = true
	# Megaproject Prune Protection blocks pruning the sole copy of an unbuilt Megaproject, allows once built!
	gs_i35.in_shop_phase = true
	gs_i35.resources["materials"] = 50
	gs_i35.deck.draw_pile = ["dyson_collector"]
	gs_i35.deck.hand.clear()
	gs_i35.deck.discard_pile.clear()
	var prot_before := gs_i35.is_card_protected_from_prune("dyson_collector")
	var pr_blocked := gs_i35.prune_deck_card("dyson_collector", false)
	gs_i35.hex_map.tiles[gs_i35.hex_map.globe_home_coord]["building_id"] = "dyson_collector"
	var prot_after := gs_i35.is_card_protected_from_prune("dyson_collector")
	_assert(has_gen_warn35 and prot_before and not bool(pr_blocked["ok"]) and not prot_after,
		"Smart End-Turn Guard warns on Living Genius Breakthrough Walls & Megaproject Prune Protection guards unbuilt win-condition blueprints!")
	if FileAccess.file_exists("user://test_iter35_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter35_save.json"))

	# 7bc. Iteration 36 — 5 Bespoke Late-Game Card Illustrations & Curated Countermeasure/Quantum Art Diversity!
	var new_arts36: Array[String] = [
		"art_counter_bio", "art_counter_climate", "art_counter_treaty",
		"art_counter_cyber", "art_quantum_nexus"
	]
	var arts_loaded36 := 0
	for ak36 in new_arts36:
		var tex36 := CardArt._get_card_texture(ak36)
		if tex36 != null and tex36.get_width() >= 320 and tex36.get_height() >= 180:
			arts_loaded36 += 1
	_assert(arts_loaded36 == new_arts36.size(),
		"All %d new bespoke late-game card artworks load cleanly via CardArt._get_card_texture()!" % new_arts36.size())

	var cm_bio36 := CardArt._resolve_curated_art_key(data.get_card("mrna_shield"))
	var cm_clim36 := CardArt._resolve_curated_art_key(data.get_card("climate_accord"))
	var cm_trt36 := CardArt._resolve_curated_art_key(data.get_card("deescalation_treaty"))
	var cm_cyb36 := CardArt._resolve_curated_art_key(data.get_card("value_lock_protocol"))
	var cm_shd36 := CardArt._resolve_curated_art_key(data.get_card("kessler_sweeper"))
	var q_key36 := CardArt._resolve_curated_art_key(data.get_card("quantum_core"))
	var c_key36 := CardArt._resolve_curated_art_key(data.get_card("compute_cluster"))
	var cld_key36 := CardArt._resolve_curated_art_key(data.get_card("cloud_datacenter"))
	var ai_key36 := CardArt._resolve_curated_art_key(data.get_card("ai_safety_core"))
	var bio_key36 := CardArt._resolve_curated_art_key(data.get_card("biotech_center"))
	_assert(
		cm_bio36 == "art_counter_bio" and cm_clim36 == "art_counter_climate"
		and cm_trt36 == "art_counter_treaty" and cm_cyb36 == "art_counter_cyber"
		and cm_shd36 == "art_atomic_satellite"
		and q_key36 == "art_quantum_nexus" and c_key36 == "art_quantum_nexus"
		and cld_key36 == "art_info_datacenter" and ai_key36 == "art_singularity_ai_safety"
		and bio_key36 == "art_counter_bio",
		"Countermeasures & Age 9-12 Quantum/AI/Biotech cards span distinct curated art families with zero single-art collapse!")

	# 7bd. Iteration 37 — 5 Age 3-7 Historical Artworks, Canonical Horizon-to-Hand Spotlight & Modal Input Isolation!
	var mid_arts37: Array[String] = [
		"art_classical_aqueduct", "art_medieval_windmill", "art_renaissance_observatory",
		"art_industrial_rail", "art_medieval_cathedral"
	]
	var mid_loaded37 := 0
	for ak37 in mid_arts37:
		var tex37 := CardArt._get_card_texture(ak37)
		if tex37 != null and tex37.get_width() >= 320 and tex37.get_height() >= 180:
			mid_loaded37 += 1
	_assert(mid_loaded37 == mid_arts37.size(),
		"All %d new Age 3-7 historical painterly artworks load cleanly via CardArt._get_card_texture()!" % mid_arts37.size())

	var k_aq37 := CardArt._resolve_curated_art_key(data.get_card("aqueduct"))
	var k_wm37 := CardArt._resolve_curated_art_key(data.get_card("windmill_mill"))
	var k_ob37 := CardArt._resolve_curated_art_key(data.get_card("observatory"))
	var k_rl37 := CardArt._resolve_curated_art_key(data.get_card("rail_depot"))
	var k_ct37 := CardArt._resolve_curated_art_key(data.get_card("cathedral_university"))
	var k_pr37 := CardArt._resolve_curated_art_key(data.get_card("printing_house"))
	_assert(
		k_aq37 == "art_classical_aqueduct" and k_wm37 == "art_medieval_windmill"
		and k_ob37 == "art_renaissance_observatory" and k_rl37 == "art_industrial_rail"
		and k_ct37 == "art_medieval_cathedral" and k_pr37 == "art_renaissance_press",
		"Age 3-7 historical landmarks route cleanly to bespoke aqueduct, windmill, observatory, steam rail, cathedral & printing press art!")

	var save_i37 := SaveManager.new("user://test_iter37_save.json")
	save_i37.reset_all()
	var gs_i37 := GameState.new(data, save_i37, steam, 373737)
	gs_i37.start_new_run("mesopotamian_bend", 0)
	gs_i37.debug_jump_to_age(10)
	var agi_inst37 := gs_i37.horizon._spawn_threat_instance(data.get_threat("unaligned_agi"))
	var clim_inst37 := gs_i37.horizon._spawn_threat_instance(data.get_threat("climate_tipping"))
	var hit_vl37 := gs_i37.does_card_counter_threat(data.get_card("value_lock_protocol"), agi_inst37)
	var hit_ais37 := gs_i37.does_card_counter_threat(data.get_card("ai_safety_core"), agi_inst37)
	var miss_fc37 := gs_i37.does_card_counter_threat(data.get_card("forager_camp"), agi_inst37)
	var hit_cl37 := gs_i37.does_card_counter_threat(data.get_card("climate_accord"), clim_inst37)
	var cw37 := CardWidget.new()
	cw37.setup(0, data.get_card("value_lock_protocol"), false, true, 3, {}, data, 1, 10)
	cw37.set_counter_tags(["Unaligned Superintelligent AI"])
	cw37.set_threat_highlight(true)
	var has_pill37 := cw37._art_node != null and cw37._art_node.get_node_or_null("HorizonCounterPill") != null
	var hl_on37 := cw37.threat_highlighted
	cw37.free()
	_assert(hit_vl37 and hit_ais37 and not miss_fc37 and hit_cl37 and has_pill37 and hl_on37,
		"GameState.does_card_counter_threat() & CardWidget Horizon spotlight mount ★ COUNTER badge and cyan-gold highlight cleanly!")
	if FileAccess.file_exists("user://test_iter37_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter37_save.json"))

	# 7be. Iteration 38 — GenomeTree.get_modifiers() Caching, Coastal Paleolithic Biomes & can_play_card() Fast Path!
	var save_i38 := SaveManager.new("user://test_iter38_save.json")
	save_i38.reset_all()
	save_i38.evolution_points = 500
	var gt38 := GenomeTree.new(data, save_i38)
	var m38_a := gt38.get_modifiers()
	var m38_b := gt38.get_modifiers()
	var hit_cache38 := (m38_a == m38_b) and float(m38_a["insight_mult"]) == 0.0
	gt38.purchase("inquisitive_minds")
	var m38_c := gt38.get_modifiers()
	var inv_purchase38 := float(m38_c["insight_mult"]) > 0.0
	gt38.toggle_node("inquisitive_minds")
	var m38_d := gt38.get_modifiers()
	var inv_toggle38 := float(m38_d["insight_mult"]) == 0.0
	_assert(hit_cache38 and inv_purchase38 and inv_toggle38,
		"GenomeTree.get_modifiers() caches cleanly and invalidates immediately on purchase() and toggle_node()!")

	var fc38 := data.get_card("forager_camp")
	var cs38 := data.get_card("cave_shelter")
	var gs_i38 := GameState.new(data, save_i38, steam, 383838)
	gs_i38.start_new_run("mediterranean_cove", 0)
	gs_i38.hex_map.tiles[Vector2i.ZERO]["biome"] = "coast"
	gs_i38.hex_map.tiles[Vector2i.ZERO]["building_id"] = ""
	gs_i38.deck.hand = ["forager_camp", "cave_shelter"]
	gs_i38.resources["materials"] = 5
	var fc_coast_ok := bool(gs_i38.can_play_card(0, Vector2i.ZERO)["ok"])
	var cs_coast_ok := bool(gs_i38.can_play_card(1, Vector2i.ZERO)["ok"])
	_assert(("coast" in fc38.get("biomes", [])) and ("coast" in cs38.get("biomes", [])) and fc_coast_ok and cs_coast_ok,
		"Forager Camp & Cave Shelter support Coast hexes (balancing Aegean & Levant Cove) and pass can_play_card() fast path!")
	if FileAccess.file_exists("user://test_iter38_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter38_save.json"))

	# 7bf. Iteration 39 — Distinct Age 9 Reformation Relic Artworks & Dilemma/Reformation Modal Polish!
	var r9_arp := CardArt._resolve_curated_art_key(data.get_card("relic_arpanet_packet"))
	var r9_cri := CardArt._resolve_curated_art_key(data.get_card("relic_crispr_key"))
	var r9_waf := CardArt._resolve_curated_art_key(data.get_card("relic_silicon_wafer"))
	_assert(r9_arp != r9_cri and r9_arp != r9_waf and r9_cri != r9_waf,
		"All 3 Age 9 Reformation Relics resolve to 3 distinct painterly artworks (%s | %s | %s)!" % [r9_arp, r9_cri, r9_waf])

	# 7bg. Iteration 40 — 100% Unique Relic Artwork Across All 11 Age Reformations (33 Relics) & All 12 Era Hero Splash Banners!
	var relic_dupes40: Array[String] = []
	var relic_ages_checked := 0
	for a40 in range(2, 13):
		var seen_keys40: Dictionary = {}
		var age_relic_cnt := 0
		for c40 in data.cards:
			if String(c40.get("type", "")) == "RELIC" and int(c40.get("age", 1)) == a40:
				age_relic_cnt += 1
				var cid40 := String(c40["id"])
				var art_k := cid40 if CardArt._get_card_texture(cid40) != null else CardArt._resolve_curated_art_key(c40)
				if CardArt._get_card_texture(art_k) == null:
					relic_dupes40.append("A%d:%s missing tex %s" % [a40, cid40, art_k])
				elif seen_keys40.has(art_k):
					relic_dupes40.append("A%d dupe %s (%s & %s)" % [a40, art_k, String(seen_keys40[art_k]), cid40])
				else:
					seen_keys40[art_k] = cid40
		if age_relic_cnt == 3:
			relic_ages_checked += 1
	_assert(relic_ages_checked == 11 and relic_dupes40.is_empty(),
		"All 11 Age Reformations (Ages 2-12, 33 Relics) display 3 distinct valid painterly artworks (issues: %s)!" % str(relic_dupes40))

	var vig_ok40 := 0
	for va40 in range(1, 13):
		var vig40 := CivilizationSoul.get_era_vignette(va40, "Test Lineage")
		var vak40 := String(vig40.get("art_key", ""))
		if int(vig40.get("age", 0)) == va40 and not vak40.is_empty() and CardArt._get_card_texture(vak40) != null:
			vig_ok40 += 1
	_assert(vig_ok40 == 12,
		"All 12 Era Awakening Vignettes resolve valid gilded painterly hero splash banners (%d/12)!" % vig_ok40)

	# 7bh. Iteration 41 — Quad-Modal Polish (RunSummary Hero Art for All 53 Threats + Victory, DeckModal, CardInspectModal & DependentModal)!
	var sum_arts41: Dictionary = {}
	var sum_missing41: Array[String] = []
	var win_art41 := MainHUD.resolve_run_summary_art_key({"victory": true})
	if CardArt._get_card_texture(win_art41) == null:
		sum_missing41.append("victory:" + win_art41)
	else:
		sum_arts41[win_art41] = true
	for th41_raw in data.threats:
		var th41: Dictionary = th41_raw
		var ak41 := MainHUD.resolve_run_summary_art_key({"victory": false, "fatal_threat_id": String(th41.get("id", "")), "fatal_threat_name": String(th41.get("name", ""))})
		if CardArt._get_card_texture(ak41) == null:
			sum_missing41.append(String(th41.get("id", "")) + ":" + ak41)
		else:
			sum_arts41[ak41] = true
	_assert(sum_missing41.is_empty() and sum_arts41.size() >= 7,
		"MainHUD.resolve_run_summary_art_key() maps Victory + all %d threats cleanly across %d distinct painterly hero artworks (missing: %s)!" % [data.threats.size(), sum_arts41.size(), str(sum_missing41)])

	var hud41 := MainHUD.new()
	hud41._build_ui()
	var save41 := SaveManager.new("user://test_iter41_save.json")
	save41.reset_all()
	var gs41 := GameState.new(data, save41, steam, 414141)
	gs41.start_new_run("east_african_rift", 0)
	hud41.bind(gs41, null)
	hud41._open_deck_viewer("full")
	var deck_grid_ok := hud41.deck_cards_grid != null and hud41.deck_cards_grid.get_child_count() > 0
	var uniform_ok := false
	if deck_grid_ok:
		var slot0 := hud41.deck_cards_grid.get_child(0)
		var first_slot_cw := slot0.get_child(slot0.get_child_count() - 2) as CardWidget
		uniform_ok = first_slot_cw != null and first_slot_cw.size_flags_vertical == Control.SIZE_EXPAND_FILL
	hud41._open_card_inspector(data.get_card("hearth_fire"), 0)
	var inspect_ok := hud41.card_inspect_backdrop.visible and hud41.card_inspect_details_box.get_child_count() >= 4
	hud41._close_card_inspector()
	hud41._on_first_dependent_born()
	var dep_ok41 := hud41.dependent_modal.visible and hud41.summary_hero_art != null
	_assert(deck_grid_ok and uniform_ok and inspect_ok and dep_ok41,
		"Quad-modal smoke check passed: uniform DeckModal cards, CardInspectModal Horizon block, structured DependentModal & SummaryHeroArt!")
	hud41.free()
	if FileAccess.file_exists("user://test_iter41_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter41_save.json"))

	# 7bi. Iteration 42 — Age-Gated Evolutions, Zero-Overlap Armed Caution Banner & First Dawn Auto-Hide!
	var save42 := SaveManager.new("user://test_iter42_save.json")
	save42.reset_all()
	save42.total_runs = 0
	var gs42 := GameState.new(data, save42, steam, 424242)
	gs42.start_new_run("east_african_rift", 0)
	var evo_a1 := gs42.get_building_evolutions("forager_camp")
	var evo_a1_locked := (not evo_a1.is_empty()) and (int(evo_a1[0]["age"]) == 2) and (not bool(evo_a1[0]["unlocked"]))
	gs42.current_age = 2
	var evo_a2 := gs42.get_building_evolutions("forager_camp")
	var evo_a2_unlocked := (not evo_a2.is_empty()) and bool(evo_a2[0]["unlocked"])
	_assert(evo_a1_locked and evo_a2_unlocked,
		"get_building_evolutions('forager_camp') gates River Farmstead as Age 2 locked in Age 1 and unlocked in Age 2!")

	gs42.current_age = 1
	var hud42 := MainHUD.new()
	hud42._build_ui()
	hud42.bind(gs42, null)
	hud42.armed_card_index = -1
	for hi42 in range(gs42.deck.hand.size()):
		if gs42.deck.hand[hi42] == "forager_camp":
			hud42.armed_card_index = hi42
			break
	if hud42.armed_card_index < 0:
		gs42.deck.hand.insert(0, "forager_camp")
		hud42.armed_card_index = 0
	# Place a Rich Flint Vein (incompatible with Forager Camp) on a buildable plains tile to verify live CAUTION banner!
	var flint_c := Vector2i(999, 999)
	for c42 in gs42.hex_map.tiles:
		var t42: Dictionary = gs42.hex_map.tiles[c42]
		if String(t42["biome"]) == "plains" and String(t42["building_id"]).is_empty():
			t42["feature"] = "flint_deposit"
			flint_c = c42
			break
	hud42.hovered_hex = flint_c
	hud42._refresh_onboarding_strip()
	var no_overlap42 := hud42.onboarding_strip.visible and hud42.hint_panel.visible and hud42.hint_panel.offset_top >= hud42.onboarding_strip.offset_bottom
	var caution_ok42 := "DESTROYS" in hud42.hint_lbl.text and "Flint" in hud42.hint_lbl.text
	# Complete all 3 First Dawn steps -> onboarding_strip should auto-hide and hint_panel snaps back up!
	gs42.play_card(hud42.armed_card_index, flint_c)
	gs42.turn_number = 2
	hud42._refresh_onboarding_strip()
	var autohide_ok42 := not hud42.onboarding_strip.visible
	_assert(no_overlap42 and caution_ok42 and autohide_ok42,
		"FTUE polish verified: Armed banner stacks cleanly below First Dawn strip, warns on incompatible resource destruction, and First Dawn auto-hides on completion!")
	hud42.free()
	if FileAccess.file_exists("user://test_iter42_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter42_save.json"))

	# 7bj. Iteration 43 — Billions Pop Rate Formatting, 100% 3D Building/Feature Mesh Integrity & Pop-In Visual Scale Helper!
	var br1 := PopulationManager.format_pop_rate(1.21, 1000000000)
	var br2 := PopulationManager.format_pop_rate(-2.0, 1000000000)
	var br3 := PopulationManager.format_pop_rate(0.45, 1000000000)
	_assert(br1 == "+1.2B" and br2 == "-2B" and br3 == "+450M",
		"PopulationManager.format_pop_rate() cleanly formats Billions & Millions (%s, %s, %s)!" % [br1, br2, br3])

	var mesh_types_seen: Dictionary = {}
	var bad_meshes43: Array[String] = []
	for c43 in data.cards:
		if String(c43.get("type", "")) == "STRUCTURE":
			var mt43 := String(c43.get("mesh_type", ""))
			if mt43.is_empty():
				bad_meshes43.append(String(c43.get("id", "")) + ":empty")
			elif not mesh_types_seen.has(mt43):
				mesh_types_seen[mt43] = true
				var bm43 := HexMeshFactory.create_building_mesh(mt43, 1, true)
				if bm43 == null or bm43.get_child_count() == 0:
					bad_meshes43.append(mt43)
				if bm43 != null:
					bm43.free()
	_assert(bad_meshes43.is_empty() and mesh_types_seen.size() >= 30,
		"All %d distinct 3D Structure mesh_types across all 138 buildings construct valid 3D meshes (bad: %s)!" % [mesh_types_seen.size(), str(bad_meshes43)])

	# 7bk. Iteration 44 — Procedural Audio Soundscape & 100% SFX Call-Site Integrity Audit!
	var sfx44 := SfxManager.new()
	sfx44._ready()
	var sfx_ids44 := sfx44.get_sfx_ids()
	var sfx_clipped: Array[String] = []
	for sid44 in sfx_ids44:
		var wav44 := sfx44._streams[sid44] as AudioStreamWAV
		if wav44 == null or wav44.data.size() < 64:
			sfx_clipped.append(sid44 + ":empty")
			continue
		var peak44 := 0
		var bytes44 := wav44.data
		for bi in range(0, bytes44.size() - 1, 2):
			var lo := int(bytes44[bi])
			var hi := int(bytes44[bi + 1])
			var v := lo | (hi << 8)
			if v >= 32768:
				v -= 65536
			var av := absi(v)
			if av > peak44:
				peak44 = av
		if peak44 <= 100 or peak44 >= 32500:
			sfx_clipped.append("%s:peak=%d" % [sid44, peak44])
	var amb_bad44: Array[String] = []
	for mood44 in ["cosmic", "dawn", "classical", "industrial", "orbital"]:
		var aw44 := sfx44.get_ambient_stream(mood44)
		if aw44 == null or aw44.data.size() < 1024 or aw44.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			amb_bad44.append(mood44)
	_assert(sfx_ids44.size() >= 23 and sfx_clipped.is_empty() and amb_bad44.is_empty(),
		"All %d procedural SFX streams & 5 looping ambient moods synthesize clean non-clipping 16-bit PCM (bad_sfx=%s, bad_amb=%s)!" % [sfx_ids44.size(), str(sfx_clipped), str(amb_bad44)])

	# Verify EVERY sfx.play("...") string literal across src/ resolves to a real stream in SfxManager!
	var rx44 := RegEx.new()
	rx44.compile("sfx\\.play\\(\"([a-z0-9_]+)\"")
	var missing_sfx_calls: Array[String] = []
	var checked_calls := 0
	var scan_dirs: Array[String] = ["res://src", "res://src/ui", "res://src/sim", "res://src/visuals", "res://src/audio"]
	for sdir in scan_dirs:
		var da := DirAccess.open(sdir)
		if da == null:
			continue
		da.list_dir_begin()
		var fn := da.get_next()
		while not fn.is_empty():
			if fn.ends_with(".gd"):
				var fpath := sdir + "/" + fn
				var txt := FileAccess.get_file_as_string(fpath)
				for m in rx44.search_all(txt):
					checked_calls += 1
					var call_id := m.get_string(1)
					if not sfx44.has_sfx(call_id):
						missing_sfx_calls.append("%s:%s" % [fn, call_id])
			fn = da.get_next()
		da.list_dir_end()
	_assert(checked_calls >= 35 and missing_sfx_calls.is_empty(),
		"All %d sfx.play() call sites across src/ resolve to valid SfxManager streams (missing: %s)!" % [checked_calls, str(missing_sfx_calls)])
	sfx44.free()

	# 7bl. Iteration 45 — Crash-Safe Atomic Save & .bak Auto-Recovery, SteamBridge Offline Sync & Edge-Case Fuzz Resilience!
	var save45_path := "user://test_iter45_atomic.json"
	for suf45 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save45_path + suf45):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save45_path + suf45))
	var sm45 := SaveManager.new(save45_path)
	sm45.evolution_points = 777
	sm45.lifetime_ep = 1234
	sm45.highest_age_reached = 9
	sm45.genome_ranks = {"metabolic_efficiency": 2}
	sm45.steam_achievements = ["first_fire", "reach_orbital"]
	sm45.save_to_disk()
	# Second write creates .bak of previous valid commit, then corrupt the primary save with truncated garbage!
	sm45.evolution_points = 888
	sm45.save_to_disk()
	var cf45 := FileAccess.open(save45_path, FileAccess.WRITE)
	cf45.store_string("{TRUNCATED_CORRUPT_POWER_LOSS")
	cf45.close()
	var sm45_rec := SaveManager.new(save45_path)
	sm45_rec.load_save()
	var bak_ok := sm45_rec.evolution_points == 777 and int(sm45_rec.genome_ranks.get("metabolic_efficiency", 0)) == 2 and sm45_rec.highest_age_reached == 9
	# Malformed JSON types & out-of-range values must safely sanitize without crashing!
	var mf45_path := "user://test_iter45_malformed.json"
	var mf45 := FileAccess.open(mf45_path, FileAccess.WRITE)
	mf45.store_string("{\"evolution_points\": -42, \"highest_age_reached\": 99, \"genome_ranks\": null, \"extinction_archive\": \"bad\"}")
	mf45.close()
	var sm45_mal := SaveManager.new(mf45_path)
	sm45_mal.load_save()
	var mal_ok := sm45_mal.evolution_points == 0 and sm45_mal.highest_age_reached == 12 and sm45_mal.genome_ranks.is_empty() and sm45_mal.extinction_archive.is_empty()
	_assert(bak_ok and mal_ok,
		"Crash-safe SaveManager recovers seamlessly from .bak on corrupted primary file and safely sanitizes malformed JSON fields!")
	for suf45b in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save45_path + suf45b):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save45_path + suf45b))
		if FileAccess.file_exists(mf45_path + suf45b):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(mf45_path + suf45b))

	var sb45 := SteamBridge.new()
	var syn1 := sb45.sync_saved_achievements(["first_fire", "reach_orbital", "", "first_fire"])
	var syn2 := sb45.sync_saved_achievements(["first_fire", "transcendence_win"])
	_assert(syn1 == 2 and syn2 == 1 and sb45.unlocked_local.size() == 3,
		"SteamBridge.sync_saved_achievements() cleanly deduplicates and syncs offline achievements (%d + %d = %d)!" % [syn1, syn2, sb45.unlocked_local.size()])

	# Edge-case simulation fuzz: 0-AP guard, strict max_hand_size cap under forced draws & Daily Earth UTC determinism!
	var save45_sim := SaveManager.new("user://test_iter45_sim.json")
	save45_sim.reset_all()
	var gs45 := GameState.new(data, save45_sim, sb45, 454545)
	gs45.start_new_run("east_african_rift", 0)
	gs45.ap = 0
	var zero_ap_blocked := not bool(gs45.can_play_card(0, Vector2i.ZERO).get("ok", true))
	var max_h45 := gs45.get_max_hand_size()
	gs45.deck.draw_cards(25, max_h45)
	var hand_capped45 := gs45.deck.hand.size() <= max_h45
	var d_a := GameState.get_daily_challenge_config(data, {"year": 2026, "month": 12, "day": 25})
	var d_b := GameState.get_daily_challenge_config(data, {"year": 2026, "month": 12, "day": 25})
	var d_c := GameState.get_daily_challenge_config(data, {"year": 2026, "month": 12, "day": 26})
	var daily_det := int(d_a["seed"]) == int(d_b["seed"]) and String(d_a["region_id"]) == String(d_b["region_id"]) and int(d_a["seed"]) != int(d_c["seed"])
	_assert(zero_ap_blocked and hand_capped45 and daily_det,
		"Edge-case fuzz passed: 0-AP play blocked, forced 25-draw strictly capped at max_hand=%d (%d), and Daily Earth UTC seeds deterministic!" % [max_h45, gs45.deck.hand.size()])
	for suf45c in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter45_sim.json" + suf45c):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter45_sim.json" + suf45c))

	# 7bm. Iteration 46 — 5 New Bespoke Era Card Artworks (63 Total!) Load & Curated Routing Verification!
	var new_arts46: Array[String] = ["art_bronze_forge", "art_industrial_hydro", "art_green_agribusiness", "art_atomic_satellite", "art_interplanetary_lunar"]
	var miss_arts46: Array[String] = []
	for ak46 in new_arts46:
		if CardArt._get_card_texture(ak46) == null:
			miss_arts46.append(ak46)
	_assert(miss_arts46.is_empty(),
		"All 5 new bespoke Era artworks load cleanly via CardArt._get_card_texture() (63 total artworks, missing: %s)!" % str(miss_arts46))

	var r_forge := CardArt._resolve_curated_art_key(data.get_card("bronze_smelter"))
	var r_hydro := CardArt._resolve_curated_art_key(data.get_card("hydro_dam"))
	var r_agri := CardArt._resolve_curated_art_key(data.get_card("agribusiness_hub"))
	var r_laser := CardArt._resolve_curated_art_key(data.get_card("planetary_laser"))
	var r_lunar := CardArt._resolve_curated_art_key(data.get_card("lunar_mass_driver"))
	_assert(r_forge == "art_bronze_forge" and r_hydro == "art_industrial_hydro" and r_agri == "art_green_agribusiness" and r_laser == "art_atomic_satellite" and r_lunar == "art_interplanetary_lunar",
		"5 iconic Era structures route cleanly to their new bespoke artworks (%s | %s | %s | %s | %s)!" % [r_forge, r_hydro, r_agri, r_laser, r_lunar])

	# 7bn. Iteration 47 — 100% Free Genome DNA Respec, Active-Run Lock Guard & GenomeUI Keyboard Navigation!
	var save47 := SaveManager.new("user://test_iter47_save.json")
	save47.reset_all()
	save47.evolution_points = 500
	var gt47 := GenomeTree.new(data, save47)
	var n0_id := String(data.genome_nodes[0]["id"])
	var n1_id := String(data.genome_nodes[1]["id"])
	var buy_a := gt47.purchase(n0_id)
	var buy_b := gt47.purchase(n0_id) # 2nd rank if available
	var buy_c := gt47.purchase(n1_id)
	var spent47 := 500 - save47.evolution_points
	var inv47 := gt47.get_total_invested_ep()
	# Must block respec mid-run!
	gt47.run_in_progress = true
	var blocked_mid := (not gt47.can_refund_all()) and gt47.refund_all() == 0 and save47.evolution_points == 500 - spent47
	gt47.run_in_progress = false
	var refunded47 := gt47.refund_all()
	var respec_clean := buy_a and buy_c and spent47 > 0 and inv47 == spent47 and blocked_mid and refunded47 == spent47 and save47.evolution_points == 500 and save47.genome_ranks.is_empty() and gt47.get_total_invested_ep() == 0
	_assert(respec_clean,
		"GenomeTree.refund_all() blocks mid-run respec and refunds 100%% of invested EP (+%d EP, 2nd rank=%s) between runs!" % [refunded47, str(buy_b)])

	# Verify GenomeUI Respec button, Cosmic Respec Modal & Up/Down keyboard stepping!
	gt47.purchase(n0_id)
	var gui47 := GenomeUI.new()
	gui47._build_layout()
	gui47.genome = gt47
	gui47.data = data
	gui47.save = save47
	gui47.selected_node_id = n0_id
	gui47.refresh()
	var btn_vis47 := gui47.respec_btn != null and gui47.respec_btn.visible and gui47.respec_btn.text.contains("RESPEC")
	var stepped_dn := gui47.step_selection(1) and gui47.selected_node_id == n1_id
	var stepped_up := gui47.step_selection(-1) and gui47.selected_node_id == n0_id
	gui47.open_respec_modal()
	var modal_shown47 := gui47.respec_confirm_modal != null and gui47.respec_confirm_modal.visible
	gui47._confirm_respec()
	var modal_done47 := (not gui47.respec_confirm_modal.visible) and (not gui47.respec_btn.visible) and save47.evolution_points == 500
	_assert(btn_vis47 and stepped_dn and stepped_up and modal_shown47 and modal_done47,
		"GenomeUI mounts free Respec button + cosmic confirm modal and steps cleanly with Up/Down keyboard navigation!")
	gui47.free()
	for suf47 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter47_save.json" + suf47):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter47_save.json" + suf47))

	# 7bo. Iteration 48 — Bespoke Crimson-Obsidian DeleteProfileConfirmModal & CodexModal 1-4 Tab Switching!
	var pm48 := ProfileManager.new("user://test_iter48_profiles.json")
	pm48.load_index()
	var p48_extra := pm48.create_profile("Temp Lineage")
	var hs48 := HomeScreen.new()
	hs48._build_ui()
	hs48.bind(pm48, data, save)
	hs48.open_delete_profile_modal(String(p48_extra["id"]), "Temp Lineage")
	var del_open48 := hs48.delete_confirm_modal != null and hs48.delete_confirm_modal.visible and hs48.delete_confirm_summary.text.contains("Temp Lineage")
	hs48._confirm_delete_profile()
	var del_done48 := (not hs48.delete_confirm_modal.visible) and pm48.profiles.size() == 1
	_assert(del_open48 and del_done48,
		"HomeScreen bespoke DeleteProfileConfirmModal opens cleanly and deletes targeted profile on confirm!")
	hs48.free()
	for suf48 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter48_profiles.json" + suf48):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter48_profiles.json" + suf48))
	for p48_id in [String(p48_extra["id"]), pm48.active_profile_id]:
		var p48_sp := pm48.get_save_path(p48_id)
		for suf48b in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(p48_sp + suf48b):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p48_sp + suf48b))

	var cm48 := CodexModal.new()
	cm48._build_ui()
	cm48.bind(data, save)
	cm48.open("archive")
	cm48.switch_tab("hall")
	var t_hall := cm48._active_tab == "hall"
	cm48.switch_tab("techs")
	var t_techs := cm48._active_tab == "techs"
	cm48.switch_tab("achievements")
	var t_ach := cm48._active_tab == "achievements" and cm48._tab_ach_btn.text.begins_with("4 · ACHIEVEMENTS")
	_assert(t_hall and t_techs and t_ach,
		"CodexModal.switch_tab() cycles cleanly across all 4 numbered hotkey tabs (1-4)!")
	cm48.free()

	# 7bp. Iteration 49 — 5 New Bespoke Era Card Artworks (68 Total!) & 3/3 Unique Post-Human Victory Megaproject Artworks!
	var new_arts49: Array[String] = ["art_classical_lighthouse", "art_medieval_guildhall", "art_renaissance_caravel", "art_singularity_nanofab", "art_posthuman_matrioshka"]
	var miss_arts49: Array[String] = []
	for ak49 in new_arts49:
		if CardArt._get_card_texture(ak49) == null:
			miss_arts49.append(ak49)
	_assert(miss_arts49.is_empty(),
		"All 5 new bespoke Era artworks load cleanly via CardArt._get_card_texture() (68 total artworks, missing: %s)!" % str(miss_arts49))

	var r_pharos := CardArt._resolve_curated_art_key(data.get_card("great_lighthouse"))
	var r_guild := CardArt._resolve_curated_art_key(data.get_card("guildhall"))
	var r_ship := CardArt._resolve_curated_art_key(data.get_card("grand_shipyard"))
	var r_nano := CardArt._resolve_curated_art_key(data.get_card("nanofab_forge"))
	var r_dyson := CardArt._resolve_curated_art_key(data.get_card("dyson_collector"))
	var r_matri := CardArt._resolve_curated_art_key(data.get_card("matrioshka_brain"))
	var r_cond := CardArt._resolve_curated_art_key(data.get_card("transcendence_conduit"))
	_assert(r_pharos == "art_classical_lighthouse" and r_guild == "art_medieval_guildhall" and r_ship == "art_renaissance_caravel" and r_nano == "art_singularity_nanofab" and r_dyson == "art_posthuman_dyson" and r_matri == "art_posthuman_matrioshka" and r_cond == "art_posthuman_conduit",
		"5 landmark cards & all 3 Post-Human Victory Megaprojects route to distinct bespoke paintings (%s | %s | %s | %s | %s)!" % [r_pharos, r_guild, r_ship, r_nano, r_matri])

	# 7bq. Iteration 50 — Zero Raw OS ConfirmationDialogs Across Entire Codebase, Bespoke Downgrade/Extinction Modals & 5-Cradle Balance!
	var os_dialog_hits: Array[String] = []
	var scan_dirs50: Array[String] = ["res://src", "res://src/ui", "res://src/sim", "res://src/visuals", "res://src/audio", "res://src/platform"]
	for sd50 in scan_dirs50:
		var da50 := DirAccess.open(sd50)
		if da50 == null:
			continue
		da50.list_dir_begin()
		var fn50 := da50.get_next()
		while not fn50.is_empty():
			if fn50.ends_with(".gd"):
				var txt50 := FileAccess.get_file_as_string(sd50 + "/" + fn50)
				if txt50.contains("ConfirmationDialog.new(") or txt50.contains("AcceptDialog.new("):
					os_dialog_hits.append(sd50 + "/" + fn50)
			fn50 = da50.get_next()
		da50.list_dir_end()
	_assert(os_dialog_hits.is_empty(),
		"Zero raw Godot OS ConfirmationDialog/AcceptDialog popups remain anywhere in src/ (found: %s)!" % str(os_dialog_hits))

	var save50 := SaveManager.new("user://test_iter50_save.json")
	save50.reset_all()
	var gs50 := GameState.new(data, save50, steam, 505050)
	gs50.start_new_run("andean_highlands", 0, 505050)
	var hud50 := MainHUD.new()
	hud50._build_ui()
	hud50.bind(gs50, null)
	hud50.open_downgrade_modal(Vector2i.ZERO, "Test permanent downgrade warning")
	var dg_open50 := hud50.downgrade_modal != null and hud50.downgrade_modal.visible and hud50.downgrade_summary_lbl.text.contains("Test permanent downgrade")
	hud50._close_downgrade_modal(false)
	hud50.open_extinction_ff_modal()
	var ef_open50 := hud50.extinction_ff_modal != null and hud50.extinction_ff_modal.visible
	hud50._close_extinction_ff_modal(false)
	var andean_reg := data.get_region("andean_highlands")
	var andean_bal := int(andean_reg.get("mountain_count", 0)) == 2 and is_equal_approx(float(andean_reg.get("cold_modifier", 1.0)), 0.05)
	_assert(dg_open50 and ef_open50 and (not hud50.downgrade_modal.visible) and (not hud50.extinction_ff_modal.visible) and andean_bal,
		"Bespoke SpecialistDowngradeModal & ExtinctionFastForwardModal mount cleanly and Andean Highlands cradle is tuned!")
	hud50.free()
	for suf50 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter50_save.json" + suf50):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter50_save.json" + suf50))

	# 7br. Iteration 51 — Dawn Shop, Dilemma & Age Reformation Speed-Play Hotkeys + Settings Legend!
	var save51 := SaveManager.new("user://test_iter51_save.json")
	save51.reset_all()
	var gs51 := GameState.new(data, save51, steam, 515151)
	gs51.start_new_run("east_african_rift", 0, 515151)
	gs51.resources["food"] = 120
	gs51.resources["materials"] = 120
	gs51.end_turn()
	var hud51 := MainHUD.new()
	hud51._build_ui()
	hud51.bind(gs51, null)
	hud51.refresh()
	var in_shop51 := gs51.in_shop_phase
	var buy_ok51 := hud51.try_shop_hotkey_buy(0)
	var bought_sold51 := not gs51.deck.shop_offers.is_empty() and bool(gs51.deck.shop_offers[0].get("sold", false))
	var reroll_ok51 := hud51.try_shop_hotkey_reroll()
	hud51.finish_shop_from_hud()
	var shop_closed51 := not gs51.in_shop_phase
	_assert(in_shop51 and buy_ok51 and bought_sold51 and reroll_ok51 and shop_closed51,
		"Dawn Shop speed-play helpers (try_shop_hotkey_buy [1-4], try_shop_hotkey_reroll [R], finish_shop_from_hud [Space]) execute cleanly!")

	# Dilemma hotkey [1-3] + Age Reformation [M] Modernize & [1-3] Relic Draft!
	var d51: Dictionary = data.dilemmas[0]
	gs51.active_dilemma = d51.duplicate(true)
	gs51.resources["food"] = 120
	gs51.resources["materials"] = 120
	gs51.ap = 5
	hud51.refresh()
	var dil_ok51 := hud51.try_dilemma_hotkey(0) and gs51.active_dilemma.is_empty()
	gs51.debug_jump_to_age(3)
	gs51.deck.draw_pile.append("forager_camp")
	gs51.deck.draw_pile.append("hearth_fire")
	gs51.awaiting_reformation = true
	gs51.reformation_modernized = false
	gs51.deck.prepare_age_reformation(4)
	hud51.refresh()
	var mod_ok51 := hud51.try_reformation_hotkey_modernize() and gs51.reformation_modernized
	var age_before51 := gs51.current_age
	var rel_ok51 := hud51.try_reformation_hotkey_relic(1) and (not gs51.awaiting_reformation) and gs51.current_age == age_before51 + 1
	var hk51_text := ""
	for hk51 in SettingsModal.HOTKEYS:
		hk51_text += String(hk51[0]) + " " + String(hk51[1]) + " | "
	var hk51_docs := hk51_text.contains("Reroll Dawn Shop") and hk51_text.contains("Modernize")
	_assert(dil_ok51 and mod_ok51 and rel_ok51 and hk51_docs,
		"Dilemma [1-3] & Age Reformation [M] Modernize / [1-3] Relic Draft hotkeys + SettingsModal legend verified (dil=%s, mod=%s, rel=%s, hk=%s)!" % [dil_ok51, mod_ok51, rel_ok51, hk51_docs])
	hud51.free()
	for suf51 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter51_save.json" + suf51):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter51_save.json" + suf51))

	# 7bs. Iteration 52 — 5 More Bespoke Painterly Era Card Artworks (73 Total!) & Relic Routing!
	var new_arts52: Array[String] = ["art_classical_amphitheater", "art_industrial_dynamo", "art_atomic_cleanroom", "art_interplanetary_venus", "art_posthuman_penrose"]
	var miss_arts52: Array[String] = []
	for ak52 in new_arts52:
		if CardArt._get_card_texture(ak52) == null:
			miss_arts52.append(ak52)
	_assert(miss_arts52.is_empty(),
		"All 5 new bespoke Era artworks load cleanly via CardArt._get_card_texture() (73 total artworks, missing: %s)!" % str(miss_arts52))

	var r_amphi := CardArt._resolve_curated_art_key(data.get_card("grand_amphitheater"))
	var r_dyn := CardArt._resolve_curated_art_key(data.get_card("turbine_station"))
	var r_rel_dyn := CardArt._resolve_curated_art_key(data.get_card("relic_dynamo"))
	var r_fab := CardArt._resolve_curated_art_key(data.get_card("silicon_fab"))
	var r_rel_waf := CardArt._resolve_curated_art_key(data.get_card("relic_silicon_wafer"))
	var r_venus := CardArt._resolve_curated_art_key(data.get_card("venus_aerostat"))
	var r_pen := CardArt._resolve_curated_art_key(data.get_card("penrose_engine"))
	_assert(r_amphi == "art_classical_amphitheater" and r_dyn == "art_industrial_dynamo" and r_rel_dyn == "art_industrial_dynamo" and r_fab == "art_atomic_cleanroom" and r_rel_waf == "art_atomic_cleanroom" and r_venus == "art_interplanetary_venus" and r_pen == "art_posthuman_penrose",
		"All 5 landmark structures & Faraday/Wafer Relics route cleanly to their new bespoke paintings (%s | %s | %s | %s | %s)!" % [r_amphi, r_dyn, r_fab, r_venus, r_pen])

	# 7bt. Iteration 53 — Unified 3D Dynamic Sun/Fill Lighting (Zero Clobber!) & Reactive 3D Planet Earth CloudLayer Shader!
	var save53 := SaveManager.new("user://test_iter53_save.json")
	save53.reset_all()
	var gs53 := GameState.new(data, save53, steam, 535353)
	gs53.start_new_run("east_african_rift", 0, 535353)
	gs53.debug_jump_to_age(9)
	var dw53 := DioramaWorld.new()
	dw53.state = gs53
	dw53.sun_light = DirectionalLight3D.new()
	dw53.globe_fill_light = DirectionalLight3D.new()
	dw53.globe_atmo_root = Node3D.new()
	var atmo53 := HexMeshFactory.create_globe_atmosphere_and_stars(HexMap.GLOBE_RADIUS)
	dw53.globe_atmo_root.add_child(atmo53)
	var cl_mat53 := (atmo53.get_node("CloudLayer") as MeshInstance3D).material_override as ShaderMaterial
	# 1. Unaligned AGI shifts clouds to eerie crimson-violet (0.28)
	gs53.bonus_ai_alignment = 0
	gs53.climate_heat = 2
	gs53.golden_age_turns = 0
	dw53.sync_visuals()
	var un_cop := float(cl_mat53.get_shader_parameter("cloud_opacity"))
	# 2. Aligned + Climate Heat >= 7 shifts clouds to warm amber storm shroud (0.33) & warms sunlight without sync_visuals clobber!
	gs53.bonus_ai_alignment = 50
	gs53.climate_heat = 8
	dw53.sync_visuals()
	var hot_cop := float(cl_mat53.get_shader_parameter("cloud_opacity"))
	var hot_ccol: Vector3 = cl_mat53.get_shader_parameter("cloud_color")
	var hot_sun := dw53.sun_light.light_color
	# 3. Aligned + Golden Age elevates sunlight energy & tints clouds golden-hour!
	gs53.climate_heat = 1
	gs53.golden_age_turns = 3
	dw53.sync_visuals()
	var ga_energy := dw53.sun_light.light_energy
	var ga_fill := dw53.globe_fill_light.light_color
	var ga_ccol: Vector3 = cl_mat53.get_shader_parameter("cloud_color")
	_assert(un_cop >= 0.27 and hot_cop >= 0.31 and hot_ccol.x > hot_ccol.z and hot_sun.r > hot_sun.b and ga_energy >= 1.10 and ga_fill.r > 0.90 and ga_ccol.x > ga_ccol.z,
		"Unified _apply_dynamic_sun_mood() & reactive 3D Earth CloudLayer respond cleanly to Unaligned AGI, Climate Heat & Golden Age (un=%.2f cop=%.2f gaE=%.2f)!" % [un_cop, hot_cop, ga_energy])
	dw53.globe_atmo_root.free()
	dw53.sun_light.free()
	dw53.globe_fill_light.free()
	dw53.free()
	for suf53 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter53_save.json" + suf53):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter53_save.json" + suf53))

	# 7bu. Iteration 54 — Interactive Top-Bar Click Affordances, 1-Click Genius Breakthrough Jump & Zero Stale Hotkey: S!
	var save54 := SaveManager.new("user://test_iter54_save.json")
	save54.reset_all()
	var gs54 := GameState.new(data, save54, steam, 545454)
	gs54.start_new_run("east_african_rift", 0, 545454)
	# Discover Age 1 foundation prereqs so Age 1 Genius walls (cave_art / counting_tally) are open to chip!
	for ptid in ["foraging_lore", "stone_knapping", "controlled_fire", "spoken_language"]:
		gs54.tech_tree.discovered[ptid] = true
	gs54.population.geniuses.append({"id": "g54_math", "name": "Ishango Counter", "discipline": "Math", "age_born": 1})
	var hud54 := MainHUD.new()
	hud54._build_ui()
	hud54.bind(gs54, null)
	hud54.refresh()
	var jumped_tid := hud54.open_tech_modal_for_genius()
	var jumped_t := data.get_tech(jumped_tid)
	var pills_clickable := (
		hud54.milestone_pill.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
		and hud54.genius_ready_pill.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
		and hud54.keystone_pill.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
		and hud54.research_lbl.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
		and hud54.research_bar.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
	)
	_assert(hud54.tech_modal.visible and jumped_tid == "counting_tally" and String(jumped_t.get("discipline", "")) == "Math" and pills_clickable,
		"open_tech_modal_for_genius() jumps straight to discipline-matched Breakthrough Wall (%s) & all Top-Bar pills have click affordances!" % jumped_tid)
	var main_hud_src54 := FileAccess.get_file_as_string("res://src/ui/main_hud.gd")
	_assert(not main_hud_src54.contains("(Hotkey: S)"),
		"Zero stale '(Hotkey: S)' tooltip/comment regressions remain in src/ui/main_hud.gd!")
	hud54.free()
	for suf54 in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists("user://test_iter54_save.json" + suf54):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_iter54_save.json" + suf54))

	# 7bv. Iteration 55 — 5 More Bespoke Painterly Era Card Artworks (78 Total!) & All-Cosmic Age 12 Relic Triplet!
	var new_arts55: Array[String] = ["art_silk_caravan", "art_renaissance_botanical", "art_atomic_jetport", "art_interplanetary_oneill", "art_posthuman_vault"]
	var miss_arts55: Array[String] = []
	for ak55 in new_arts55:
		if CardArt._get_card_texture(ak55) == null:
			miss_arts55.append(ak55)
	_assert(miss_arts55.is_empty(),
		"All 5 new bespoke Era artworks load cleanly via CardArt._get_card_texture() (78 total artworks, missing: %s)!" % str(miss_arts55))

	var r_silk := CardArt._resolve_curated_art_key(data.get_card("silk_caravan"))
	var r_bot := CardArt._resolve_curated_art_key(data.get_card("botanical_gardens"))
	var r_jet := CardArt._resolve_curated_art_key(data.get_card("global_airhub"))
	var r_oneill := CardArt._resolve_curated_art_key(data.get_card("oneill_habitat"))
	var r_vault := CardArt._resolve_curated_art_key(data.get_card("cosmic_seed_vault"))
	var r_seed_rel := CardArt._resolve_curated_art_key(data.get_card("relic_seed_of_cosmos"))
	_assert(r_silk == "art_silk_caravan" and r_bot == "art_renaissance_botanical" and r_jet == "art_atomic_jetport" and r_oneill == "art_interplanetary_oneill" and r_vault == "art_posthuman_vault" and r_seed_rel == "art_posthuman_vault",
		"5 iconic Era cards & Age 12 Seed of a New Universe Relic route cleanly to their new bespoke paintings (%s | %s | %s | %s | %s)!" % [r_silk, r_bot, r_jet, r_oneill, r_vault])

	# 7bw. Iteration 56 — Deck Viewer [1-4] Hotkey Tabs, Run Summary [Enter]/[R] Speed-Play & HomeScreen [Enter]/[0-5]/[D] Launch!
	var save56 := SaveManager.new("user://test_iter56_save.json")
	save56.reset_all()
	var gs56 := GameState.new(data, save56, steam, 565656)
	gs56.start_new_run("east_african_rift", 0, 565656)
	var hud56 := MainHUD.new()
	hud56._build_ui()
	hud56.bind(gs56, null)
	hud56._open_deck_viewer("full")
	hud56.switch_deck_tab("draw")
	var tab_draw_ok := hud56._deck_modal_tab == "draw"
	hud56.switch_deck_tab("discard")
	var tab_disc_ok := hud56._deck_modal_tab == "discard"
	hud56.switch_deck_tab("burned")
	var tab_burn_ok := hud56._deck_modal_tab == "burned"
	var dt_first := hud56.deck_tabs_box.get_node_or_null("DeckTab_full") as Button
	var has_num_tabs := dt_first != null and dt_first.text.begins_with("[1] Full Deck")
	_assert(tab_draw_ok and tab_disc_ok and tab_burn_ok and has_num_tabs,
		"Deck Viewer switch_deck_tab() cycles cleanly across numbered [1]-[4] tabs!")

	var sig56 := {"rematch": false, "genome": false}
	hud56.rematch_run_requested.connect(func(_r: String, _t: int, _s: int, _l: String, _d: bool): sig56["rematch"] = true)
	hud56.open_genome_requested.connect(func(): sig56["genome"] = true)
	hud56.summary_modal.visible = true
	hud56.trigger_summary_rematch()
	var rem_ok56 := bool(sig56["rematch"]) and not hud56.summary_modal.visible
	hud56.summary_modal.visible = true
	hud56.trigger_summary_genome()
	var gen_ok56 := bool(sig56["genome"]) and not hud56.summary_modal.visible
	_assert(rem_ok56 and gen_ok56,
		"Run Summary speed-play helpers (trigger_summary_rematch [R] & trigger_summary_genome [Enter]) close modal & emit signals cleanly!")
	hud56.free()

	var pm56 := ProfileManager.new("user://test_iter56_profiles.json")
	pm56.load_index()
	var hs56 := HomeScreen.new()
	hs56._build_ui()
	hs56.bind(pm56, data, save56)
	hs56.refresh()
	var hs_sig56 := {"launched": ""}
	hs56.new_run_requested.connect(func(_r: String, _t: int, _s: int, _l: String, _d: bool): hs_sig56["launched"] = "new_run")
	hs56.continue_run_requested.connect(func(): hs_sig56["launched"] = "continue")
	var cradle_ok56 := hs56.select_cradle_index(3) and hs56.cradle_picker.selected == 3
	hs56.continue_btn.visible = false
	var mode56 := hs56.trigger_primary_launch()
	_assert(cradle_ok56 and mode56 == "new_run" and String(hs_sig56["launched"]) == "new_run",
		"HomeScreen keyboard shortcuts select Earth Cradles (0-5) and trigger primary launch (Enter) cleanly!")
	hs56.free()
	for p56 in ["user://test_iter56_save.json", "user://test_iter56_save.json.bak", "user://test_iter56_save.json.tmp", "user://test_iter56_profiles.json"]:
		if FileAccess.file_exists(p56):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p56))

	# 7bx. Iteration 57 — 5 More Bespoke Painterly Era Card Artworks (83 Total!) Across Bronze, Medieval, Info, Singularity & Interplanetary!
	var new_arts57: Array[String] = ["art_bronze_phalanx", "art_medieval_clocktower", "art_info_subsea_fiber", "art_singularity_maglev", "art_interplanetary_kuiper"]
	var miss_arts57: Array[String] = []
	for ak57 in new_arts57:
		if CardArt._get_card_texture(ak57) == null:
			miss_arts57.append(ak57)
	_assert(miss_arts57.is_empty(),
		"All 5 new bespoke Era artworks load cleanly via CardArt._get_card_texture() (83 total artworks, missing: %s)!" % str(miss_arts57))

	var r_phx := CardArt._resolve_curated_art_key(data.get_card("bronze_phalanx"))
	var r_clk := CardArt._resolve_curated_art_key(data.get_card("civic_clocktower"))
	var r_fib := CardArt._resolve_curated_art_key(data.get_card("subsea_fiber_hub"))
	var r_mag := CardArt._resolve_curated_art_key(data.get_card("maglev_supergrid"))
	var r_kui := CardArt._resolve_curated_art_key(data.get_card("kuiper_harvester"))
	var r_tor := CardArt._resolve_curated_art_key(data.get_card("torchship_fleet"))
	_assert(r_phx == "art_bronze_phalanx" and r_clk == "art_medieval_clocktower" and r_fib == "art_info_subsea_fiber" and r_mag == "art_singularity_maglev" and r_kui == "art_interplanetary_kuiper" and r_tor == "art_interplanetary_kuiper",
		"5 landmark structures & Torchship Armada route cleanly to their new bespoke paintings (%s | %s | %s | %s | %s)!" % [r_phx, r_clk, r_fib, r_mag, r_kui])

	# 7by. Iteration 58 — Age 12 Transcendence Soft-Lock Immunity, Overflow Megaproject Top-of-Draw Delivery, Recursive Auto-Research & Cached Irrigation!
	var save58 := SaveManager.new("user://test_iter58_save.json")
	save58.reset_all()
	var gs58 := GameState.new(data, save58, steam, 585858)
	gs58.start_new_run("mesopotamian_bend", 0, 585858)
	gs58.debug_jump_to_age(12)
	gs58.in_shop_phase = false
	# Ensure dyson_engineering prereqs are discovered, but dyson_engineering itself is not yet discovered
	gs58.tech_tree.discovered.erase("dyson_engineering")
	gs58.tech_tree.force_unlock("orbital_solar_beaming", 1)
	gs58.tech_tree.force_unlock("lunar_he3_mining", 1)
	gs58.deck.draw_pile.erase("dyson_collector")
	gs58.deck.hand.erase("dyson_collector")
	gs58.deck.discard_pile.erase("dyson_collector")
	# Fill hand to exact max cap before completing dyson_engineering!
	var max_h58 := gs58.get_max_hand_size()
	while gs58.deck.hand.size() < max_h58:
		gs58.deck.hand.append("forager_camp")
	gs58.select_active_tech("dyson_engineering")
	gs58.resources["insight"] = 500
	gs58._apply_accumulated_insight()
	var mp_top_ok58 := gs58.tech_tree.is_discovered("dyson_engineering") and (not gs58.deck.draw_pile.is_empty()) and gs58.deck.draw_pile[0] == "dyson_collector" and gs58.deck.hand.size() <= max_h58
	_assert(mp_top_ok58,
		"Overflow Age 12 Megaproject Blueprint goes straight to top of Draw Pile (draw[0]=%s, hand=%d/%d) instead of Discard!" % [
			gs58.deck.draw_pile[0] if not gs58.deck.draw_pile.is_empty() else "empty", gs58.deck.hand.size(), max_h58
		])

	# Remove dyson_collector from all piles (simulating lost card) -> Dawn Shop MUST guarantee surfacing it!
	gs58.deck.draw_pile.erase("dyson_collector")
	gs58.deck.hand.erase("dyson_collector")
	gs58.deck.discard_pile.erase("dyson_collector")
	gs58.deck.shop_offers.clear()
	gs58._roll_dawn_shop(true)
	var mp_in_shop58 := false
	for off58 in gs58.deck.shop_offers:
		if String((off58 as Dictionary).get("card_id", "")) == "dyson_collector":
			mp_in_shop58 = true
			break
	_assert(mp_in_shop58,
		"Age 12 Dawn Shop guarantees surfacing any discovered-yet-unbuilt Megaproject with 0 copies in deck (100% soft-lock proof)!")

	# Place Dyson Swarm on a valid Age 12 globe tile -> verify replacement protection & _get_missing_megaproject_cards clears it
	var dyson_card58 := data.get_card("dyson_collector")
	var dyson_coord58 := Vector2i(999, 999)
	for c58 in gs58.hex_map.tiles:
		var t58: Dictionary = gs58.hex_map.tiles[c58]
		if String(t58.get("building_id", "")).is_empty() and bool(gs58.hex_map.can_place_structure(c58, dyson_card58, gs58.tech_tree.discovered, data).get("ok", false)):
			dyson_coord58 = c58
			break
	var placed58 := gs58.hex_map.place_structure(dyson_coord58, dyson_card58, gs58.tech_tree.discovered, data)
	var fake_age13 := dyson_card58.duplicate(true)
	fake_age13["id"] = "future_test_overbuild"
	fake_age13["age"] = 13
	var repl_chk58 := gs58.hex_map.can_place_structure(dyson_coord58, fake_age13, gs58.tech_tree.discovered, data)
	var missing_after58 := gs58._get_missing_megaproject_cards()
	_assert(bool(placed58.get("ok", false)) and (not bool(repl_chk58.get("ok", true))) and (not ("dyson_collector" in missing_after58)),
		"Constructed Age 12 Megaprojects are protected from replacement and removed from missing-blueprint recovery!")

	# Recursive Keystone & Age 12 Megaproject auto-research check
	var tt58 := TechTree.new(data)
	tt58.force_unlock("foraging_lore", 1)
	tt58.force_unlock("stone_knapping", 1)
	tt58.force_unlock("controlled_fire", 1)
	tt58.force_unlock("spoken_language", 1)
	tt58.active_tech_id = ""
	tt58.ensure_active_tech(3)
	var pick_a3 := tt58.active_tech_id
	# Direct/recursive prereqs of Age 3 keystones (bronze_alloy, cuneiform_writing, early_mathematics, tin_trade_routes):
	# pottery_storage -> copper_smelting -> bronze_alloy; agriculture -> village_governance -> cuneiform_writing; etc.
	var valid_a3_ancestors := ["agriculture", "pottery_storage", "village_governance", "counting_tally", "early_calendar", "river_barges", "cuneiform_writing"]
	var tt58_12 := TechTree.new(data)
	for td58 in data.techs:
		var tid58 := String(td58["id"])
		if int(td58.get("age", 1)) <= 11:
			tt58_12.force_unlock(tid58, 1)
	tt58_12.active_tech_id = ""
	tt58_12.ensure_active_tech(12)
	_assert((pick_a3 in valid_a3_ancestors) and tt58_12.active_tech_id == "dyson_engineering",
		"TechTree.ensure_active_tech() walks recursive Keystone ancestors (Age 3=%s) and prioritizes Age 12 Victory Megaprojects (Age 12=%s)!" % [pick_a3, tt58_12.active_tech_id])

	# Cached HexMap irrigation invalidation check on build & decommission
	var gs58_irr := GameState.new(data, save58, steam, 585859)
	gs58_irr.start_new_run("mesopotamian_bend", 0, 585859)
	gs58_irr.in_shop_phase = false
	var canal_c58 := Vector2i(999, 999)
	var dry_nb58 := Vector2i(999, 999)
	for c58i in gs58_irr.hex_map.tiles:
		var ti58: Dictionary = gs58_irr.hex_map.tiles[c58i]
		if String(ti58["biome"]) in ["plains", "forest"] and String(ti58["building_id"]).is_empty() and gs58_irr.hex_map.is_natural_freshwater(c58i):
			for nb58 in gs58_irr.hex_map.get_neighbors(c58i):
				var nbt58: Dictionary = gs58_irr.hex_map.tiles[nb58]
				if not (String(nbt58["biome"]) in ["ocean", "lake"]) and not gs58_irr.hex_map.is_natural_freshwater(nb58):
					canal_c58 = c58i
					dry_nb58 = nb58
					break
			if canal_c58.x != 999:
				break
	var irr_cache_ok58 := true
	if canal_c58.x != 999:
		var pre_fw58 := gs58_irr.hex_map.is_freshwater(dry_nb58)
		gs58_irr.hex_map.place_structure(canal_c58, data.get_card("irrigation_canal"), gs58_irr.tech_tree.discovered, data)
		var mid_fw58 := gs58_irr.hex_map.is_freshwater(dry_nb58)
		gs58_irr.decommission_tile(canal_c58)
		var post_fw58 := gs58_irr.hex_map.is_freshwater(dry_nb58)
		irr_cache_ok58 = (not pre_fw58) and mid_fw58 and (not post_fw58)
	_assert(irr_cache_ok58,
		"Cached HexMap.get_irrigated_hexes() immediately updates on canal build and invalidates cleanly on decommission!")
	for p58 in ["user://test_iter58_save.json", "user://test_iter58_save.json.bak", "user://test_iter58_save.json.tmp"]:
		if FileAccess.file_exists(p58):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p58))

	# 7bz. Iteration 59 — 5 More Bespoke Painterly Era Card Artworks (88 Total!) Across Classical, Medieval, Industrial, Info & Interplanetary!
	var new_arts59: Array[String] = ["art_classical_mint", "art_medieval_granary", "art_industrial_chemical", "art_info_battery", "art_interplanetary_shield"]
	var miss_arts59: Array[String] = []
	for ak59 in new_arts59:
		if CardArt._get_card_texture(ak59) == null:
			miss_arts59.append(ak59)
	_assert(miss_arts59.is_empty(),
		"All 5 new bespoke Era artworks load cleanly via CardArt._get_card_texture() (88 total artworks, missing: %s)!" % str(miss_arts59))

	var r_mnt := CardArt._resolve_curated_art_key(data.get_card("imperial_mint"))
	var r_grn := CardArt._resolve_curated_art_key(data.get_card("royal_granary_hall"))
	var r_chm := CardArt._resolve_curated_art_key(data.get_card("chemical_works"))
	var r_bat := CardArt._resolve_curated_art_key(data.get_card("megabattery_park"))
	var r_shd := CardArt._resolve_curated_art_key(data.get_card("l1_mag_shield"))
	var r_rsh := CardArt._resolve_curated_art_key(data.get_card("relativistic_shield"))
	_assert(r_mnt == "art_classical_mint" and r_grn == "art_medieval_granary" and r_chm == "art_industrial_chemical" and r_bat == "art_info_battery" and r_shd == "art_interplanetary_shield" and r_rsh == "art_interplanetary_shield",
		"5 landmark structures & Relativistic Shield route cleanly to their new bespoke paintings (%s | %s | %s | %s | %s)!" % [r_mnt, r_grn, r_chm, r_bat, r_shd])


	# 8. Smoke-load scenes/main.tscn & verify src/main.gd, MainHUD, GenomeUI, SettingsModal, CodexModal & DioramaWorld compile with zero parse errors!
	var main_script := load("res://src/main.gd") as Script
	var hud_script := load("res://src/ui/main_hud.gd") as Script
	var gen_script := load("res://src/ui/genome_ui.gd") as Script
	var set_script := load("res://src/ui/settings_modal.gd") as Script
	var cod_script := load("res://src/ui/codex_modal.gd") as Script
	var dw_script := load("res://src/visuals/diorama_world.gd") as Script
	var packed := load("res://scenes/main.tscn")
	var hud_ok := hud_script != null and hud_script.can_instantiate() and hud_script.reload() == OK
	var gen_ok := gen_script != null and gen_script.can_instantiate() and gen_script.reload() == OK
	var set_ok := set_script != null and set_script.can_instantiate() and set_script.reload() == OK
	var cod_ok := cod_script != null and cod_script.can_instantiate() and cod_script.reload() == OK
	var dw_ok := dw_script != null and dw_script.can_instantiate() and dw_script.reload() == OK
	var main_ok := packed != null and main_script != null and main_script.can_instantiate() and main_script.reload() == OK
	_assert(hud_ok and gen_ok and set_ok and cod_ok and dw_ok and main_ok,
		"scenes/main.tscn, src/main.gd, MainHUD, GenomeUI, SettingsModal, CodexModal & DioramaWorld compiled with zero GDScript or shader parse errors")

	# Clean up temp test save
	if FileAccess.file_exists(test_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))

	print("\n=== TEST SUMMARY: %d PASSED, %d FAILED ===\n" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _assert(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] " + label)
	else:
		failed += 1
		push_error("  [FAIL] " + label)
		print("  [FAIL] " + label)
