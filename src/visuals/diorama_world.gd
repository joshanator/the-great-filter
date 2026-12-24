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
var synergy_arcs_root: Node3D
var placement_ghost_root: Node3D
var vfx_root: Node3D
var globe_atmo_root: Node3D
var orbital_ring_root: Node3D
var golden_motes_node: MultiMeshInstance3D
var weather_motes_root: Node3D
var _weather_mode: String = ""
var _orbital_ring_key: String = ""
var _world_tweens: Array[Tween] = []

var tile_nodes: Dictionary = {}      # Vector2i -> {root: Node3D, mesh: MeshInstance3D, mat: ShaderMaterial, water: MeshInstance3D}
var feature_nodes: Dictionary = {}   # Vector2i -> {node: Node3D, fid: String, built: bool}
var building_nodes: Dictionary = {}  # Vector2i -> Node3D
var building_sigs: Dictionary = {}   # Vector2i -> String (cached mesh signature so buildings aren't rebuilt unnecessarily!)
var _building_cache_warm: bool = false
var _synergy_arc_key: String = ""
var _placement_ghost_key: String = ""
var _ghost_base_pos: Vector3 = Vector3.ZERO
var _ghost_normal: Vector3 = Vector3.UP
var _anim_time: float = 0.0
var _shake_trauma: float = 0.0
var screen_shake_enabled: bool = true
var camera_speed_mult: float = 1.0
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

	synergy_arcs_root = Node3D.new()
	synergy_arcs_root.name = "SynergyArcsRoot"
	add_child(synergy_arcs_root)

	placement_ghost_root = Node3D.new()
	placement_ghost_root.name = "PlacementGhostRoot"
	add_child(placement_ghost_root)

	vfx_root = Node3D.new()
	vfx_root.name = "VfxRoot"
	add_child(vfx_root)

	globe_atmo_root = Node3D.new()
	globe_atmo_root.name = "GlobeAtmoRoot"
	add_child(globe_atmo_root)

	orbital_ring_root = Node3D.new()
	orbital_ring_root.name = "OrbitalRingRoot"
	add_child(orbital_ring_root)

	golden_motes_node = HexMeshFactory.create_golden_age_motes()
	add_child(golden_motes_node)

	weather_motes_root = Node3D.new()
	weather_motes_root.name = "WeatherMotesRoot"
	add_child(weather_motes_root)


func bind_state(game_state: GameState) -> void:
	state = game_state
	state.state_changed.connect(sync_visuals)
	state.age_zoomed_out.connect(_on_age_zoomed_out)
	state.vfx_event_triggered.connect(_spawn_orbital_beam)
	state.tile_event_triggered.connect(func(_t: String, _m: String, sev: String):
		if sev == "danger":
			add_camera_shake(0.32)
	)
	rebuild_map()


func apply_settings(settings_mgr: SettingsManager) -> void:
	if settings_mgr == null:
		return
	screen_shake_enabled = settings_mgr.screen_shake
	camera_speed_mult = settings_mgr.camera_speed


func add_camera_shake(amount: float) -> void:
	if not screen_shake_enabled:
		return
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 0.85)


var _hovered_threat_hexes: Dictionary = {} # Vector2i -> "helper" | "unstaffed_helper" | "hazard"


func set_preview_card(hand_index: int) -> void:
	preview_card_index = hand_index
	if hand_index >= 0:
		_hovered_threat_hexes.clear()
	_refresh_tile_highlights()


func set_hovered_threat(threat_inst: Dictionary) -> void:
	if state == null or threat_inst.is_empty():
		if not _hovered_threat_hexes.is_empty():
			_hovered_threat_hexes.clear()
			_refresh_tile_highlights()
		return
	var scan := state.get_threat_relevant_hexes(threat_inst)
	_hovered_threat_hexes = scan.get("hexes", {})
	_refresh_tile_highlights()


func set_scan_hexes(hexes: Dictionary) -> void:
	if hexes.is_empty():
		if not _hovered_threat_hexes.is_empty():
			_hovered_threat_hexes.clear()
			_refresh_tile_highlights()
		return
	_hovered_threat_hexes = hexes.duplicate()
	_refresh_tile_highlights()


func select_hex(coord: Vector2i) -> void:
	selected_hex = coord
	_refresh_tile_highlights()


func focus_on_hex(coord: Vector2i) -> bool:
	## Smoothly pans the diorama camera (or rotates the 3D Planet Earth Globe) directly onto coord!
	if state == null or not state.hex_map.has_tile(coord):
		return false
	selected_hex = coord
	_refresh_tile_highlights()
	if _is_globe_mode():
		var n := state.hex_map.get_tile_surface_normal(coord).normalized()
		var target_yaw := atan2(n.x, n.z)
		var target_pitch := clampf(asin(clampf(n.y, -0.96, 0.96)), -1.12, 1.15)
		var delta_yaw := wrapf(target_yaw - cam_yaw, -PI, PI)
		var dest_yaw := cam_yaw + delta_yaw
		var start_yaw := cam_yaw
		var start_pitch := cam_pitch
		if is_inside_tree():
			var tw := _track_tween(create_tween())
			tw.tween_method(func(t: float):
				cam_yaw = lerpf(start_yaw, dest_yaw, t)
				cam_pitch = lerpf(start_pitch, target_pitch, t)
				_update_camera_transform()
			, 0.0, 1.0, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		else:
			cam_yaw = dest_yaw
			cam_pitch = target_pitch
			_update_camera_transform()
	else:
		var wp := HexMap.axial_to_world(coord, 1.00)
		var start_focus := cam_focus
		var dest_focus := Vector3(wp.x, -0.35, wp.z + 0.55)
		var rad := state.hex_map.radius
		var lim := maxf(6.5, float(rad) * 2.8 + 2.0)
		dest_focus.x = clampf(dest_focus.x, -lim, lim)
		dest_focus.z = clampf(dest_focus.z, -lim, lim)
		if is_inside_tree():
			var tw := _track_tween(create_tween())
			tw.tween_method(func(t: float):
				cam_focus = start_focus.lerp(dest_focus, t)
				_update_camera_transform()
			, 0.0, 1.0, 0.36).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		else:
			cam_focus = dest_focus
			_update_camera_transform()
	return true


func _kill_world_tweens() -> void:
	for tw in _world_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_world_tweens.clear()


func _track_tween(tw: Tween) -> Tween:
	# Prune finished tweens lazily so the array stays tiny
	for i in range(_world_tweens.size() - 1, -1, -1):
		if _world_tweens[i] == null or not _world_tweens[i].is_valid():
			_world_tweens.remove_at(i)
	_world_tweens.append(tw)
	return tw


func get_tile_visual_scale(coord: Vector2i) -> float:
	if not tile_nodes.has(coord):
		return 0.0
	var root_n: Node3D = tile_nodes[coord].get("root") as Node3D
	if root_n == null or not is_instance_valid(root_n):
		return 0.0
	return root_n.scale.x


func rebuild_map(animate_pop: bool = true) -> void:
	if state == null:
		return
	_kill_world_tweens()
	for ch in tiles_root.get_children():
		ch.queue_free()
	for ch in rivers_root.get_children():
		ch.queue_free()
	for ch in features_root.get_children():
		ch.queue_free()
	for ch in buildings_root.get_children():
		ch.queue_free()
	for ch in synergy_arcs_root.get_children():
		ch.queue_free()
	if placement_ghost_root != null:
		for ch in placement_ghost_root.get_children():
			ch.queue_free()
	_placement_ghost_key = ""
	for ch in vfx_root.get_children():
		ch.queue_free()
	for ch in globe_atmo_root.get_children():
		ch.queue_free()
	tile_nodes.clear()
	feature_nodes.clear()
	building_nodes.clear()
	building_sigs.clear()
	_building_cache_warm = false
	_synergy_arc_key = ""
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
			var inv_b := b.transposed()
			var w_orig := n * outer_r
			var max_cr := 0.95
			for cp in corners:
				var u: Vector3 = (cp as Vector3).normalized()
				var lp := inv_b * (u * outer_r - w_orig)
				max_cr = maxf(max_cr, Vector2(lp.x, lp.z).length())
			mat.set_shader_parameter("tile_radius", max_cr)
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
				var tw := _track_tween(hex_root.create_tween())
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
	var want_fleet := state.hex_map.is_globe and state.current_age >= 9
	var fleet_tier := 2 if state.current_age >= 11 else (1 if want_fleet else 0)
	var mp: Dictionary = state.get_era_systems_status().get("megaprojects", {})
	var has_dyson := state.hex_map.is_globe and bool(mp.get("dyson_swarm", false))
	var has_mat := state.hex_map.is_globe and bool(mp.get("matrioshka_brain", false))
	var has_cond := state.hex_map.is_globe and bool(mp.get("transcendence_conduit", false))
	var key := "%s_%s_%s_%d_%d%d%d" % [
		str(state.hex_map.is_globe), str(want_ring), str(want_dyson), fleet_tier,
		1 if has_dyson else 0, 1 if has_mat else 0, 1 if has_cond else 0
	]
	if _orbital_ring_key == key:
		return
	_orbital_ring_key = key
	for ch in orbital_ring_root.get_children():
		ch.queue_free()
	if want_ring:
		if state.hex_map.is_globe:
			var base_dyson := want_dyson and not (has_dyson or has_mat or has_cond)
			orbital_ring_root.add_child(HexMeshFactory.create_globe_orbital_ring(HexMap.GLOBE_RADIUS, base_dyson))
		else:
			orbital_ring_root.add_child(HexMeshFactory.create_orbital_dyson_ring(state.hex_map.radius))
	if want_fleet:
		orbital_ring_root.add_child(HexMeshFactory.create_globe_orbital_fleet(HexMap.GLOBE_RADIUS, state.current_age))
	if has_dyson or has_mat or has_cond:
		orbital_ring_root.add_child(HexMeshFactory.create_globe_megaproject_halo(HexMap.GLOBE_RADIUS, has_dyson, has_mat, has_cond))


func get_active_weather_mode() -> String:
	if state == null:
		return ""
	var is_globe := state.hex_map.is_globe
	for inst in state.horizon.get_active_cataclysms():
		var vtag := String(inst.get("visual_tag", ""))
		if vtag == "frost":
			return "snow"
		if vtag == "ash" or vtag == "raids" or vtag == "climate":
			return "ash"
		if vtag == "plague":
			return "plague"
	if not is_globe:
		if state.get_effective_frost_intensity() >= 0.55:
			return "snow"
		if state.current_age >= 7 and state.climate_heat >= 6:
			return "ash"
	return ""


func _sync_weather_motes() -> void:
	if weather_motes_root == null or state == null:
		return
	var desired := get_active_weather_mode()
	if state.hex_map.is_globe and desired == "snow":
		desired = ""
	if desired == _weather_mode:
		return
	_weather_mode = desired
	for ch in weather_motes_root.get_children():
		ch.queue_free()
	if not _weather_mode.is_empty():
		weather_motes_root.add_child(HexMeshFactory.create_weather_motes(_weather_mode))


func _sync_globe_atmosphere() -> void:
	if state == null or globe_atmo_root == null or globe_atmo_root.get_child_count() == 0:
		return
	var atmo_root := globe_atmo_root.get_child(0)
	var atmo_mi := atmo_root.get_node_or_null("AtmosphereHalo") as MeshInstance3D
	var cloud_mi := atmo_root.get_node_or_null("CloudLayer") as MeshInstance3D
	var aurora_mi := atmo_root.get_node_or_null("AuroraLayer") as MeshInstance3D
	var era_sys := state.get_era_systems_status()
	var is_win := state.victory_achieved
	var is_ga := state.golden_age_turns > 0
	var unaligned := state.current_age >= 9 and not bool(era_sys.get("ai_aligned", true))
	var hot := state.current_age >= 7 and state.climate_heat >= 7
	var has_cosmic := false
	for inst in state.horizon.active_threats:
		var vec := String(inst.get("vector", ""))
		if vec == "cos" or vec == "hub" or String(inst.get("id", "")) == "solar_superflare":
			has_cosmic = true
			break

	if atmo_mi != null and atmo_mi.material_override is ShaderMaterial:
		var amat := atmo_mi.material_override as ShaderMaterial
		var acol := Vector3(0.24, 0.68, 1.0)
		var aint := 1.35
		if is_win:
			acol = Vector3(0.45, 0.96, 1.0)
			aint = 1.85
		elif unaligned:
			acol = Vector3(0.96, 0.28, 0.56)
			aint = 1.55
		elif hot:
			acol = Vector3(0.95, 0.46, 0.22)
			aint = 1.50
		elif is_ga:
			acol = Vector3(0.96, 0.82, 0.36)
			aint = 1.55
		elif state.current_age >= 12:
			acol = Vector3(0.36, 0.82, 1.0)
			aint = 1.50
		amat.set_shader_parameter("atmo_color", acol)
		amat.set_shader_parameter("atmo_intensity", aint)

	if cloud_mi != null and cloud_mi.material_override is ShaderMaterial:
		var cmat := cloud_mi.material_override as ShaderMaterial
		var ccol := Vector3(0.92, 0.96, 1.0)
		var cop := 0.24
		if is_win:
			ccol = Vector3(0.84, 0.99, 1.0)
			cop = 0.22
		elif unaligned:
			ccol = Vector3(0.94, 0.64, 0.80)
			cop = 0.28
		elif hot:
			ccol = Vector3(0.96, 0.74, 0.52)
			cop = 0.33
		elif is_ga:
			ccol = Vector3(1.0, 0.94, 0.76)
			cop = 0.26
		cmat.set_shader_parameter("cloud_color", ccol)
		cmat.set_shader_parameter("cloud_opacity", cop)

	if aurora_mi != null and aurora_mi.material_override is ShaderMaterial:
		var aumat := aurora_mi.material_override as ShaderMaterial
		var au_col := Vector3(0.22, 0.96, 0.70)
		var au_acc := Vector3(0.42, 0.64, 1.0)
		var au_str := 0.28
		if is_win:
			au_col = Vector3(1.0, 0.88, 0.40)
			au_acc = Vector3(0.42, 0.96, 1.0)
			au_str = 0.78
		elif is_ga:
			au_col = Vector3(1.0, 0.86, 0.38)
			au_acc = Vector3(0.38, 0.96, 0.76)
			au_str = 0.58
		elif has_cosmic:
			au_col = Vector3(0.30, 0.98, 0.84)
			au_acc = Vector3(0.76, 0.44, 1.0)
			au_str = 0.62
		elif state.current_age >= 11:
			au_col = Vector3(0.32, 0.94, 0.98)
			au_acc = Vector3(0.72, 0.54, 1.0)
			au_str = 0.48
		aumat.set_shader_parameter("aurora_color", au_col)
		aumat.set_shader_parameter("aurora_accent", au_acc)
		aumat.set_shader_parameter("aurora_strength", au_str)


func sync_visuals() -> void:
	if state == null:
		return
	_sync_orbital_ring()
	_sync_weather_motes()
	_sync_globe_atmosphere()
	_apply_dynamic_sun_mood()

	var is_globe := state.hex_map.is_globe
	var ash_lvl := state.horizon.get_ash_intensity()
	var agrarian_on := state.is_agrarian_mechanics_active()
	var irrigated_hexes: Dictionary = state.hex_map.get_irrigated_hexes() if agrarian_on else {}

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
			var f_target_scale := Vector3.ONE * 0.78 if has_bldg else Vector3.ONE
			if has_bldg:
				fnode.position = surf_pos + surf_basis * Vector3(0.38, 0.01, 0.36)
				fnode.basis = surf_basis
				fnode.scale = f_target_scale
			else:
				fnode.position = surf_pos
				fnode.basis = surf_basis
			features_root.add_child(fnode)
			var hroot: Node3D = tn["root"]
			if not is_globe and hroot != null and hroot.scale.x < 0.10:
				fnode.scale = Vector3(0.01, 0.01, 0.01)
				var ftw := _track_tween(fnode.create_tween())
				ftw.tween_interval(float(HexMap.hex_distance(coord, Vector2i.ZERO)) * 0.055)
				ftw.tween_property(fnode, "scale", f_target_scale, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			feature_nodes[coord] = {"node": fnode, "fid": fid, "built": has_bldg}

		# Sync building mesh ONLY when signature changes (huge perf win + enables bouncy placement juice!)
		var props: Node3D = tn["props"]
		var desired_sig := ""
		var card := {}
		var staffed := true
		if has_bldg:
			card = state.data.get_card(bid)
			var max_slots := state.population.get_max_slots_for_tile(t, card)
			staffed = (max_slots <= 0) or ((int(t["staffed_normals"]) + int(t["staffed_specialists"])) > 0)
			desired_sig = "B|%s|%d|%d|%s|%d|%d" % [bid, int(t["level"]), 1 if staffed else 0, fid, 1 if is_globe else 0, 1 if state.current_age >= 11 else 0]
		elif bool(t.get("is_capital", false)) and state.current_age >= 2:
			desired_sig = "CAP|%d" % (1 if is_globe else 0)

		var prev_sig := String(building_sigs.get(coord, ""))
		if prev_sig != desired_sig:
			if building_nodes.has(coord) and is_instance_valid(building_nodes[coord]):
				building_nodes[coord].queue_free()
				building_nodes.erase(coord)
			building_sigs[coord] = desired_sig

			if has_bldg:
				var bnode := HexMeshFactory.create_building_mesh(String(card.get("mesh_type", "camp")), int(t["level"]), staffed)
				if is_globe:
					var clights := HexMeshFactory.create_globe_city_lights_mesh(coord.x * 73856093 ^ coord.y * 19349663 ^ state.current_age, state.current_age >= 11)
					bnode.add_child(clights)
				var b_scale := 1.08 if is_globe else 1.0
				var target_scale := Vector3.ONE * ((0.90 if not fid.is_empty() else 1.0) * b_scale)
				if not fid.is_empty():
					bnode.position = surf_pos + surf_basis * Vector3(-0.16, 0.0, -0.14)
				else:
					bnode.position = surf_pos
				bnode.basis = surf_basis
				bnode.scale = target_scale
				buildings_root.add_child(bnode)
				building_nodes[coord] = bnode

				# Play tactile springy drop-in + golden ripple ONLY on genuine new build/upgrade!
				var prev_parts := prev_sig.split("|")
				var is_new_or_upgrade := _building_cache_warm and (prev_parts.size() < 3 or prev_parts[0] != "B" or prev_parts[1] != bid or int(prev_parts[2]) != int(t["level"]))
				if is_new_or_upgrade:
					bnode.scale = Vector3(target_scale.x * 1.18, 0.06, target_scale.z * 1.18)
					var btw := _track_tween(bnode.create_tween())
					btw.tween_property(bnode, "scale", target_scale, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					var rcol := Color(0.32, 0.94, 1.0) if (prev_parts.size() >= 2 and prev_parts[0] == "B") else Color(1.0, 0.86, 0.36)
					_spawn_build_ripple(surf_pos, surf_basis, rcol)
			elif desired_sig.begins_with("CAP"):
				var cap := HexMeshFactory.create_capital_monument()
				cap.position = surf_pos
				cap.basis = surf_basis
				buildings_root.add_child(cap)
				building_nodes[coord] = cap

		if has_bldg:
			if props != null and String(t["biome"]) != "lake" and String(t["biome"]) != "ocean":
				props.visible = false
		else:
			if props != null:
				props.visible = fid.is_empty() or String(t["biome"]) == "forest" or String(t["biome"]) == "hills"

	_building_cache_warm = true

	# Sync frost onto Civ-style edge river ribbons
	for re in river_entries:
		var fa := float(state.hex_map.get_tile(re["a"]).get("frost", 0.0))
		var fb := float(state.hex_map.get_tile(re["b"]).get("frost", 0.0))
		var rmat: ShaderMaterial = re["mat"]
		if rmat != null:
			rmat.set_shader_parameter("frost_amount", (fa + fb) * 0.5)

	_sync_human_agents()
	_refresh_tile_highlights()


func _spawn_build_ripple(surf_pos: Vector3, surf_basis: Basis, col: Color) -> void:
	if vfx_root == null:
		return
	var rip := HexMeshFactory.create_build_ripple_mesh(col)
	rip.position = surf_pos + surf_basis * Vector3(0.0, 0.06, 0.0)
	rip.basis = surf_basis
	rip.scale = Vector3(0.35, 0.35, 0.35)
	vfx_root.add_child(rip)
	var tw := _track_tween(rip.create_tween())
	tw.set_parallel(true)
	tw.tween_property(rip, "scale", Vector3(1.55, 1.0, 1.55), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var rmat := rip.material_override as StandardMaterial3D
	if rmat != null:
		tw.tween_property(rmat, "albedo_color:a", 0.0, 0.42).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(rip.queue_free)


func _spawn_orbital_beam(coord: Vector2i, kind: String) -> void:
	if vfx_root == null or state == null or not is_inside_tree():
		return
	var target := coord
	if not state.hex_map.has_tile(target):
		target = state.hex_map.globe_home_coord if state.hex_map.is_globe else Vector2i.ZERO
	if not state.hex_map.has_tile(target):
		return
	var surf_pos := state.hex_map.get_tile_surface_pos(target)
	var surf_basis := state.hex_map.get_tile_surface_basis(target)
	var col := Color(0.32, 0.94, 1.0)
	var h := 3.4
	var rad := 0.22
	match kind:
		"megaproject":
			col = Color(1.0, 0.88, 0.34)
			h = 5.4
			rad = 0.34
			add_camera_shake(0.18)
		"countermeasure":
			col = Color(0.28, 0.96, 0.84)
			h = 4.2
			rad = 0.26
		"safeguard":
			col = Color(0.42, 0.92, 1.0)
			h = 2.8
			rad = 0.20
		"genius_inspire":
			col = Color(0.88, 0.56, 1.0)
			h = 4.5
			rad = 0.24
		"relic":
			col = Color(1.0, 0.82, 0.30)
			h = 3.6
			rad = 0.24
		"transcendence":
			col = Color(0.46, 0.96, 1.0)
			h = 7.4
			rad = 0.44
			add_camera_shake(0.28)
			if _is_globe_mode():
				target_cam_distance = maxf(target_cam_distance, 27.0)

	var beam := HexMeshFactory.create_orbital_beam_vfx(col, h, rad)
	beam.position = surf_pos + surf_basis * Vector3(0.0, 0.05, 0.0)
	beam.basis = surf_basis
	beam.scale = Vector3(0.25, 0.12, 0.25)
	vfx_root.add_child(beam)

	var core: MeshInstance3D = beam.get_node_or_null("BeamCore") as MeshInstance3D
	var ring: MeshInstance3D = beam.get_node_or_null("BeamRing") as MeshInstance3D
	var tw := _track_tween(beam.create_tween())
	tw.set_parallel(true)
	tw.tween_property(beam, "scale", Vector3(1.15, 1.22, 1.15), 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if ring != null:
		tw.tween_property(ring, "scale", Vector3(2.4, 1.0, 2.4), 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var rmat := ring.material_override as StandardMaterial3D
		if rmat != null:
			tw.tween_property(rmat, "albedo_color:a", 0.0, 0.82).set_ease(Tween.EASE_IN)
	if core != null:
		var cmat := core.material_override as StandardMaterial3D
		if cmat != null:
			tw.tween_property(cmat, "albedo_color:a", 0.0, 0.85).set_delay(0.18).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(beam.queue_free)


func _sync_human_agents() -> void:
	if humans_root == null:
		return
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
	var arc_source_id := ""
	if is_struct_preview and state.hex_map.has_tile(hovered_hex):
		var hchk := state.hex_map.can_place_structure(hovered_hex, preview_card, state.tech_tree.discovered, state.data)
		if bool(hchk["ok"]):
			arc_source_id = String(preview_card["id"])
			var sprev := state.hex_map.get_placement_synergy_preview(hovered_hex, arc_source_id, state.data)
			for lnk in sprev.get("links", []):
				synergy_neighbors[lnk["neighbor"]] = true
	elif not is_struct_preview and _hovered_threat_hexes.is_empty() and state.hex_map.has_tile(hovered_hex):
		# Hovering an already-built structure reveals its live 3D Synergy Energy Arcs to active neighbors!
		var ht := state.hex_map.get_tile(hovered_hex)
		var hbid := String(ht.get("building_id", ""))
		if not hbid.is_empty():
			arc_source_id = "built:" + hbid
			var sprev2 := state.hex_map.get_placement_synergy_preview(hovered_hex, hbid, state.data)
			for lnk2 in sprev2.get("links", []):
				synergy_neighbors[lnk2["neighbor"]] = true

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
					if not fid.is_empty() and not is_danger:
						if HexMap.is_building_compatible_with_feature(fid, String(preview_card.get("id", ""))):
							col = Color(0.22, 1.0, 0.54) # Vivid Bountiful Emerald = Harnesses Tile Resource!
							strength = 0.96 if coord == hovered_hex else 0.78
						else:
							col = Color(0.98, 0.52, 0.14) # Caution Amber-Orange = Destroys Incompatible Resource!
							strength = 0.96 if coord == hovered_hex else 0.68
					else:
						col = Color(0.42, 1.0, 0.78) # Luminous Mint = Safe Build!
						strength = 0.95 if coord == hovered_hex else 0.62
			elif coord == hovered_hex:
				col = Color(0.95, 0.28, 0.25)
				strength = 0.65
		elif not _hovered_threat_hexes.is_empty():
			# Interactive Extinction Horizon Map Scan Highlighting!
			var role := String(_hovered_threat_hexes.get(coord, ""))
			if role == "helper":
				col = Color(0.28, 0.94, 1.0) # Luminous Cyan = Active counter-structure defending this Threat!
				strength = 0.88
			elif role == "unstaffed_helper":
				col = Color(1.0, 0.84, 0.18) # Radiant Amber-Gold = Existing counter-structure waiting for workers!
				strength = 0.96
			elif role == "hazard":
				col = Color(1.0, 0.22, 0.16) # Fiery Crimson = Structure actively worsening this Threat!
				strength = 0.96
			elif is_danger:
				col = Color(0.96, 0.20, 0.16)
				strength = 0.24
		else:
			if coord == selected_hex:
				col = Color(1.0, 0.36, 0.22) if is_danger else Color(1.0, 0.84, 0.36)
				strength = 0.78
			elif synergy_neighbors.has(coord):
				col = Color(1.0, 0.86, 0.28) # Warm Gold = Active Adjacency Synergy Partner of hovered building!
				strength = 0.76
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

	# Render luminous 3D Synergy Energy Arcs between hovered hex (preview OR already-built!) and its synergy neighbors!
	var arc_key := "%d_%d_%s_%d" % [hovered_hex.x, hovered_hex.y, arc_source_id, synergy_neighbors.size()]
	if synergy_arcs_root != null and arc_key != _synergy_arc_key:
		_synergy_arc_key = arc_key
		for ch in synergy_arcs_root.get_children():
			ch.queue_free()
		if not arc_source_id.is_empty() and not synergy_neighbors.is_empty() and state.hex_map.has_tile(hovered_hex):
			var p_from := state.hex_map.get_tile_surface_pos(hovered_hex)
			var up_from := state.hex_map.get_tile_surface_normal(hovered_hex) if _is_globe_mode() else Vector3.UP
			for n_coord in synergy_neighbors:
				if state.hex_map.has_tile(n_coord):
					var p_to := state.hex_map.get_tile_surface_pos(n_coord)
					var up_avg := (up_from + (state.hex_map.get_tile_surface_normal(n_coord) if _is_globe_mode() else Vector3.UP)).normalized()
					synergy_arcs_root.add_child(HexMeshFactory.create_synergy_arc_mesh(p_from, p_to, up_avg))

	_sync_placement_ghost(preview_card, is_struct_preview)


func _apply_hologram_material(node: Node, holo_mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = holo_mat
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_apply_hologram_material(ch, holo_mat)


func _sync_placement_ghost(preview_card: Dictionary, is_struct_preview: bool) -> void:
	if placement_ghost_root == null or state == null:
		return
	var valid := false
	var mode := "new"
	var is_danger := false
	var target_lvl := 1
	if is_struct_preview and not preview_card.is_empty() and state.hex_map.has_tile(hovered_hex):
		var chk := state.hex_map.can_place_structure(hovered_hex, preview_card, state.tech_tree.discovered, state.data)
		if bool(chk.get("ok", false)):
			valid = true
			mode = String(chk.get("mode", "new"))
			var ht := state.hex_map.get_tile(hovered_hex)
			is_danger = HexMap.is_dangerous_feature(String(ht.get("feature", "")))
			target_lvl = mini(3, int(ht.get("level", 0)) + 1) if mode == "stack" else 1

	var gkey := ""
	if valid:
		gkey = "%d_%d_%s_%s_%d_%d" % [hovered_hex.x, hovered_hex.y, String(preview_card.get("id", "")), mode, target_lvl, 1 if _is_globe_mode() else 0]
	if gkey == _placement_ghost_key:
		return
	_placement_ghost_key = gkey
	for ch in placement_ghost_root.get_children():
		placement_ghost_root.remove_child(ch)
		ch.queue_free()
	if not valid:
		return

	var mesh_type := String(preview_card.get("mesh_type", "camp"))
	var ghost := HexMeshFactory.create_building_mesh(mesh_type, target_lvl, true)
	ghost.name = "PlacementGhost"
	var tint := Color(0.18, 0.92, 0.70, 0.66) # Luminous Mint = New Build
	if is_danger:
		tint = Color(1.0, 0.28, 0.14, 0.70) # Fiery Orange = Risky Conquest
	elif mode == "stack":
		tint = Color(1.0, 0.80, 0.16, 0.68) # Radiant Gold = Level Up
	elif mode == "evolve":
		tint = Color(0.18, 0.82, 1.0, 0.70) # Electric Cyan = Era Evolve
	elif mode == "replace":
		tint = Color(1.0, 0.62, 0.18, 0.66) # Warm Amber = Overbuild
	var holo := StandardMaterial3D.new()
	holo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo.albedo_color = tint
	holo.emission_enabled = true
	holo.emission = Color(tint.r * 0.85, tint.g * 0.85, tint.b * 0.85)
	holo.emission_energy_multiplier = 0.52
	holo.roughness = 0.35
	holo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_apply_hologram_material(ghost, holo)

	_ghost_base_pos = state.hex_map.get_tile_surface_pos(hovered_hex)
	_ghost_normal = state.hex_map.get_tile_surface_normal(hovered_hex) if _is_globe_mode() else Vector3.UP
	ghost.basis = state.hex_map.get_tile_surface_basis(hovered_hex)
	ghost.position = _ghost_base_pos + _ghost_normal * 0.06
	ghost.scale = Vector3.ONE * (0.94 if _is_globe_mode() else 1.04)
	placement_ghost_root.add_child(ghost)


func _on_age_zoomed_out(_new_age: int, _bonuses: Dictionary) -> void:
	selected_hex = state.hex_map.globe_home_coord if (state != null and state.hex_map.is_globe) else Vector2i.ZERO
	rebuild_map(true)


func _is_globe_mode() -> bool:
	return state != null and state.hex_map != null and state.hex_map.is_globe


func is_keyboard_camera_blocked() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var foc := vp.gui_get_focus_owner()
	return (foc is LineEdit) or (foc is TextEdit)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	if placement_ghost_root != null and placement_ghost_root.get_child_count() > 0:
		var gnode := placement_ghost_root.get_child(0) as Node3D
		if gnode != null:
			gnode.position = _ghost_base_pos + _ghost_normal * (0.06 + sin(_anim_time * 4.5) * 0.035)
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.45)

	var globe := _is_globe_mode()
	var spd := camera_speed_mult
	# Keyboard orbit / pan shortcuts (blocked whenever player is typing in a search or text input!)
	if not is_keyboard_camera_blocked():
		if Input.is_key_pressed(KEY_Q):
			cam_yaw -= delta * 1.4 * spd
		if Input.is_key_pressed(KEY_E):
			cam_yaw += delta * 1.4 * spd
		if globe:
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				cam_yaw -= delta * 1.5 * spd
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				cam_yaw += delta * 1.5 * spd
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				cam_pitch = clampf(cam_pitch + delta * 1.2 * spd, -1.25, 1.25)
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				cam_pitch = clampf(cam_pitch - delta * 1.2 * spd, -1.25, 1.25)
			cam_focus = Vector3(0.0, -0.55, 0.0)
		else:
			var pan_speed := delta * 6.5 * spd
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
	elif globe:
		cam_focus = Vector3(0.0, -0.55, 0.0)

	cam_distance = lerpf(cam_distance, target_cam_distance, delta * 5.0)
	if orbital_ring_root != null and orbital_ring_root.get_child_count() > 0:
		orbital_ring_root.rotation.y += delta * 0.10
		var fleet: Node3D = orbital_ring_root.get_node_or_null("OrbitalFleet")
		if fleet != null:
			var fa: Node3D = fleet.get_node_or_null("OrbitalFleetA")
			var fb: Node3D = fleet.get_node_or_null("OrbitalFleetB")
			if fa != null:
				fa.rotate_object_local(Vector3.UP, delta * 0.24)
			if fb != null:
				fb.rotate_object_local(Vector3.UP, -delta * 0.19)
		var mphalo: Node3D = orbital_ring_root.get_node_or_null("MegaprojectHalo")
		if mphalo != null:
			var dr: Node3D = mphalo.get_node_or_null("DysonRing")
			var mr: Node3D = mphalo.get_node_or_null("MatrioshkaRing")
			var cr: Node3D = mphalo.get_node_or_null("ConduitHalo")
			if dr != null:
				dr.rotate_object_local(Vector3.UP, delta * 0.18)
			if mr != null:
				mr.rotate_object_local(Vector3.UP, -delta * 0.22)
			if cr != null:
				cr.rotate_object_local(Vector3.UP, delta * 0.28)
	if globe and globe_atmo_root != null and globe_atmo_root.get_child_count() > 0:
		var ga_root := globe_atmo_root.get_child(0)
		var cl: Node3D = ga_root.get_node_or_null("CloudLayer")
		if cl != null:
			cl.rotation.y += delta * 0.042
		var au: Node3D = ga_root.get_node_or_null("AuroraLayer")
		if au != null:
			au.rotation.y -= delta * 0.025
		var sf: Node3D = ga_root.get_node_or_null("Starfield")
		if sf != null:
			sf.rotation.y -= delta * 0.008

	# Subtle live animations on placed 3D structures (hearth flames, windmill blades, fusion plasma, Dyson orbs!)
	for coord in building_nodes:
		var bn: Node3D = building_nodes[coord]
		if not is_instance_valid(bn):
			continue
		var phase := _anim_time + float(coord.x * 7 + coord.y * 13) * 0.37
		var fl: Node3D = bn.get_node_or_null("AnimFlame")
		if fl != null:
			var sc := 1.0 + sin(phase * 7.5) * 0.08 + cos(phase * 11.3) * 0.05
			fl.scale = Vector3(1.0 + (sc - 1.0) * 0.5, sc, 1.0 + (sc - 1.0) * 0.5)
		var sz: Node3D = bn.get_node_or_null("AnimSpinZ")
		if sz != null:
			sz.rotation.z += delta * 1.45
		var sy: Node3D = bn.get_node_or_null("AnimSpinY")
		if sy != null:
			sy.rotation.y += delta * 1.25
		var bb: Node3D = bn.get_node_or_null("AnimBob")
		if bb != null:
			if not bb.has_meta("base_y"):
				bb.set_meta("base_y", bb.position.y)
			bb.position.y = float(bb.get_meta("base_y")) + sin(phase * 2.4) * 0.055

	# Living predatory motion on dangerous wildlife / storm tiles so danger hexes feel unmistakably alive!
	for coord in feature_nodes:
		var fentry: Dictionary = feature_nodes[coord]
		var fid := String(fentry.get("fid", ""))
		var fnode: Node3D = fentry.get("node") as Node3D
		if fnode != null and is_instance_valid(fnode) and HexMap.is_dangerous_feature(fid):
			var dphase := _anim_time * 2.4 + float(coord.x * 5 - coord.y * 9) * 0.41
			var pulse := 1.0 + sin(dphase) * 0.045
			fnode.scale = Vector3(pulse, 1.0 + sin(dphase * 1.5) * 0.06, pulse)

	# Rising golden sunlight motes during an active Golden Age!
	if golden_motes_node != null:
		var show_motes := (not globe) and state != null and state.golden_age_turns > 0
		golden_motes_node.visible = show_motes
		if show_motes:
			golden_motes_node.rotation.y += delta * 0.12
			golden_motes_node.position.y = fmod(_anim_time * 0.35, 1.4) * 0.45

	# Live 3D Atmospheric Weather & Cataclysm Motes (Snowfall, Volcanic Embers, Plague Spores)!
	if weather_motes_root != null and weather_motes_root.get_child_count() > 0:
		weather_motes_root.visible = not globe
		if not globe:
			match _weather_mode:
				"snow":
					weather_motes_root.rotation.y += delta * 0.09
					weather_motes_root.position.y = 1.1 - fmod(_anim_time * 0.65, 1.6)
				"ash":
					weather_motes_root.rotation.y -= delta * 0.14
					weather_motes_root.position.y = fmod(_anim_time * 0.55, 1.5) - 0.3
				"plague":
					weather_motes_root.rotation.y += delta * 0.06
					weather_motes_root.position.y = sin(_anim_time * 1.3) * 0.22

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
	globe_fill_light.light_color = Color(0.42, 0.70, 1.0)
	globe_fill_light.light_energy = 0.24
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
	var shake_off := Vector3.ZERO
	if _shake_trauma > 0.005:
		var mag := _shake_trauma * _shake_trauma * 0.28
		shake_off = Vector3(sin(_anim_time * 47.0) * mag, cos(_anim_time * 53.0) * mag * 0.65, sin(_anim_time * 39.0) * mag)
	camera.global_position = cam_focus + offset + shake_off
	camera.look_at(cam_focus + shake_off * 0.35, Vector3.UP)

	if sun_light != null:
		if _is_globe_mode():
			# Keep the sunlit day hemisphere gently offset to the upper-right of the orbital camera
			# so whichever continent the player spins to face has rich sculptural relief and zero glare!
			var sun_yaw := cam_yaw + 0.64
			var sun_pitch := clampf(cam_pitch + 0.36, -0.85, 1.05)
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
	var base_energy := 0.96 if is_globe else 0.88
	var sun_col := Color(1.0, 0.92, 0.78)
	var fill_col := Color(0.45, 0.72, 1.0)
	if state != null:
		var is_win := state.victory_achieved
		var is_ga := state.golden_age_turns > 0
		var frost := state.get_effective_frost_intensity()
		var heat_t := clampf(float(state.climate_heat) / 10.0, 0.0, 1.0)
		var era_sys := state.get_era_systems_status()
		var unaligned := state.current_age >= 9 and not bool(era_sys.get("ai_aligned", true))

		# 1. Era base daylight palette
		if state.current_age >= 12:
			sun_col = Color(0.95, 0.94, 1.0)
			fill_col = Color(0.56, 0.88, 1.0)
		elif state.current_age >= 11:
			sun_col = Color(0.95, 0.97, 1.0)
			fill_col = Color(0.46, 0.80, 1.0)
		elif state.current_age >= 9:
			sun_col = Color(1.0, 0.95, 0.89)
			fill_col = Color(0.42, 0.76, 1.0)
		elif state.is_agrarian_mechanics_active() and not is_globe:
			match state.season_index:
				0: sun_col = Color(1.0, 0.96, 0.88) # Spring
				1: sun_col = Color(1.0, 0.92, 0.76) # Summer
				2: sun_col = Color(1.0, 0.84, 0.66) # Autumn
				_: sun_col = Color(0.84, 0.91, 1.0) # Winter

		# 2. Planetary & Cataclysm atmospheric overlays (Ages 7+ Climate Heat, Flat Frost, Unaligned AGI)
		if state.current_age >= 7 and state.climate_heat >= 5:
			sun_col = sun_col.lerp(Color(1.0, 0.76, 0.50), clampf((heat_t - 0.35) * 1.15, 0.0, 0.72))
			fill_col = fill_col.lerp(Color(0.86, 0.50, 0.32), clampf((heat_t - 0.40) * 0.9, 0.0, 0.55))
		if frost >= 0.40 and not is_globe:
			sun_col = sun_col.lerp(Color(0.80, 0.90, 1.0), clampf(frost - 0.25, 0.0, 0.65))
		if unaligned:
			sun_col = sun_col.lerp(Color(1.0, 0.76, 0.86), 0.55)
			fill_col = Color(0.86, 0.34, 0.62)

		# 3. Golden Age & Post-Human Transcendence elevation
		if is_ga:
			sun_col = sun_col.lerp(Color(1.0, 0.94, 0.66), 0.55)
			fill_col = Color(1.0, 0.86, 0.46)
			base_energy += 0.16
		if is_win:
			sun_col = Color(0.94, 0.99, 1.0)
			fill_col = Color(0.56, 0.98, 1.0)
			base_energy += 0.22
	sun_light.light_color = sun_col
	sun_light.light_energy = base_energy
	if globe_fill_light != null:
		globe_fill_light.light_color = fill_col
