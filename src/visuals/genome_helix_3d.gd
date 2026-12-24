class_name GenomeHelix3D
extends Node3D

## Interactive glowing 3D Human Genome Double Helix meta-progression centerpiece.
## Supports smooth mouse-drag rotation, vertical chromosome scroll, 3D base-pair clicking,
## and golden bioluminescent sequencing waves when unlocking DNA upgrades!

signal node_selected(node_id: String)

const DNA_GLASS_SHADER := preload("res://src/visuals/shaders/dna_glass.gdshader")

var genome: GenomeTree
var data: DataLoader

var camera: Camera3D
var world_env: WorldEnvironment
var helix_tilt: Node3D
var helix_pivot: Node3D
var stardust_root: Node3D

var node_visuals: Dictionary = {}   # node_id -> {sphere: MeshInstance3D, rung: MeshInstance3D, mat: ShaderMaterial, base_col: Color}
var selected_node_id: String = ""
var hovered_node_id: String = ""

var spin_angle: float = 0.0
var auto_spin_speed: float = 0.24
var scroll_y: float = 0.0
var target_scroll_y: float = 0.0
var _scroll_limit: float = 5.5
var _dragging: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _wave_timer: float = 0.0


func _ready() -> void:
	_setup_cosmic_environment()
	helix_tilt = Node3D.new()
	helix_tilt.rotation_degrees = Vector3(0.0, 0.0, -24.0) # Iconic diagonal floating helix!
	add_child(helix_tilt)

	helix_pivot = Node3D.new()
	helix_tilt.add_child(helix_pivot)

	stardust_root = Node3D.new()
	add_child(stardust_root)
	_build_stardust()


func bind_genome(genome_tree: GenomeTree, loader: DataLoader) -> void:
	genome = genome_tree
	data = loader
	_build_helix()
	refresh_node_states()


func trigger_sequence_wave() -> void:
	_wave_timer = 1.2


func select_node(node_id: String) -> void:
	selected_node_id = node_id
	if node_visuals.has(node_id):
		var ny := float(node_visuals[node_id].get("y", 0.0))
		target_scroll_y = clampf(-ny, -_scroll_limit, _scroll_limit)
	refresh_node_states()


func focus_strand(strand_id: String) -> void:
	if data == null:
		return
	for n in data.genome_nodes:
		if String(n["strand"]) == strand_id:
			select_node(String(n["id"]))
			node_selected.emit(selected_node_id)
			return


func refresh_node_states() -> void:
	if genome == null or data == null:
		return
	for nid in node_visuals:
		var vis: Dictionary = node_visuals[nid]
		var mat: ShaderMaterial = vis["mat"]
		var base_col: Color = vis["base_col"]
		var rank := genome.get_rank(nid)
		var active := genome.is_active(nid)
		var can_buy := genome.can_purchase(nid)
		var unlocked := genome.is_unlocked(nid)

		var col := base_col
		var energy := 0.32
		var pulse := 0.0

		if rank > 0 and active:
			# Sequenced: luminous golden-tinted strand crystal without pure-white blowout!
			col = base_col.lerp(Color(1.0, 0.90, 0.54), 0.42)
			col.a = 0.92
			energy = 1.28
		elif rank > 0 and not active:
			col = base_col * 0.45
			col.a = 0.45
			energy = 0.36
		elif can_buy:
			col = base_col
			col.a = 0.88
			energy = 1.12
			pulse = 3.8
		elif unlocked:
			col = base_col * 0.72
			col.a = 0.62
			energy = 0.65
		else:
			# Locked upper crystal glass
			col = Color(0.28, 0.36, 0.48, 0.34)
			energy = 0.24

		if nid == selected_node_id:
			energy += 0.48
			col = col.lerp(Color(1.0, 0.98, 0.92), 0.12)
		elif nid == hovered_node_id:
			energy += 0.28

		mat.set_shader_parameter("base_color", col)
		mat.set_shader_parameter("glow_energy", energy)
		mat.set_shader_parameter("pulse_speed", pulse)


func _build_helix() -> void:
	if helix_pivot == null:
		return
	for ch in helix_pivot.get_children():
		ch.queue_free()
	node_visuals.clear()

	var strand_colors := {}
	for s in data.genome_strands:
		strand_colors[String(s["id"])] = Color.from_string(String(s["color"]), Color.CYAN)

	var total_nodes := data.genome_nodes.size()
	var spacing := 0.66 if total_nodes > 20 else 0.72
	var radius := 1.45
	var twist_per_step := 0.56
	var start_y := -float(total_nodes) * spacing * 0.45
	_scroll_limit = maxf(5.5, float(total_nodes) * spacing * 0.44)

	# Build smooth glowing twin sugar-phosphate backbone beads via GPU-instanced MultiMeshInstance3D (2 draw calls instead of 242!)
	var steps := total_nodes * 4 + 9
	var backbone_mat_a := _make_glass_mat(Color(0.32, 0.72, 0.98, 0.46), 0.85)
	var backbone_mat_b := _make_glass_mat(Color(0.86, 0.68, 0.34, 0.46), 0.85)
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.11
	bead_mesh.height = 0.22
	bead_mesh.radial_segments = 12
	bead_mesh.rings = 8
	var mm_a := MultiMesh.new()
	mm_a.transform_format = MultiMesh.TRANSFORM_3D
	mm_a.mesh = bead_mesh
	mm_a.instance_count = steps
	var mm_b := MultiMesh.new()
	mm_b.transform_format = MultiMesh.TRANSFORM_3D
	mm_b.mesh = bead_mesh
	mm_b.instance_count = steps
	for i in range(steps):
		var t := float(i) / 4.0 - 1.0
		var y := start_y + t * spacing
		var ang := t * twist_per_step
		var pos_a := Vector3(cos(ang) * radius, y, sin(ang) * radius)
		var pos_b := Vector3(cos(ang + PI) * radius, y, sin(ang + PI) * radius)
		mm_a.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos_a))
		mm_b.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos_b))
	var mmi_a := MultiMeshInstance3D.new()
	mmi_a.multimesh = mm_a
	mmi_a.material_override = backbone_mat_a
	helix_pivot.add_child(mmi_a)
	var mmi_b := MultiMeshInstance3D.new()
	mmi_b.multimesh = mm_b
	mmi_b.material_override = backbone_mat_b
	helix_pivot.add_child(mmi_b)

	# Place each Genome Node as an interactive glowing base-pair rung!
	for idx in range(total_nodes):
		var node: Dictionary = data.genome_nodes[idx]
		var nid := String(node["id"])
		var strand := String(node["strand"])
		var base_col: Color = strand_colors.get(strand, Color.CYAN)

		var t := float(idx)
		var y := start_y + t * spacing
		var ang := t * twist_per_step
		var pos_a := Vector3(cos(ang) * radius, y, sin(ang) * radius)
		var pos_b := Vector3(cos(ang + PI) * radius, y, sin(ang + PI) * radius)

		var mat := _make_glass_mat(base_col, 1.1)

		var rung_root := Node3D.new()
		rung_root.position = (pos_a + pos_b) * 0.5
		var x_axis := (pos_a - pos_b).normalized()
		var z_axis := x_axis.cross(Vector3.UP).normalized()
		rung_root.basis = Basis(x_axis, Vector3.UP, z_axis)
		helix_pivot.add_child(rung_root)

		# Horizontal nucleotide base-pair bridge cylinder spanning cleanly between both outer backbone spheres
		var rung := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.075 if strand == "keystone" else 0.055
		cyl.bottom_radius = cyl.top_radius
		cyl.height = pos_a.distance_to(pos_b) - 0.08
		rung.mesh = cyl
		rung.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		rung.material_override = mat
		rung_root.add_child(rung)

		# Prominent clickable nucleotide orb on the outer strand (or center for Gold Hydrogen Bridges!)
		var orb_pos := Vector3.ZERO if strand == "keystone" else Vector3(radius * 0.65, 0.0, 0.0)
		var orb_rad := 0.28 if strand == "keystone" else 0.21
		var orb := _make_sphere(orb_rad, mat, orb_pos)
		rung_root.add_child(orb)

		# Complementary nucleotide cap on opposite side
		var cap := _make_sphere(0.14, mat, Vector3(-radius * 0.65, 0.0, 0.0))
		rung_root.add_child(cap)

		# Clickable collider for raycasting
		var body := StaticBody3D.new()
		body.set_meta("genome_node_id", nid)
		var cs := CollisionShape3D.new()
		var shp := SphereShape3D.new()
		shp.radius = 0.42
		cs.shape = shp
		cs.position = orb_pos
		body.add_child(cs)
		rung_root.add_child(body)

		node_visuals[nid] = {
			"orb": orb,
			"rung": rung,
			"mat": mat,
			"base_col": base_col,
			"y": y,
		}

	if selected_node_id.is_empty() and not data.genome_nodes.is_empty():
		selected_node_id = String(data.genome_nodes[0]["id"])


func _build_stardust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42069
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(0.75, 0.90, 1.0)
	star_mat.emission_enabled = true
	star_mat.emission = Color(0.55, 0.82, 1.0)
	star_mat.emission_energy_multiplier = 1.6
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 1.0
	star_mesh.height = 2.0
	star_mesh.radial_segments = 8
	star_mesh.rings = 6
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = star_mesh
	mm.instance_count = 75
	for i in range(75):
		var rad := rng.randf_range(0.025, 0.065)
		var pos := Vector3(
			rng.randf_range(-11.0, 11.0),
			rng.randf_range(-8.0, 8.0),
			rng.randf_range(-10.0, -2.5)
		)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rad), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = star_mat
	stardust_root.add_child(mmi)


var _wave_active: bool = false


func _process(delta: float) -> void:
	if not visible:
		return
	if not _dragging:
		spin_angle += delta * auto_spin_speed
	scroll_y = lerpf(scroll_y, target_scroll_y, delta * 6.0)
	helix_pivot.rotation.y = spin_angle
	helix_pivot.position.y = scroll_y
	stardust_root.rotation.y += delta * 0.02

	if _wave_timer > 0.0:
		_wave_active = true
		_wave_timer = max(0.0, _wave_timer - delta)
		var wave_y := lerpf(-_scroll_limit - 1.0, _scroll_limit + 1.0, 1.0 - (_wave_timer / 1.2))
		for nid in node_visuals:
			var ny := float(node_visuals[nid]["y"])
			var boost := clampf(1.0 - abs(ny - wave_y) * 0.55, 0.0, 1.0) * 2.8
			node_visuals[nid]["mat"].set_shader_parameter("wave_boost", boost)
	elif _wave_active:
		_wave_active = false
		for nid in node_visuals:
			node_visuals[nid]["mat"].set_shader_parameter("wave_boost", 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or camera == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_scroll_y = clampf(target_scroll_y - 0.85, -_scroll_limit, _scroll_limit)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_scroll_y = clampf(target_scroll_y + 0.85, -_scroll_limit, _scroll_limit)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var picked := _raycast_node(mb.position)
			if not picked.is_empty():
				selected_node_id = picked
				refresh_node_states()
				node_selected.emit(picked)
			else:
				_dragging = true
				_last_mouse = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_dragging = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			var d := mm.position - _last_mouse
			_last_mouse = mm.position
			spin_angle += d.x * 0.01
			target_scroll_y = clampf(target_scroll_y - d.y * 0.014, -_scroll_limit, _scroll_limit)
		else:
			var picked := _raycast_node(mm.position)
			if picked != hovered_node_id:
				hovered_node_id = picked
				refresh_node_states()


func _raycast_node(screen_pos: Vector2) -> String:
	var space := get_world_3d().direct_space_state
	if space == null:
		return ""
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 60.0
	var res := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	if res.is_empty():
		return ""
	var col: Object = res.get("collider")
	if col != null and col.has_meta("genome_node_id"):
		return String(col.get_meta("genome_node_id"))
	return ""


var rim_light: DirectionalLight3D


func set_active(active: bool) -> void:
	visible = active
	if rim_light != null:
		rim_light.visible = active
	if camera != null and active:
		camera.current = true


func _setup_cosmic_environment() -> void:
	rim_light = DirectionalLight3D.new()
	rim_light.light_color = Color(0.55, 0.82, 1.0)
	rim_light.light_energy = 0.95
	rim_light.visible = false
	rim_light.rotation_degrees = Vector3(-25.0, 35.0, 0.0)
	add_child(rim_light)

	camera = Camera3D.new()
	camera.fov = 45.0
	camera.position = Vector3(0.0, 0.0, 9.6)
	add_child(camera)


func _make_glass_mat(col: Color, energy: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = DNA_GLASS_SHADER
	m.set_shader_parameter("base_color", col)
	m.set_shader_parameter("glow_energy", energy)
	return m


func _make_sphere(rad: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = rad
	s.height = rad * 2.0
	s.radial_segments = 16
	s.rings = 10
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	return mi
