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
var idle_clock := 0.0
var _time: float = 0.0
var _blink_timer: float = 2.4
var _blink_amount: float = 0.0
var _walk_phase: float = 0.0
var _hammer_pose_t: float = 0.0 # 0=idle, 1=raised/charge, 2=swing
var _hammer_state: String = "idle"
var _celebrate_timer: float = 0.0
var _bump_timer: float = 0.0
var _crystal_glow: float = 0.5

# Current movement inputs passed from MiraController
var move_speed_ratio: float = 0.0
var is_flying: bool = false
var is_taking_off: bool = false
var is_landing: bool = false
var bank_angle: float = 0.0
var turn_rate: float = 0.0

func _ready() -> void:
	_load_mira_model()

func _load_mira_model() -> void:
	var mira_scene := load("res://assets/models/mira.glb") as PackedScene
	if mira_scene:
		model_root = mira_scene.instantiate() as Node3D
		add_child(model_root)
		# Scale Mira nicely to ~1.35m tall in gameplay world so she reads clearly from top-down camera
		model_root.scale = Vector3.ONE * 1.65
		# Rotate so Mira faces +Z (matching Godot CharacterBody3D forward)
		model_root.rotation_degrees.y = 0.0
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
		hammer_emit_point.position = Vector3(0.45, 0.95, 0.35)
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
	if node is MeshInstance3D:
		# Ensure hair/suit/skin look warm and crisp under Compatibility renderer
		for s in range(node.mesh.get_surface_count()):
			var mat: Material = node.get_active_material(s)
			if mat is StandardMaterial3D:
				var nm: String = mat.resource_name.to_lower()
				if nm.contains("hair") and not nm.contains("tie"):
					mat.albedo_color = Color(0.24, 0.14, 0.09)
					mat.roughness = 0.58
				elif nm.contains("skin"):
					mat.albedo_color = Color(0.96, 0.78, 0.66)
					mat.roughness = 0.62
				elif nm.contains("suit"):
					mat.albedo_color = Color(0.88, 0.16, 0.18)
					mat.roughness = 0.48
				elif nm.contains("cape"):
					mat.albedo_color = Color(0.42, 0.18, 0.66)
					mat.roughness = 0.55
				elif nm.contains("gold") or nm.contains("bolt"):
					mat.albedo_color = Color(0.98, 0.78, 0.22)
					mat.roughness = 0.32
					mat.metallic = 0.35
	for c in node.get_children():
		_tune_mira_materials(c)

func _attach_hammer() -> void:
	if not _bone_ids.has("hand_r"):
		return
	hammer_attachment = BoneAttachment3D.new()
	hammer_attachment.name = "HammerHandAttachment"
	hammer_attachment.bone_name = "hand_r"
	skeleton.add_child(hammer_attachment)

	hammer_node = Node3D.new()
	hammer_node.name = "MagicHammer"
	hammer_attachment.add_child(hammer_node)
	hammer_node.position = Vector3(0.0, 0.06, 0.02)
	hammer_node.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	hammer_node.scale = Vector3.ONE * 1.85

	var h_scene := load("res://assets/models/hammer.glb") as PackedScene
	if h_scene:
		var h_mesh := h_scene.instantiate() as Node3D
		hammer_node.add_child(h_mesh)

	# Glowing magical crystal core on the hammer head
	var crystal := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.048
	sph.height = 0.096
	crystal.mesh = sph
	crystal.position = Vector3(0.0, 0.14, 0.0)
	hammer_crystal_mat = StandardMaterial3D.new()
	hammer_crystal_mat.albedo_color = Color(0.45, 0.90, 1.0)
	hammer_crystal_mat.emission_enabled = true
	hammer_crystal_mat.emission = Color(0.35, 0.86, 1.0)
	hammer_crystal_mat.emission_energy_multiplier = 1.4
	crystal.material_override = hammer_crystal_mat
	hammer_node.add_child(crystal)

	hammer_emit_point = Marker3D.new()
	hammer_emit_point.name = "HammerEmitPoint"
	hammer_emit_point.position = Vector3(0.0, 0.18, 0.0)
	hammer_node.add_child(hammer_emit_point)

func set_hammer_state(state: String) -> void:
	_hammer_state = state
	_hammer_pose_t = 0.0

func set_crystal_glow(intensity: float) -> void:
	_crystal_glow = intensity
	if hammer_crystal_mat:
		hammer_crystal_mat.emission_energy_multiplier = clampf(intensity, 0.6, 5.0)

func trigger_celebrate(duration: float = 1.2) -> void:
	_celebrate_timer = duration

func trigger_bump(duration: float = 0.35) -> void:
	_bump_timer = duration

func _process(delta: float) -> void:
	_time += delta
	if not GameState.reduced_motion and move_speed_ratio < 0.05 and not is_flying and _hammer_state == "idle":
		idle_clock += delta
		if idle_clock > 6.0:
			trigger_celebrate(1.3)
			idle_clock = 0.0
		if _celebrate_timer > 0:
			get_parent().rotation.y = lerp_angle(get_parent().rotation.y, 0, delta*5)
	else:
		idle_clock = 0
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)
	if _bump_timer > 0.0:
		_bump_timer = maxf(0.0, _bump_timer - delta)
	_hammer_pose_t += delta

	# Blinking
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.6, 5.2)
	_blink_amount = 1.0 if _blink_timer < 0.13 else 0.0

	if not is_flying and move_speed_ratio > 0.08:
		_walk_phase += delta * (7.5 + move_speed_ratio * 4.5)
	else:
		_walk_phase += delta * 2.0

	if skeleton:
		_animate_skeleton(delta)

	# Whole-body tilt for flight banking & gentle landing/takeoff squash
	if model_root:
		var target_pitch := 0.0
		var target_roll := 0.0
		var target_scale := Vector3.ONE * 1.65
		if is_flying:
			target_pitch = (12.0 if GameState.reduced_motion else 29.0) * move_speed_ratio + sin(_time * 3.0) * 3.0
			target_roll = 0.0 if GameState.reduced_motion else clampf(bank_angle * 22.0, -24.0, 24.0)
		elif is_taking_off:
			target_scale = Vector3(1.76, 1.48, 1.76)
		elif is_landing:
			target_scale = Vector3(1.74, 1.50, 1.74)
		elif _bump_timer > 0.0:
			target_pitch = -12.0 * (_bump_timer / 0.35)
		elif _celebrate_timer > 0.0:
			target_scale = Vector3.ONE * (1.65 + sin(_time * 16.0) * 0.06)

		model_root.rotation_degrees.x = lerpf(model_root.rotation_degrees.x, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
		model_root.rotation_degrees.z = lerpf(model_root.rotation_degrees.z, target_roll, clampf(delta * 10.0, 0.0, 1.0))
		model_root.scale = model_root.scale.lerp(target_scale, clampf(delta * 12.0, 0.0, 1.0))

func _set_bone_rot(bone_name: String, euler_deg: Vector3) -> void:
	if not _bone_ids.has(bone_name):
		return
	var idx: int = _bone_ids[bone_name]
	var rest: Transform3D = _rest_poses[bone_name]
	var q := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	skeleton.set_bone_pose_rotation(idx, rest.basis.get_rotation_quaternion() * q)

func _animate_skeleton(_delta: float) -> void:
	var breath := sin(_time * 2.6) * 2.5
	_set_bone_rot("spine_01", Vector3(breath, 0, 0))
	_set_bone_rot("spine_02", Vector3(breath * 0.8, 0, 0))

	# Head look-around & celebration nod
	var head_y := sin(_time * 0.9) * 8.0 if move_speed_ratio < 0.1 else 0.0
	var head_x := -10.0 if is_flying else (sin(_time * 12.0) * 8.0 if _celebrate_timer > 0.0 else 0.0)
	_set_bone_rot("head", Vector3(head_x, head_y, 0.0))

	# Eyelid blink
	_set_bone_rot("ctrl_lid_upper_l", Vector3(_blink_amount * 28.0, 0, 0))
	_set_bone_rot("ctrl_lid_upper_r", Vector3(_blink_amount * 28.0, 0, 0))

	# Legs: walking vs flying superhero tuck vs idle
	if is_taking_off:
		_set_bone_rot("thigh_l", Vector3(-32,0,0))
		_set_bone_rot("thigh_r", Vector3(-32,0,0))
		_set_bone_rot("calf_l", Vector3(48,0,0))
		_set_bone_rot("calf_r", Vector3(48,0,0))
	elif is_flying:
		_set_bone_rot("thigh_l", Vector3(-18.0 + sin(_time * 4.0) * 6.0, 0, 0))
		_set_bone_rot("calf_l", Vector3(26.0, 0, 0))
		_set_bone_rot("thigh_r", Vector3(-28.0 + cos(_time * 4.0) * 6.0, 0, 0))
		_set_bone_rot("calf_r", Vector3(36.0, 0, 0))
	elif move_speed_ratio > 0.08:
		var swing := sin(_walk_phase) * 34.0 * move_speed_ratio
		_set_bone_rot("thigh_l", Vector3(swing, 0, 0))
		_set_bone_rot("calf_l", Vector3(maxf(0.0, -swing * 0.85), 0, 0))
		_set_bone_rot("thigh_r", Vector3(-swing, 0, 0))
		_set_bone_rot("calf_r", Vector3(maxf(0.0, swing * 0.85), 0, 0))
	else:
		_set_bone_rot("thigh_l", Vector3.ZERO)
		_set_bone_rot("calf_l", Vector3.ZERO)
		_set_bone_rot("thigh_r", Vector3.ZERO)
		_set_bone_rot("calf_r", Vector3.ZERO)

	# Arms: hammer charge/swing > celebrate > flight > walk > idle
	if _hammer_state == "charge":
		_set_bone_rot("upperarm_r", Vector3(-135.0, 0.0, -18.0))
		_set_bone_rot("lowerarm_r", Vector3(-25.0, 0.0, 0.0))
		_set_bone_rot("upperarm_l", Vector3(-20.0, 0.0, 22.0))
	elif _hammer_state == "swing":
		_set_bone_rot("upperarm_r", Vector3(-42.0, 12.0, -10.0))
		_set_bone_rot("lowerarm_r", Vector3(-10.0, 0.0, 0.0))
		_set_bone_rot("upperarm_l", Vector3(25.0, 0.0, 18.0))
	elif _celebrate_timer > 0.0:
		var wave := sin(_time * 14.0) * 16.0
		_set_bone_rot("upperarm_l", Vector3(-135.0, 0, 20.0 + wave))
		_set_bone_rot("upperarm_r", Vector3(-135.0, 0, -20.0 - wave))
		_set_bone_rot("lowerarm_l", Vector3(-15.0, 0, 0))
		_set_bone_rot("lowerarm_r", Vector3(-15.0, 0, 0))
	elif is_flying:
		# Classic superhero flying pose (hammer arm forward!)
		_set_bone_rot("upperarm_r", Vector3(-115.0, 0, -12.0))
		_set_bone_rot("lowerarm_r", Vector3(-12.0, 0, 0))
		_set_bone_rot("upperarm_l", Vector3(32.0, 0, 26.0))
		_set_bone_rot("lowerarm_l", Vector3(-14.0, 0, 0))
	elif move_speed_ratio > 0.08:
		var aswing := sin(_walk_phase) * 26.0 * move_speed_ratio
		_set_bone_rot("upperarm_l", Vector3(-aswing, 0, 8.0))
		_set_bone_rot("lowerarm_l", Vector3(-18.0, 0, 0))
		_set_bone_rot("upperarm_r", Vector3(aswing * 0.65 - 14.0, 0, -8.0))
		_set_bone_rot("lowerarm_r", Vector3(-24.0, 0, 0))
	else:
		_set_bone_rot("upperarm_l", Vector3(0, 0, 10.0 + breath))
		_set_bone_rot("lowerarm_l", Vector3(-10.0, 0, 0))
		_set_bone_rot("upperarm_r", Vector3(-12.0, 0, -10.0 - breath))
		_set_bone_rot("lowerarm_r", Vector3(-22.0, 0, 0))

	# Secondary motion: flowing cape & bouncy pigtails!
	var cape_lift := 58.0 if is_flying else (18.0 * move_speed_ratio + 4.0)
	var cape_wave := sin(_time * (11.0 if is_flying else 4.5)) * (12.0 if is_flying else 5.0)
	for suffix in ["l", "c", "r"]:
		_set_bone_rot("cape_01_" + suffix, Vector3(cape_lift, 0, 0))
		_set_bone_rot("cape_02_" + suffix, Vector3(cape_lift * 0.45 + cape_wave, 0, 0))
		_set_bone_rot("cape_03_" + suffix, Vector3(cape_wave * 1.2, 0, 0))

	var hair_bounce := sin(_walk_phase * 2.0) * 10.0 * move_speed_ratio + (16.0 if is_flying else 3.0)
	_set_bone_rot("pigtail_01_l", Vector3(hair_bounce, 0, 8.0))
	_set_bone_rot("pigtail_02_l", Vector3(hair_bounce * 0.8, 0, 6.0))
	_set_bone_rot("pigtail_01_r", Vector3(hair_bounce, 0, -8.0))
	_set_bone_rot("pigtail_02_r", Vector3(hair_bounce * 0.8, 0, -6.0))
