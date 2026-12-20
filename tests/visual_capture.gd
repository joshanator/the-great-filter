extends Node

## Visual & Interactive E2E Verification Driver for The Great Filter.
## Run under Xvfb + Mesa OpenGL to capture real screenshots and verify real mouse clicks!
## Usage:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -s "-screen 0 1600x900x24" \
##     godot4 --rendering-driver opengl3 --path . res://tests/visual_capture.tscn

var out_dir: String = "/tmp/tgf_verify"
var main_scene: Node


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main_scene = packed.instantiate()
	add_child(main_scene)
	call_deferred("_run_sequence")


func _run_sequence() -> void:
	# Wait for map pop-in animations & shaders to render
	await _wait_frames(35)
	await _snap("01_initial_diorama.png")

	var hud: MainHUD = main_scene.main_hud
	var world: DioramaWorld = main_scene.diorama_world
	var state: GameState = main_scene.state

	print("[VERIFY] Hand size: %d, AP: %d, Resources: %s" % [state.deck.hand.size(), state.ap, str(state.resources)])

	# Test REAL mouse click on the center of Card 0 (including its banner!)
	var structure_idx := -1
	for i in range(state.deck.hand.size()):
		var c := state.data.get_card(state.deck.hand[i])
		if String(c.get("type", "")) == "STRUCTURE":
			structure_idx = i
			break

	if structure_idx >= 0 and structure_idx < hud.hand_box.get_child_count():
		var card_ctrl: Control = hud.hand_box.get_child(structure_idx)
		var card_center := card_ctrl.get_global_rect().get_center()
		print("[VERIFY] Clicking Card %d (%s) at screen pos %s" % [structure_idx, state.deck.hand[structure_idx], str(card_center)])
		_click_at(card_center)
		await _wait_frames(8)
		print("[VERIFY] Armed card index after real click: %d (expected %d)" % [hud.armed_card_index, structure_idx])
		await _snap("02_card_armed.png")

		# Test REAL mouse click on a valid 3D hex projected to screen coordinates!
		var target_coord := Vector2i(999, 999)
		var card_data := state.data.get_card(state.deck.hand[structure_idx])
		for coord in state.hex_map.tiles:
			if state.hex_map.can_place_structure(coord, card_data)["ok"]:
				target_coord = coord
				break
		if target_coord != Vector2i(999, 999):
			var wp := HexMap.axial_to_world(target_coord)
			wp.y = float(state.hex_map.tiles[target_coord]["elevation"])
			var hex_screen := world.camera.unproject_position(wp)
			print("[VERIFY] Clicking 3D hex %s at screen pos %s" % [str(target_coord), str(hex_screen)])
			_click_at(hex_screen)
			await _wait_frames(15)
			print("[VERIFY] Building at %s after real click: '%s' | armed_card_index now: %d" % [str(target_coord), String(state.hex_map.tiles[target_coord]["building_id"]), hud.armed_card_index])
			await _snap("03_after_build.png")

	# Verify Shop modal click & capture!
	var shop_btn := hud.find_child("ShopBtn", true, false) as Control
	if shop_btn != null:
		_click_at(shop_btn.get_global_rect().get_center())
		await _wait_frames(8)
		print("[VERIFY] Shop modal visible after real click: %s" % str(hud.shop_modal.visible))
		await _snap("05_shop_modal.png")
		hud.shop_modal.visible = false
		await _wait_frames(4)

	# Verify Historical Achievements modal click & capture!
	var tech_btn := hud.find_child("TechBtn", true, false) as Control
	if tech_btn != null:
		_click_at(tech_btn.get_global_rect().get_center())
		await _wait_frames(8)
		print("[VERIFY] Tech modal visible after real click: %s" % str(hud.tech_modal.visible))
		await _snap("06_tech_modal.png")
		hud.tech_modal.visible = false
		await _wait_frames(4)

	# Switch to 3D Human Genome Helix via real button click & capture!
	var genome_btn := hud.find_child("GenomeBtn", true, false) as Control
	if genome_btn != null:
		_click_at(genome_btn.get_global_rect().get_center())
	else:
		main_scene._show_genome_screen()
	await _wait_frames(20)
	await _snap("04_genome_helix.png")

	print("[VERIFY] Visual capture complete -> " + out_dir)
	get_tree().quit(0)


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
