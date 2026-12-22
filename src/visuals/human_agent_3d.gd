class_name HumanAgent3D
extends Node3D

## Charming procedural animated tiny 3D human figure for the Earth diorama.
## High-contrast silhouettes for Normal, Specialist, radiant golden Genius, and Dependent humans!

const GENIUS_SHADER := preload("res://src/visuals/shaders/genius_aura.gdshader")

var human_class: String = "normal"
var target_pos: Vector3 = Vector3.ZERO
var is_working: bool = false
var _phase: float = 0.0
var _body_pivot: Node3D


func setup(p_class: String, start_pos: Vector3, phase_offset: float = 0.0) -> void:
	human_class = p_class
	position = start_pos
	target_pos = start_pos
	_phase = phase_offset

	_body_pivot = Node3D.new()
	add_child(_body_pivot)

	var body_mat: Material
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.82, 0.62, 0.46)
	head_mat.roughness = 0.75

	if human_class == "genius":
		var sm := ShaderMaterial.new()
		sm.shader = GENIUS_SHADER
		body_mat = sm
		head_mat = null
	else:
		var m := StandardMaterial3D.new()
		m.roughness = 0.80
		match human_class:
			"normal": m.albedo_color = Color(0.72, 0.30, 0.16)
			"specialist": m.albedo_color = Color(0.16, 0.42, 0.78)
			"dependent": m.albedo_color = Color(0.62, 0.50, 0.24)
			_: m.albedo_color = Color(0.72, 0.30, 0.16)
		body_mat = m

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.085 if human_class != "dependent" else 0.068
	cap.height = 0.28 if human_class != "dependent" else 0.21
	body.mesh = cap
	body.material_override = body_mat
	body.position = Vector3(0.0, cap.height * 0.5, 0.0)
	_body_pivot.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.072 if human_class != "dependent" else 0.058
	sph.height = sph.radius * 2.0
	head.mesh = sph
	head.material_override = body_mat if head_mat == null else head_mat
	head.position = Vector3(0.0, cap.height + sph.radius * 0.75, 0.0)
	_body_pivot.add_child(head)

	if human_class == "specialist":
		var hat := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.095
		hm.bottom_radius = 0.082
		hm.height = 0.04
		hat.mesh = hm
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.95, 0.78, 0.24)
		hat.material_override = hmat
		hat.position = Vector3(0.0, cap.height + 0.125, 0.0)
		_body_pivot.add_child(hat)

	if human_class == "genius":
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.36)
		light.light_energy = 1.1
		light.omni_range = 1.9
		light.position = Vector3(0.0, 0.28, 0.0)
		_body_pivot.add_child(light)


var on_globe: bool = false

func move_to(dest: Vector3, working: bool, surf_basis: Basis = Basis.IDENTITY, globe_mode: bool = false) -> void:
	target_pos = dest
	is_working = working
	on_globe = globe_mode
	if on_globe:
		position = dest
		basis = surf_basis


func _process(delta: float) -> void:
	_phase += delta
	var dist := position.distance_to(target_pos)
	if not on_globe and dist > 0.04:
		var dir := (target_pos - position).normalized()
		position = position.move_toward(target_pos, delta * 2.6)
		_body_pivot.position.y = abs(sin(_phase * 11.0)) * 0.095
		_body_pivot.rotation.z = sin(_phase * 11.0) * 0.14
		if dir.length_squared() > 0.001:
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 8.0)
	else:
		if is_working:
			_body_pivot.position.y = abs(sin(_phase * 5.2)) * 0.045
			_body_pivot.rotation.x = sin(_phase * 5.2) * 0.20
			_body_pivot.rotation.z = 0.0
		elif human_class == "genius":
			_body_pivot.position.y = 0.07 + sin(_phase * 2.6) * 0.04
			_body_pivot.rotation.x = 0.0
			_body_pivot.rotation.z = 0.0
		else:
			_body_pivot.position.y = abs(sin(_phase * 2.1)) * 0.018
			_body_pivot.rotation.x = 0.0
			_body_pivot.rotation.z = 0.0
