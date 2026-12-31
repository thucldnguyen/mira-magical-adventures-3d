class_name MiraAnimator
extends Node3D

var model_root: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var hammer_attachment: BoneAttachment3D
var hammer_node: Node3D
var hammer_emit_point: Marker3D
var hammer_crystal_mat: StandardMaterial3D
var carry_anchor: Marker3D
var cape_attachment: BoneAttachment3D
var cape_mat: ShaderMaterial
var _cape_flow_cur: float = 0.15

var _bone_ids: Dictionary = {}
var _time: float = 0.0
var _hammer_state: String = "idle"
var _celebrate_timer: float = 0.0
var _bump_timer: float = 0.0
var _ouch_timer: float = 0.0
var _mira_mats: Array[Dictionary] = []
var _current_anim: String = ""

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
	var mira_scene := GameState.shared_asset("res://assets/models/mira.glb") as PackedScene
	if mira_scene:
		model_root = mira_scene.instantiate() as Node3D
		add_child(model_root)
		model_root.scale = Vector3.ONE * BASE_SCALE
		skeleton = _find_node_by_type(model_root, Skeleton3D) as Skeleton3D
		anim_player = _find_node_by_type(model_root, AnimationPlayer) as AnimationPlayer
		if anim_player:
			_configure_animations()
		if skeleton:
			for i in range(skeleton.get_bone_count()):
				_bone_ids[skeleton.get_bone_name(i)] = i
			_attach_hammer()
			_attach_flowing_cape()
		_tune_mira_materials(model_root)
	else:
		push_error("MiraAnimator: could not load res://assets/models/mira.glb")
	if not hammer_emit_point:
		hammer_emit_point = Marker3D.new()
		hammer_emit_point.name = "HammerEmitPoint"
		hammer_emit_point.position = Vector3(-0.45, 1.05, 0.35)
		add_child(hammer_emit_point)
	carry_anchor = Marker3D.new()
	carry_anchor.name = "CarryAnchor"
	# Clearly visible in front of Mira's hands/chest and well below her face!
	carry_anchor.position = Vector3(0.0, 0.62, 0.64)
	add_child(carry_anchor)

func set_hammer_visible(is_vis: bool) -> void:
	if is_instance_valid(hammer_node):
		hammer_node.visible = is_vis

func get_carry_anchor() -> Marker3D:
	return carry_anchor

func _find_node_by_type(node: Node, t: Variant) -> Node:
	if is_instance_of(node, t):
		return node
	for c in node.get_children():
		var found := _find_node_by_type(c, t)
		if found:
			return found
	return null

func _configure_animations() -> void:
	# Mark looping KayKit/Quaternius clips cleanly!
	var loops := ["Idle_A", "Idle_LookAround_Loop", "Walking_A", "Running_A", "Jump_Idle", "Cheer", "Waving"]
	for nm in anim_player.get_animation_list():
		var anim := anim_player.get_animation(nm)
		if anim and loops.has(nm):
			anim.loop_mode = Animation.LOOP_LINEAR
	_play_anim("Idle_A", 0.0)

func _play_anim(anim_name: String, blend: float = 0.16, speed: float = 1.0) -> void:
	if not anim_player or not anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	anim_player.speed_scale = speed
	anim_player.play(anim_name, blend)

func _tune_mira_materials(node: Node) -> void:
	if node is MeshInstance3D:
		for s in range(node.mesh.get_surface_count()):
			var mat: Material = node.get_active_material(s)
			if mat is StandardMaterial3D:
				# Never carry an interrupted bump flash into the next game.
				if mat != hammer_crystal_mat:
					mat = mat.duplicate()
					node.set_surface_override_material(s, mat)
				mat.roughness = clampf(mat.roughness, 0.50, 0.80)
				mat.metallic = minf(mat.metallic, 0.12)
				# Pre-enable emission at energy 0.0 so trigger_ouch() only tweaks uniforms (zero shader recompile!)
				if not mat.emission_enabled:
					mat.emission_enabled = true
					mat.emission = Color(1.0, 0.15, 0.12)
					mat.emission_energy_multiplier = 0.0
				_mira_mats.append({
					"mat": mat,
					"orig_col": mat.albedo_color,
					"orig_em_col": mat.emission,
					"orig_em_energy": mat.emission_energy_multiplier,
				})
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
	hammer_node.position = Vector3(-0.08, 0.02, 0.06)
	hammer_node.rotation_degrees = Vector3(10.0, 0.0, 90.0)
	hammer_node.scale = Vector3.ONE * 0.85

	var h_scene := GameState.shared_asset("res://assets/models/hammer.glb") as PackedScene
	if h_scene:
		var h_mesh := h_scene.instantiate() as Node3D
		hammer_node.add_child(h_mesh)

	# Glowing magical crystal aura at the hammer head
	var crystal := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.28
	crystal.mesh = sph
	crystal.position = Vector3(0.0, 0.65, 0.0)
	hammer_crystal_mat = StandardMaterial3D.new()
	hammer_crystal_mat.albedo_color = Color(0.45, 0.92, 1.0, 0.85)
	hammer_crystal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hammer_crystal_mat.emission_enabled = true
	hammer_crystal_mat.emission = Color(0.35, 0.88, 1.0)
	hammer_crystal_mat.emission_energy_multiplier = 1.6
	crystal.material_override = hammer_crystal_mat
	hammer_node.add_child(crystal)

	hammer_emit_point = Marker3D.new()
	hammer_emit_point.name = "HammerEmitPoint"
	hammer_emit_point.position = Vector3(0.0, 0.82, 0.0)
	hammer_node.add_child(hammer_emit_point)

func _attach_flowing_cape() -> void:
	var chest_bone := "chest" if _bone_ids.has("chest") else ("spine_02" if _bone_ids.has("spine_02") else "")
	if chest_bone.is_empty():
		return
	cape_attachment = BoneAttachment3D.new()
	cape_attachment.name = "CapeChestAttachment"
	cape_attachment.bone_name = chest_bone
	skeleton.add_child(cape_attachment)

	# Build a lightweight, gracefully flared trapezoid cape mesh (8x10 grid = 160 tris)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 8
	var rows := 10
	var top_w := 0.56
	var bot_w := 1.08
	var cape_len := 1.28
	var verts: Array = []
	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var row_pts: Array = []
		var w := lerpf(top_w, bot_w, pow(v, 0.85))
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var x := (u - 0.5) * w
			# Slight natural drape curve around shoulders
			var arch := (1.0 - absf(u - 0.5) * 2.0) * 0.06
			var y := -v * cape_len
			var z := -0.18 - v * 0.14 - arch * (1.0 - v * 0.5)
			row_pts.append({"pos": Vector3(x, y, z), "uv": Vector2(u, v)})
		verts.append(row_pts)
	for r in range(rows):
		for c in range(cols):
			var a: Dictionary = verts[r][c]
			var b: Dictionary = verts[r][c + 1]
			var d: Dictionary = verts[r + 1][c]
			var e: Dictionary = verts[r + 1][c + 1]
			st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_uv(b["uv"]); st.add_vertex(b["pos"])
			st.set_uv(e["uv"]); st.add_vertex(e["pos"])
			st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_uv(e["uv"]); st.add_vertex(e["pos"])
			st.set_uv(d["uv"]); st.add_vertex(d["pos"])
	st.generate_normals()

	var cape_mi := MeshInstance3D.new()
	cape_mi.name = "FlowingSuperheroCape"
	cape_mi.mesh = st.commit()
	cape_mi.position = Vector3(0.0, 0.22, -0.02)
	cape_mat = ShaderMaterial.new()
	cape_mat.shader = load("res://shaders/cape_flow.gdshader")
	cape_mi.material_override = cape_mat
	cape_attachment.add_child(cape_mi)

func set_hammer_state(state: String) -> void:
	_hammer_state = state

func set_crystal_glow(intensity: float) -> void:
	if hammer_crystal_mat:
		hammer_crystal_mat.emission_energy_multiplier = clampf(intensity, 0.8, 5.0)

func trigger_celebrate(duration: float = 1.4) -> void:
	_celebrate_timer = duration

func trigger_bump(duration: float = 0.35) -> void:
	_bump_timer = duration

func trigger_ouch(duration: float = 0.50) -> void:
	_ouch_timer = duration
	_bump_timer = maxf(_bump_timer, 0.38)
	for entry in _mira_mats:
		var m: StandardMaterial3D = entry["mat"]
		m.albedo_color = Color(1.0, 0.25, 0.22)
		m.emission = Color(1.0, 0.15, 0.12)
		m.emission_energy_multiplier = 0.85

func _process(delta: float) -> void:
	_time += delta
	if _celebrate_timer > 0.0:
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)
	if _bump_timer > 0.0:
		_bump_timer = maxf(0.0, _bump_timer - delta)
	if _ouch_timer > 0.0:
		_ouch_timer = maxf(0.0, _ouch_timer - delta)
		if _ouch_timer <= 0.0:
			for entry in _mira_mats:
				var m: StandardMaterial3D = entry["mat"]
				m.albedo_color = entry["orig_col"]
				m.emission = entry["orig_em_col"]
				m.emission_energy_multiplier = entry["orig_em_energy"]

	# Select real baked KayKit / Quaternius animation clip!
	if _hammer_state == "charge":
		_play_anim("Spellcast_Raise", 0.08, 1.6)
	elif _hammer_state == "swing":
		_play_anim("1H_Melee_Attack_Chop", 0.06, 1.9)
	elif _bump_timer > 0.0:
		_play_anim("Hit_A", 0.08, 1.2)
	elif _celebrate_timer > 0.0:
		_play_anim("Cheer", 0.12, 1.1)
	elif is_taking_off:
		_play_anim("Jump_Start", 0.08, 1.3)
	elif is_landing:
		_play_anim("Jump_Land", 0.08, 1.4)
	elif is_flying:
		_play_anim("Jump_Idle", 0.16, 0.9)
	elif move_speed_ratio > 0.45:
		_play_anim("Running_A", 0.14, 0.85 + move_speed_ratio * 0.4)
	elif move_speed_ratio > 0.08:
		_play_anim("Walking_A", 0.14, 1.0)
	else:
		_play_anim("Idle_A", 0.22, 1.0)

	# Smooth superhero flight banking, forward flight pitch, and subtle takeoff/landing squash
	if model_root:
		var target_pitch := 0.0
		var target_roll := 0.0
		var target_scale := Vector3.ONE * BASE_SCALE
		if is_flying:
			target_pitch = 24.0 * move_speed_ratio + sin(_time * 3.0) * 3.0
			target_roll = clampf(bank_angle * 22.0, -24.0, 24.0)
		elif is_taking_off:
			target_scale = Vector3(BASE_SCALE * 1.06, BASE_SCALE * 0.92, BASE_SCALE * 1.06)
		elif is_landing:
			target_scale = Vector3(BASE_SCALE * 1.05, BASE_SCALE * 0.94, BASE_SCALE * 1.05)

		model_root.rotation_degrees.x = lerpf(model_root.rotation_degrees.x, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
		model_root.rotation_degrees.z = lerpf(model_root.rotation_degrees.z, target_roll, clampf(delta * 10.0, 0.0, 1.0))
		model_root.scale = model_root.scale.lerp(target_scale, clampf(delta * 12.0, 0.0, 1.0))

	# Drive GPU-animated flowing cape smoothly based on idle / walking / flying / banking!
	if cape_mat:
		var target_flow := 0.14
		if is_flying:
			target_flow = 0.95 + move_speed_ratio * 0.45
		elif is_taking_off:
			target_flow = 0.85
		elif move_speed_ratio > 0.08:
			target_flow = 0.30 + move_speed_ratio * 0.48
		_cape_flow_cur = lerpf(_cape_flow_cur, target_flow, clampf(delta * 7.0, 0.0, 1.0))
		cape_mat.set_shader_parameter("flow_amount", _cape_flow_cur)
		cape_mat.set_shader_parameter("bank_bend", clampf(bank_angle, -1.0, 1.0))
		cape_mat.set_shader_parameter("motion_scale", 0.35 if GameState.reduced_motion else 1.0)
