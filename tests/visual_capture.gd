extends Node

## Visual & Interactive E2E Verification Driver for The Great Filter.
## Captures real rendered screenshots and verifies:
##   - Floating over-hex staffing widgets (◀ 1/2 ▶) + real click unassign/assign
##   - Active Research strip & Visual Branching Tech Tree with Living Lead Genius
##   - 3D Human Genome Helix + real click on "◀ RETURN TO GAME (ESC)"!

var out_dir: String = "/tmp/tgf_verify"
var main_scene: Node


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main_scene = packed.instantiate()
	add_child(main_scene)
	call_deferred("_run_sequence")


func _run_sequence() -> void:
	await _wait_frames(30)
	var home: HomeScreen = main_scene.home_screen
	var hud: MainHUD = main_scene.main_hud
	var world: DioramaWorld = main_scene.diorama_world
	var state: GameState = main_scene.state

	# 0. Verify boot onto Home Screen + create a 2nd profile so multi-profile manager is visible!
	print("[VERIFY] Booted onto Home Screen: %s | Profiles: %d" % [str(home.visible), main_scene.profile_mgr.profiles.size()])
	if main_scene.profile_mgr.profiles.size() < 2:
		home.new_profile_input.text = "Hardcore Nomads"
		var create_btn := home.find_child("CreateProfileBtn", true, false) as Control
		if create_btn != null:
			_click_at(create_btn.get_global_rect().get_center())
			await _wait_frames(10)
	await _snap("00_home_screen.png")

	# Click "START NEW RUN" to launch Turn 1 on the 3D Earth Diorama!
	var new_run_btn := home.find_child("NewRunBtn", true, false) as Control
	if new_run_btn != null:
		_click_at(new_run_btn.get_global_rect().get_center())
		await _wait_frames(15)

	print("[VERIFY] Turn 1 skips Shop modal (expected false): %s | in_shop_phase=%s" % [str(hud.shop_modal.visible), str(state.in_shop_phase)])
	await _snap("01_turn1_start.png")

	# Verify hideable toggles: collapse Horizon, hide Labels, hide Hand -> spotless 3D map view!
	hud.horizon_visible = false
	hud.labels_visible = false
	hud.hand_visible = false
	hud._apply_panel_toggles()
	await _wait_frames(4)
	print("[VERIFY] Minimal View -> horizon=%s, labels=%s, hand=%s" % [str(hud.horizon_panel.visible), str(hud.labels_visible), str(hud.hand_center.visible)])
	await _snap("01b_minimal_toggles.png")

	# Verify expanded drawers: show Horizon + Tribal Actions + Chronicle Log + Hand + Labels
	hud.horizon_visible = true
	hud.tribal_visible = true
	hud.log_visible = true
	hud.labels_visible = true
	hud.hand_visible = true
	hud._apply_panel_toggles()
	await _wait_frames(4)
	await _snap("01c_expanded_drawers.png")

	# Reset to clean default layout for remaining captures
	hud.tribal_visible = false
	hud.log_visible = false
	hud._apply_panel_toggles()
	await _wait_frames(4)

	# Hover an unconquered DANGEROUS FAUNA tile to verify 3D beasts, floating DANGER % & resource badges, and crimson risk/payout tooltip!
	var orig_focus: Vector3 = world.cam_focus
	for c in state.hex_map.tiles:
		var fid := String(state.hex_map.tiles[c].get("feature", ""))
		if HexMap.is_dangerous_feature(fid):
			var dwp := HexMap.axial_to_world(c)
			dwp.y = float(state.hex_map.tiles[c]["elevation"])
			# Pan camera slightly so northern edge danger hexes sit cleanly below TopBar
			world.cam_focus = Vector3(dwp.x * 0.60, -0.35, dwp.z * 0.65)
			await _wait_frames(8)
			_hover_at(world.camera.unproject_position(dwp))
			await _wait_frames(10)
			print("[VERIFY] Dangerous fauna hover tooltip (%s): %s" % [fid, hud.hover_tooltip_lbl.text.replace("\n", " | ")])
			await _snap("02d_hover_dangerous_fauna.png")
			world.cam_focus = orig_focus
			await _wait_frames(6)
			break

	# Hover an UNUSABLE locked hex (Mountain or Desert) with no card armed to verify informative hover tooltip + 3D edge rivers/mountains/lakes!
	for c in state.hex_map.tiles:
		var b := String(state.hex_map.tiles[c]["biome"])
		if b == "mountain" or b == "desert":
			var lock_wp := HexMap.axial_to_world(c)
			lock_wp.y = float(state.hex_map.tiles[c]["elevation"])
			_hover_at(world.camera.unproject_position(lock_wp))
			await _wait_frames(10)
			print("[VERIFY] Locked terrain hover tooltip (%s): %s" % [b, hud.hover_tooltip_lbl.text.replace("\n", " | ")])
			await _snap("02c_hover_locked_terrain.png")
			break

	# Unlock Spoken Language BEFORE spawning a Genius, open Tech Tree & inspect Counting & Tally Sticks to verify purple-gold Genius lock!
	state.tech_tree.force_unlock("spoken_language", 1)
	state.state_changed.emit()
	await _wait_frames(6)
	var tech_btn_lock := hud.find_child("TechBtn", true, false) as Control
	if tech_btn_lock != null:
		_click_at(tech_btn_lock.get_global_rect().get_center())
		await _wait_frames(8)
		hud._inspected_tech_id = "counting_tally"
		hud._refresh_tech_modal()
		await _wait_frames(8)
		print("[VERIFY] Tech Tree Genius-locked button: visible=%s disabled=%s text=%s" % [str(hud.tech_action_btn.visible), str(hud.tech_action_btn.disabled), hud.tech_action_btn.text])
		await _snap("06a_tech_tree_genius_locked.png")
		hud.tech_modal.visible = false
		await _wait_frames(4)

	# Give 2 extra Normals & a Living Named Genius so we can visually inspect multi-slot 1/2 -> 2/2 & Tech Tree Eureka!
	state.population.normal_total = 4
	state.population.spawn_genius("Engineering")
	state.resources["materials"] = 12
	state.tech_tree.progress["controlled_fire"] = 4.0
	state.state_changed.emit()
	await _wait_frames(10)

	# Build a Structure AND stack it to Lv 2 so we show a crisp ◀ 1/2 ▶ floating widget!
	var s_idx := -1
	for i in range(state.deck.hand.size()):
		if String(state.data.get_card(state.deck.hand[i]).get("type", "")) == "STRUCTURE":
			s_idx = i
			break
	if s_idx >= 0:
		var cid := state.deck.hand[s_idx]
		var cdata := state.data.get_card(cid)
		var target := Vector2i.ZERO
		if not state.hex_map.can_place_structure(target, cdata, state.tech_tree.discovered)["ok"]:
			for c in state.hex_map.tiles:
				if state.hex_map.can_place_structure(c, cdata, state.tech_tree.discovered)["ok"]:
					target = c
					break
		# Click card to arm it!
		var card_ctrl: Control = hud.hand_box.get_child(s_idx)
		_click_at(card_ctrl.get_global_rect().get_center())
		await _wait_frames(8)

		# Hover an INVALID biome hex (if any) to verify red placement explanation tooltip!
		for c in state.hex_map.tiles:
			if not state.hex_map.can_place_structure(c, cdata, state.tech_tree.discovered)["ok"]:
				var inv_wp := HexMap.axial_to_world(c)
				inv_wp.y = float(state.hex_map.tiles[c]["elevation"])
				_hover_at(world.camera.unproject_position(inv_wp))
				await _wait_frames(8)
				print("[VERIFY] Invalid hex hover tooltip: " + hud.hover_tooltip_lbl.text.replace("\n", " | "))
				await _snap("02a_hover_invalid.png")
				break

		# Hover a VALID hex to verify green build preview tooltip, then click to build!
		var wp := HexMap.axial_to_world(target)
		wp.y = float(state.hex_map.tiles[target]["elevation"])
		_hover_at(world.camera.unproject_position(wp))
		await _wait_frames(8)
		print("[VERIFY] Valid hex hover tooltip: " + hud.hover_tooltip_lbl.text)
		await _snap("02b_hover_valid.png")

		_click_at(world.camera.unproject_position(wp))
		await _wait_frames(10)

		# Stack a 2nd copy to Lv 2 (2 staffing slots) + build a Hearth nearby
		state.hex_map.place_structure(target, cdata, state.tech_tree.discovered)
		var neighbor := state.hex_map.get_neighbors(target)[0]
		state.hex_map.place_structure(neighbor, state.data.get_card("hearth_fire"), state.tech_tree.discovered)
		state.state_changed.emit()
		await _wait_frames(12)
		await _snap("03_floating_staffing.png")

		# Click the floating ▶ button right above the Lv 2 building to verify staffing goes 1/2 -> 2/2!
		var overlay := hud.hex_overlays_layer.find_child("HexOverlay_%d_%d" % [target.x, target.y], true, false)
		if overlay != null:
			var plus_btn := overlay.find_child("StaffPlus", true, false) as Control
			if plus_btn != null:
				_click_at(plus_btn.get_global_rect().get_center())
				await _wait_frames(10)
				var staffed := int(state.hex_map.tiles[target]["staffed_normals"])
				print("[VERIFY] Clicked floating ▶ arrow above %s -> staffed now: %d / 2" % [str(target), staffed])
				await _snap("03b_after_arrow_staff.png")

	# Click Tech Tree button & snap Breakthrough Wall (1/2 chipped + spendable Math Genius ready for EUREKA!)
	var tech_btn := hud.find_child("TechBtn", true, false) as Control
	if tech_btn != null:
		state.tech_tree.strike_breakthrough_wall("counting_tally", "Imhotep", 1, false)
		state.population.spawn_genius("Math")
		_click_at(tech_btn.get_global_rect().get_center())
		await _wait_frames(8)
		hud._inspected_tech_id = "counting_tally"
		hud._refresh_tech_modal()
		await _wait_frames(8)
		print("[VERIFY] Visual Branching Tech Tree visible: %s | Wall action btn: %s" % [str(hud.tech_modal.visible), hud.tech_action_btn.text])
		await _snap("06_tech_tree.png")
		hud.tech_modal.visible = false
		await _wait_frames(4)

	# Trigger an Active Multi-Turn Ice Age Cataclysm to verify frozen 3D map, red depletion banner & Active Horizon card!
	for th in state.horizon.active_threats:
		if String(th["id"]) == "glacial_snap":
			th["active"] = true
			th["true_eta"] = 0
			th["turns_remaining"] = 3
			th["duration_total"] = 3
			break
	state.hex_map.update_frost_overlay(state.horizon.get_frost_intensity())
	state.state_changed.emit()
	await _wait_frames(12)
	print("[VERIFY] Active Ice Age banner visible: %s | text: %s" % [str(hud.cataclysm_banner.visible), hud.cataclysm_lbl.text])
	await _snap("07_active_ice_age.png")

	# Trigger First Dependent Born popup -> snap -> click "I Understand" to verify clean dismissal!
	state.first_dependent_born.emit()
	await _wait_frames(8)
	print("[VERIFY] First Dependent popup visible: %s" % str(hud.dependent_modal.visible))
	await _snap("08_dependent_popup.png")
	var dep_ok_btn := hud.find_child("DependentOkBtn", true, false) as Control
	if dep_ok_btn != null:
		_click_at(dep_ok_btn.get_global_rect().get_center())
		await _wait_frames(8)
		print("[VERIFY] After clicking I Understand -> dependent_modal visible: %s" % str(hud.dependent_modal.visible))

	# Click 3D Genome Helix button -> verify "◀ RETURN TO GAME (ESC)" -> click it to return!
	var genome_btn := hud.find_child("GenomeBtn", true, false) as Control
	if genome_btn != null:
		_click_at(genome_btn.get_global_rect().get_center())
		await _wait_frames(15)
		print("[VERIFY] On Genome Helix | ReturnGameBtn visible: %s" % str(main_scene.genome_ui.return_btn.visible))
		await _snap("04_genome_helix_return.png")

		var ret_btn: Control = main_scene.genome_ui.return_btn
		_click_at(ret_btn.get_global_rect().get_center())
		await _wait_frames(10)
		print("[VERIFY] Returned to live Diorama after clicking Return: main_hud=%s, run_active=%s" % [str(hud.visible), str(state.run_active)])

	# Open System Menu (☰) -> click "Dev Tools (F9)" -> click "Age 2: Agrarian Age" -> verify 37-hex zoom-out!
	var menu_btn := hud.find_child("MenuBtn", true, false) as Control
	if menu_btn != null:
		_click_at(menu_btn.get_global_rect().get_center())
		await _wait_frames(6)
	var dev_btn := hud.find_child("DevBtn", true, false) as Control
	if dev_btn != null:
		_click_at(dev_btn.get_global_rect().get_center())
		await _wait_frames(8)
		var age2_btn := hud.find_child("DevAgeBtn_2", true, false) as Control
		if age2_btn != null:
			_click_at(age2_btn.get_global_rect().get_center())
			await _wait_frames(25)
			print("[VERIFY] Dev Age Hop -> Age %d | Hexes: %d | DevPanel visible: %s" % [state.current_age, state.hex_map.tiles.size(), str(hud.dev_panel.visible)])
			await _snap("10_dev_age2_hop.png")
		hud.dev_panel.visible = false
		await _wait_frames(4)

	# Open Age 2 Shop briefly to verify Age 2 Rarity Odds strip & higher-tier rarity cards visually!
	state.in_shop_phase = true
	state.deck.roll_shop(state.current_age, state.tech_tree.discovered, state.horizon.get_urgent_threats(), false, true)
	state.state_changed.emit()
	await _wait_frames(10)
	print("[VERIFY] Age 2 Shop open: %s | Odds pills: %d" % [str(hud.shop_modal.visible), hud.shop_odds_row.get_child_count()])
	await _snap("10b_age2_shop_odds.png")
	state.finish_shop_phase()
	await _wait_frames(6)

	# Verify Age 2 Agrarian Mechanics visually: Season Pill (Autumn/Summer), Food Storage Cap + Spoilage, Canal Irrigation & Soil Depletion!
	state.debug_unlock_irrigation()
	state.season_index = 1 # Summer (50% Spoilage, golden light)
	state.resources["food"] = 24 # Over base 18 cap -> triggers amber spoilage warning in Top Bar!
	for c in state.hex_map.tiles:
		var t: Dictionary = state.hex_map.tiles[c]
		if c != Vector2i.ZERO and String(t["building_id"]).is_empty() and String(t["biome"]) == "plains":
			if state.hex_map.is_natural_freshwater(c):
				state.hex_map.place_structure(c, state.data.get_card("irrigation_canal"), state.tech_tree.discovered)
				break
	for c in state.hex_map.tiles:
		var t: Dictionary = state.hex_map.tiles[c]
		if c != Vector2i.ZERO and String(t["building_id"]).is_empty() and String(t["biome"]) == "plains" and not state.hex_map.is_freshwater(c):
			t["soil"] = 1 # Parched depleted soil!
			hud.selected_hex = c
			world.select_hex(c)
			break
	state.state_changed.emit()
	await _wait_frames(12)
	print("[VERIFY] Age 2 Agrarian HUD -> SeasonPill visible=%s (%s) | FoodCap=%d" % [
		str(hud.season_pill.visible), hud.season_lbl.text, state.get_food_storage_cap()
	])
	await _snap("10c_age2_agrarian.png")

	# Verify Pass B Tribal Survival Dilemma modal & Pass A Last Turn Dawn Summary in Shop!
	state.population.geniuses.clear()
	state.debug_trigger_dilemma()
	await _wait_frames(10)
	print("[VERIFY] Tribal Dilemma modal visible=%s | title=%s" % [str(hud.dilemma_modal.visible), hud.dilemma_title_lbl.text])
	await _snap("14_dilemma_modal.png")
	state.resolve_dilemma(0)
	await _wait_frames(6)

	# End turn to populate Last Turn Dawn Summary and verify it renders cleanly in the Shop modal!
	state.resources["food"] = 28
	state.end_turn()
	await _wait_frames(10)
	print("[VERIFY] Turn 2 Shop Dawn Summary visible=%s | chips=%d" % [str(hud.shop_dawn_panel.visible), hud.shop_dawn_row.get_child_count()])
	await _snap("14b_shop_dawn_summary.png")
	state.finish_shop_phase()
	await _wait_frames(6)

	# Verify Left-Click-and-Drag smoothly pans the 3D map!
	var focus_before := world.cam_focus
	await _drag_left(Vector2(760, 420), Vector2(540, 310), 10)
	await _wait_frames(6)
	var pan_dist := world.cam_focus.distance_to(focus_before)
	print("[VERIFY] Left-drag pan moved cam_focus by %.2f units (%s -> %s)" % [pan_dist, str(focus_before), str(world.cam_focus)])
	await _snap("11_after_map_drag.png")

	# Click "Deck (...)" button -> inspect Full Deck Viewer modal & tab switching!
	var deck_btn := hud.find_child("DeckBtn", true, false) as Control
	if deck_btn != null:
		_click_at(deck_btn.get_global_rect().get_center())
		await _wait_frames(10)
		print("[VERIFY] Full Deck Viewer visible: %s | Cards rendered: %d" % [str(hud.deck_modal.visible), hud.deck_cards_grid.get_child_count()])
		await _snap("12_deck_viewer.png")
		hud.deck_modal.visible = false
		await _wait_frames(4)

	# Trigger real Discard -> Draw reshuffle when Draw pile empties and capture mid-flight card animation!
	state.deck.hand = state.deck.hand.slice(0, mini(3, state.deck.hand.size()))
	state.deck.draw_pile = ["forager_camp"]
	state.deck.discard_pile = ["stone_gatherer", "supply_forage", "spark_of_curiosity", "forager_camp", "emergency_rations"]
	state.state_changed.emit()
	await _wait_frames(4)
	state.deck.draw_one()
	state.state_changed.emit()
	await _wait_frames(2) # Catch flying cards right at the apex of their Discard -> Draw arc!
	print("[VERIFY] Shuffle FX active children mid-flight: %d | Draw now: %d | Discard now: %d" % [
		hud.shuffle_fx_layer.get_child_count(), state.deck.draw_pile.size(), state.deck.discard_pile.size()
	])
	await _snap("13_shuffle_anim.png")
	await _wait_frames(12)

	# Open System Menu (☰) -> click "Home / Profiles" from live game -> verify auto-save & Continue Run button visible!
	var menu_btn2 := hud.find_child("MenuBtn", true, false) as Control
	if menu_btn2 != null:
		_click_at(menu_btn2.get_global_rect().get_center())
		await _wait_frames(6)
	var home_btn := hud.find_child("HomeBtn", true, false) as Control
	if home_btn != null:
		_click_at(home_btn.get_global_rect().get_center())
		await _wait_frames(12)
		print("[VERIFY] Returned to Home Screen: home=%s | ContinueRunBtn visible=%s (%s)" % [
			str(home.visible), str(home.continue_btn.visible), home.continue_btn.text
		])
		await _snap("09_home_continue.png")

	print("[VERIFY] Visual capture complete -> " + out_dir)
	get_tree().quit(0)


func _drag_left(from_pos: Vector2, to_pos: Vector2, steps: int = 8) -> void:
	_hover_at(from_pos)
	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = MOUSE_BUTTON_LEFT
	ev_down.pressed = true
	ev_down.position = from_pos
	ev_down.global_position = from_pos
	Input.parse_input_event(ev_down)
	for i in range(1, steps + 1):
		var p := from_pos.lerp(to_pos, float(i) / float(steps))
		_hover_at(p)
		await _wait_frames(1)
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_LEFT
	ev_up.pressed = false
	ev_up.position = to_pos
	ev_up.global_position = to_pos
	Input.parse_input_event(ev_up)


func _hover_at(pos: Vector2) -> void:
	var ev_move := InputEventMouseMotion.new()
	ev_move.position = pos
	ev_move.global_position = pos
	Input.parse_input_event(ev_move)


func _click_at(pos: Vector2) -> void:
	var ev_move := InputEventMouseMotion.new()
	ev_move.position = pos
	ev_move.global_position = pos
	Input.parse_input_event(ev_move)

	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = MOUSE_BUTTON_LEFT
	ev_down.pressed = true
	ev_down.position = pos
	ev_down.global_position = pos
	Input.parse_input_event(ev_down)

	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_LEFT
	ev_up.pressed = false
	ev_up.position = pos
	ev_up.global_position = pos
	Input.parse_input_event(ev_up)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := out_dir + "/" + filename
	img.save_png(full_path)
	print("[SNAP] Saved " + full_path + " (" + str(img.get_width()) + "x" + str(img.get_height()) + ")")
