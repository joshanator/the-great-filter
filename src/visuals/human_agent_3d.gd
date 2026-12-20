class_name HumanAgent3D
extends Node3D

## Charming procedural animated tiny 3D human figure for the Earth diorama.
## Visually distinguishes Normal, Specialist, radiant golden Genius, and Dependent humans!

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
	head_mat.albedo_color = Color(0.92, 0.76, 0.62)
	head_mat.roughness = 0.7

	if human_class == "genius":
		var sm := ShaderMaterial.new()
		sm.shader = GENIUS_SHADER
		body_mat = sm
		head_mat = null
	else:
		var m := StandardMaterial3D.new()
		m.roughness = 0.75
		match human_class:
			"normal": m.albedo_color = Color(0.76, 0.42, 0.24)
			"specialist": m.albedo_color = Color(0.22, 0.50, 0.84)
			"dependent": m.albedo_color = Color(0.72, 0.62, 0.36)
			_: m.albedo_color = Color(0.76, 0.42, 0.24)
		body_mat = m

	# Torso / tunic capsule
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.065 if human_class != "dependent" else 0.052
	cap.height = 0.22 if human_class != "dependent" else 0.16
	body.mesh = cap
	body.material_override = body_mat
	body.position = Vector3(0.0, cap.height * 0.5, 0.0)
	_body_pivot.add_child(body)

	# Head sphere
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.055 if human_class != "dependent" else 0.046
	sph.height = sph.radius * 2.0
	head.mesh = sph
	head.material_override = body_mat if head_mat == null else head_mat
	head.position = Vector3(0.0, cap.height + sph.radius * 0.75, 0.0)
	_body_pivot.add_child(head)

	# Specialist scholar cap!
	if human_class == "specialist":
		var hat := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.075
		hm.bottom_radius = 0.065
		hm.height = 0.03
		hat.mesh = hm
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.95, 0.80, 0.32)
		hat.material_override = hmat
		hat.position = Vector3(0.0, cap.height + 0.095, 0.0)
		_body_pivot.add_child(hat)

	# Named Genius radiant golden glow light!
	if human_class == "genius":
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.88, 0.42)
		light.light_energy = 1.4
		light.omni_range = 1.8
		light.position = Vector3(0.0, 0.24, 0.0)
		_body_pivot.add_child(light)


func move_to(dest: Vector3, working: bool) -> void:
	target_pos = dest
	is_working = working


func _process(delta: float) -> void:
	_phase += delta
	var dist := position.distance_to(target_pos)
	if dist > 0.04:
		var dir := (target_pos - position).normalized()
		position = position.move_toward(target_pos, delta * 2.4)
		# Bouncy hop-walk animation
		_body_pivot.position.y = abs(sin(_phase * 11.0)) * 0.085
		_body_pivot.rotation.z = sin(_phase * 11.0) * 0.14
		if dir.length_squared() > 0.001:
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 8.0)
	else:
		if is_working:
			# Expressive rhythmic working bounce/swing
			_body_pivot.position.y = abs(sin(_phase * 5.2)) * 0.04
			_body_pivot.rotation.x = sin(_phase * 5.2) * 0.18
			_body_pivot.rotation.z = 0.0
		elif human_class == "genius":
			# Subtle ethereal float for glowing Named Geniuses
			_body_pivot.position.y = 0.06 + sin(_phase * 2.6) * 0.04
			_body_pivot.rotation.x = 0.0
			_body_pivot.rotation.z = 0.0
		else:
			_body_pivot.position.y = abs(sin(_phase * 2.1)) * 0.015
			_body_pivot.rotation.x = 0.0
			_body_pivot.rotation.z = 0.0
