class_name DioramaWorld
extends Node3D

## Stylized 3D Earth Hex Diorama Renderer & Interactive Camera for The Great Filter.
## Handles procedural beveled hexes, Age Zoom-Out transitions, building visuals,
## animated tiny humans, creeping Ice Age frost, and crisp mouse hex picking.

signal hex_hovered(coord: Vector2i)
signal hex_clicked(coord: Vector2i)
signal globe_mode_changed(is_globe: bool)

var state: GameState
var camera: Camera3D
var camera_pivot: Node3D
var sun_light: DirectionalLight3D
var globe_fill_light: DirectionalLight3D
var world_env: WorldEnvironment

var tiles_root: Node3D
var rivers_root: Node3D
var features_root: Node3D
var buildings_root: Node3D
var humans_root: Node3D
var globe_atmo_root: Node3D
var orbital_ring_root: Node3D
var _orbital_ring_key: String = ""

var tile_nodes: Dictionary = {}      # Vector2i -> {root: Node3D, mesh: MeshInstance3D, mat: ShaderMaterial, water: MeshInstance3D}
var feature_nodes: Dictionary = {}   # Vector2i -> {node: Node3D, fid: String, built: bool}
var building_nodes: Dictionary = {}  # Vector2i -> Node3D
var river_entries: Array = []        # Array of {a: Vector2i, b: Vector2i, mat: ShaderMaterial}
var human_agents: Array[HumanAgent3D] = []

var selected_hex: Vector2i = Vector2i(999, 999)
var hovered_hex: Vector2i = Vector2i(999, 999)
var preview_card_index: int = -1

# Orbit / Pan / Zoom camera parameters
var cam_yaw: float = 0.55
var cam_pitch: float = 0.78
var cam_distance: float = 9.5
var target_cam_distance: float = 9.5
var cam_focus: Vector3 = Vector3.ZERO
var _dragging_orbit: bool = false
var _dragging_pan: bool = false
var _left_pressed: bool = false
var _left_dragged: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _pan_grab_world: Vector3 = Vector3.ZERO
var _pan_grab_valid: bool = false
var _last_mouse: Vector2 = Vector2.ZERO


func _ready() -> void:
	_setup_environment()
	tiles_root = Node3D.new()
	tiles_root.name = "TilesRoot"
	add_child(tiles_root)

	rivers_root = Node3D.new()
	rivers_root.name = "RiversRoot"
	add_child(rivers_root)

	features_root = Node3D.new()
	features_root.name = "FeaturesRoot"
	add_child(features_root)

	buildings_root = Node3D.new()
	buildings_root.name = "BuildingsRoot"
	add_child(buildings_root)

	humans_root = Node3D.new()
	humans_root.name = "HumansRoot"
	add_child(humans_root)

	globe_atmo_root = Node3D.new()
	globe_atmo_root.name = "GlobeAtmoRoot"
	add_child(globe_atmo_root)

	orbital_ring_root = Node3D.new()
	orbital_ring_root.name = "OrbitalRingRoot"
	add_child(orbital_ring_root)


func bind_state(game_state: GameState) -> void:
	state = game_state
	state.state_changed.connect(sync_visuals)
	state.age_zoomed_out.connect(_on_age_zoomed_out)
	rebuild_map()


func set_preview_card(hand_index: int) -> void:
	preview_card_index = hand_index
	_refresh_tile_highlights()


func select_hex(coord: Vector2i) -> void:
	selected_hex = coord
	_refresh_tile_highlights()


func rebuild_map(animate_pop: bool = true) -> void:
	if state == null:
		return
	for ch in tiles_root.get_children():
		ch.queue_free()
	for ch in rivers_root.get_children():
		ch.queue_free()
	for ch in features_root.get_children():
		ch.queue_free()
	for ch in buildings_root.get_children():
		ch.queue_free()
	for ch in globe_atmo_root.get_children():
		ch.queue_free()
	tile_nodes.clear()
	feature_nodes.clear()
	building_nodes.clear()
	river_entries.clear()

	var is_globe := state.hex_map.is_globe
	globe_mode_changed.emit(is_globe)
	if globe_fill_light != null:
		globe_fill_light.visible = is_globe and visible

	if is_globe:
		globe_atmo_root.add_child(HexMeshFactory.create_globe_atmosphere_and_stars(HexMap.GLOBE_RADIUS))
		for coord in state.hex_map.tiles:
			var t: Dictionary = state.hex_map.tiles[coord]
			var n := state.hex_map.get_tile_surface_normal(coord)
			var b := state.hex_map.get_tile_surface_basis(coord)
			var outer_r := state.hex_map.get_tile_outer_radius(coord)
			var corners: Array = state.hex_map.globe_corners_unit.get(coord, [])

			var hex_root := Node3D.new()
			hex_root.position = n * outer_r
			hex_root.basis = b
			tiles_root.add_child(hex_root)

			var mi := MeshInstance3D.new()
			mi.mesh = HexMeshFactory.create_globe_tile_mesh(corners, n, b, outer_r, 0.95)
			var biome := String(t["biome"])
			var mat := HexMeshFactory.create_hex_material(biome)
			if biome == "ocean":
				mat.set_shader_parameter("top_color", Color(0.06, 0.28, 0.56))
			mi.material_override = mat
			hex_root.add_child(mi)

			# Tangential collision body for accurate 3D sphere raycast clicking!
			var body := StaticBody3D.new()
			body.set_meta("hex_coord", coord)
			var shape := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 1.06
			cyl.height = 0.36
			shape.shape = cyl
			shape.position = Vector3(0.0, -0.14, 0.0)
			body.add_child(shape)
			hex_root.add_child(body)

			var props := HexMeshFactory.create_biome_props(biome, coord.x * 73856093 ^ 9127 ^ state.current_age)
			props.name = "Props"
			if biome == "ocean" or biome == "lake":
				var wp_n: Node = props.get_node_or_null("WaterPlane")
				if wp_n != null:
					wp_n.visible = false
			hex_root.add_child(props)

			tile_nodes[coord] = {
				"root": hex_root,
				"mesh": mi,
				"mat": mat,
				"water": null,
				"props": props,
			}

		# Frame the full 3D rotating Planet Earth cleanly with cosmic breathing room above the card hand!
		cam_focus = Vector3(0.0, -0.55, 0.0)
		cam_yaw = 0.25
		cam_pitch = 0.30
		target_cam_distance = 22.4 if state.current_age < 11 else 25.0
		cam_distance = target_cam_distance
	else:
		var prism := HexMeshFactory.get_hex_prism_mesh()
		var idx := 0
		for coord in state.hex_map.tiles:
			var t: Dictionary = state.hex_map.tiles[coord]
			var world_pos := HexMap.axial_to_world(coord)
			var elev := float(t["elevation"])

			var hex_root := Node3D.new()
			hex_root.position = Vector3(world_pos.x, elev, world_pos.z)
			tiles_root.add_child(hex_root)

			var mi := MeshInstance3D.new()
			mi.mesh = prism
			var mat := HexMeshFactory.create_hex_material(String(t["biome"]))
			mi.material_override = mat
			hex_root.add_child(mi)

			# Collision body for reliable mouse raycast hex picking
			var body := StaticBody3D.new()
			body.set_meta("hex_coord", coord)
			var shape := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.94
			cyl.height = 0.35
			shape.shape = cyl
			shape.position = Vector3(0.0, -0.1, 0.0)
			body.add_child(shape)
			hex_root.add_child(body)

			# Biome decorative props (trees, boulders, mountains, dunes, lakes, oceans)
			var props := HexMeshFactory.create_biome_props(String(t["biome"]), coord.x * 73856093 ^ coord.y * 19349663 ^ state.current_age)
			props.name = "Props"
			hex_root.add_child(props)

			var water_node: MeshInstance3D = props.get_node_or_null("WaterPlane")
			tile_nodes[coord] = {
				"root": hex_root,
				"mesh": mi,
				"mat": mat,
				"water": water_node,
				"props": props,
			}

			if animate_pop:
				hex_root.scale = Vector3(0.01, 0.01, 0.01)
				var tw := create_tween()
				tw.tween_interval(float(HexMap.hex_distance(coord, Vector2i.ZERO)) * 0.055)
				tw.tween_property(hex_root, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			idx += 1

		# Build Civ-style 3D Rivers flowing right along the shared edges BETWEEN hexes!
		for re in state.hex_map.river_edges:
			var a: Vector2i = re[0]
			var b: Vector2i = re[1]
			if not state.hex_map.tiles.has(a) or not state.hex_map.tiles.has(b):
				continue
			var pts := HexMap.get_shared_edge_world_endpoints(a, b, 1.00)
			var elev_a := float(state.hex_map.tiles[a]["elevation"])
			var elev_b := float(state.hex_map.tiles[b]["elevation"])
			var rinfo := HexMeshFactory.create_river_edge_mesh(pts[0], pts[1], elev_a, elev_b)
			var rnode: Node3D = rinfo["node"]
			rivers_root.add_child(rnode)
			river_entries.append({"a": a, "b": b, "mat": rinfo["mat"]})

		# Fit camera distance nicely above the bottom card hand across Ages 1-8 (r=2 -> r=5!)
		var r_now := state.hex_map.radius
		if r_now <= 2:
			target_cam_distance = 10.6
		elif r_now == 3:
			target_cam_distance = 14.0
		elif r_now == 4:
			target_cam_distance = 17.8
		else:
			target_cam_distance = 21.2
		cam_pitch = clampf(cam_pitch, 0.42, 1.32)
		if cam_pitch < 0.65:
			cam_pitch = 0.78
		cam_focus = Vector3(0.0, -0.35, 0.55)

	_orbital_ring_key = ""
	_sync_orbital_ring()
	_update_camera_transform()
	sync_visuals()


func _sync_orbital_ring() -> void:
	if state == null or orbital_ring_root == null:
		return
	var age_data := state.data.get_age(state.current_age)
	var want_ring := bool(age_data.get("orbital_ring", false))
	var want_dyson := bool(age_data.get("dyson_halo", false))
	var key := "%s_%s_%s" % [str(state.hex_map.is_globe), str(want_ring), str(want_dyson)]
	if _orbital_ring_key == key:
		return
	_orbital_ring_key = key
	for ch in orbital_ring_root.get_children():
		ch.queue_free()
	if want_ring:
		if state.hex_map.is_globe:
			orbital_ring_root.add_child(HexMeshFactory.create_globe_orbital_ring(HexMap.GLOBE_RADIUS, want_dyson))
		else:
			orbital_ring_root.add_child(HexMeshFactory.create_orbital_dyson_ring(state.hex_map.radius))


func sync_visuals() -> void:
	if state == null:
		return
	_sync_orbital_ring()
	_apply_dynamic_sun_mood()

	var is_globe := state.hex_map.is_globe
	var ash_lvl := state.horizon.get_ash_intensity()
	var agrarian_on := state.is_agrarian_mechanics_active()
	var irrigated_hexes: Dictionary = state.hex_map.get_irrigated_hexes() if agrarian_on else {}
	var era_sys := state.get_era_systems_status()

	# Atmosphere sunlight mood across seasons & late-Era planetary conditions!
	if sun_light != null:
		if state.current_age >= 11:
			sun_light.light_color = Color(0.95, 0.97, 1.0)
		elif state.current_age >= 9 and not bool(era_sys.get("ai_aligned", true)):
			sun_light.light_color = Color(1.0, 0.82, 0.88) # Tense crimson-violet warning tint!
		elif state.current_age >= 7 and state.climate_heat > 6:
			sun_light.light_color = Color(1.0, 0.78, 0.54) # Warm industrial climate haze!
		elif agrarian_on and not is_globe:
			match state.season_index:
				0: sun_light.light_color = Color(1.0, 0.97, 0.90)
				1: sun_light.light_color = Color(1.0, 0.93, 0.78)
				2: sun_light.light_color = Color(1.0, 0.84, 0.66)
				_: sun_light.light_color = Color(0.84, 0.91, 1.0)
		else:
			sun_light.light_color = Color(1.0, 0.96, 0.90)

	# 1. Update frost/ash/soil/irrigation shaders, 3D tile features (wildlife/food/dangers) & buildings per tile
	for coord in state.hex_map.tiles:
		if not tile_nodes.has(coord):
			continue
		var t: Dictionary = state.hex_map.tiles[coord]
		var tn: Dictionary = tile_nodes[coord]
		var mat: ShaderMaterial = tn["mat"]
		var frost := float(t.get("frost", 0.0))
		mat.set_shader_parameter("frost_amount", frost)
		mat.set_shader_parameter("ash_amount", ash_lvl)
		if agrarian_on:
			var b := String(t["biome"])
			var is_land := (b != "ocean" and b != "lake" and b != "mountain")
			var soil_lvl := int(t.get("soil", 3))
			var depl := clampf((2.0 - float(soil_lvl)) * 0.48, 0.0, 0.90) if (is_land and b != "desert") else 0.0
			mat.set_shader_parameter("soil_depletion", depl)
			mat.set_shader_parameter("irrigated_lush", 0.72 if (is_land and irrigated_hexes.has(coord)) else 0.0)
		else:
			mat.set_shader_parameter("soil_depletion", 0.0)
			mat.set_shader_parameter("irrigated_lush", 0.0)
		if tn["water"] != null:
			var wmat: ShaderMaterial = tn["water"].material_override
			if wmat != null:
				wmat.set_shader_parameter("frost_amount", frost)

		var surf_pos := state.hex_map.get_tile_surface_pos(coord)
		var surf_basis := state.hex_map.get_tile_surface_basis(coord)

		# Sync 3D Bountiful Resource / Dangerous Fauna prop on this tile
		var fid := String(t.get("feature", ""))
		var bid := String(t["building_id"])
		var has_bldg := not bid.is_empty()
		if feature_nodes.has(coord):
			var existing: Dictionary = feature_nodes[coord]
			if String(existing["fid"]) != fid or bool(existing["built"]) != has_bldg:
				if is_instance_valid(existing["node"]):
					existing["node"].queue_free()
				feature_nodes.erase(coord)
		if not fid.is_empty() and not feature_nodes.has(coord):
			var fnode := HexMeshFactory.create_feature_mesh(fid)
			if has_bldg:
				fnode.position = surf_pos + surf_basis * Vector3(0.38, 0.01, 0.36)
				fnode.basis = surf_basis
				fnode.scale = Vector3.ONE * 0.78
			else:
				fnode.position = surf_pos
				fnode.basis = surf_basis
			features_root.add_child(fnode)
			feature_nodes[coord] = {"node": fnode, "fid": fid, "built": has_bldg}

		# Rebuild building mesh for this tile
		if building_nodes.has(coord) and is_instance_valid(building_nodes[coord]):
			building_nodes[coord].queue_free()
			building_nodes.erase(coord)

		var props: Node3D = tn["props"]
		if has_bldg:
			var card := state.data.get_card(bid)
			var max_slots := state.population.get_max_slots_for_tile(t, card)
			var staffed := (max_slots <= 0) or ((int(t["staffed_normals"]) + int(t["staffed_specialists"])) > 0)
			var bnode := HexMeshFactory.create_building_mesh(String(card.get("mesh_type", "camp")), int(t["level"]), staffed)
			var b_scale := 1.08 if is_globe else 1.0
			if not fid.is_empty():
				bnode.position = surf_pos + surf_basis * Vector3(-0.16, 0.0, -0.14)
				bnode.basis = surf_basis
				bnode.scale = Vector3.ONE * (0.90 * b_scale)
			else:
				bnode.position = surf_pos
				bnode.basis = surf_basis
				bnode.scale = Vector3.ONE * b_scale
			buildings_root.add_child(bnode)
			building_nodes[coord] = bnode
			if props != null and String(t["biome"]) != "lake" and String(t["biome"]) != "ocean":
				props.visible = false
		else:
			if props != null:
				props.visible = fid.is_empty() or String(t["biome"]) == "forest" or String(t["biome"]) == "hills"
			if bool(t.get("is_capital", false)) and state.current_age >= 2:
				var cap := HexMeshFactory.create_capital_monument()
				cap.position = surf_pos
				cap.basis = surf_basis
				buildings_root.add_child(cap)
				building_nodes[coord] = cap

	# Sync frost onto Civ-style edge river ribbons
	for re in river_entries:
		var fa := float(state.hex_map.get_tile(re["a"]).get("frost", 0.0))
		var fb := float(state.hex_map.get_tile(re["b"]).get("frost", 0.0))
		var rmat: ShaderMaterial = re["mat"]
		if rmat != null:
			rmat.set_shader_parameter("frost_amount", (fa + fb) * 0.5)

	_sync_human_agents()
	_refresh_tile_highlights()


func _sync_human_agents() -> void:
	# Build desired list of animated tiny 3D humans on the diorama / 3D Planet Earth Globe
	var is_globe := state.hex_map.is_globe
	var desired: Array = [] # {cls: String, pos: Vector3, basis: Basis, working: bool}
	var home_c := state.hex_map.globe_home_coord if is_globe else Vector2i.ZERO
	var home_pos := state.hex_map.get_tile_surface_pos(home_c)
	var home_basis := state.hex_map.get_tile_surface_basis(home_c)

	# Assigned Normals & Specialists stand directly on their staffed tiles!
	for coord in state.hex_map.tiles:
		var t: Dictionary = state.hex_map.tiles[coord]
		var sp := state.hex_map.get_tile_surface_pos(coord)
		var sb := state.hex_map.get_tile_surface_basis(coord)
		for i in range(int(t["staffed_normals"])):
			var a := float(i) * 1.9 + 0.6
			desired.append({"cls": "normal", "pos": sp + sb * Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.36), "basis": sb, "working": true})
		for i in range(int(t["staffed_specialists"])):
			var a := float(i) * 1.9 + 2.5
			desired.append({"cls": "specialist", "pos": sp + sb * Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.36), "basis": sb, "working": true})

	# Idle Normals, Specialists, Dependents, and Geniuses gather around the Origin Capital
	var idle_ring := 0
	for _i in range(min(8, state.population.get_idle_normals(state.hex_map))):
		var a := float(idle_ring) * 0.95
		desired.append({"cls": "normal", "pos": home_pos + home_basis * Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42), "basis": home_basis, "working": false})
		idle_ring += 1
	for _i in range(min(5, state.population.get_idle_specialists(state.hex_map))):
		var a := float(idle_ring) * 0.95
		desired.append({"cls": "specialist", "pos": home_pos + home_basis * Vector3(cos(a) * 0.55, 0.0, sin(a) * 0.55), "basis": home_basis, "working": false})
		idle_ring += 1
	for _i in range(min(6, state.population.dependent_total)):
		var a := float(idle_ring) * 0.95
		desired.append({"cls": "dependent", "pos": home_pos + home_basis * Vector3(cos(a) * 0.64, 0.0, sin(a) * 0.64), "basis": home_basis, "working": false})
		idle_ring += 1
	for g in state.population.geniuses:
		var a := float(idle_ring) * 1.15
		desired.append({"cls": "genius", "pos": home_pos + home_basis * Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72), "basis": home_basis, "working": false})
		idle_ring += 1

	# Rebuild/retarget agents smoothly
	var needs_rebuild := desired.size() != human_agents.size()
	if not needs_rebuild:
		for i in range(desired.size()):
			if human_agents[i].human_class != String(desired[i]["cls"]) or human_agents[i].on_globe != is_globe:
				needs_rebuild = true
				break

	if needs_rebuild:
		for a in human_agents:
			if is_instance_valid(a):
				a.queue_free()
		human_agents.clear()
		for i in range(desired.size()):
			var d: Dictionary = desired[i]
			var agent := HumanAgent3D.new()
			humans_root.add_child(agent)
			agent.setup(String(d["cls"]), d["pos"], float(i) * 0.7)
			agent.move_to(d["pos"], bool(d["working"]), d["basis"], is_globe)
			human_agents.append(agent)
	else:
		for i in range(desired.size()):
			var d: Dictionary = desired[i]
			human_agents[i].move_to(d["pos"], bool(d["working"]), d["basis"], is_globe)


func _refresh_tile_highlights() -> void:
	if state == null:
		return
	var preview_card := {}
	if preview_card_index >= 0 and preview_card_index < state.deck.hand.size():
		preview_card = state.data.get_card(state.deck.hand[preview_card_index])
	var is_struct_preview := String(preview_card.get("type", "")) == "STRUCTURE"
	var synergy_neighbors: Dictionary = {}
	if is_struct_preview and state.hex_map.has_tile(hovered_hex):
		var hchk := state.hex_map.can_place_structure(hovered_hex, preview_card, state.tech_tree.discovered, state.data)
		if bool(hchk["ok"]):
			var sprev := state.hex_map.get_placement_synergy_preview(hovered_hex, String(preview_card["id"]), state.data)
			for lnk in sprev.get("links", []):
				synergy_neighbors[lnk["neighbor"]] = true

	for coord in tile_nodes:
		var mat: ShaderMaterial = tile_nodes[coord]["mat"]
		var t: Dictionary = state.hex_map.get_tile(coord)
		var fid := String(t.get("feature", ""))
		var is_danger := HexMap.is_dangerous_feature(fid)
		var col := Color(1.0, 0.9, 0.45)
		var strength := 0.0

		if is_struct_preview:
			var check := state.hex_map.can_place_structure(coord, preview_card, state.tech_tree.discovered, state.data)
			if synergy_neighbors.has(coord):
				col = Color(1.0, 0.88, 0.28) # Radiant Gold = Active Adjacency Synergy Partner!
				strength = 0.92
			elif check["ok"]:
				var mode := String(check["mode"])
				if is_danger:
					col = Color(1.0, 0.32, 0.14) # Fiery orange-red = Risky Dangerous Conquest!
					strength = 0.95 if coord == hovered_hex else 0.64
				elif mode == "stack":
					col = Color(1.0, 0.84, 0.22) # Gold = Stack Level Up!
					strength = 0.95 if coord == hovered_hex else 0.62
				elif mode == "evolve":
					col = Color(0.28, 0.90, 1.0) # Cyan = Era Evolve!
					strength = 0.95 if coord == hovered_hex else 0.62
				elif mode == "replace":
					col = Color(0.98, 0.72, 0.28) # Amber-Gold = Overbuild Outdated Structure (-25% salvage)!
					strength = 0.95 if coord == hovered_hex else 0.60
				else:
					col = Color(0.42, 1.0, 0.78) # Luminous Mint = Safe Build!
					strength = 0.95 if coord == hovered_hex else 0.62
			elif coord == hovered_hex:
				col = Color(0.95, 0.28, 0.25)
				strength = 0.65
		else:
			if coord == selected_hex:
				col = Color(1.0, 0.36, 0.22) if is_danger else Color(1.0, 0.84, 0.36)
				strength = 0.78
			elif coord == hovered_hex:
				var hb := String(t.get("biome", "plains"))
				var unlock_info := HexMap.get_tile_unlock_info(hb, state.tech_tree.discovered)
				if is_danger:
					col = Color(1.0, 0.24, 0.18)
					strength = 0.72
				elif not bool(unlock_info["usable"]):
					col = Color(0.96, 0.56, 0.34) # Warm amber-crimson highlight for locked terrain!
					strength = 0.52
				elif not fid.is_empty():
					col = Color(0.48, 0.96, 0.62) # Bountiful natural resource highlight!
					strength = 0.48
				else:
					col = Color(0.95, 0.96, 1.0)
					strength = 0.35
			elif is_danger:
				# Permanent subtle crimson threat rim so Dangerous Fauna tiles stand out across the valley!
				col = Color(0.96, 0.20, 0.16)
				strength = 0.34

		mat.set_shader_parameter("highlight_color", col)
		mat.set_shader_parameter("highlight_strength", strength)


func _on_age_zoomed_out(_new_age: int, _bonuses: Dictionary) -> void:
	selected_hex = state.hex_map.globe_home_coord if (state != null and state.hex_map.is_globe) else Vector2i.ZERO
	rebuild_map(true)


func _is_globe_mode() -> bool:
	return state != null and state.hex_map != null and state.hex_map.is_globe


func _process(delta: float) -> void:
	if not visible:
		return
	var globe := _is_globe_mode()
	# Keyboard orbit / pan shortcuts
	if Input.is_key_pressed(KEY_Q):
		cam_yaw -= delta * 1.4
	if Input.is_key_pressed(KEY_E):
		cam_yaw += delta * 1.4
	if globe:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			cam_yaw -= delta * 1.5
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			cam_yaw += delta * 1.5
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			cam_pitch = clampf(cam_pitch + delta * 1.2, -1.25, 1.25)
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			cam_pitch = clampf(cam_pitch - delta * 1.2, -1.25, 1.25)
		cam_focus = Vector3(0.0, -0.55, 0.0)
	else:
		var pan_speed := delta * 6.5
		var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			cam_focus += forward * pan_speed
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			cam_focus -= forward * pan_speed
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			cam_focus -= right * pan_speed
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			cam_focus += right * pan_speed
		_clamp_cam_focus()

	cam_distance = lerpf(cam_distance, target_cam_distance, delta * 5.0)
	if orbital_ring_root != null and orbital_ring_root.get_child_count() > 0:
		orbital_ring_root.rotation.y += delta * 0.14
	_update_camera_transform()


func _input(event: InputEvent) -> void:
	if not visible or camera == null:
		return
	var globe := _is_globe_mode()
	# Always clear drag states on mouse release even if released over a HUD control!
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_dragging_orbit = false
			elif mb.button_index == MOUSE_BUTTON_MIDDLE:
				_dragging_pan = false
				_pan_grab_valid = false
			elif mb.button_index == MOUSE_BUTTON_LEFT and _left_dragged:
				_left_pressed = false
				_left_dragged = false
				_pan_grab_valid = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_orbit or (globe and (_dragging_pan or _left_dragged)):
			var delta := mm.position - _last_mouse
			_last_mouse = mm.position
			cam_yaw -= delta.x * 0.0075
			if globe:
				cam_pitch = clampf(cam_pitch + delta.y * 0.0065, -1.25, 1.25)
			else:
				cam_pitch = clampf(cam_pitch + delta.y * 0.006, 0.42, 1.32)
		elif _dragging_pan or _left_dragged:
			_apply_ground_pan(mm.position)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or camera == null:
		return
	var globe := _is_globe_mode()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var min_d := 10.5 if globe else 4.5
		var max_d := 31.0 if globe else 29.0
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_cam_distance = clampf(target_cam_distance - 1.3, min_d, max_d)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_cam_distance = clampf(target_cam_distance + 1.3, min_d, max_d)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_orbit = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_pan = mb.pressed
			_last_mouse = mb.position
			if mb.pressed and not globe:
				_begin_ground_pan(mb.position)
			else:
				_pan_grab_valid = false
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_left_pressed = true
				_left_dragged = false
				_left_press_pos = mb.position
				_last_mouse = mb.position
			else:
				var was_click := _left_pressed and not _left_dragged
				_left_pressed = false
				_left_dragged = false
				_pan_grab_valid = false
				if was_click:
					var picked := _raycast_hex(mb.position)
					if picked != Vector2i(999, 999):
						selected_hex = picked
						_refresh_tile_highlights()
						hex_clicked.emit(picked)

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_orbit or _dragging_pan or _left_dragged:
			return
		if _left_pressed:
			if mm.position.distance_to(_left_press_pos) >= 6.0:
				_left_dragged = true
				if globe:
					_last_mouse = mm.position
				else:
					_begin_ground_pan(_last_mouse)
					_apply_ground_pan(mm.position)
			else:
				_last_mouse = mm.position
		else:
			var picked := _raycast_hex(mm.position)
			if picked != hovered_hex:
				hovered_hex = picked
				_refresh_tile_highlights()
				hex_hovered.emit(picked)

	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_HOME:
			if globe:
				cam_focus = Vector3(0.0, -0.75, 0.0)
				cam_yaw = 0.25
				cam_pitch = 0.32
			else:
				cam_focus = Vector3(0.0, -0.35, 0.55)
			_update_camera_transform()


func _begin_ground_pan(screen_pos: Vector2) -> void:
	_last_mouse = screen_pos
	var hit := _screen_to_ground(screen_pos)
	if hit.y > -50.0:
		_pan_grab_world = hit
		_pan_grab_valid = true
	else:
		_pan_grab_valid = false


func _apply_ground_pan(screen_pos: Vector2) -> void:
	var delta := screen_pos - _last_mouse
	_last_mouse = screen_pos
	var now_world := _screen_to_ground(screen_pos)
	if _pan_grab_valid and now_world.y > -50.0:
		cam_focus.x += _pan_grab_world.x - now_world.x
		cam_focus.z += _pan_grab_world.z - now_world.z
		_clamp_cam_focus()
		_update_camera_transform()
		_pan_grab_world = _screen_to_ground(screen_pos)
	else:
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var scale_factor := cam_distance * 0.0018
		cam_focus += (-right * delta.x + forward * delta.y) * scale_factor
		_clamp_cam_focus()
		_update_camera_transform()


func _screen_to_ground(screen_pos: Vector2) -> Vector3:
	if camera == null:
		return Vector3(0.0, -100.0, 0.0)
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.05:
		return Vector3(0.0, -100.0, 0.0)
	var plane_y := 0.20
	var t := (plane_y - origin.y) / dir.y
	if t < 0.0:
		return Vector3(0.0, -100.0, 0.0)
	return origin + dir * t


func _clamp_cam_focus() -> void:
	var rad := state.hex_map.radius if state != null else 2
	var lim := maxf(6.5, float(rad) * 2.8 + 2.0)
	cam_focus.x = clampf(cam_focus.x, -lim, lim)
	cam_focus.z = clampf(cam_focus.z, -lim, lim)


func _raycast_hex(screen_pos: Vector2) -> Vector2i:
	var space := get_world_3d().direct_space_state
	if space == null:
		return Vector2i(999, 999)
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var res := space.intersect_ray(query)
	if res.is_empty():
		return Vector2i(999, 999)
	var collider: Object = res.get("collider")
	if collider != null and collider.has_meta("hex_coord"):
		return collider.get_meta("hex_coord")
	return Vector2i(999, 999)


func set_active(active: bool) -> void:
	visible = active
	if sun_light != null:
		sun_light.visible = active
	if globe_fill_light != null:
		globe_fill_light.visible = active and _is_globe_mode()
	if camera != null and active:
		camera.current = true


func _setup_environment() -> void:
	# Warm golden-hour diorama sun (calibrated for crisp contrast, zero blowout!)
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.90, 0.74)
	sun_light.light_energy = 0.88
	sun_light.shadow_enabled = true
	sun_light.shadow_opacity = 0.72
	sun_light.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	add_child(sun_light)

	# Cool space rim fill light (only enabled in 3D Planet Earth Globe mode!)
	globe_fill_light = DirectionalLight3D.new()
	globe_fill_light.light_color = Color(0.45, 0.72, 1.0)
	globe_fill_light.light_energy = 0.42
	globe_fill_light.shadow_enabled = false
	globe_fill_light.visible = false
	add_child(globe_fill_light)

	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.1
	camera.far = 160.0
	camera_pivot.add_child(camera)
	cam_distance = 10.2
	target_cam_distance = 10.2
	_update_camera_transform()


func _update_camera_transform() -> void:
	if camera == null:
		return
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch),
		sin(cam_pitch),
		cos(cam_yaw) * cos(cam_pitch)
	) * cam_distance
	camera.global_position = cam_focus + offset
	camera.look_at(cam_focus, Vector3.UP)

	if sun_light != null:
		if _is_globe_mode():
			# Keep the sunlit day hemisphere gently offset to the upper-right of the orbital camera
			# so whichever continent the player spins to face is brightly lit with a dramatic limb!
			var sun_yaw := cam_yaw + 0.48
			var sun_pitch := clampf(cam_pitch + 0.34, -0.85, 1.05)
			var sun_dir := Vector3(
				sin(sun_yaw) * cos(sun_pitch),
				sin(sun_pitch),
				cos(sun_yaw) * cos(sun_pitch)
			).normalized()
			sun_light.look_at_from_position(sun_dir * 20.0, Vector3.ZERO, Vector3.UP)
			if globe_fill_light != null:
				globe_fill_light.look_at_from_position(-sun_dir * 20.0 + Vector3(0.0, 6.0, 0.0), Vector3.ZERO, Vector3.UP)
		else:
			sun_light.position = Vector3.ZERO
			sun_light.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
		_apply_dynamic_sun_mood()


func _apply_dynamic_sun_mood() -> void:
	if sun_light == null:
		return
	var is_globe := _is_globe_mode()
	var base_energy := 1.08 if is_globe else 0.88
	var sun_col := Color(1.0, 0.90, 0.74)
	var fill_col := Color(0.45, 0.72, 1.0)
	if state != null:
		var is_ga := state.golden_age_turns > 0
		var frost := state.get_effective_frost_intensity()
		var heat_t := clampf(float(state.climate_heat) / 10.0, 0.0, 1.0)
		if state.current_age >= 12:
			sun_col = Color(0.96, 0.94, 1.0)
			fill_col = Color(0.56, 0.88, 1.0)
		elif state.current_age >= 9:
			sun_col = Color(1.0, 0.95, 0.88)
			fill_col = Color(0.42, 0.76, 1.0)
		elif state.current_age == 7 and heat_t > 0.2:
			sun_col = sun_col.lerp(Color(1.0, 0.78, 0.56), heat_t * 0.65)
		if frost >= 0.45 and not is_globe:
			sun_col = sun_col.lerp(Color(0.80, 0.90, 1.0), clampf(frost - 0.30, 0.0, 0.65))
		if is_ga:
			sun_col = sun_col.lerp(Color(1.0, 0.94, 0.66), 0.55)
			fill_col = Color(1.0, 0.86, 0.46)
			base_energy += 0.16
	sun_light.light_color = sun_col
	sun_light.light_energy = base_energy
	if globe_fill_light != null:
		globe_fill_light.light_color = fill_col
