class_name MiraAnimator
extends Node3D

var model_root: Node3D
var skeleton: Skeleton3D
var hammer_attachment: BoneAttachment3D
var hammer_node: Node3D
var hammer_emit_point: Marker3D
var hammer_crystal_mat: StandardMaterial3D

var _rest_poses: Dictionary = {}
var _bone_ids: Dictionary = {}
var _time: float = 0.0
var _walk_phase: float = 0.0
var _hammer_pose_t: float = 0.0
var _hammer_state: String = "idle"
var _celebrate_timer: float = 0.0
var _bump_timer: float = 0.0
var _crystal_glow: float = 1.2

# Current movement inputs passed from MiraController
var move_speed_ratio: float = 0.0
var is_flying: bool = false
var is_taking_off: bool = false
var is_landing: bool = false
var bank_angle: float = 0.0
var turn_rate: float = 0.0

const BASE_SCALE := 0.64

func _ready() -> void:
	_load_mira_model()

func _load_mira_model() -> void:
	var mira_scene := load("res://assets/models/mira.glb") as PackedScene
	if mira_scene:
		model_root = mira_scene.instantiate() as Node3D
		add_child(model_root)
		# Cast Mira is 2.65 units tall -> scale 0.64 = ~1.70m crisp gameplay height!
		model_root.scale = Vector3.ONE * BASE_SCALE
		skeleton = _find_skeleton(model_root)
		if skeleton:
			_cache_bones()
			_attach_hammer()
		_tune_mira_materials(model_root)
	else:
		push_error("MiraAnimator: could not load res://assets/models/mira.glb")
	if not hammer_emit_point:
		hammer_emit_point = Marker3D.new()
		hammer_emit_point.name = "HammerEmitPoint"
		hammer_emit_point.position = Vector3(-0.45, 1.05, 0.35)
		add_child(hammer_emit_point)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null

func _cache_bones() -> void:
	for i in range(skeleton.get_bone_count()):
		var bn := skeleton.get_bone_name(i)
		_bone_ids[bn] = i
		_rest_poses[bn] = skeleton.get_bone_rest(i)

func _tune_mira_materials(node: Node) -> void:
	# Preserve Cast Mira's exact vertex colors & storybook cartoon shading!
	if node is MeshInstance3D:
		for s in range(node.mesh.get_surface_count()):
			var mat: Material = node.get_active_material(s)
			if mat is StandardMaterial3D:
				mat.roughness = clampf(mat.roughness, 0.50, 0.80)
				mat.metallic = minf(mat.metallic, 0.12)
	for c in node.get_children():
		_tune_mira_materials(c)

func _attach_hammer() -> void:
	var hand_bone := "handr" if _bone_ids.has("handr") else ("hand_r" if _bone_ids.has("hand_r") else "")
	if hand_bone.is_empty():
		return
	hammer_attachment = BoneAttachment3D.new()
	hammer_attachment.name = "HammerHandAttachment"
	hammer_attachment.bone_name = hand_bone
	skeleton.add_child(hammer_attachment)

	hammer_node = Node3D.new()
	hammer_node.name = "MagicHammer"
	hammer_attachment.add_child(hammer_node)
	hammer_node.position = Vector3(-0.08, 0.0, 0.05)
	hammer_node.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	hammer_node.scale = Vector3.ONE * 3.8

	var h_scene := load("res://assets/models/hammer.glb") as PackedScene
	if h_scene:
		var h_mesh := h_scene.instantiate() as Node3D
		hammer_node.add_child(h_mesh)

	# Glowing magical crystal core on the hammer head
	var crystal := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.052
	sph.height = 0.104
	crystal.mesh = sph
	crystal.position = Vector3(0.0, 0.15, 0.0)
	hammer_crystal_mat = StandardMaterial3D.new()
	hammer_crystal_mat.albedo_color = Color(0.45, 0.92, 1.0)
	hammer_crystal_mat.emission_enabled = true
	hammer_crystal_mat.emission = Color(0.35, 0.88, 1.0)
	hammer_crystal_mat.emission_energy_multiplier = 1.6
	crystal.material_override = hammer_crystal_mat
	hammer_node.add_child(crystal)

	hammer_emit_point = Marker3D.new()
	hammer_emit_point.name = "HammerEmitPoint"
	hammer_emit_point.position = Vector3(0.0, 0.20, 0.0)
	hammer_node.add_child(hammer_emit_point)

func set_hammer_state(state: String) -> void:
	_hammer_state = state
	_hammer_pose_t = 0.0

func set_crystal_glow(intensity: float) -> void:
	_crystal_glow = intensity
	if hammer_crystal_mat:
		hammer_crystal_mat.emission_energy_multiplier = clampf(intensity, 0.8, 5.0)

func trigger_celebrate(duration: float = 1.2) -> void:
	_celebrate_timer = duration

func trigger_bump(duration: float = 0.35) -> void:
	_bump_timer = duration

func _process(delta: float) -> void:
	_time += delta
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)
	if _bump_timer > 0.0:
		_bump_timer = maxf(0.0, _bump_timer - delta)
	_hammer_pose_t += delta

	if not is_flying and move_speed_ratio > 0.08:
		_walk_phase += delta * (8.5 + move_speed_ratio * 4.5)
	else:
		_walk_phase += delta * 2.2

	if skeleton:
		_animate_skeleton(delta)

	if model_root:
		var target_pitch := 0.0
		var target_roll := 0.0
		var target_scale := Vector3.ONE * BASE_SCALE
		var target_y := 0.0
		if is_flying:
			target_pitch = 20.0 * move_speed_ratio + sin(_time * 3.0) * 3.0
			target_roll = clampf(bank_angle * 22.0, -24.0, 24.0)
		elif is_taking_off:
			target_scale = Vector3(BASE_SCALE * 1.07, BASE_SCALE * 0.90, BASE_SCALE * 1.07)
		elif is_landing:
			target_scale = Vector3(BASE_SCALE * 1.06, BASE_SCALE * 0.92, BASE_SCALE * 1.06)
		elif _bump_timer > 0.0:
			target_pitch = -12.0 * (_bump_timer / 0.35)
		elif _celebrate_timer > 0.0:
			target_y = absf(sin(_time * 10.0)) * 0.16
		elif move_speed_ratio > 0.08:
			target_y = absf(sin(_walk_phase)) * 0.05

		model_root.rotation_degrees.x = lerpf(model_root.rotation_degrees.x, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
		model_root.rotation_degrees.z = lerpf(model_root.rotation_degrees.z, target_roll, clampf(delta * 10.0, 0.0, 1.0))
		model_root.scale = model_root.scale.lerp(target_scale, clampf(delta * 12.0, 0.0, 1.0))
		model_root.position.y = lerpf(model_root.position.y, target_y, clampf(delta * 14.0, 0.0, 1.0))

func _set_bone_rot(bone_name: String, euler_deg: Vector3) -> void:
	if not _bone_ids.has(bone_name):
		return
	var idx: int = _bone_ids[bone_name]
	var rest: Transform3D = _rest_poses[bone_name]
	var q := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	skeleton.set_bone_pose_rotation(idx, rest.basis.get_rotation_quaternion() * q)

func _animate_skeleton(_delta: float) -> void:
	# Cast Mira skeleton: T-pose, facing +Z, left = +X, right = -X
	var breath := sin(_time * 2.8) * 2.5
	_set_bone_rot("spine", Vector3(breath, 0.0, 0.0))
	_set_bone_rot("chest", Vector3(breath * 0.7, 0.0, 0.0))

	# Expressive head look-around / tilt
	var head_y := sin(_time * 1.1) * 10.0 if move_speed_ratio < 0.1 else 0.0
	var head_x := -14.0 if is_flying else (sin(_time * 10.0) * 6.0 if _celebrate_timer > 0.0 else 0.0)
	_set_bone_rot("head", Vector3(head_x, head_y, 0.0))

	# Legs: superhero flying tuck (matching reference!) vs joyful walk/run vs idle
	if is_flying:
		_set_bone_rot("upperlegl", Vector3(-28.0 + sin(_time * 3.5) * 5.0, 0.0, 4.0))
		_set_bone_rot("lowerlegl", Vector3(52.0, 0.0, 0.0))
		_set_bone_rot("upperlegr", Vector3(8.0 + cos(_time * 3.5) * 4.0, 0.0, -4.0))
		_set_bone_rot("lowerlegr", Vector3(14.0, 0.0, 0.0))
	elif move_speed_ratio > 0.08:
		var swing := sin(_walk_phase) * 38.0 * move_speed_ratio
		_set_bone_rot("upperlegl", Vector3(-swing, 0.0, 2.0))
		_set_bone_rot("lowerlegl", Vector3(maxf(0.0, swing * 0.95), 0.0, 0.0))
		_set_bone_rot("upperlegr", Vector3(swing, 0.0, -2.0))
		_set_bone_rot("lowerlegr", Vector3(maxf(0.0, -swing * 0.95), 0.0, 0.0))
	else:
		_set_bone_rot("upperlegl", Vector3(0.0, 0.0, 3.0))
		_set_bone_rot("lowerlegl", Vector3.ZERO)
		_set_bone_rot("upperlegr", Vector3(0.0, 0.0, -3.0))
		_set_bone_rot("lowerlegr", Vector3.ZERO)

	# Arms: Remember in T-pose (left=+X, right=-X):
	#   Z < 0 lowers LEFT arm, Z > 0 raises LEFT arm
	#   Z > 0 lowers RIGHT arm, Z < 0 raises RIGHT arm
	if _hammer_state == "charge":
		# Raise hammer high overhead!
		_set_bone_rot("upperarmr", Vector3(-18.0, 0.0, -68.0))
		_set_bone_rot("lowerarmr", Vector3(0.0, 22.0, -14.0))
		_set_bone_rot("upperarml", Vector3(12.0, 0.0, -56.0))
		_set_bone_rot("lowerarml", Vector3(0.0, -18.0, 0.0))
	elif _hammer_state == "swing":
		# Bold superhero forward hammer strike!
		_set_bone_rot("upperarmr", Vector3(0.0, 78.0, 12.0))
		_set_bone_rot("lowerarmr", Vector3(0.0, 12.0, 0.0))
		_set_bone_rot("upperarml", Vector3(18.0, -20.0, -52.0))
		_set_bone_rot("lowerarml", Vector3(0.0, -15.0, 0.0))
	elif _celebrate_timer > 0.0:
		# Both arms raised cheering!
		var wave := sin(_time * 14.0) * 14.0
		_set_bone_rot("upperarml", Vector3(-10.0, 0.0, 58.0 + wave))
		_set_bone_rot("lowerarml", Vector3(0.0, -15.0, 10.0))
		_set_bone_rot("upperarmr", Vector3(-10.0, 0.0, -58.0 - wave))
		_set_bone_rot("lowerarmr", Vector3(0.0, 15.0, -10.0))
	elif is_flying:
		# Iconic superhero flying pose (just like the reference image: right arm raised high, left arm back/down!)
		_set_bone_rot("upperarmr", Vector3(-16.0, -12.0, -64.0))
		_set_bone_rot("lowerarmr", Vector3(0.0, 10.0, -8.0))
		_set_bone_rot("upperarml", Vector3(16.0, 10.0, -58.0))
		_set_bone_rot("lowerarml", Vector3(0.0, -14.0, 0.0))
	elif move_speed_ratio > 0.08:
		var aswing := sin(_walk_phase) * 34.0 * move_speed_ratio
		_set_bone_rot("upperarml", Vector3(0.0, aswing, -64.0))
		_set_bone_rot("lowerarml", Vector3(0.0, -24.0, 0.0))
		_set_bone_rot("upperarmr", Vector3(0.0, aswing * 0.7 - 16.0, 56.0))
		_set_bone_rot("lowerarmr", Vector3(0.0, 28.0, 0.0))
	else:
		# Natural relaxed superhero stance with hammer at ready
		_set_bone_rot("upperarml", Vector3(0.0, 6.0, -68.0 - breath))
		_set_bone_rot("lowerarml", Vector3(0.0, -16.0, 0.0))
		_set_bone_rot("upperarmr", Vector3(0.0, -22.0, 58.0 + breath))
		_set_bone_rot("lowerarmr", Vector3(0.0, 24.0, 0.0))
