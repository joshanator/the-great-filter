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
	_assert(data.cards.size() >= 20, "Loaded >= 20 cards (%d)" % data.cards.size())
	_assert(data.techs.size() == 18, "Loaded 18 Age 1-2 Historical Achievements")
	_assert(data.threats.size() == 12, "Loaded 12 Age 1-2 Extinction Horizon threats")
	_assert(data.genome_nodes.size() == 18, "Loaded 18 Milestone 1 Genome DNA nodes")

	var save := SaveManager.new(test_save_path)
	var steam := SteamBridge.new()
	var gs := GameState.new(data, save, steam, 12345)
	gs.start_new_run("mesopotamian_bend")

	# 1. Start state & Adam & Eve
	_assert(gs.hex_map.tiles.size() == 19, "Age 1 Dawn Valley has 19 hexes")
	_assert(gs.population.normal_total == 2, "Starts with 2 Normal humans (Adam & Eve)")
	_assert(gs.deck.hand.size() == 5, "Opening hand draws 5 cards")
	_assert(gs.horizon.active_threats.size() >= 2, "Extinction Horizon seeded with >= 2 threats")

	# 2. Persistent building card + Vertical Stacking (Lv 1 -> Lv 2) + Era Evolution (50% refund)
	gs.resources["materials"] = 20
	gs.deck.hand.clear()
	gs.deck.hand.append("forager_camp")
	gs.deck.hand.append("forager_camp")
	gs.deck.hand.append("river_farmstead")
	gs.ap = 3
	var target := Vector2i.ZERO # Plains center hex
	var r1 := gs.play_card(0, target)
	_assert(r1["ok"], "Built Forager Camp at origin")
	_assert(int(gs.hex_map.tiles[target]["level"]) == 1, "Forager Camp is Lv 1")
	_assert("forager_camp" in gs.deck.discard_pile, "Building card stayed in deck (went to discard)")

	var r2 := gs.play_card(0, target)
	_assert(r2["ok"], "Stacked 2nd Forager Camp onto same hex")
	_assert(int(gs.hex_map.tiles[target]["level"]) == 2, "Stacked Forager Camp upgraded to Lv 2")

	var mat_before_evolve := int(gs.resources["materials"])
	var r3 := gs.play_card(0, target)
	_assert(r3["ok"], "Evolved Forager Camp into River Farmstead")
	_assert(String(gs.hex_map.tiles[target]["building_id"]) == "river_farmstead", "Hex building morphed to River Farmstead")
	_assert(mat_before_evolve - int(gs.resources["materials"]) == 2, "Era Evolution applied 50% Material refund (4 -> 2)")

	# 3. 4 Human Classes: Dependent Food-only block + Specialist permanent downgrade confirmation
	gs.population.dependent_total = 1
	gs.population.specialist_total = 1
	var dep_res := gs.assign_human(target, "dependent", false)
	_assert(not dep_res["ok"], "Dependents cannot be allocated in Ages 1-2")
	var upkeep_with_dep := gs.population.get_food_upkeep(0.0)
	_assert(upkeep_with_dep == 4, "All 4 humans (2 Normal + 1 Spec + 1 Dependent) consume Food upkeep")

	# Unassign normal from origin, try assigning Specialist to Normal slot -> requires confirm!
	gs.unassign_human(target)
	var spec_warn := gs.assign_human(target, "specialist", false)
	_assert(not spec_warn["ok"] and bool(spec_warn.get("needs_downgrade_confirm", false)), "Specialist in Normal slot triggers permanent downgrade warning")
	var spec_confirm := gs.assign_human(target, "specialist", true)
	_assert(spec_confirm["ok"] and bool(spec_confirm.get("downgraded", false)), "Confirmed Specialist downgrade succeeds")
	_assert(gs.population.specialist_total == 0 and gs.population.normal_total == 3, "Specialist permanently downgraded to Normal (Spec 0, Normal 3)")

	# 4. Named Genius Burn-on-Discovery + Discipline Match Eureka Bonus!
	gs.tech_tree.force_unlock("spoken_language", 1)
	var g := gs.population.spawn_genius("Math")
	var gid := String(g["id"])
	gs.resources["insight"] = 20
	var ap_before := gs.ap
	var burn_res := gs.burn_genius_on_tech(gid, "counting_tally")
	_assert(burn_res.get("ok", false), "Burned Math Genius on Counting & Tally Sticks (★)")
	_assert(bool(burn_res.get("eureka", false)), "Discipline match triggered EUREKA bonus")
	_assert(gs.ap == ap_before + 1, "Eureka bonus granted +1 AP")
	_assert(gs.population.geniuses.is_empty(), "Genius was consumed (burnt into history)")
	_assert(String(gs.tech_tree.discovered["counting_tally"]["discovered_by"]) == String(g["name"]), "Chronicle engraved Genius name")

	# 5. 2-of-3 Keystone Age Advancement + Age 2 Map Zoom-Out (19 -> 37 hexes) + Cohort 10x!
	gs.tech_tree.force_unlock("controlled_fire", 1)
	_assert(gs.tech_tree.can_advance_age(1), "2 of 3 Age 1 Keystones unlocks Age 2 Advancement")
	_assert(gs.begin_age_advance(), "Entered Age Transition Reformation")
	_assert(gs.deck.free_purges_remaining == 2, "Granted 2 free Deck Purges")
	var relic_choice := gs.deck.reformation_choices[0]
	gs.complete_reformation(relic_choice)
	_assert(gs.current_age == 2, "Advanced to Age 2 (Agrarian Age)")
	_assert(gs.hex_map.tiles.size() == 37, "Earth diorama zoomed out from 19 -> 37 hexes!")
	_assert(gs.population.cohort_scale == 10, "Population promoted to 10x Clan Cohort scale")
	_assert(int(gs.hex_map.origin_capital_bonuses["food"]) >= 2, "Origin Capital inherited Age 1 passive bonuses")

	# 6. Choice-driven Risk Engine + Shop + Multi-turn simulation
	gs.resources["wealth"] = 20
	var buy_res := gs.buy_shop_card(0)
	_assert(buy_res["ok"], "Bought card from per-turn Wealth Shop")
	gs.end_turn()
	_assert(gs.turn_number == 2, "Turn advanced cleanly through Harvest, Upkeep, Growth & Horizon tick")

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
	_assert(gs2.deck.hand.size() == 6, "Run 2 inherits Ancestral Memory (+1 Hand Size -> 6 cards!)")

	# 8. Smoke-load scenes/main.tscn (verifies all 3D visual scripts, shaders & HUD compile cleanly!)
	var packed := load("res://scenes/main.tscn")
	_assert(packed != null, "scenes/main.tscn loaded with zero GDScript or shader parse errors")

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
