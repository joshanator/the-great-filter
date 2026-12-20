class_name DioramaWorld
extends Node3D

## Stylized 3D Earth Hex Diorama Renderer & Interactive Camera for The Great Filter.
## Handles procedural beveled hexes, Age Zoom-Out transitions, building visuals,
## animated tiny humans, creeping Ice Age frost, and crisp mouse hex picking.

signal hex_hovered(coord: Vector2i)
signal hex_clicked(coord: Vector2i)

var state: GameState
var camera: Camera3D
var camera_pivot: Node3D
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment

var tiles_root: Node3D
var buildings_root: Node3D
var humans_root: Node3D

var tile_nodes: Dictionary = {}      # Vector2i -> {root: Node3D, mesh: MeshInstance3D, mat: ShaderMaterial, water: MeshInstance3D}
var building_nodes: Dictionary = {}  # Vector2i -> Node3D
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
var _last_mouse: Vector2 = Vector2.ZERO


func _ready() -> void:
	_setup_environment()
	tiles_root = Node3D.new()
	tiles_root.name = "TilesRoot"
	add_child(tiles_root)

	buildings_root = Node3D.new()
	buildings_root.name = "BuildingsRoot"
	add_child(buildings_root)

	humans_root = Node3D.new()
	humans_root.name = "HumansRoot"
	add_child(humans_root)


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
	for ch in buildings_root.get_children():
		ch.queue_free()
	tile_nodes.clear()
	building_nodes.clear()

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

		# Biome decorative props (trees, boulders, water)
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

	# Fit camera distance nicely to map radius
	target_cam_distance = 8.6 if state.hex_map.radius <= 2 else 12.2
	cam_focus = Vector3.ZERO
	sync_visuals()


func sync_visuals() -> void:
	if state == null:
		return

	var ash_lvl := state.horizon.get_ash_intensity()

	# 1. Update frost/ash shaders & 3D buildings per hex
	for coord in state.hex_map.tiles:
		if not tile_nodes.has(coord):
			continue
		var t: Dictionary = state.hex_map.tiles[coord]
		var tn: Dictionary = tile_nodes[coord]
		var mat: ShaderMaterial = tn["mat"]
		var frost := float(t.get("frost", 0.0))
		mat.set_shader_parameter("frost_amount", frost)
		mat.set_shader_parameter("ash_amount", ash_lvl)
		if tn["water"] != null:
			var wmat: ShaderMaterial = tn["water"].material_override
			if wmat != null:
				wmat.set_shader_parameter("frost_amount", frost)

		# Rebuild building mesh for this hex
		if building_nodes.has(coord) and is_instance_valid(building_nodes[coord]):
			building_nodes[coord].queue_free()
			building_nodes.erase(coord)

		var bid := String(t["building_id"])
		var props: Node3D = tn["props"]
		if not bid.is_empty():
			var card := state.data.get_card(bid)
			var staffed := (int(card.get("slots", 0)) <= 0) or ((int(t["staffed_normals"]) + int(t["staffed_specialists"])) >= int(card.get("slots", 0)))
			var bnode := HexMeshFactory.create_building_mesh(String(card.get("mesh_type", "camp")), int(t["level"]), staffed)
			var wp := HexMap.axial_to_world(coord)
			bnode.position = Vector3(wp.x, float(t["elevation"]), wp.z)
			buildings_root.add_child(bnode)
			building_nodes[coord] = bnode
			if props != null and String(t["biome"]) != "river" and String(t["biome"]) != "coast":
				props.visible = false
		else:
			if props != null:
				props.visible = true
			if bool(t.get("is_capital", false)) and state.current_age >= 2:
				var cap := HexMeshFactory.create_capital_monument()
				var wp := HexMap.axial_to_world(coord)
				cap.position = Vector3(wp.x, float(t["elevation"]), wp.z)
				buildings_root.add_child(cap)
				building_nodes[coord] = cap

	_sync_human_agents()
	_refresh_tile_highlights()


func _sync_human_agents() -> void:
	# Build desired list of animated tiny 3D humans on the diorama (capped for clean readability)
	var desired: Array = [] # {cls: String, pos: Vector3, working: bool}
	var origin_tile := state.hex_map.get_tile(Vector2i.ZERO)
	var origin_elev := float(origin_tile.get("elevation", 0.18))

	# Assigned Normals & Specialists walk directly onto their staffed hexes!
	for coord in state.hex_map.tiles:
		var t: Dictionary = state.hex_map.tiles[coord]
		var wp := HexMap.axial_to_world(coord)
		var elev := float(t["elevation"])
		for i in range(int(t["staffed_normals"])):
			var a := float(i) * 1.9 + 0.6
			desired.append({"cls": "normal", "pos": Vector3(wp.x + cos(a) * 0.36, elev, wp.z + sin(a) * 0.36), "working": true})
		for i in range(int(t["staffed_specialists"])):
			var a := float(i) * 1.9 + 2.5
			desired.append({"cls": "specialist", "pos": Vector3(wp.x + cos(a) * 0.36, elev, wp.z + sin(a) * 0.36), "working": true})

	# Idle Normals, Idle Specialists, Dependents, and Named Geniuses gather around the Origin Valley center
	var idle_ring := 0
	for _i in range(min(8, state.population.get_idle_normals(state.hex_map))):
		var a := float(idle_ring) * 0.95
		desired.append({"cls": "normal", "pos": Vector3(cos(a) * 0.42, origin_elev, sin(a) * 0.42), "working": false})
		idle_ring += 1
	for _i in range(min(5, state.population.get_idle_specialists(state.hex_map))):
		var a := float(idle_ring) * 0.95
		desired.append({"cls": "specialist", "pos": Vector3(cos(a) * 0.55, origin_elev, sin(a) * 0.55), "working": false})
		idle_ring += 1
	for _i in range(min(6, state.population.dependent_total)):
		var a := float(idle_ring) * 0.95
		desired.append({"cls": "dependent", "pos": Vector3(cos(a) * 0.64, origin_elev, sin(a) * 0.64), "working": false})
		idle_ring += 1
	for g in state.population.geniuses:
		var a := float(idle_ring) * 1.15
		desired.append({"cls": "genius", "pos": Vector3(cos(a) * 0.72, origin_elev, sin(a) * 0.72), "working": false})
		idle_ring += 1

	# Rebuild/retarget agents smoothly
	var needs_rebuild := desired.size() != human_agents.size()
	if not needs_rebuild:
		for i in range(desired.size()):
			if human_agents[i].human_class != String(desired[i]["cls"]):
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
			agent.is_working = bool(d["working"])
			human_agents.append(agent)
	else:
		for i in range(desired.size()):
			human_agents[i].move_to(desired[i]["pos"], bool(desired[i]["working"]))


func _refresh_tile_highlights() -> void:
	if state == null:
		return
	var preview_card := {}
	if preview_card_index >= 0 and preview_card_index < state.deck.hand.size():
		preview_card = state.data.get_card(state.deck.hand[preview_card_index])
	var is_struct_preview := String(preview_card.get("type", "")) == "STRUCTURE"

	for coord in tile_nodes:
		var mat: ShaderMaterial = tile_nodes[coord]["mat"]
		var col := Color(1.0, 0.9, 0.45)
		var strength := 0.0

		if is_struct_preview:
			var check := state.hex_map.can_place_structure(coord, preview_card)
			if check["ok"]:
				var mode := String(check["mode"])
				if mode == "stack":
					col = Color(1.0, 0.85, 0.25) # Gold = Stack Level Up!
				elif mode == "evolve":
					col = Color(0.28, 0.90, 1.0) # Cyan = Era Evolve!
				else:
					col = Color(0.32, 0.95, 0.50) # Emerald = Build!
				strength = 0.82 if coord == hovered_hex else 0.42
			elif coord == hovered_hex:
				col = Color(0.95, 0.28, 0.25)
				strength = 0.65
		else:
			if coord == selected_hex:
				col = Color(1.0, 0.84, 0.36)
				strength = 0.75
			elif coord == hovered_hex:
				col = Color(0.95, 0.96, 1.0)
				strength = 0.35

		mat.set_shader_parameter("highlight_color", col)
		mat.set_shader_parameter("highlight_strength", strength)


func _on_age_zoomed_out(_new_age: int, _bonuses: Dictionary) -> void:
	selected_hex = Vector2i.ZERO
	rebuild_map(true)


func _process(delta: float) -> void:
	if not visible:
		return
	# Keyboard orbit / pan shortcuts
	if Input.is_key_pressed(KEY_Q):
		cam_yaw -= delta * 1.4
	if Input.is_key_pressed(KEY_E):
		cam_yaw += delta * 1.4
	var pan_speed := delta * 6.0
	var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	if Input.is_key_pressed(KEY_W):
		cam_focus += forward * pan_speed
	if Input.is_key_pressed(KEY_S):
		cam_focus -= forward * pan_speed
	if Input.is_key_pressed(KEY_A):
		cam_focus -= right * pan_speed
	if Input.is_key_pressed(KEY_D):
		cam_focus += right * pan_speed
	cam_focus.x = clampf(cam_focus.x, -6.0, 6.0)
	cam_focus.z = clampf(cam_focus.z, -6.0, 6.0)

	cam_distance = lerpf(cam_distance, target_cam_distance, delta * 5.0)
	_update_camera_transform()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or camera == null:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_cam_distance = clampf(target_cam_distance - 1.0, 4.5, 18.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_cam_distance = clampf(target_cam_distance + 1.0, 4.5, 18.0)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_orbit = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_pan = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var picked := _raycast_hex(mb.position)
			if picked != Vector2i(999, 999):
				selected_hex = picked
				_refresh_tile_highlights()
				hex_clicked.emit(picked)

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_orbit:
			var delta := mm.position - _last_mouse
			_last_mouse = mm.position
			cam_yaw -= delta.x * 0.007
			cam_pitch = clampf(cam_pitch + delta.y * 0.006, 0.42, 1.32)
		elif _dragging_pan:
			var delta := mm.position - _last_mouse
			_last_mouse = mm.position
			var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
			var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
			cam_focus += (-right * delta.x + forward * delta.y) * 0.015
		else:
			var picked := _raycast_hex(mm.position)
			if picked != hovered_hex:
				hovered_hex = picked
				_refresh_tile_highlights()
				hex_hovered.emit(picked)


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


func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.48, 0.68)
	sky_mat.sky_horizon_color = Color(0.84, 0.80, 0.72)
	sky_mat.ground_bottom_color = Color(0.62, 0.68, 0.74)
	sky_mat.ground_horizon_color = Color(0.82, 0.80, 0.74)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.22
	env.fog_enabled = true
	env.fog_light_color = Color(0.82, 0.84, 0.86)
	env.fog_density = 0.008
	world_env.environment = env
	add_child(world_env)

	# Warm golden-hour diorama sun
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.93, 0.80)
	sun_light.light_energy = 1.45
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	add_child(sun_light)

	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.near = 0.1
	camera.far = 150.0
	camera_pivot.add_child(camera)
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
