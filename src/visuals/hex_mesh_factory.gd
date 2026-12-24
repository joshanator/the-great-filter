class_name HexMeshFactory
extends RefCounted

## Procedural stylized 3D diorama asset generator (zero paid assets):
##   - Snugly interlocking beveled hexagonal terrain prisms with layered earth cliff sides
##   - Rich biome props (lush layered pine forests, dark slate crags, recessed turquoise rivers)
##   - Distinct high-contrast low-poly 3D buildings with Lv 1/2/3 visual upgrades!

const HEX_TERRAIN_SHADER := preload("res://src/visuals/shaders/hex_terrain.gdshader")
const WATER_SHADER := preload("res://src/visuals/shaders/stylized_water.gdshader")

static var _cached_hex_mesh: ArrayMesh = null


static func get_biome_color(biome: String) -> Color:
	match biome:
		"plains": return Color(0.36, 0.53, 0.20)
		"forest": return Color(0.20, 0.38, 0.16)
		"hills": return Color(0.44, 0.40, 0.32)
		"mountain": return Color(0.31, 0.32, 0.36)
		"coast": return Color(0.62, 0.55, 0.35)
		"desert": return Color(0.75, 0.58, 0.30)
		"lake": return Color(0.14, 0.44, 0.48)
		"ocean": return Color(0.05, 0.20, 0.38)
		_: return Color(0.34, 0.50, 0.20)


static func get_hex_prism_mesh(radius: float = 0.99, depth: float = 1.05) -> ArrayMesh:
	if _cached_hex_mesh != null:
		return _cached_hex_mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var inner_r := radius * 0.92
	var bevel_y := -0.045
	var top_pts: Array[Vector3] = []
	var rim_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []

	for i in range(6):
		var angle := deg_to_rad(60.0 * float(i) - 30.0)
		var ca := cos(angle)
		var sa := sin(angle)
		top_pts.append(Vector3(ca * inner_r, 0.0, sa * inner_r))
		rim_pts.append(Vector3(ca * radius, bevel_y, sa * radius))
		bot_pts.append(Vector3(ca * radius * 0.94, -depth, sa * radius * 0.94))

	# Flat beveled top cap
	var center := Vector3(0.0, 0.0, 0.0)
	for i in range(6):
		var nxt := (i + 1) % 6
		st.set_normal(Vector3.UP)
		st.add_vertex(center)
		st.set_normal(Vector3.UP)
		st.add_vertex(top_pts[i])
		st.set_normal(Vector3.UP)
		st.add_vertex(top_pts[nxt])

	# Bevel lip around top edge
	for i in range(6):
		var nxt := (i + 1) % 6
		var nrm := (top_pts[i] + top_pts[nxt]).normalized()
		nrm = (nrm * 0.45 + Vector3.UP * 0.85).normalized()
		_add_quad(st, top_pts[i], rim_pts[i], rim_pts[nxt], top_pts[nxt], nrm)

	# Steep cliff sides
	for i in range(6):
		var nxt := (i + 1) % 6
		var side_n := ((rim_pts[i] + rim_pts[nxt]) * 0.5)
		side_n.y = 0.0
		side_n = side_n.normalized()
		_add_quad(st, rim_pts[i], bot_pts[i], bot_pts[nxt], rim_pts[nxt], side_n)

	_cached_hex_mesh = st.commit()
	return _cached_hex_mesh


static func create_hex_material(biome: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HEX_TERRAIN_SHADER
	mat.set_shader_parameter("top_color", get_biome_color(biome))
	return mat


static func create_biome_props(biome: String, seed_val: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	if biome == "forest":
		var count := rng.randi_range(5, 7)
		for i in range(count):
			var angle := float(i) * (TAU / float(count)) + rng.randf_range(-0.22, 0.22)
			var dist := rng.randf_range(0.28, 0.64)
			var tree := _make_pine_tree(rng.randf_range(0.95, 1.38))
			tree.position = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
			root.add_child(tree)
	elif biome == "hills":
		var rock_cols := [Color(0.38, 0.36, 0.33), Color(0.46, 0.43, 0.38), Color(0.32, 0.31, 0.29)]
		for i in range(4):
			var rock := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = rng.randf_range(0.04, 0.10)
			cone.bottom_radius = rng.randf_range(0.18, 0.28)
			cone.height = rng.randf_range(0.24, 0.42)
			cone.radial_segments = 6
			rock.mesh = cone
			rock.material_override = _flat_mat(rock_cols[i % rock_cols.size()], 0.92)
			var ang := float(i) * 1.6 + rng.randf_range(-0.25, 0.25)
			var dist := rng.randf_range(0.22, 0.50)
			rock.position = Vector3(cos(ang) * dist, cone.height * 0.45, sin(ang) * dist)
			root.add_child(rock)
	elif biome == "mountain":
		# Dramatic snow-capped alpine peaks so Mountain hexes read as impassable at a glance!
		var slate := _flat_mat(Color(0.32, 0.33, 0.38), 0.92)
		var dark_slate := _flat_mat(Color(0.24, 0.25, 0.30), 0.94)
		var snow := _flat_mat(Color(0.92, 0.95, 0.99), 0.62)
		var peaks := [
			{"pos": Vector3(0.0, 0.0, -0.04), "r": 0.48, "h": 0.96, "mat": slate},
			{"pos": Vector3(-0.34, 0.0, 0.22), "r": 0.34, "h": 0.64, "mat": dark_slate},
			{"pos": Vector3(0.32, 0.0, 0.18), "r": 0.32, "h": 0.58, "mat": dark_slate},
		]
		for pk in peaks:
			var r: float = pk["r"]
			var h: float = pk["h"]
			var p: Vector3 = pk["pos"]
			root.add_child(_cone(r, h, pk["mat"], Vector3(p.x, h * 0.48, p.z)))
			# Crisp snow cap covering top 34% of each mountain spire
			root.add_child(_cone(r * 0.38, h * 0.36, snow, Vector3(p.x, h * 0.81, p.z)))
	elif biome == "desert":
		# Sun-sculpted golden sand dunes + weathered mesa rock
		var dune_a := _flat_mat(Color(0.82, 0.65, 0.34), 0.95)
		var dune_b := _flat_mat(Color(0.72, 0.54, 0.26), 0.95)
		var d1 := MeshInstance3D.new()
		var s1 := SphereMesh.new()
		s1.radius = 0.46
		s1.height = 0.32
		s1.radial_segments = 7
		s1.rings = 3
		d1.mesh = s1
		d1.material_override = dune_a
		d1.scale = Vector3(1.15, 0.55, 0.72)
		d1.position = Vector3(-0.16, 0.05, -0.14)
		root.add_child(d1)

		var d2 := MeshInstance3D.new()
		d2.mesh = s1
		d2.material_override = dune_b
		d2.scale = Vector3(0.92, 0.48, 0.66)
		d2.rotation_degrees = Vector3(0.0, 38.0, 0.0)
		d2.position = Vector3(0.24, 0.04, 0.22)
		root.add_child(d2)

		var mesa := _flat_mat(Color(0.58, 0.36, 0.22), 0.92)
		root.add_child(_cone(0.14, 0.22, mesa, Vector3(0.32, 0.11, -0.24)))
	elif biome == "lake":
		# Bright turquoise inland freshwater basin framed by shoreline stones & reeds
		var water := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.85
		cyl.bottom_radius = 0.85
		cyl.height = 0.06
		cyl.radial_segments = 6
		water.mesh = cyl
		var wmat := ShaderMaterial.new()
		wmat.shader = WATER_SHADER
		wmat.set_shader_parameter("shallow_color", Color(0.18, 0.68, 0.76, 0.96))
		wmat.set_shader_parameter("deep_color", Color(0.07, 0.40, 0.58, 0.98))
		wmat.set_shader_parameter("foam_color", Color(0.84, 0.96, 1.0, 1.0))
		water.material_override = wmat
		water.name = "WaterPlane"
		water.position = Vector3(0.0, 0.04, 0.0)
		root.add_child(water)
		for i in range(4):
			var a := float(i) * 1.55 + 0.3
			var bush := _make_pine_tree(0.42)
			bush.position = Vector3(cos(a) * 0.74, 0.02, sin(a) * 0.74)
			root.add_child(bush)
	elif biome == "ocean":
		# Deep sapphire coastal ocean tile
		var water := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.96
		cyl.bottom_radius = 0.96
		cyl.height = 0.07
		cyl.radial_segments = 6
		water.mesh = cyl
		var wmat := ShaderMaterial.new()
		wmat.shader = WATER_SHADER
		wmat.set_shader_parameter("shallow_color", Color(0.07, 0.34, 0.54, 0.97))
		wmat.set_shader_parameter("deep_color", Color(0.02, 0.14, 0.30, 0.99))
		wmat.set_shader_parameter("foam_color", Color(0.72, 0.88, 0.96, 1.0))
		water.material_override = wmat
		water.name = "WaterPlane"
		water.position = Vector3(0.0, 0.045, 0.0)
		root.add_child(water)
	elif biome == "coast":
		# Sandy beach shore with weathered coastal rocks & scrub
		var rock_mat := _flat_mat(Color(0.48, 0.45, 0.40), 0.92)
		for i in range(3):
			var a := float(i) * 2.1 + 0.5
			root.add_child(_cone(0.14, 0.16, rock_mat, Vector3(cos(a) * 0.52, 0.08, sin(a) * 0.52)))
	elif biome == "plains":
		for i in range(4):
			var tuft := _make_pine_tree(rng.randf_range(0.42, 0.62))
			var ang := float(i) * 1.55 + rng.randf_range(-0.3, 0.3)
			tuft.position = Vector3(cos(ang) * 0.65, 0.0, sin(ang) * 0.65)
			root.add_child(tuft)
	return root


static func create_river_edge_mesh(p0: Vector3, p1: Vector3, elev_a: float, elev_b: float) -> Dictionary:
	# Renders a crisp Civ-style turquoise river ribbon right along the shared edge between two hexes!
	var root := Node3D.new()
	var mid := (p0 + p1) * 0.5
	var dir := p1 - p0
	var seg_len := dir.length()
	var yaw := atan2(dir.x, dir.z)

	# Anchor cleanly on the upper edge of the lower tile so it never floats weirdly over valleys
	var low_y := minf(elev_a, elev_b)
	var high_y := maxf(elev_a, elev_b)
	var surf_y := low_y + 0.042
	if high_y - low_y <= 0.16:
		surf_y = high_y + 0.032

	root.position = Vector3(mid.x, surf_y, mid.z)
	root.rotation.y = yaw

	# Grounded riverbank bed underneath the water ribbon so elevation steps never show gaps
	var bank_mat := _flat_mat(Color(0.24, 0.38, 0.18), 0.94)
	var bank := _box(Vector3(0.27, 0.12, seg_len + 0.08), bank_mat, Vector3(0.0, -0.062, 0.0))
	root.add_child(bank)

	# Animated turquoise water ribbon + rounded corner caps for seamless 60-degree river bends!
	var wmat := ShaderMaterial.new()
	wmat.shader = WATER_SHADER
	wmat.set_shader_parameter("shallow_color", Color(0.18, 0.72, 0.88, 0.98))
	wmat.set_shader_parameter("deep_color", Color(0.06, 0.42, 0.66, 0.99))
	wmat.set_shader_parameter("foam_color", Color(0.86, 0.97, 1.0, 1.0))

	var stream := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.19, 0.045, seg_len + 0.03)
	stream.mesh = bm
	stream.material_override = wmat
	root.add_child(stream)

	for end_z in [-seg_len * 0.5, seg_len * 0.5]:
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.10
		cm.bottom_radius = 0.10
		cm.height = 0.045
		cm.radial_segments = 8
		cap.mesh = cm
		cap.material_override = wmat
		cap.position = Vector3(0.0, 0.0, end_z)
		root.add_child(cap)

	return {"node": root, "mat": wmat}


static func create_building_mesh(mesh_type: String, level: int, staffed: bool) -> Node3D:
	var root := Node3D.new()
	var dim_factor := 1.0 if staffed else 0.65
	var wood := _flat_mat(Color(0.42, 0.26, 0.14) * dim_factor, 0.88)
	var dark_wood := _flat_mat(Color(0.26, 0.16, 0.09) * dim_factor, 0.90)
	var stone := _flat_mat(Color(0.48, 0.46, 0.42) * dim_factor, 0.88)
	var thatch := _flat_mat(Color(0.72, 0.56, 0.24) * dim_factor, 0.92)
	var clay := _flat_mat(Color(0.66, 0.34, 0.20) * dim_factor, 0.85)
	var gold := _flat_mat(Color(0.92, 0.72, 0.22), 0.32, 0.45)
	var fire_mat := _emissive_mat(Color(1.0, 0.50, 0.12), 1.9 if staffed else 0.3)

	match mesh_type:
		"hearth":
			for i in range(7):
				var a := float(i) * (TAU / 7.0)
				root.add_child(_box(Vector3(0.12, 0.09, 0.12), stone, Vector3(cos(a) * 0.26, 0.045, sin(a) * 0.26)))
			root.add_child(_box(Vector3(0.28, 0.06, 0.08), dark_wood, Vector3(0.0, 0.04, 0.0)))
			var flame := _cone(0.18, 0.38 + 0.10 * float(level - 1), fire_mat, Vector3(0.0, 0.20, 0.0))
			if staffed:
				flame.name = "AnimFlame"
			root.add_child(flame)
			if staffed:
				var light := OmniLight3D.new()
				light.light_color = Color(1.0, 0.58, 0.22)
				light.light_energy = 1.2 + 0.3 * float(level)
				light.omni_range = 2.4
				light.position = Vector3(0.0, 0.45, 0.0)
				root.add_child(light)
		"cave":
			var dome := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.40 + 0.05 * float(level - 1)
			sph.height = 0.62
			sph.radial_segments = 8
			sph.rings = 4
			dome.mesh = sph
			dome.material_override = stone
			dome.position = Vector3(0.0, 0.18, 0.0)
			root.add_child(dome)
			root.add_child(_box(Vector3(0.24, 0.24, 0.20), _flat_mat(Color(0.06, 0.05, 0.07), 1.0), Vector3(0.0, 0.12, 0.30)))
		"camp", "farm":
			root.add_child(_box(Vector3(0.44, 0.28, 0.38), wood, Vector3(0.0, 0.14, 0.0)))
			root.add_child(_cone(0.40, 0.32, thatch, Vector3(0.0, 0.42, 0.0)))
			root.add_child(_box(Vector3(0.12, 0.18, 0.05), dark_wood, Vector3(0.0, 0.09, 0.19)))
			if mesh_type == "farm":
				for row in range(-1, 2):
					root.add_child(_box(Vector3(0.58, 0.07, 0.09), _flat_mat(Color(0.76, 0.60, 0.18) * dim_factor, 0.9), Vector3(0.0, 0.035, 0.36 + float(row) * 0.13)))
		"quarry", "workshop":
			root.add_child(_box(Vector3(0.36, 0.26, 0.32), stone, Vector3(-0.15, 0.13, 0.0)))
			root.add_child(_box(Vector3(0.28, 0.38, 0.26), stone, Vector3(0.18, 0.19, -0.06)))
			root.add_child(_box(Vector3(0.54, 0.07, 0.09), dark_wood, Vector3(0.0, 0.40, 0.0)))
			root.add_child(_box(Vector3(0.07, 0.40, 0.07), dark_wood, Vector3(-0.24, 0.20, 0.16)))
			root.add_child(_box(Vector3(0.07, 0.40, 0.07), dark_wood, Vector3(0.24, 0.20, 0.16)))
		"tower":
			root.add_child(_box(Vector3(0.26, 0.64 + 0.14 * float(level - 1), 0.26), wood, Vector3(0.0, 0.32, 0.0)))
			root.add_child(_box(Vector3(0.40, 0.09, 0.40), dark_wood, Vector3(0.0, 0.64, 0.0)))
			root.add_child(_cone(0.30, 0.26, thatch, Vector3(0.0, 0.80, 0.0)))
		"circle", "hall", "archive":
			var accent := _flat_mat(Color(0.20, 0.48, 0.74) * dim_factor, 0.5) if mesh_type == "archive" else clay
			root.add_child(_cyl(0.44, 0.10, stone, Vector3(0.0, 0.05, 0.0)))
			for i in range(6):
				var a := float(i) * (TAU / 6.0)
				root.add_child(_box(Vector3(0.08, 0.34, 0.08), stone, Vector3(cos(a) * 0.32, 0.22, sin(a) * 0.32)))
			root.add_child(_cone(0.42, 0.28, accent, Vector3(0.0, 0.50, 0.0)))
		"granary", "stone_house", "apothecary":
			var roof_col := _flat_mat(Color(0.22, 0.58, 0.36) * dim_factor, 0.75) if mesh_type == "apothecary" else clay
			root.add_child(_cyl(0.32, 0.42, stone, Vector3(0.0, 0.21, 0.0)))
			root.add_child(_cone(0.38, 0.30, roof_col, Vector3(0.0, 0.56, 0.0)))
		"canal":
			root.add_child(_box(Vector3(0.74, 0.09, 0.30), _flat_mat(Color(0.14, 0.54, 0.68), 0.2), Vector3(0.0, 0.045, 0.0)))
			root.add_child(_box(Vector3(0.78, 0.14, 0.09), stone, Vector3(0.0, 0.07, 0.20)))
			root.add_child(_box(Vector3(0.78, 0.14, 0.09), stone, Vector3(0.0, 0.07, -0.20)))
		# ── Age 3: Classical & Renaissance ───────────────────────────────────
		"foundry":
			var iron := _flat_mat(Color(0.24, 0.26, 0.30) * dim_factor, 0.45, 0.55)
			var brick := _flat_mat(Color(0.56, 0.24, 0.16) * dim_factor, 0.86)
			var molten := _emissive_mat(Color(1.0, 0.42, 0.10), 1.8 if staffed else 0.3)
			root.add_child(_box(Vector3(0.54, 0.30, 0.44), brick, Vector3(-0.06, 0.15, 0.0)))
			root.add_child(_cyl(0.11, 0.72, iron, Vector3(0.22, 0.36, -0.10)))
			root.add_child(_box(Vector3(0.20, 0.14, 0.14), molten, Vector3(-0.06, 0.10, 0.22)))
		"library":
			var marble := _flat_mat(Color(0.86, 0.84, 0.78) * dim_factor, 0.62)
			var dome_m := _flat_mat(Color(0.18, 0.50, 0.64) * dim_factor, 0.38, 0.20)
			root.add_child(_box(Vector3(0.68, 0.10, 0.56), marble, Vector3(0.0, 0.05, 0.0)))
			root.add_child(_box(Vector3(0.54, 0.30, 0.42), marble, Vector3(0.0, 0.25, 0.0)))
			for cx in [-0.26, -0.09, 0.09, 0.26]:
				root.add_child(_cyl(0.035, 0.32, marble, Vector3(cx, 0.26, 0.24)))
			root.add_child(_cone(0.34, 0.26, dome_m, Vector3(0.0, 0.52, 0.0)))
			root.add_child(_cone(0.07, 0.14, gold, Vector3(0.0, 0.68, 0.0)))
		"aqueduct":
			var marble := _flat_mat(Color(0.82, 0.78, 0.70) * dim_factor, 0.70)
			var water_m := _emissive_mat(Color(0.20, 0.78, 0.96), 0.75)
			for ax in [-0.30, -0.10, 0.10, 0.30]:
				root.add_child(_box(Vector3(0.09, 0.42, 0.16), marble, Vector3(ax, 0.21, 0.0)))
			root.add_child(_box(Vector3(0.76, 0.12, 0.20), marble, Vector3(0.0, 0.44, 0.0)))
			root.add_child(_box(Vector3(0.78, 0.05, 0.12), water_m, Vector3(0.0, 0.52, 0.0)))
		"port":
			var sail := _flat_mat(Color(0.95, 0.93, 0.88), 0.75)
			var beacon := _emissive_mat(Color(1.0, 0.84, 0.34), 1.8 if staffed else 0.3)
			root.add_child(_box(Vector3(0.62, 0.08, 0.22), wood, Vector3(-0.08, 0.08, 0.12)))
			root.add_child(_box(Vector3(0.32, 0.12, 0.16), dark_wood, Vector3(0.14, 0.10, -0.16)))
			root.add_child(_cyl(0.02, 0.44, wood, Vector3(0.14, 0.32, -0.16)))
			root.add_child(_cone(0.16, 0.30, sail, Vector3(0.14, 0.36, -0.16)))
			root.add_child(_cyl(0.09, 0.52, stone, Vector3(-0.28, 0.28, 0.10)))
			root.add_child(_box(Vector3(0.10, 0.10, 0.10), beacon, Vector3(-0.28, 0.58, 0.10)))
		"observatory":
			var marble := _flat_mat(Color(0.84, 0.82, 0.76) * dim_factor, 0.65)
			var brass := _flat_mat(Color(0.78, 0.64, 0.32) * dim_factor, 0.32, 0.65)
			root.add_child(_cyl(0.32, 0.34, marble, Vector3(0.0, 0.17, 0.0)))
			var dome := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.30
			sph.height = 0.50
			sph.radial_segments = 10
			sph.rings = 5
			dome.mesh = sph
			dome.material_override = brass
			dome.position = Vector3(0.0, 0.38, 0.0)
			root.add_child(dome)
			var scope := _cyl(0.055, 0.42, gold, Vector3(0.14, 0.54, 0.12))
			scope.rotation_degrees = Vector3(42, 32, -25)
			root.add_child(scope)
		# ── Age 4: Industrial & Atomic ───────────────────────────────────────
		"coal_plant":
			var soot := _flat_mat(Color(0.24, 0.24, 0.27) * dim_factor, 0.82, 0.35)
			var brick := _flat_mat(Color(0.50, 0.22, 0.16) * dim_factor, 0.86)
			var glow := _emissive_mat(Color(1.0, 0.56, 0.14), 1.4 if staffed else 0.2)
			root.add_child(_box(Vector3(0.56, 0.32, 0.42), soot, Vector3(-0.08, 0.16, 0.04)))
			root.add_child(_box(Vector3(0.42, 0.08, 0.04), glow, Vector3(-0.08, 0.18, 0.26)))
			root.add_child(_cyl(0.085, 0.86, brick, Vector3(0.22, 0.43, -0.14)))
			root.add_child(_cyl(0.075, 0.74, brick, Vector3(0.26, 0.37, 0.10)))
		"factory":
			var steel := _flat_mat(Color(0.36, 0.40, 0.46) * dim_factor, 0.45, 0.60)
			var roof := _flat_mat(Color(0.22, 0.26, 0.32) * dim_factor, 0.60, 0.40)
			var win := _emissive_mat(Color(1.0, 0.76, 0.32), 1.1 if staffed else 0.2)
			root.add_child(_box(Vector3(0.68, 0.30, 0.48), steel, Vector3(0.0, 0.15, 0.0)))
			for rx in [-0.20, 0.0, 0.20]:
				root.add_child(_box(Vector3(0.16, 0.12, 0.46), roof, Vector3(rx, 0.35, 0.0)))
			root.add_child(_box(Vector3(0.54, 0.07, 0.04), win, Vector3(0.0, 0.18, 0.25)))
			root.add_child(_cyl(0.065, 0.72, roof, Vector3(-0.26, 0.36, -0.20)))
		"nuclear_plant":
			var conc := _flat_mat(Color(0.72, 0.74, 0.78) * dim_factor, 0.76)
			var core := _emissive_mat(Color(0.26, 0.88, 1.0), 1.8 if staffed else 0.3)
			root.add_child(_cyl(0.18, 0.66, conc, Vector3(-0.20, 0.33, -0.06)))
			root.add_child(_cyl(0.15, 0.56, conc, Vector3(0.22, 0.28, -0.12)))
			var dome := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.24
			sph.height = 0.38
			sph.radial_segments = 10
			sph.rings = 5
			dome.mesh = sph
			dome.material_override = conc
			dome.position = Vector3(0.02, 0.18, 0.18)
			root.add_child(dome)
			root.add_child(_cyl(0.12, 0.06, core, Vector3(0.02, 0.38, 0.18)))
		"hospital":
			var white := _flat_mat(Color(0.92, 0.94, 0.96) * dim_factor, 0.55)
			var red := _emissive_mat(Color(0.96, 0.22, 0.22), 1.2)
			var glass := _flat_mat(Color(0.28, 0.62, 0.82) * dim_factor, 0.25, 0.20)
			root.add_child(_box(Vector3(0.64, 0.42, 0.44), white, Vector3(0.0, 0.21, 0.0)))
			root.add_child(_box(Vector3(0.56, 0.10, 0.46), glass, Vector3(0.0, 0.26, 0.0)))
			root.add_child(_box(Vector3(0.24, 0.05, 0.08), red, Vector3(0.0, 0.45, 0.0)))
			root.add_child(_box(Vector3(0.08, 0.05, 0.24), red, Vector3(0.0, 0.45, 0.0)))
		"university":
			var sand := _flat_mat(Color(0.76, 0.66, 0.52) * dim_factor, 0.72)
			var slate := _flat_mat(Color(0.22, 0.30, 0.42) * dim_factor, 0.58)
			root.add_child(_box(Vector3(0.68, 0.26, 0.52), sand, Vector3(0.0, 0.13, 0.0)))
			root.add_child(_box(Vector3(0.20, 0.68, 0.20), sand, Vector3(0.0, 0.34, -0.10)))
			root.add_child(_cone(0.16, 0.28, slate, Vector3(0.0, 0.80, -0.10)))
			root.add_child(_box(Vector3(0.10, 0.10, 0.04), gold, Vector3(0.0, 0.56, 0.01)))
		"launchpad":
			var pad := _flat_mat(Color(0.36, 0.38, 0.42), 0.85)
			var gantry := _flat_mat(Color(0.86, 0.34, 0.16), 0.55)
			var rocket := _flat_mat(Color(0.95, 0.96, 0.98), 0.35, 0.25)
			var flame := _emissive_mat(Color(1.0, 0.62, 0.18), 1.6 if staffed else 0.2)
			root.add_child(_cyl(0.42, 0.08, pad, Vector3(0.0, 0.04, 0.0)))
			root.add_child(_box(Vector3(0.10, 0.82, 0.10), gantry, Vector3(-0.18, 0.44, 0.0)))
			root.add_child(_cyl(0.09, 0.64, rocket, Vector3(0.04, 0.40, 0.0)))
			root.add_child(_cone(0.095, 0.24, gantry, Vector3(0.04, 0.84, 0.0)))
			root.add_child(_cone(0.12, 0.14, flame, Vector3(0.04, 0.10, 0.0)))
		# ── Age 5: Singularity ───────────────────────────────────────────────
		"datacenter":
			var obs := _flat_mat(Color(0.10, 0.14, 0.20) * dim_factor, 0.30, 0.65)
			var neon := _emissive_mat(Color(0.22, 0.90, 1.0), 1.8 if staffed else 0.3)
			for ix in [-0.20, 0.0, 0.20]:
				root.add_child(_box(Vector3(0.14, 0.58 + (0.14 if ix == 0.0 else 0.0), 0.44), obs, Vector3(ix, 0.29, 0.0)))
				root.add_child(_box(Vector3(0.04, 0.46, 0.46), neon, Vector3(ix, 0.30, 0.0)))
		"ai_safety":
			var pearl := _flat_mat(Color(0.88, 0.92, 0.96) * dim_factor, 0.35, 0.30)
			var safe_glow := _emissive_mat(Color(0.32, 0.98, 0.72), 1.7 if staffed else 0.3)
			root.add_child(_cyl(0.40, 0.14, pearl, Vector3(0.0, 0.07, 0.0)))
			root.add_child(_cyl(0.26, 0.38, pearl, Vector3(0.0, 0.32, 0.0)))
			root.add_child(_cyl(0.32, 0.06, safe_glow, Vector3(0.0, 0.42, 0.0)))
			root.add_child(_cone(0.18, 0.28, gold, Vector3(0.0, 0.64, 0.0)))
		"fusion":
			var pearl := _flat_mat(Color(0.80, 0.84, 0.90) * dim_factor, 0.35, 0.45)
			var plasma := _emissive_mat(Color(0.58, 0.44, 1.0), 2.2 if staffed else 0.4)
			root.add_child(_cyl(0.42, 0.14, pearl, Vector3(0.0, 0.07, 0.0)))
			var torus := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.18
			tm.outer_radius = 0.34
			tm.rings = 16
			tm.ring_segments = 8
			torus.mesh = tm
			torus.material_override = plasma
			torus.position = Vector3(0.0, 0.30, 0.0)
			if staffed:
				torus.name = "AnimSpinY"
			root.add_child(torus)
			root.add_child(_cyl(0.10, 0.54, pearl, Vector3(0.0, 0.27, 0.0)))
		"scrubber":
			var white := _flat_mat(Color(0.84, 0.88, 0.92), 0.45, 0.20)
			var cyan := _emissive_mat(Color(0.28, 0.92, 0.98), 1.2)
			for sx in [-0.20, 0.20]:
				root.add_child(_cyl(0.16, 0.62, white, Vector3(sx, 0.31, 0.0)))
				root.add_child(_cyl(0.17, 0.08, cyan, Vector3(sx, 0.56, 0.0)))
		"arcology":
			var glass := _emissive_mat(Color(0.28, 0.86, 0.74), 0.75)
			var steel := _flat_mat(Color(0.76, 0.82, 0.86), 0.30, 0.50)
			root.add_child(_cyl(0.46, 0.10, steel, Vector3(0.0, 0.05, 0.0)))
			var dome := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.42
			sph.height = 0.66
			sph.radial_segments = 10
			sph.rings = 5
			dome.mesh = sph
			dome.material_override = glass
			dome.position = Vector3(0.0, 0.22, 0.0)
			root.add_child(dome)
			root.add_child(_cone(0.10, 0.46, gold, Vector3(0.0, 0.72, 0.0)))
		"biotech":
			var mint := _emissive_mat(Color(0.32, 0.96, 0.68), 1.2 if staffed else 0.3)
			var white := _flat_mat(Color(0.90, 0.94, 0.96), 0.40)
			root.add_child(_cyl(0.15, 0.62, white, Vector3(-0.16, 0.31, 0.0)))
			root.add_child(_cyl(0.15, 0.62, white, Vector3(0.16, 0.31, 0.0)))
			for hy in [0.16, 0.34, 0.52]:
				root.add_child(_box(Vector3(0.36, 0.05, 0.08), mint, Vector3(0.0, hy, 0.0)))
		# ── Age 6: Post-Human Transcendence Megaprojects! ────────────────────
		"dyson":
			var sun_gold := _emissive_mat(Color(1.0, 0.78, 0.22), 1.45)
			var dark := _flat_mat(Color(0.16, 0.18, 0.24), 0.25, 0.80)
			root.add_child(_cyl(0.46, 0.12, dark, Vector3(0.0, 0.06, 0.0)))
			root.add_child(_cyl(0.12, 0.95, dark, Vector3(0.0, 0.52, 0.0)))
			for p_i in range(6):
				var a := float(p_i) * (TAU / 6.0)
				var petal := _box(Vector3(0.18, 0.38, 0.05), sun_gold, Vector3(cos(a) * 0.34, 0.62, sin(a) * 0.34))
				petal.rotation = Vector3(0.35, -a, 0.0)
				root.add_child(petal)
			var orb := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.20
			sp.height = 0.40
			orb.mesh = sp
			orb.material_override = sun_gold
			orb.position = Vector3(0.0, 1.06, 0.0)
			orb.name = "AnimBob"
			root.add_child(orb)
		"matrioshka":
			var cyan_core := _emissive_mat(Color(0.24, 0.86, 1.0), 1.45)
			var gold_ring := _emissive_mat(Color(0.98, 0.74, 0.22), 1.25)
			var base_m := _flat_mat(Color(0.14, 0.18, 0.28), 0.25, 0.80)
			root.add_child(_cyl(0.44, 0.12, base_m, Vector3(0.0, 0.06, 0.0)))
			var gyro := Node3D.new()
			gyro.position = Vector3(0.0, 0.62, 0.0)
			gyro.name = "AnimSpinY"
			root.add_child(gyro)
			for r_idx in range(2):
				var t_mi := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.28 - float(r_idx) * 0.09
				tm.outer_radius = 0.36 - float(r_idx) * 0.09
				t_mi.mesh = tm
				t_mi.material_override = gold_ring if r_idx == 0 else cyan_core
				t_mi.rotation_degrees = Vector3(45.0 if r_idx == 0 else -45.0, float(r_idx) * 60.0, 28.0)
				gyro.add_child(t_mi)
			var core_s := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.14
			sp.height = 0.28
			core_s.mesh = sp
			core_s.material_override = cyan_core
			core_s.position = Vector3(0.0, 0.62, 0.0)
			core_s.name = "AnimBob"
			root.add_child(core_s)
		"conduit":
			var portal := _emissive_mat(Color(0.82, 0.34, 1.0), 1.65)
			var pylon := _flat_mat(Color(0.14, 0.14, 0.20), 0.22, 0.85)
			root.add_child(_cyl(0.48, 0.12, pylon, Vector3(0.0, 0.06, 0.0)))
			root.add_child(_box(Vector3(0.14, 1.08, 0.18), pylon, Vector3(-0.34, 0.56, 0.0)))
			root.add_child(_box(Vector3(0.14, 1.08, 0.18), pylon, Vector3(0.34, 0.56, 0.0)))
			root.add_child(_box(Vector3(0.82, 0.14, 0.20), gold, Vector3(0.0, 1.12, 0.0)))
			var gate := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.18
			tm.outer_radius = 0.30
			gate.mesh = tm
			gate.material_override = portal
			gate.position = Vector3(0.0, 0.62, 0.0)
			gate.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			gate.name = "AnimSpinZ"
			root.add_child(gate)
		"ziggurat":
			var mudbrick := _flat_mat(Color(0.76, 0.56, 0.34) * dim_factor, 0.86)
			var lapis := _flat_mat(Color(0.14, 0.30, 0.62) * dim_factor, 0.45, 0.15)
			var shrine := _emissive_mat(Color(1.0, 0.80, 0.30), 1.2 if staffed else 0.25)
			root.add_child(_box(Vector3(0.76, 0.18, 0.76), mudbrick, Vector3(0.0, 0.09, 0.0)))
			root.add_child(_box(Vector3(0.56, 0.18, 0.56), mudbrick, Vector3(0.0, 0.27, 0.0)))
			root.add_child(_box(Vector3(0.36, 0.18, 0.36), mudbrick, Vector3(0.0, 0.45, 0.0)))
			root.add_child(_box(Vector3(0.22, 0.16, 0.22), lapis, Vector3(0.0, 0.62, 0.0)))
			root.add_child(_box(Vector3(0.16, 0.05, 0.16), shrine, Vector3(0.0, 0.72, 0.0)))
			root.add_child(_box(Vector3(0.14, 0.42, 0.14), stone, Vector3(0.0, 0.22, 0.34)))
		"windmill":
			var wall := _flat_mat(Color(0.84, 0.78, 0.66) * dim_factor, 0.86)
			var roof := _flat_mat(Color(0.50, 0.24, 0.16) * dim_factor, 0.82)
			var sail := _flat_mat(Color(0.96, 0.93, 0.84), 0.78)
			root.add_child(_cyl(0.24, 0.58, wall, Vector3(0.0, 0.29, 0.0)))
			root.add_child(_cone(0.27, 0.26, roof, Vector3(0.0, 0.70, 0.0)))
			var hub := Node3D.new()
			hub.position = Vector3(0.0, 0.56, 0.25)
			hub.rotation_degrees = Vector3(0.0, 0.0, 22.0)
			if staffed:
				hub.name = "AnimSpinZ"
			hub.add_child(_box(Vector3(0.07, 0.68, 0.04), wood, Vector3.ZERO))
			hub.add_child(_box(Vector3(0.68, 0.07, 0.04), wood, Vector3.ZERO))
			hub.add_child(_box(Vector3(0.14, 0.26, 0.02), sail, Vector3(0.06, 0.20, 0.02)))
			hub.add_child(_box(Vector3(0.14, 0.26, 0.02), sail, Vector3(-0.06, -0.20, 0.02)))
			hub.add_child(_box(Vector3(0.26, 0.14, 0.02), sail, Vector3(0.20, -0.06, 0.02)))
			hub.add_child(_box(Vector3(0.26, 0.14, 0.02), sail, Vector3(-0.20, 0.06, 0.02)))
			root.add_child(hub)
		"castle":
			var keep_stone := _flat_mat(Color(0.56, 0.55, 0.52) * dim_factor, 0.88)
			var turret_roof := _flat_mat(Color(0.18, 0.28, 0.48) * dim_factor, 0.70)
			var banner := _emissive_mat(Color(0.92, 0.20, 0.18), 0.75)
			root.add_child(_box(Vector3(0.58, 0.36, 0.58), keep_stone, Vector3(0.0, 0.18, 0.0)))
			root.add_child(_box(Vector3(0.32, 0.58, 0.32), keep_stone, Vector3(0.0, 0.29, 0.0)))
			for cx in [-0.28, 0.28]:
				for cz in [-0.28, 0.28]:
					root.add_child(_cyl(0.11, 0.50, keep_stone, Vector3(cx, 0.25, cz)))
					root.add_child(_cone(0.13, 0.20, turret_roof, Vector3(cx, 0.58, cz)))
			root.add_child(_box(Vector3(0.05, 0.24, 0.14), banner, Vector3(0.0, 0.70, 0.0)))
		"cathedral":
			var lime := _flat_mat(Color(0.84, 0.80, 0.72) * dim_factor, 0.78)
			var slate := _flat_mat(Color(0.22, 0.28, 0.36) * dim_factor, 0.65)
			var rose := _emissive_mat(Color(1.0, 0.74, 0.28), 1.3 if staffed else 0.3)
			root.add_child(_box(Vector3(0.46, 0.34, 0.66), lime, Vector3(0.0, 0.17, -0.02)))
			root.add_child(_box(Vector3(0.68, 0.28, 0.24), lime, Vector3(0.0, 0.14, -0.08)))
			for sx in [-0.18, 0.18]:
				root.add_child(_box(Vector3(0.16, 0.66, 0.16), lime, Vector3(sx, 0.33, 0.24)))
				root.add_child(_cone(0.11, 0.34, slate, Vector3(sx, 0.82, 0.24)))
			root.add_child(_cyl(0.08, 0.06, rose, Vector3(0.0, 0.38, 0.32)))
		"bank":
			var marble := _flat_mat(Color(0.92, 0.90, 0.85) * dim_factor, 0.52)
			root.add_child(_box(Vector3(0.70, 0.10, 0.56), marble, Vector3(0.0, 0.05, 0.0)))
			root.add_child(_box(Vector3(0.60, 0.32, 0.44), marble, Vector3(0.0, 0.24, -0.02)))
			for bx in [-0.24, -0.08, 0.08, 0.24]:
				root.add_child(_cyl(0.038, 0.34, marble, Vector3(bx, 0.25, 0.22)))
			root.add_child(_box(Vector3(0.66, 0.08, 0.50), marble, Vector3(0.0, 0.44, 0.0)))
			var dome := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.22
			sp.height = 0.30
			dome.mesh = sp
			dome.material_override = gold
			dome.position = Vector3(0.0, 0.52, -0.02)
			root.add_child(dome)
		"solar_farm":
			var panel_mat := _flat_mat(Color(0.10, 0.24, 0.58) * dim_factor, 0.18, 0.65)
			var frame := _flat_mat(Color(0.76, 0.80, 0.86), 0.40, 0.45)
			var beacon := _emissive_mat(Color(1.0, 0.92, 0.46), 1.9 if staffed else 0.35)
			for sx in [-0.24, 0.0, 0.24]:
				for sz in [-0.20, 0.20]:
					if sx == 0.0 and sz == -0.20:
						continue
					var pan := _box(Vector3(0.20, 0.03, 0.24), panel_mat, Vector3(sx, 0.14, sz))
					pan.rotation_degrees = Vector3(28.0, 0.0, 0.0)
					root.add_child(pan)
					root.add_child(_cyl(0.025, 0.14, frame, Vector3(sx, 0.07, sz)))
			root.add_child(_cyl(0.06, 0.62, frame, Vector3(0.0, 0.31, -0.20)))
			root.add_child(_box(Vector3(0.14, 0.14, 0.14), beacon, Vector3(0.0, 0.64, -0.20)))
		"space_elevator":
			var anchor := _flat_mat(Color(0.24, 0.28, 0.36), 0.32, 0.78)
			var tether := _emissive_mat(Color(0.32, 0.94, 1.0), 2.5 if staffed else 0.5)
			root.add_child(_cyl(0.46, 0.14, anchor, Vector3(0.0, 0.07, 0.0)))
			for i in range(4):
				var a := float(i) * 1.57 + 0.4
				var strut := _box(Vector3(0.08, 0.54, 0.08), anchor, Vector3(cos(a) * 0.26, 0.28, sin(a) * 0.26))
				strut.rotation_degrees = Vector3(sin(a) * 20.0, 0.0, -cos(a) * 20.0)
				root.add_child(strut)
			root.add_child(_cyl(0.055, 1.75, tether, Vector3(0.0, 0.90, 0.0)))
			root.add_child(_cyl(0.18, 0.08, gold, Vector3(0.0, 0.95, 0.0)))
		"planetary_laser":
			var armor := _flat_mat(Color(0.30, 0.34, 0.42), 0.35, 0.75)
			var beam := _emissive_mat(Color(0.36, 0.88, 1.0), 2.6 if staffed else 0.4)
			root.add_child(_cyl(0.44, 0.16, armor, Vector3(0.0, 0.08, 0.0)))
			var turret := _box(Vector3(0.36, 0.24, 0.36), armor, Vector3(0.0, 0.28, 0.0))
			root.add_child(turret)
			for lx in [-0.11, 0.11]:
				var barrel := _cyl(0.05, 0.74, armor, Vector3(lx, 0.58, -0.06))
				barrel.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
				root.add_child(barrel)
				var glow := _cyl(0.032, 0.86, beam, Vector3(lx, 0.68, -0.10))
				glow.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
				root.add_child(glow)
		_:
			root.add_child(_box(Vector3(0.40, 0.30, 0.40), wood, Vector3(0.0, 0.15, 0.0)))
			root.add_child(_cone(0.36, 0.28, thatch, Vector3(0.0, 0.42, 0.0)))

	if level >= 2:
		root.add_child(_box(Vector3(0.18, 0.18, 0.18), clay, Vector3(0.36, 0.09, 0.24)))
	if level >= 3:
		root.add_child(_cone(0.11, 0.24, gold, Vector3(0.0, 0.90, 0.0)))

	return root


static func create_globe_tile_mesh(unit_corners: Array, unit_normal: Vector3, tile_basis: Basis, outer_radius: float, depth: float = 0.95) -> ArrayMesh:
	# Builds an exact watertight 5-sided or 6-sided geodesic spherical tile prism in LOCAL tile space
	# (+Y = outward surface normal, y = 0 = top cap) so hex_terrain.gdshader works identically on the 3D Planet Earth!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := unit_corners.size()
	if n < 3:
		return st.commit()

	var inv_b := tile_basis.transposed()
	var world_origin := unit_normal * outer_radius
	var top_pts: Array[Vector3] = []
	var rim_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []
	for cp in unit_corners:
		var u: Vector3 = (cp as Vector3).normalized()
		var u_in := u.lerp(unit_normal, 0.075).normalized()
		var p_top := inv_b * (u_in * outer_radius - world_origin)
		var p_rim := inv_b * (u * (outer_radius - 0.035) - world_origin)
		var p_bot := inv_b * (u * maxf(0.5, outer_radius - depth) - world_origin)
		top_pts.append(p_top)
		rim_pts.append(p_rim)
		bot_pts.append(p_bot)

	# Guarantee CW winding when viewed from +Y (Godot front face!)
	if top_pts[0].cross(top_pts[1]).y > 0.0:
		top_pts.reverse()
		rim_pts.reverse()
		bot_pts.reverse()

	var center := Vector3.ZERO
	for i in range(n):
		var nxt := (i + 1) % n
		st.set_normal(Vector3.UP)
		st.add_vertex(center)
		st.set_normal(Vector3.UP)
		st.add_vertex(top_pts[i])
		st.set_normal(Vector3.UP)
		st.add_vertex(top_pts[nxt])

	for i in range(n):
		var nxt := (i + 1) % n
		var nrm := (top_pts[i] + top_pts[nxt]).normalized()
		nrm = (nrm * 0.42 + Vector3.UP * 0.88).normalized()
		_add_quad(st, top_pts[i], rim_pts[i], rim_pts[nxt], top_pts[nxt], nrm)

	for i in range(n):
		var nxt := (i + 1) % n
		var side_n := ((rim_pts[i] + rim_pts[nxt]) * 0.5)
		side_n.y = 0.0
		if side_n.length_squared() < 0.0001:
			side_n = Vector3.RIGHT
		else:
			side_n = side_n.normalized()
		_add_quad(st, rim_pts[i], bot_pts[i], bot_pts[nxt], rim_pts[nxt], side_n)

	return st.commit()


static func create_globe_atmosphere_and_stars(globe_radius: float = 5.4) -> Node3D:
	# Deep-ocean inner core + NASA Blue Marble glowing Fresnel atmosphere rim + 220 deep-space stars!
	var root := Node3D.new()

	# 1. Inner ocean core sphere (prevents any sub-pixel seam gaps between spherical tiles)
	var core := MeshInstance3D.new()
	var cmesh := SphereMesh.new()
	cmesh.radius = globe_radius - 0.14
	cmesh.height = (globe_radius - 0.14) * 2.0
	cmesh.radial_segments = 32
	cmesh.rings = 16
	core.mesh = cmesh
	core.material_override = _flat_mat(Color(0.04, 0.16, 0.34), 0.35, 0.10)
	root.add_child(core)

	# 2. Glowing Atmospheric Fresnel Halo (reacts live to Climate Heat, Unaligned AGI, Golden Age & Transcendence!)
	var atmo := MeshInstance3D.new()
	atmo.name = "AtmosphereHalo"
	var amesh := SphereMesh.new()
	amesh.radius = globe_radius + 0.58
	amesh.height = (globe_radius + 0.58) * 2.0
	amesh.radial_segments = 36
	amesh.rings = 20
	atmo.mesh = amesh
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never;
uniform vec3 atmo_color = vec3(0.24, 0.68, 1.0);
uniform float atmo_intensity = 1.35;
void fragment() {
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.8);
	ALBEDO = atmo_color * fresnel * atmo_intensity;
	ALPHA = clamp(fresnel * 0.72, 0.0, 0.85);
}
"""
	var amat := ShaderMaterial.new()
	amat.shader = sh
	atmo.material_override = amat
	root.add_child(atmo)

	# 2b. Subtle Drifting Procedural Orbital Cloud Wisps (rotates gently in DioramaWorld._process!)
	var clouds := MeshInstance3D.new()
	clouds.name = "CloudLayer"
	var clmesh := SphereMesh.new()
	clmesh.radius = globe_radius + 0.34
	clmesh.height = (globe_radius + 0.34) * 2.0
	clmesh.radial_segments = 40
	clmesh.rings = 22
	clouds.mesh = clmesh
	var csh := Shader.new()
	csh.code = """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform vec3 cloud_color = vec3(0.92, 0.96, 1.0);
uniform float cloud_opacity = 0.24;
varying vec3 local_dir;
void vertex() {
	local_dir = normalize(VERTEX);
}
void fragment() {
	vec3 p = local_dir * 3.6;
	float n1 = sin(p.x * 1.9 + cos(p.z * 2.3 + p.y * 1.4)) * cos(p.y * 2.6 + sin(p.x * 1.7));
	float n2 = sin(p.z * 4.1 - p.x * 3.3 + cos(p.y * 3.8)) * 0.5;
	float wisp = smoothstep(0.44, 0.94, n1 * 0.65 + n2 * 0.45 + 0.14);
	float rim_factor = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.55);
	float limb_weight = mix(0.38, 1.0, rim_factor);
	ALBEDO = cloud_color;
	ALPHA = clamp(wisp * cloud_opacity * limb_weight, 0.0, 0.36);
}
"""
	var cmat := ShaderMaterial.new()
	cmat.shader = csh
	clouds.material_override = cmat
	root.add_child(clouds)

	# 2c. Ethereal Polar Aurora Borealis & Australis Curtains (intensifies during Golden Ages, Cosmic Storms & Age 12!)
	var aurora := MeshInstance3D.new()
	aurora.name = "AuroraLayer"
	var aumesh := SphereMesh.new()
	aumesh.radius = globe_radius + 0.46
	aumesh.height = (globe_radius + 0.46) * 2.0
	aumesh.radial_segments = 44
	aumesh.rings = 20
	aurora.mesh = aumesh
	var aush := Shader.new()
	aush.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec3 aurora_color = vec3(0.24, 0.96, 0.72);
uniform vec3 aurora_accent = vec3(0.42, 0.64, 1.0);
uniform float aurora_strength = 0.28;
varying vec3 local_dir;
void vertex() {
	local_dir = normalize(VERTEX);
}
void fragment() {
	float ay = abs(local_dir.y);
	float band = smoothstep(0.66, 0.80, ay) * (1.0 - smoothstep(0.87, 0.97, ay));
	float ang = atan(local_dir.z, local_dir.x);
	float wave = sin(ang * 7.0 + TIME * 0.75 + sin(ang * 3.0 - TIME * 0.45) * 1.4);
	float ribbon = smoothstep(-0.15, 0.85, wave * 0.65 + cos(ang * 13.0 - TIME * 1.1) * 0.35);
	vec3 col = mix(aurora_color, aurora_accent, smoothstep(0.74, 0.90, ay));
	float alpha = clamp(band * ribbon * aurora_strength, 0.0, 0.72);
	ALBEDO = col * (0.95 + 0.35 * ribbon);
	ALPHA = alpha;
}
"""
	var aumat := ShaderMaterial.new()
	aumat.shader = aush
	aurora.material_override = aumat
	root.add_child(aurora)

	# 3. Deep-space starfield backdrop (single-draw-call MultiMesh of 240 tinted stars!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260912
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 240
	var tiny_box := BoxMesh.new()
	tiny_box.size = Vector3(0.15, 0.15, 0.15)
	mm.mesh = tiny_box
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.vertex_color_use_as_albedo = true
	for i in range(240):
		var u := rng.randf_range(-1.0, 1.0)
		var theta := rng.randf_range(0.0, TAU)
		var r_xy := sqrt(maxf(0.0, 1.0 - u * u))
		var dir := Vector3(r_xy * cos(theta), u, r_xy * sin(theta))
		var dist := rng.randf_range(44.0, 74.0)
		var s := rng.randf_range(0.55, 1.55)
		var xform := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), dir * dist)
		mm.set_instance_transform(i, xform)
		var col := Color(0.92, 0.96, 1.0) if (i % 3 == 0) else (Color(0.56, 0.80, 1.0) if (i % 3 == 1) else Color(1.0, 0.86, 0.56))
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Starfield"
	mmi.multimesh = mm
	mmi.material_override = star_mat
	root.add_child(mmi)

	return root


static func create_globe_city_lights_mesh(seed_val: int, is_post_human: bool = false) -> Node3D:
	## Delicate cluster of glowing metropolitan city lights hugging built continental tiles on 3D Planet Earth!
	var root := Node3D.new()
	root.name = "CityLights"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cnt := 9
	mm.instance_count = cnt
	var dot := BoxMesh.new()
	dot.size = Vector3(0.065, 0.028, 0.065)
	mm.mesh = dot
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	for i in range(cnt):
		var a := float(i) * (TAU / float(cnt)) + rng.randf_range(-0.22, 0.22)
		var r := rng.randf_range(0.32, 0.72)
		var sc := rng.randf_range(0.7, 1.35)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, 1.0, sc)), Vector3(cos(a) * r, 0.025, sin(a) * r)))
		var col := Color(0.55, 1.28, 1.45) if is_post_human else (Color(1.42, 1.10, 0.45) if (i % 3 != 0) else Color(1.32, 0.82, 0.30))
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	root.add_child(mmi)
	return root


static func create_golden_age_motes() -> MultiMeshInstance3D:
	## Single-draw-call rising golden sunlight motes floating above the 3D diorama during a Golden Age!
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 44
	var mote := BoxMesh.new()
	mote.size = Vector3(0.065, 0.065, 0.065)
	mm.mesh = mote
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	for i in range(44):
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.8, 7.2)
		var y := rng.randf_range(0.4, 4.2)
		var sc := rng.randf_range(0.6, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3(cos(a) * r, y, sin(a) * r)))
		var col := Color(1.0, 0.92, 0.46, 0.82) if (i % 3 != 0) else Color(1.0, 0.78, 0.28, 0.76)
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GoldenAgeMotes"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visible = false
	return mmi


static func create_weather_motes(mode: String) -> MultiMeshInstance3D:
	## Single-draw-call 72-particle atmospheric storm field for Glacial Snow, Volcanic Ash/Embers, or Plague Miasma!
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 72
	var mote := BoxMesh.new()
	match mode:
		"snow":
			mote.size = Vector3(0.046, 0.046, 0.046)
		"ash":
			mote.size = Vector3(0.052, 0.074, 0.052)
		_:
			mote.size = Vector3(0.068, 0.068, 0.068)
	mm.mesh = mote
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261401 + mode.hash()
	for i in range(72):
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.5, 9.2)
		var y := rng.randf_range(0.35, 5.2)
		var sc := rng.randf_range(0.55, 1.15)
		var rot := Basis.from_euler(Vector3(rng.randf_range(0.0, PI), rng.randf_range(0.0, TAU), rng.randf_range(0.0, PI)))
		mm.set_instance_transform(i, Transform3D(rot.scaled(Vector3.ONE * sc), Vector3(cos(a) * r, y, sin(a) * r)))
		var col := Color(0.86, 0.94, 1.0, 0.84)
		if mode == "snow":
			col = Color(0.86, 0.95, 1.0, 0.86) if (i % 3 != 0) else Color(0.68, 0.86, 1.0, 0.72)
		elif mode == "ash":
			col = Color(1.0, 0.46, 0.14, 0.88) if (i % 3 != 0) else Color(0.28, 0.24, 0.22, 0.78)
		elif mode == "plague":
			col = Color(0.46, 0.94, 0.34, 0.68) if (i % 2 == 0) else Color(0.76, 0.94, 0.24, 0.58)
		mm.set_instance_color(i, col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "WeatherMotes_" + mode
	mmi.multimesh = mm
	mmi.material_override = mat
	return mmi


static func create_orbital_beam_vfx(col: Color, height: float = 3.2, radius: float = 0.20) -> Node3D:
	## Luminous vertical/radial Defense Beam, Breakthrough Starburst, or Megaproject Ascension Pillar + expanding ring!
	var root := Node3D.new()
	root.name = "OrbitalBeamVfx"
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.86)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var core_mi := MeshInstance3D.new()
	core_mi.name = "BeamCore"
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.42
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	core_mi.mesh = cm
	core_mi.material_override = beam_mat
	core_mi.position = Vector3(0.0, height * 0.5, 0.0)
	root.add_child(core_mi)

	var ring_mi := create_build_ripple_mesh(col)
	ring_mi.name = "BeamRing"
	ring_mi.position = Vector3(0.0, 0.12, 0.0)
	root.add_child(ring_mi)
	return root


static func create_globe_megaproject_halo(globe_radius: float, has_dyson: bool, has_matrioshka: bool, has_conduit: bool) -> Node3D:
	## Progressive Age 12 Kardashev-II orbital rings added to 3D Planet Earth as each Transcendence Megaproject is built!
	var root := Node3D.new()
	root.name = "MegaprojectHalo"
	if has_dyson:
		var dys := Node3D.new()
		dys.name = "DysonRing"
		dys.rotation_degrees = Vector3(26.0, 12.0, -14.0)
		var g_mat := _flat_mat(Color(0.94, 0.70, 0.18), 0.24, 0.85)
		g_mat.emission_enabled = true
		g_mat.emission = Color(0.92, 0.62, 0.12)
		g_mat.emission_energy_multiplier = 0.62
		var tm := TorusMesh.new()
		tm.inner_radius = globe_radius + 1.44
		tm.outer_radius = globe_radius + 1.51
		tm.rings = 56
		tm.ring_segments = 8
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = g_mat
		dys.add_child(mi)
		root.add_child(dys)
	if has_matrioshka:
		var mat_r := Node3D.new()
		mat_r.name = "MatrioshkaRing"
		mat_r.rotation_degrees = Vector3(-34.0, 44.0, 22.0)
		var c_mat := _flat_mat(Color(0.14, 0.74, 0.96), 0.20, 0.68)
		c_mat.emission_enabled = true
		c_mat.emission = Color(0.18, 0.78, 1.0)
		c_mat.emission_energy_multiplier = 0.70
		var tm2 := TorusMesh.new()
		tm2.inner_radius = globe_radius + 1.64
		tm2.outer_radius = globe_radius + 1.70
		tm2.rings = 56
		tm2.ring_segments = 8
		var mi2 := MeshInstance3D.new()
		mi2.mesh = tm2
		mi2.material_override = c_mat
		mat_r.add_child(mi2)
		root.add_child(mat_r)
	if has_conduit:
		var cond := Node3D.new()
		cond.name = "ConduitHalo"
		cond.rotation_degrees = Vector3(54.0, -28.0, 38.0)
		var v_mat := _flat_mat(Color(0.68, 0.36, 0.96), 0.20, 0.65)
		v_mat.emission_enabled = true
		v_mat.emission = Color(0.76, 0.42, 1.0)
		v_mat.emission_energy_multiplier = 0.82
		var tm3 := TorusMesh.new()
		tm3.inner_radius = globe_radius + 1.85
		tm3.outer_radius = globe_radius + 1.91
		tm3.rings = 56
		tm3.ring_segments = 8
		var mi3 := MeshInstance3D.new()
		mi3.mesh = tm3
		mi3.material_override = v_mat
		cond.add_child(mi3)
		for k in range(6):
			var ka := float(k) * (TAU / 6.0)
			var orb_r := globe_radius + 1.88
			cond.add_child(_box(Vector3(0.15, 0.15, 0.15), v_mat, Vector3(cos(ka) * orb_r, 0.0, sin(ka) * orb_r)))
		root.add_child(cond)
	return root


static func create_globe_orbital_ring(globe_radius: float = 5.4, is_dyson: bool = false) -> Node3D:
	# Age 11 Interplanetary: sleek titanium-and-cyan Geostationary Orbital Ring around 3D Planet Earth!
	# Age 12 Post-Human: rich metallic Gold, Sapphire-Cyan, and Amethyst Dyson Swarm Halos (zero white blowout!).
	var root := Node3D.new()
	var hull := _flat_mat(Color(0.18, 0.22, 0.30), 0.24, 0.88)
	var gold_metal := _flat_mat(Color(0.92, 0.68, 0.18), 0.22, 0.86)
	gold_metal.emission_enabled = true
	gold_metal.emission = Color(0.88, 0.58, 0.10)
	gold_metal.emission_energy_multiplier = 0.52

	var cyan_glow := _flat_mat(Color(0.12, 0.68, 0.92), 0.20, 0.60)
	cyan_glow.emission_enabled = true
	cyan_glow.emission = Color(0.16, 0.76, 0.98)
	cyan_glow.emission_energy_multiplier = 0.62

	var violet_glow := _flat_mat(Color(0.54, 0.22, 0.88), 0.22, 0.55)
	violet_glow.emission_enabled = true
	violet_glow.emission = Color(0.62, 0.26, 0.96)
	violet_glow.emission_energy_multiplier = 0.65

	var r1 := globe_radius + 1.38
	var eq_ring := MeshInstance3D.new()
	var tm1 := TorusMesh.new()
	tm1.inner_radius = r1 - 0.085
	tm1.outer_radius = r1 + 0.085
	tm1.rings = 56
	tm1.ring_segments = 10
	eq_ring.mesh = tm1
	eq_ring.material_override = gold_metal if is_dyson else hull
	eq_ring.rotation_degrees = Vector3(8.0, 0.0, 12.0)
	root.add_child(eq_ring)

	var eq_trim := MeshInstance3D.new()
	var tm1b := TorusMesh.new()
	tm1b.inner_radius = r1 - 0.13
	tm1b.outer_radius = r1 - 0.075
	tm1b.rings = 56
	tm1b.ring_segments = 8
	eq_trim.mesh = tm1b
	eq_trim.material_override = cyan_glow
	eq_trim.rotation_degrees = Vector3(8.0, 0.0, 12.0)
	root.add_child(eq_trim)

	var node_cnt := 14 if is_dyson else 8
	for i in range(node_cnt):
		var a := float(i) * (TAU / float(node_cnt))
		var p := Vector3(cos(a) * r1, 0.0, sin(a) * r1)
		var st_box := _box(Vector3(0.40, 0.14, 0.24) if is_dyson else Vector3(0.30, 0.12, 0.20), gold_metal if (is_dyson and i % 2 == 0) else hull, p)
		st_box.rotation = Vector3(0.0, -a, 0.0)
		eq_ring.add_child(st_box)
		var beacon := _box(Vector3(0.11, 0.20, 0.11), cyan_glow if (i % 2 == 0) else gold_metal, p + Vector3(0.0, 0.12, 0.0))
		eq_ring.add_child(beacon)

	if is_dyson:
		# Second inclined Sapphire-Cyan Matrioshka Compute Ring
		var r2 := globe_radius + 1.84
		var ring2 := MeshInstance3D.new()
		var tm2 := TorusMesh.new()
		tm2.inner_radius = r2 - 0.055
		tm2.outer_radius = r2 + 0.055
		tm2.rings = 56
		tm2.ring_segments = 8
		ring2.mesh = tm2
		ring2.material_override = cyan_glow
		ring2.rotation_degrees = Vector3(44.0, 25.0, -18.0)
		root.add_child(ring2)
		for j in range(12):
			var aj := float(j) * (TAU / 12.0)
			var wing := _box(Vector3(0.42, 0.05, 0.20), gold_metal, Vector3(cos(aj) * r2, 0.0, sin(aj) * r2))
			wing.rotation = Vector3(0.25, -aj, 0.0)
			ring2.add_child(wing)

		# Third counter-inclined Transcendence Amethyst Halo
		var r3 := globe_radius + 2.20
		var ring3 := MeshInstance3D.new()
		var tm3 := TorusMesh.new()
		tm3.inner_radius = r3 - 0.045
		tm3.outer_radius = r3 + 0.045
		tm3.rings = 56
		tm3.ring_segments = 8
		ring3.mesh = tm3
		ring3.material_override = violet_glow
		ring3.rotation_degrees = Vector3(-48.0, -30.0, 26.0)
		root.add_child(ring3)

	return root


static func create_globe_orbital_fleet(globe_radius: float = 5.4, age: int = 9) -> Node3D:
	## Two counter-inclined low-draw-call MultiMesh orbital shells of sunlit satellites (Ages 9-10)
	## evolving into radiant cyan-gold interplanetary vessels & light-sails (Ages 11-12)!
	var root := Node3D.new()
	root.name = "OrbitalFleet"
	var is_inter := age >= 11
	var cnt_a := 18 if is_inter else 12
	var cnt_b := 18 if is_inter else 10
	var craft_mesh := BoxMesh.new()
	craft_mesh.size = Vector3(0.24, 0.05, 0.08) if is_inter else Vector3(0.18, 0.045, 0.065)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true

	for shell_idx in range(2):
		var shell := Node3D.new()
		shell.name = "OrbitalFleetA" if shell_idx == 0 else "OrbitalFleetB"
		shell.rotation_degrees = Vector3(24.0, 0.0, 14.0) if shell_idx == 0 else Vector3(-36.0, 18.0, -22.0)
		var cnt := cnt_a if shell_idx == 0 else cnt_b
		var r_base := globe_radius + (0.82 if shell_idx == 0 else 1.08)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = cnt
		mm.mesh = craft_mesh
		var rng := RandomNumberGenerator.new()
		rng.seed = 20269901 + shell_idx * 1337 + age * 17
		for i in range(cnt):
			var ang := float(i) * (TAU / float(cnt)) + rng.randf_range(-0.14, 0.14)
			var r := r_base + rng.randf_range(-0.07, 0.09)
			var y_off := rng.randf_range(-0.22, 0.22)
			var pos := Vector3(cos(ang) * r, y_off, sin(ang) * r)
			var tangent := Vector3(-sin(ang), 0.0, cos(ang)).normalized()
			var up_v := pos.normalized()
			var right_v := tangent.cross(up_v).normalized()
			var b := Basis(tangent, up_v, right_v)
			var sc := rng.randf_range(0.85, 1.35)
			mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * sc), pos))
			var col := Color(0.75, 1.25, 1.42) if (i % 2 == 0) else Color(1.38, 1.12, 0.48)
			if not is_inter:
				col = Color(0.92, 1.08, 1.28) if (i % 3 != 0) else Color(0.45, 1.15, 1.38)
			mm.set_instance_color(i, col)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		shell.add_child(mmi)
		root.add_child(shell)
	return root


static func create_synergy_arc_mesh(p_start: Vector3, p_end: Vector3, up_vec: Vector3 = Vector3.UP) -> Node3D:
	# Glowing golden quadratic Bezier energy arc connecting synergistic neighboring hexes during placement preview!
	var root := Node3D.new()
	var mid := (p_start + p_end) * 0.5 + up_vec.normalized() * 0.72
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.88, 0.34, 0.92)
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var segs := 10
	var prev_pt := p_start + up_vec.normalized() * 0.22
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var omt := 1.0 - t
		var pt := omt * omt * (p_start + up_vec.normalized() * 0.22) + 2.0 * omt * t * mid + t * t * (p_end + up_vec.normalized() * 0.22)
		var seg_vec := pt - prev_pt
		var seg_len := seg_vec.length()
		if seg_len > 0.005:
			var seg_mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.055, 0.055, seg_len + 0.02)
			seg_mi.mesh = bm
			seg_mi.material_override = glow_mat
			seg_mi.position = (prev_pt + pt) * 0.5
			var z_dir := seg_vec.normalized()
			var ref_up := up_vec.normalized()
			if absf(z_dir.dot(ref_up)) > 0.96:
				ref_up = Vector3.RIGHT
			var x_dir := ref_up.cross(z_dir).normalized()
			var y_dir := z_dir.cross(x_dir).normalized()
			seg_mi.basis = Basis(x_dir, y_dir, z_dir)
			root.add_child(seg_mi)
		prev_pt = pt

	# Luminous anchor gems at both endpoints
	var gem_mesh := SphereMesh.new()
	gem_mesh.radius = 0.09
	gem_mesh.height = 0.18
	for ep in [p_start + up_vec.normalized() * 0.22, p_end + up_vec.normalized() * 0.22]:
		var gm := MeshInstance3D.new()
		gm.mesh = gem_mesh
		gm.material_override = glow_mat
		gm.position = ep
		root.add_child(gm)
	return root


static func create_build_ripple_mesh(col: Color = Color(1.0, 0.86, 0.36)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.58
	tm.outer_radius = 0.72
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	return mi


static func create_orbital_dyson_ring(map_radius: int = 5) -> Node3D:
	# Fallback flat-map Dyson Halo Ring (kept for backwards compatibility)
	var root := Node3D.new()
	var ring_r := maxf(8.2, float(map_radius) * 1.98 + 1.1)
	var gold_glow := _emissive_mat(Color(1.0, 0.80, 0.28), 1.65)
	var cyan_glow := _emissive_mat(Color(0.28, 0.92, 1.0), 1.90)
	var hull := _flat_mat(Color(0.18, 0.22, 0.30), 0.28, 0.82)

	var main_torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = ring_r - 0.14
	tm.outer_radius = ring_r + 0.14
	tm.rings = 48
	tm.ring_segments = 10
	main_torus.mesh = tm
	main_torus.material_override = gold_glow
	root.add_child(main_torus)

	var inner_arc := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = ring_r - 0.56
	tm2.outer_radius = ring_r - 0.48
	tm2.rings = 48
	tm2.ring_segments = 8
	inner_arc.mesh = tm2
	inner_arc.material_override = cyan_glow
	inner_arc.position = Vector3(0.0, 0.26, 0.0)
	root.add_child(inner_arc)

	# 12 Orbital Collector Stations spaced evenly around the Dyson Ring!
	for i in range(12):
		var a := float(i) * (TAU / 12.0)
		var st := Node3D.new()
		st.position = Vector3(cos(a) * ring_r, 0.0, sin(a) * ring_r)
		st.rotation.y = -a
		st.add_child(_box(Vector3(0.46, 0.22, 0.88), hull, Vector3.ZERO))
		st.add_child(_box(Vector3(0.18, 0.08, 1.46), gold_glow if (i % 2 == 0) else cyan_glow, Vector3(0.0, 0.14, 0.0)))
		root.add_child(st)

	root.position = Vector3(0.0, 2.35, 0.0)
	return root


static func create_capital_monument() -> Node3D:
	var root := Node3D.new()
	var stone := _flat_mat(Color(0.56, 0.52, 0.44), 0.78)
	var gold := _emissive_mat(Color(0.98, 0.78, 0.26), 1.1)
	root.add_child(_cyl(0.46, 0.12, stone, Vector3(0.0, 0.06, 0.0)))
	root.add_child(_box(Vector3(0.20, 0.54, 0.20), stone, Vector3(0.0, 0.38, 0.0)))
	root.add_child(_cone(0.16, 0.24, gold, Vector3(0.0, 0.76, 0.0)))
	return root


static func create_feature_mesh(feature_id: String) -> Node3D:
	var root := Node3D.new()
	match feature_id:
		"wild_game":
			# 3 stylized grazing deer / antelope standing in the meadow!
			var coat := _flat_mat(Color(0.76, 0.55, 0.32), 0.88)
			var belly := _flat_mat(Color(0.92, 0.86, 0.74), 0.90)
			var antler := _flat_mat(Color(0.32, 0.22, 0.14), 0.90)
			var offsets := [
				{"p": Vector3(-0.20, 0.0, 0.12), "y": 0.4, "s": 1.05, "ant": true},
				{"p": Vector3(0.22, 0.0, -0.08), "y": 2.3, "s": 0.90, "ant": false},
				{"p": Vector3(0.04, 0.0, 0.28), "y": -1.1, "s": 0.80, "ant": false},
			]
			for d in offsets:
				var animal := Node3D.new()
				animal.position = d["p"]
				animal.rotation.y = float(d["y"])
				animal.scale = Vector3.ONE * float(d["s"])
				animal.add_child(_box(Vector3(0.12, 0.10, 0.24), coat, Vector3(0.0, 0.14, 0.0)))
				animal.add_child(_box(Vector3(0.04, 0.12, 0.04), coat, Vector3(-0.04, 0.06, 0.08)))
				animal.add_child(_box(Vector3(0.04, 0.12, 0.04), coat, Vector3(0.04, 0.06, 0.08)))
				animal.add_child(_box(Vector3(0.04, 0.12, 0.04), coat, Vector3(-0.04, 0.06, -0.08)))
				animal.add_child(_box(Vector3(0.04, 0.12, 0.04), coat, Vector3(0.04, 0.06, -0.08)))
				animal.add_child(_box(Vector3(0.07, 0.13, 0.07), coat, Vector3(0.0, 0.23, 0.10)))
				animal.add_child(_box(Vector3(0.08, 0.07, 0.11), coat, Vector3(0.0, 0.28, 0.14)))
				animal.add_child(_box(Vector3(0.05, 0.05, 0.05), belly, Vector3(0.0, 0.16, -0.13)))
				if bool(d["ant"]):
					animal.add_child(_box(Vector3(0.12, 0.08, 0.02), antler, Vector3(0.0, 0.35, 0.12)))
				root.add_child(animal)
		"wild_berries":
			# Lush emerald bushes bursting with ruby-red & golden berries!
			var bush_mat := _flat_mat(Color(0.14, 0.44, 0.18), 0.90)
			var berry_red := _emissive_mat(Color(0.95, 0.18, 0.26), 0.65)
			var berry_gold := _emissive_mat(Color(1.0, 0.78, 0.22), 0.55)
			var spots := [Vector3(-0.22, 0.11, -0.12), Vector3(0.20, 0.12, 0.08), Vector3(-0.04, 0.10, 0.26)]
			for idx in range(spots.size()):
				var sp: Vector3 = spots[idx]
				var b := MeshInstance3D.new()
				var sph := SphereMesh.new()
				sph.radius = 0.20
				sph.height = 0.30
				sph.radial_segments = 7
				sph.rings = 4
				b.mesh = sph
				b.material_override = bush_mat
				b.position = sp
				root.add_child(b)
				for k in range(4):
					var a := float(k) * 1.57 + float(idx) * 0.6
					var dot := MeshInstance3D.new()
					var bs := SphereMesh.new()
					bs.radius = 0.045
					bs.height = 0.09
					bs.radial_segments = 6
					bs.rings = 3
					dot.mesh = bs
					dot.material_override = berry_red if (k % 2 == 0) else berry_gold
					dot.position = sp + Vector3(cos(a) * 0.16, 0.08, sin(a) * 0.16)
					root.add_child(dot)
		"flint_deposit":
			# Glossy obsidian & amber-flint crystal shards
			var flint_dark := _flat_mat(Color(0.16, 0.20, 0.26), 0.28, 0.35)
			var flint_shine := _emissive_mat(Color(0.45, 0.62, 0.78), 0.45)
			root.add_child(_cone(0.18, 0.44, flint_dark, Vector3(0.0, 0.22, 0.0)))
			var s1 := _cone(0.13, 0.34, flint_shine, Vector3(-0.20, 0.16, 0.14))
			s1.rotation_degrees = Vector3(14, 20, 18)
			root.add_child(s1)
			var s2 := _cone(0.14, 0.32, flint_dark, Vector3(0.22, 0.15, -0.10))
			s2.rotation_degrees = Vector3(-16, -15, -18)
			root.add_child(s2)
		"medicinal_herbs":
			# Glowing emerald-gold botanical glade
			var leaf := _flat_mat(Color(0.16, 0.56, 0.34), 0.85)
			var bloom := _emissive_mat(Color(0.36, 0.96, 0.72), 0.9)
			var gold_bloom := _emissive_mat(Color(1.0, 0.88, 0.38), 0.85)
			for i in range(5):
				var a := float(i) * (TAU / 5.0)
				var p := Vector3(cos(a) * 0.28, 0.0, sin(a) * 0.28)
				root.add_child(_cone(0.12, 0.18, leaf, p + Vector3(0.0, 0.09, 0.0)))
				root.add_child(_box(Vector3(0.07, 0.07, 0.07), bloom if (i % 2 == 0) else gold_bloom, p + Vector3(0.0, 0.21, 0.0)))
		"apex_predators":
			# Fierce crouching sabertooth beasts with glowing crimson eyes + subtle bone/crimson danger markers!
			var fur := _flat_mat(Color(0.24, 0.14, 0.10), 0.86)
			var mane := _flat_mat(Color(0.14, 0.08, 0.07), 0.90)
			var eye := _emissive_mat(Color(1.0, 0.22, 0.14), 2.4)
			var bone := _flat_mat(Color(0.92, 0.88, 0.78), 0.80)
			var lair := _flat_mat(Color(0.32, 0.12, 0.10), 0.94)
			var warn_glow := _emissive_mat(Color(0.96, 0.22, 0.16), 0.95)
			root.add_child(_cyl(0.36, 0.02, lair, Vector3(0.0, 0.012, 0.0)))
			for m_i in range(6):
				var ma := float(m_i) * (TAU / 6.0) + 0.25
				var mp := Vector3(cos(ma) * 0.56, 0.06, sin(ma) * 0.56)
				root.add_child(_cone(0.045, 0.12, bone if (m_i % 2 == 0) else warn_glow, mp))
			for idx in range(2):
				var cat := Node3D.new()
				cat.position = Vector3(-0.18 if idx == 0 else 0.22, 0.0, 0.10 if idx == 0 else -0.14)
				cat.rotation.y = 0.7 if idx == 0 else -2.1
				cat.add_child(_box(Vector3(0.16, 0.13, 0.32), fur, Vector3(0.0, 0.15, 0.0)))
				cat.add_child(_box(Vector3(0.19, 0.16, 0.16), mane, Vector3(0.0, 0.21, 0.16)))
				cat.add_child(_box(Vector3(0.04, 0.04, 0.04), eye, Vector3(-0.05, 0.24, 0.24)))
				cat.add_child(_box(Vector3(0.04, 0.04, 0.04), eye, Vector3(0.05, 0.24, 0.24)))
				cat.add_child(_box(Vector3(0.03, 0.07, 0.03), bone, Vector3(-0.04, 0.16, 0.25)))
				cat.add_child(_box(Vector3(0.03, 0.07, 0.03), bone, Vector3(0.04, 0.16, 0.25)))
				cat.add_child(_box(Vector3(0.05, 0.13, 0.05), fur, Vector3(-0.06, 0.06, 0.11)))
				cat.add_child(_box(Vector3(0.05, 0.13, 0.05), fur, Vector3(0.06, 0.06, 0.11)))
				cat.add_child(_box(Vector3(0.05, 0.13, 0.05), fur, Vector3(-0.06, 0.06, -0.11)))
				cat.add_child(_box(Vector3(0.05, 0.13, 0.05), fur, Vector3(0.06, 0.06, -0.11)))
				root.add_child(cat)
		"mammoth_herd":
			# Massive shaggy bull mammoth with sweeping bright ivory tusks + trampled ground & crimson markers!
			var shaggy := _flat_mat(Color(0.28, 0.18, 0.12), 0.92)
			var ivory := _flat_mat(Color(0.97, 0.94, 0.84), 0.45)
			var eye := _emissive_mat(Color(1.0, 0.26, 0.14), 2.0)
			var dirt := _flat_mat(Color(0.36, 0.22, 0.14), 0.95)
			var warn_glow := _emissive_mat(Color(0.96, 0.26, 0.16), 0.95)
			root.add_child(_cyl(0.40, 0.02, dirt, Vector3(0.0, 0.012, 0.0)))
			for m_i in range(6):
				var ma := float(m_i) * (TAU / 6.0)
				var mp := Vector3(cos(ma) * 0.58, 0.05, sin(ma) * 0.58)
				root.add_child(_box(Vector3(0.06, 0.10, 0.06), warn_glow, mp))
			var mam := Node3D.new()
			mam.rotation.y = 0.55
			mam.add_child(_box(Vector3(0.32, 0.30, 0.46), shaggy, Vector3(0.0, 0.30, -0.02)))
			mam.add_child(_box(Vector3(0.26, 0.26, 0.24), shaggy, Vector3(0.0, 0.36, 0.24)))
			mam.add_child(_box(Vector3(0.09, 0.26, 0.09), shaggy, Vector3(0.0, 0.20, 0.38)))
			for lx in [-0.11, 0.11]:
				for lz in [-0.15, 0.14]:
					mam.add_child(_box(Vector3(0.09, 0.20, 0.09), shaggy, Vector3(lx, 0.10, lz)))
			for side in [-1.0, 1.0]:
				var tusk := _cone(0.04, 0.34, ivory, Vector3(side * 0.13, 0.26, 0.42))
				tusk.rotation_degrees = Vector3(58, side * 16, 0)
				mam.add_child(tusk)
				mam.add_child(_box(Vector3(0.04, 0.04, 0.04), eye, Vector3(side * 0.11, 0.40, 0.34)))
			root.add_child(mam)
		"venomous_wilds":
			# Coiled venomous vipers & glowing acid-lime spore pods over a dark marshy bog pool!
			var toxic := _emissive_mat(Color(0.58, 0.96, 0.20), 1.35)
			var viper := _flat_mat(Color(0.14, 0.32, 0.13), 0.65)
			var bog := _flat_mat(Color(0.13, 0.28, 0.12), 0.42)
			var amber_warn := _emissive_mat(Color(0.96, 0.34, 0.14), 0.90)
			root.add_child(_cyl(0.42, 0.02, bog, Vector3(0.0, 0.012, 0.0)))
			for m_i in range(6):
				var ma := float(m_i) * (TAU / 6.0) + 0.30
				var mp := Vector3(cos(ma) * 0.54, 0.045, sin(ma) * 0.54)
				root.add_child(_box(Vector3(0.055, 0.08, 0.055), amber_warn if (m_i % 2 == 0) else toxic, mp))
			for i in range(4):
				var a := float(i) * 1.57 + 0.35
				var p := Vector3(cos(a) * 0.24, 0.0, sin(a) * 0.24)
				root.add_child(_cone(0.10, 0.26, viper, p + Vector3(0.0, 0.13, 0.0)))
				root.add_child(_box(Vector3(0.08, 0.08, 0.08), toxic, p + Vector3(0.0, 0.28, 0.0)))
			root.add_child(_cone(0.14, 0.34, viper, Vector3(0.0, 0.17, 0.0)))
			root.add_child(_box(Vector3(0.11, 0.11, 0.11), toxic, Vector3(0.0, 0.36, 0.0)))
		"fertile_silt":
			# Age 2 Alluvial Silt Basin: dark rich terraced loam + shimmering cyan rivulet + golden wild grain tufts!
			var silt := _flat_mat(Color(0.24, 0.17, 0.10), 0.88)
			var loam := _flat_mat(Color(0.32, 0.22, 0.13), 0.90)
			var water := _emissive_mat(Color(0.26, 0.78, 0.96), 0.55)
			var wheat := _flat_mat(Color(0.94, 0.78, 0.28), 0.76)
			var stalk := _flat_mat(Color(0.42, 0.62, 0.24), 0.85)
			root.add_child(_cyl(0.46, 0.03, silt, Vector3(0.0, 0.015, 0.0)))
			root.add_child(_box(Vector3(0.14, 0.035, 0.72), water, Vector3(0.0, 0.022, 0.0)))
			for side in [-1.0, 1.0]:
				root.add_child(_box(Vector3(0.20, 0.05, 0.56), loam, Vector3(side * 0.24, 0.03, 0.0)))
				for wz in [-0.20, 0.0, 0.20]:
					var p := Vector3(side * 0.24, 0.05, wz)
					root.add_child(_cyl(0.035, 0.16, stalk, p + Vector3(0.0, 0.08, 0.0)))
					root.add_child(_cone(0.065, 0.14, wheat, p + Vector3(0.0, 0.20, 0.0)))
		"clay_banks":
			# Age 2 River Clay Beds: terraced terracotta clay mounds + stacked clay bricks & fired jars!
			var clay_dark := _flat_mat(Color(0.58, 0.28, 0.16), 0.86)
			var clay_mid := _flat_mat(Color(0.76, 0.38, 0.22), 0.82)
			var clay_hi := _flat_mat(Color(0.86, 0.50, 0.30), 0.76)
			var mud := _flat_mat(Color(0.44, 0.26, 0.16), 0.90)
			root.add_child(_cyl(0.44, 0.03, mud, Vector3(0.0, 0.015, 0.0)))
			root.add_child(_box(Vector3(0.46, 0.14, 0.30), clay_dark, Vector3(-0.08, 0.08, -0.08)))
			root.add_child(_box(Vector3(0.32, 0.10, 0.22), clay_mid, Vector3(-0.10, 0.19, -0.06)))
			root.add_child(_box(Vector3(0.20, 0.08, 0.14), clay_hi, Vector3(0.22, 0.06, 0.14)))
			root.add_child(_box(Vector3(0.20, 0.08, 0.14), clay_mid, Vector3(0.22, 0.14, 0.14)))
			for jpos in [Vector3(-0.26, 0.0, 0.20), Vector3(-0.12, 0.0, 0.26)]:
				root.add_child(_cyl(0.065, 0.16, clay_hi, jpos + Vector3(0.0, 0.09, 0.0)))
				root.add_child(_cyl(0.04, 0.06, clay_dark, jpos + Vector3(0.0, 0.19, 0.0)))
		"copper_ore":
			# Age 2 Surface Copper Seam: dark slate outcrop veined with bright copper-orange & malachite-green ore!
			var slate := _flat_mat(Color(0.26, 0.28, 0.32), 0.84)
			var copper := _emissive_mat(Color(0.92, 0.48, 0.20), 0.65)
			var malachite := _emissive_mat(Color(0.22, 0.84, 0.54), 0.60)
			root.add_child(_cyl(0.44, 0.03, slate, Vector3(0.0, 0.015, 0.0)))
			for i in range(4):
				var a := float(i) * 1.57 + 0.35
				var p := Vector3(cos(a) * 0.22, 0.0, sin(a) * 0.22)
				var rk := _cone(0.14, 0.32, slate, p + Vector3(0.0, 0.15, 0.0))
				rk.rotation_degrees = Vector3(12, float(i) * 70.0, -8)
				root.add_child(rk)
				var vein := _box(Vector3(0.09, 0.16, 0.09), copper if (i % 2 == 0) else malachite, p + Vector3(0.0, 0.24, 0.0))
				vein.rotation_degrees = Vector3(18, float(i) * 55.0, 22)
				root.add_child(vein)
			root.add_child(_cone(0.18, 0.40, slate, Vector3(0.0, 0.19, 0.0)))
			var crown := _box(Vector3(0.13, 0.18, 0.13), copper, Vector3(0.03, 0.33, 0.02))
			crown.rotation_degrees = Vector3(20, 35, 16)
			root.add_child(crown)
		"wild_livestock":
			# Age 2 Wild Aurochs & Sheep: dark horned aurochs bull + woolly ivory sheep on green pasture!
			var pasture := _flat_mat(Color(0.26, 0.48, 0.20), 0.90)
			var bull := _flat_mat(Color(0.28, 0.18, 0.12), 0.86)
			var wool := _flat_mat(Color(0.95, 0.93, 0.86), 0.88)
			var face := _flat_mat(Color(0.22, 0.18, 0.16), 0.85)
			var horn := _flat_mat(Color(0.92, 0.86, 0.72), 0.65)
			root.add_child(_cyl(0.45, 0.02, pasture, Vector3(0.0, 0.012, 0.0)))
			# Sturdy Aurochs Bull
			var ox := Node3D.new()
			ox.position = Vector3(-0.14, 0.0, -0.06)
			ox.rotation.y = 0.55
			ox.add_child(_box(Vector3(0.18, 0.18, 0.30), bull, Vector3(0.0, 0.20, 0.0)))
			ox.add_child(_box(Vector3(0.14, 0.14, 0.14), bull, Vector3(0.0, 0.23, 0.18)))
			for side in [-1.0, 1.0]:
				var h := _cone(0.025, 0.14, horn, Vector3(side * 0.10, 0.30, 0.20))
				h.rotation_degrees = Vector3(15, 0, -side * 48)
				ox.add_child(h)
			for lx in [-0.06, 0.06]:
				for lz in [-0.10, 0.10]:
					ox.add_child(_box(Vector3(0.045, 0.13, 0.045), bull, Vector3(lx, 0.065, lz)))
			root.add_child(ox)
			# Two Woolly Sheep
			for sdata in [[Vector3(0.20, 0.0, 0.14), -0.8], [Vector3(0.16, 0.0, -0.20), 2.1]]:
				var sh := Node3D.new()
				sh.position = sdata[0]
				sh.rotation.y = sdata[1]
				sh.add_child(_box(Vector3(0.13, 0.12, 0.18), wool, Vector3(0.0, 0.13, 0.0)))
				sh.add_child(_box(Vector3(0.08, 0.08, 0.09), face, Vector3(0.0, 0.15, 0.11)))
				for lx in [-0.04, 0.04]:
					for lz in [-0.06, 0.06]:
						sh.add_child(_box(Vector3(0.03, 0.08, 0.03), face, Vector3(lx, 0.04, lz)))
				root.add_child(sh)
		"raider_encampment":
			# Age 2 Rival Raider Camp: dark timber palisade stakes + crimson war-tent + burning warning braziers!
			var dirt := _flat_mat(Color(0.32, 0.18, 0.12), 0.92)
			var stake := _flat_mat(Color(0.28, 0.16, 0.09), 0.88)
			var tent := _flat_mat(Color(0.56, 0.14, 0.12), 0.80)
			var warn_glow := _emissive_mat(Color(1.0, 0.26, 0.16), 1.25)
			root.add_child(_cyl(0.44, 0.025, dirt, Vector3(0.0, 0.012, 0.0)))
			for m_i in range(8):
				var ma := float(m_i) * (TAU / 8.0)
				var mp := Vector3(cos(ma) * 0.44, 0.15, sin(ma) * 0.44)
				var st := _cone(0.045, 0.30, stake, mp)
				st.rotation_degrees = Vector3(sin(ma) * 14.0, 0.0, -cos(ma) * 14.0)
				root.add_child(st)
				if m_i % 2 == 0:
					root.add_child(_box(Vector3(0.065, 0.08, 0.065), warn_glow, Vector3(cos(ma) * 0.56, 0.045, sin(ma) * 0.56)))
			root.add_child(_cone(0.24, 0.36, tent, Vector3(-0.06, 0.18, -0.04)))
			root.add_child(_box(Vector3(0.10, 0.12, 0.10), warn_glow, Vector3(0.18, 0.07, 0.14)))
		"blight_marsh":
			# Age 2 Miasma Blight Marsh: stagnant dark-violet bog + twisted dead reeds + glowing violet/acid spore pods!
			var bog := _flat_mat(Color(0.16, 0.11, 0.22), 0.35)
			var reed := _flat_mat(Color(0.22, 0.24, 0.16), 0.88)
			var spore := _emissive_mat(Color(0.76, 0.28, 0.98), 1.35)
			var acid := _emissive_mat(Color(0.54, 0.94, 0.24), 1.10)
			root.add_child(_cyl(0.46, 0.022, bog, Vector3(0.0, 0.012, 0.0)))
			for m_i in range(6):
				var ma := float(m_i) * (TAU / 6.0)
				var mp := Vector3(cos(ma) * 0.55, 0.045, sin(ma) * 0.55)
				root.add_child(_box(Vector3(0.055, 0.08, 0.055), spore if (m_i % 2 == 0) else acid, mp))
			for i in range(5):
				var a := float(i) * (TAU / 5.0) + 0.25
				var p := Vector3(cos(a) * 0.22, 0.0, sin(a) * 0.22)
				root.add_child(_cyl(0.03, 0.28, reed, p + Vector3(0.0, 0.14, 0.0)))
				root.add_child(_box(Vector3(0.09, 0.09, 0.09), spore if (i % 2 == 0) else acid, p + Vector3(0.0, 0.30, 0.0)))
			root.add_child(_box(Vector3(0.14, 0.14, 0.14), spore, Vector3(0.0, 0.16, 0.0)))
		"floodplain_rapids":
			# Age 2 Violent Flood Basin: surging bright-cyan rapids + whitewater foam + jagged boulders + warning markers!
			var torrent := _emissive_mat(Color(0.16, 0.66, 0.96), 0.85)
			var foam := _emissive_mat(Color(0.86, 0.96, 1.0), 1.10)
			var boulder := _flat_mat(Color(0.32, 0.34, 0.38), 0.86)
			var warn_glow := _emissive_mat(Color(1.0, 0.34, 0.18), 1.10)
			root.add_child(_cyl(0.46, 0.03, torrent, Vector3(0.0, 0.016, 0.0)))
			for m_i in range(6):
				var ma := float(m_i) * (TAU / 6.0) + 0.20
				root.add_child(_box(Vector3(0.055, 0.085, 0.055), warn_glow, Vector3(cos(ma) * 0.56, 0.045, sin(ma) * 0.56)))
			for bpos in [Vector3(-0.20, 0.10, -0.14), Vector3(0.22, 0.11, 0.12), Vector3(-0.08, 0.09, 0.22)]:
				root.add_child(_cone(0.12, 0.22, boulder, bpos))
			for fpos in [Vector3(-0.04, 0.05, -0.16), Vector3(0.08, 0.06, 0.0), Vector3(-0.12, 0.05, 0.06), Vector3(0.14, 0.05, -0.18)]:
				var fm := _box(Vector3(0.16, 0.07, 0.09), foam, fpos)
				fm.rotation_degrees = Vector3(0, 32, 0)
				root.add_child(fm)
		"iron_vein":
			var iron_dark := _flat_mat(Color(0.24, 0.26, 0.30), 0.35, 0.72)
			var rust := _flat_mat(Color(0.62, 0.30, 0.16), 0.78)
			root.add_child(_cone(0.22, 0.44, iron_dark, Vector3(0.0, 0.22, 0.0)))
			root.add_child(_box(Vector3(0.16, 0.22, 0.16), rust, Vector3(-0.20, 0.11, 0.12)))
			root.add_child(_box(Vector3(0.14, 0.18, 0.14), iron_dark, Vector3(0.20, 0.09, -0.10)))
		"marble_quarry":
			var marble := _flat_mat(Color(0.92, 0.90, 0.86), 0.45)
			var gold_v := _emissive_mat(Color(0.96, 0.82, 0.38), 0.45)
			root.add_child(_box(Vector3(0.46, 0.16, 0.34), marble, Vector3(-0.06, 0.08, 0.0)))
			root.add_child(_box(Vector3(0.28, 0.24, 0.22), marble, Vector3(0.14, 0.12, -0.10)))
			root.add_child(_box(Vector3(0.10, 0.26, 0.10), gold_v, Vector3(-0.22, 0.13, 0.16)))
		"bandit_pass":
			var rock := _flat_mat(Color(0.30, 0.24, 0.22), 0.90)
			var flag := _emissive_mat(Color(0.98, 0.24, 0.18), 1.3)
			root.add_child(_cone(0.26, 0.42, rock, Vector3(-0.14, 0.21, 0.0)))
			root.add_child(_cone(0.22, 0.36, rock, Vector3(0.18, 0.18, 0.06)))
			root.add_child(_box(Vector3(0.14, 0.10, 0.04), flag, Vector3(0.0, 0.44, 0.0)))
		"coal_seam":
			var coal := _flat_mat(Color(0.10, 0.11, 0.13), 0.35, 0.25)
			var ember := _emissive_mat(Color(0.98, 0.48, 0.14), 0.85)
			root.add_child(_box(Vector3(0.42, 0.24, 0.36), coal, Vector3(0.0, 0.12, 0.0)))
			root.add_child(_cone(0.18, 0.34, coal, Vector3(-0.18, 0.17, -0.10)))
			root.add_child(_box(Vector3(0.12, 0.12, 0.12), ember, Vector3(0.18, 0.08, 0.14)))
		"uranium_deposit":
			var slate := _flat_mat(Color(0.20, 0.24, 0.26), 0.72)
			var u_glow := _emissive_mat(Color(0.42, 1.0, 0.32), 2.1)
			root.add_child(_cone(0.20, 0.38, slate, Vector3(0.0, 0.19, 0.0)))
			for ui in range(4):
				var ua := float(ui) * 1.57
				root.add_child(_cone(0.07, 0.26, u_glow, Vector3(cos(ua) * 0.20, 0.13, sin(ua) * 0.20)))
		"toxic_smog_basin":
			var bog := _flat_mat(Color(0.22, 0.24, 0.14), 0.55)
			var fume := _emissive_mat(Color(0.84, 0.92, 0.18), 1.45)
			root.add_child(_cyl(0.44, 0.03, bog, Vector3(0.0, 0.015, 0.0)))
			for si in range(4):
				var sa := float(si) * 1.57 + 0.4
				root.add_child(_cyl(0.08, 0.30, fume, Vector3(cos(sa) * 0.22, 0.15, sin(sa) * 0.22)))
		"silicon_flats":
			var wafer := _emissive_mat(Color(0.32, 0.86, 1.0), 1.35)
			var quartz := _flat_mat(Color(0.80, 0.88, 0.94), 0.22, 0.45)
			root.add_child(_cyl(0.40, 0.04, quartz, Vector3(0.0, 0.02, 0.0)))
			for qi in range(5):
				var qa := float(qi) * (TAU / 5.0)
				root.add_child(_box(Vector3(0.08, 0.34, 0.08), wafer if (qi % 2 == 0) else quartz, Vector3(cos(qa) * 0.20, 0.17, sin(qa) * 0.20)))
		"geothermal_vent":
			var basalt := _flat_mat(Color(0.18, 0.16, 0.18), 0.88)
			var magma := _emissive_mat(Color(1.0, 0.36, 0.12), 2.1)
			root.add_child(_cone(0.34, 0.30, basalt, Vector3(0.0, 0.15, 0.0)))
			root.add_child(_cyl(0.14, 0.12, magma, Vector3(0.0, 0.28, 0.0)))
		"cyber_deadzone":
			var dark := _flat_mat(Color(0.24, 0.28, 0.38), 0.52, 0.28)
			var mid_plate := _flat_mat(Color(0.34, 0.38, 0.48), 0.48, 0.24)
			var red_ai := _emissive_mat(Color(1.0, 0.22, 0.36), 1.75)
			root.add_child(_cyl(0.40, 0.04, dark, Vector3(0.0, 0.02, 0.0)))
			root.add_child(_cyl(0.26, 0.07, mid_plate, Vector3(0.0, 0.05, 0.0)))
			root.add_child(_box(Vector3(0.18, 0.42, 0.18), mid_plate, Vector3(0.0, 0.25, 0.0)))
			root.add_child(_box(Vector3(0.24, 0.08, 0.24), red_ai, Vector3(0.0, 0.48, 0.0)))
			for ci in range(4):
				var ca := float(ci) * 1.57 + 0.4
				root.add_child(_box(Vector3(0.07, 0.16, 0.07), dark, Vector3(cos(ca) * 0.34, 0.09, sin(ca) * 0.34)))
				root.add_child(_box(Vector3(0.06, 0.06, 0.06), red_ai, Vector3(cos(ca) * 0.34, 0.19, sin(ca) * 0.34)))
	return root


static func _make_pine_tree(scale_val: float) -> Node3D:
	var t := Node3D.new()
	t.add_child(_cyl(0.045, 0.16, _flat_mat(Color(0.30, 0.19, 0.10), 0.92), Vector3(0.0, 0.08, 0.0)))
	var leaf_dark := _flat_mat(Color(0.11, 0.30, 0.13), 0.90)
	var leaf_mid := _flat_mat(Color(0.16, 0.38, 0.17), 0.88)
	t.add_child(_cone(0.16, 0.28, leaf_dark, Vector3(0.0, 0.24, 0.0)))
	t.add_child(_cone(0.12, 0.24, leaf_mid, Vector3(0.0, 0.38, 0.0)))
	t.scale = Vector3.ONE * scale_val
	return t


static func _box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	return mi


static func _cone(rad: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.01
	m.bottom_radius = rad
	m.height = h
	m.radial_segments = 6
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	return mi


static func _cyl(rad: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = rad
	m.bottom_radius = rad
	m.height = h
	m.radial_segments = 8
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	return mi


static func _flat_mat(col: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = maxf(rough, 0.30)
	m.metallic = minf(metal, 0.38)
	return m


static func _emissive_mat(col: Color, energy: float = 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3) -> void:
	st.set_normal(nrm); st.add_vertex(a)
	st.set_normal(nrm); st.add_vertex(b)
	st.set_normal(nrm); st.add_vertex(c)
	st.set_normal(nrm); st.add_vertex(a)
	st.set_normal(nrm); st.add_vertex(c)
	st.set_normal(nrm); st.add_vertex(d)
