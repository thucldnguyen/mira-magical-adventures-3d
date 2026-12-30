class_name PicnicElephant
extends Node3D

# Articulated 3D Storybook Elephant for Animal Picnic vertical slice.
# - Favorite: "apple" -> lifts trunk sky-high, flaps ears, bounces, sprays a narrow sparkling water jet
#   that tapers into fine mist with a subtle sunlight rainbow & small landing splash!
# - Wrong food (e.g. "banana") -> stages a slight side sniff so eyes, trunk & banana stay clearly visible,
#   then shakes head warmly (nonverbal, blame-free!).

enum AnimState {
	IDLE,
	REFUSE_SNIFF,
	CELEBRATE_SPRAY,
	HAPPY_FED,
}

signal refusal_started(food_id: String)
signal spray_started()

const FRIEND_ID := "elephant"
const FAVORITE_FOOD := "apple"
const ENTRY_RADIUS := 2.55
const EXIT_RADIUS := 3.55

var anim_state: int = AnimState.IDLE
var is_fed: bool = false
var mira_in_zone: bool = false
var refusal_count: int = 0
var spray_count: int = 0

var model_root: Node3D
var plate_node: Node3D
var plate_anchor: Marker3D

# Verified articulated rig nodes from assets/models/picnic_elephant.glb
var body_pivot: Node3D
var head_pivot: Node3D
var ear_l_pivot: Node3D
var ear_r_pivot: Node3D
var trunk_base: Node3D
var trunk_mid: Node3D
var trunk_tip: Node3D
var water_origin: Node3D
var tail_pivot: Node3D

var _time: float = 0.0
var _state_time: float = 0.0
var _base_body_y: float = 0.92
var _spray_spawn_acc: float = 0.0
var _splash_cooldown: float = 0.0
var _refusal_side_yaw: float = -18.0

# Pooled MultiMesh narrow water jet + fine mist + landing splash droplets (zero per-frame allocations!)
var _drop_mm: MultiMesh
var _drop_mmi: MultiMeshInstance3D
var _drops: Array[Dictionary] = []
var _splash_rings: Array[Dictionary] = []
var _rainbow_arc_root: Node3D
var _rainbow_arc_mats: Array[StandardMaterial3D] = []
var _rng := RandomNumberGenerator.new()

const JET_WATER_COLORS := [
	Color(0.86, 0.97, 1.0, 0.95),
	Color(0.64, 0.92, 1.0, 0.94),
	Color(0.46, 0.86, 1.0, 0.92),
	Color(0.95, 0.99, 1.0, 0.96),
]

const MIST_RAINBOW_COLORS := [
	Color(1.0, 0.66, 0.72, 0.76),
	Color(1.0, 0.88, 0.56, 0.76),
	Color(0.62, 0.96, 0.76, 0.76),
	Color(0.56, 0.90, 1.0, 0.82),
	Color(0.82, 0.72, 1.0, 0.74),
]

func _ready() -> void:
	name = "PicnicElephant"
	_rng.randomize()
	_build_model()
	_build_plate()
	_build_water_spray_pool()

func _build_model() -> void:
	var packed := load("res://assets/models/picnic_elephant.glb") as PackedScene
	if packed:
		model_root = packed.instantiate() as Node3D
		model_root.scale = Vector3.ONE * 1.06
		add_child(model_root)
		body_pivot = model_root.find_child("BodyPivot", true, false) as Node3D
		head_pivot = model_root.find_child("HeadPivot", true, false) as Node3D
		ear_l_pivot = model_root.find_child("EarLPivot", true, false) as Node3D
		ear_r_pivot = model_root.find_child("EarRPivot", true, false) as Node3D
		trunk_base = model_root.find_child("TrunkBase", true, false) as Node3D
		trunk_mid = model_root.find_child("TrunkMid", true, false) as Node3D
		trunk_tip = model_root.find_child("TrunkTip", true, false) as Node3D
		water_origin = model_root.find_child("WaterSprayOrigin", true, false) as Node3D
		tail_pivot = model_root.find_child("TailPivot", true, false) as Node3D
		if body_pivot:
			_base_body_y = body_pivot.position.y

	# Solid rounded body collider so Mira walks naturally around the elephant without clipping!
	var body_col := StaticBody3D.new()
	body_col.collision_layer = 1
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.92
	cyl.height = 1.9
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.95, 0.05)
	body_col.add_child(cs)
	add_child(body_col)

func _build_plate() -> void:
	# Keep our high-contrast golden-rimmed ceramic plate (preferred per M23 table!)
	var pscene := load("res://assets/models/picnic_plate.glb") as PackedScene
	if pscene:
		plate_node = pscene.instantiate() as Node3D
		plate_node.position = Vector3(0.0, 0.01, 1.55)
		add_child(plate_node)
	plate_anchor = Marker3D.new()
	plate_anchor.name = "PlateAnchor"
	plate_anchor.position = Vector3(0.0, 0.08, 1.55)
	add_child(plate_anchor)

func _build_water_spray_pool() -> void:
	var sph := SphereMesh.new()
	sph.radial_segments = 8
	sph.rings = 5
	sph.radius = 1.0
	sph.height = 2.0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sparks.gdshader")
	sph.material = mat

	_drop_mm = MultiMesh.new()
	_drop_mm.transform_format = MultiMesh.TRANSFORM_3D
	_drop_mm.use_colors = true
	_drop_mm.mesh = sph
	_drop_mm.instance_count = 160
	_drop_mm.visible_instance_count = 0

	_drop_mmi = MultiMeshInstance3D.new()
	_drop_mmi.name = "RainbowWaterSpray"
	_drop_mmi.multimesh = _drop_mm
	_drop_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drop_mmi.top_level = true
	add_child(_drop_mmi)

	# Pre-pooled landing splash rings on the grass where the spray lands!
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 0.78
	rmesh.outer_radius = 1.0
	rmesh.rings = 18
	rmesh.ring_segments = 6
	for _i in range(6):
		var rmi := MeshInstance3D.new()
		rmi.mesh = rmesh
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.top_level = true
		rmi.visible = false
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(0.76, 0.95, 1.0, 0.62)
		rmat.emission_enabled = true
		rmat.emission = Color(0.66, 0.92, 1.0)
		rmat.emission_energy_multiplier = 0.9
		rmi.material_override = rmat
		add_child(rmi)
		_splash_rings.append({"node": rmi, "mat": rmat, "active": false, "age": 0.0, "life": 0.45})

	# Delicate translucent rainbow shimmer revealed gently through the mist (never a flat solid sticker!)
	_rainbow_arc_root = Node3D.new()
	_rainbow_arc_root.name = "RainbowMistShimmer"
	_rainbow_arc_root.position = Vector3(-0.15, 2.02, 1.15)
	_rainbow_arc_root.rotation_degrees = Vector3(6.0, 26.0, 0.0)
	_rainbow_arc_root.visible = false
	add_child(_rainbow_arc_root)

	var band_colors := [
		Color(1.0, 0.56, 0.62, 0.34),
		Color(1.0, 0.86, 0.46, 0.34),
		Color(0.56, 0.95, 0.72, 0.34),
		Color(0.46, 0.88, 1.0, 0.38),
		Color(0.78, 0.66, 1.0, 0.32),
	]
	for b_idx in range(band_colors.size()):
		var r_inner := 1.42 - float(b_idx) * 0.11
		var r_outer := r_inner + 0.105
		var mi := MeshInstance3D.new()
		mi.mesh = _build_rainbow_half_arch_mesh(r_inner, r_outer, 24)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = band_colors[b_idx]
		m.emission_enabled = true
		m.emission = band_colors[b_idx]
		m.emission_energy_multiplier = 0.75
		mi.material_override = m
		mi.position = Vector3(-1.38, -0.05, 0.0)
		_rainbow_arc_root.add_child(mi)
		_rainbow_arc_mats.append(m)

func _build_rainbow_half_arch_mesh(r_in: float, r_out: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0 := float(i) / float(segs) * PI
		var a1 := float(i + 1) / float(segs) * PI
		var p0_in := Vector3(cos(a0) * r_in, sin(a0) * r_in, 0.0)
		var p0_out := Vector3(cos(a0) * r_out, sin(a0) * r_out, 0.0)
		var p1_in := Vector3(cos(a1) * r_in, sin(a1) * r_in, 0.0)
		var p1_out := Vector3(cos(a1) * r_out, sin(a1) * r_out, 0.0)
		st.add_vertex(p0_in); st.add_vertex(p0_out); st.add_vertex(p1_out)
		st.add_vertex(p0_in); st.add_vertex(p1_out); st.add_vertex(p1_in)
	return st.commit()

func has_valid_trunk_rig() -> bool:
	return is_instance_valid(head_pivot) \
		and is_instance_valid(trunk_base) \
		and is_instance_valid(trunk_mid) \
		and is_instance_valid(trunk_tip) \
		and is_instance_valid(water_origin)

func get_plate_world_pos() -> Vector3:
	return plate_anchor.global_position if is_instance_valid(plate_anchor) else global_position + Vector3(0, 0.1, 1.5)

func set_fed_restored(fed: bool) -> void:
	is_fed = fed
	anim_state = AnimState.HAPPY_FED if fed else AnimState.IDLE
	_state_time = 0.0

func reset_state() -> void:
	is_fed = false
	mira_in_zone = false
	anim_state = AnimState.IDLE
	_state_time = 0.0
	_drops.clear()
	if _drop_mm:
		_drop_mm.visible_instance_count = 0
	if _rainbow_arc_root:
		_rainbow_arc_root.visible = false
	for sr in _splash_rings:
		sr["active"] = false
		(sr["node"] as MeshInstance3D).visible = false

func play_gentle_refusal(food_id: String, mira_world_pos: Vector3 = Vector3.ZERO) -> void:
	# Warm, nonverbal side-staged sniff + gentle head shake.
	# Angling the head/trunk slightly to the side keeps the elephant's eyes, trunk & banana clearly readable!
	refusal_count += 1
	anim_state = AnimState.REFUSE_SNIFF
	_state_time = 0.0
	var local_mira := to_local(mira_world_pos)
	# Always offset slightly to one side so the trunk never overlaps dead-center behind Mira's head
	_refusal_side_yaw = -22.0 if local_mira.x <= 0.25 else 22.0
	AudioManager.play_sfx("footstep_snow_000", 0.35, 0.85)
	refusal_started.emit(food_id)

func play_happy_spray() -> void:
	is_fed = true
	spray_count += 1
	anim_state = AnimState.CELEBRATE_SPRAY
	_state_time = 0.0
	_spray_spawn_acc = 0.0
	_splash_cooldown = 0.0
	AudioManager.play_sfx("water_splash", 0.82, 1.08)
	AudioManager.play_sfx("flower_bloom", 0.65, 1.15)
	spray_started.emit()

func is_spraying() -> bool:
	return anim_state == AnimState.CELEBRATE_SPRAY

func get_active_droplet_count() -> int:
	return _drops.size()

func _process(delta: float) -> void:
	_time += delta
	_state_time += delta
	if _splash_cooldown > 0.0:
		_splash_cooldown = maxf(0.0, _splash_cooldown - delta)
	_animate_rig(delta)
	_update_water_spray(delta)
	_update_splash_rings(delta)

func _animate_rig(delta: float) -> void:
	if not is_instance_valid(body_pivot):
		return

	var calm := GameState.reduced_motion
	var target_body_y := _base_body_y + (0.0 if calm else sin(_time * 2.2) * 0.025)
	var target_head_rot := Vector3.ZERO
	var target_ear_l_y := 0.0 if calm else sin(_time * 1.9) * 7.0
	var target_ear_r_y := -target_ear_l_y
	var target_t0 := Vector3(0.0, 0.0, 0.0)
	var target_t1 := Vector3(0.0, 0.0, 0.0)
	var target_t2 := Vector3(0.0, 0.0, 0.0)
	var tail_z := 0.0 if calm else sin(_time * 3.8) * 14.0

	match anim_state:
		AnimState.IDLE:
			target_t0.x = 0.0 if calm else sin(_time * 1.7) * 5.0
			target_t1.x = 0.0 if calm else sin(_time * 1.7 - 0.6) * 7.0
			target_t2.x = 0.0 if calm else sin(_time * 1.7 - 1.2) * 8.0

		AnimState.REFUSE_SNIFF:
			# Phase 1 (0.0-0.48s): lean head & trunk slightly to the side to sniff clearly in view
			# Phase 2 (0.48-1.45s): warm gentle left-right head shake
			if _state_time < 0.48:
				target_head_rot = Vector3(8.0, _refusal_side_yaw * 0.75, 0.0)
				target_t0 = Vector3(12.0, _refusal_side_yaw * 0.95, 0.0)
				target_t1 = Vector3(8.0, _refusal_side_yaw * 0.55, 0.0)
				target_t2 = Vector3(-10.0, 0.0, 0.0)
			elif _state_time < 1.45:
				var p := (_state_time - 0.48) / 0.97
				var shake_amp := 12.0 if calm else 24.0
				var shake := sin(p * TAU * 2.0) * shake_amp * (1.0 - p * 0.25)
				target_head_rot = Vector3(4.0, shake, 0.0)
				target_t0 = Vector3(6.0, shake * 0.45, 0.0)
				target_t1 = Vector3(4.0, shake * 0.30, 0.0)
				target_ear_l_y = -10.0
				target_ear_r_y = 10.0
			else:
				anim_state = AnimState.HAPPY_FED if is_fed else AnimState.IDLE
				_state_time = 0.0

		AnimState.CELEBRATE_SPRAY:
			# Signature reward: trunk lifts sky-high, ears flap happily, bouncy joy, tapered water jet!
			if _state_time < 3.5:
				var bounce := 0.04 if calm else absf(sin(_state_time * 5.8)) * 0.14
				target_body_y = _base_body_y + bounce
				target_head_rot = Vector3(-14.0, -8.0, 0.0)
				var flap := 12.0 if calm else sin(_state_time * 12.0) * 26.0
				target_ear_l_y = 16.0 + flap
				target_ear_r_y = -16.0 - flap
				var sway := 0.0 if calm else sin(_state_time * 4.2) * 7.0
				target_t0 = Vector3(-54.0, -10.0 + sway, 0.0)
				target_t1 = Vector3(-48.0, sway * 0.5, 0.0)
				target_t2 = Vector3(-28.0, 0.0, 0.0)
				tail_z = 22.0 if calm else sin(_state_time * 11.0) * 32.0
			else:
				anim_state = AnimState.HAPPY_FED
				_state_time = 0.0

		AnimState.HAPPY_FED:
			target_body_y = _base_body_y + (0.0 if calm else absf(sin(_time * 2.6)) * 0.04)
			target_ear_l_y = 6.0 if calm else sin(_time * 4.2) * 14.0
			target_ear_r_y = -target_ear_l_y
			target_t0 = Vector3(-16.0, 0.0, 0.0)
			target_t1 = Vector3(-14.0, 0.0, 0.0)
			target_t2 = Vector3(-10.0, 0.0, 0.0)
			tail_z = 0.0 if calm else sin(_time * 6.0) * 22.0

	var k := clampf(delta * 9.5, 0.0, 1.0)
	body_pivot.position.y = lerpf(body_pivot.position.y, target_body_y, k)
	if head_pivot:
		head_pivot.rotation_degrees = head_pivot.rotation_degrees.lerp(target_head_rot, k)
	if ear_l_pivot:
		ear_l_pivot.rotation_degrees.y = lerpf(ear_l_pivot.rotation_degrees.y, target_ear_l_y, k)
	if ear_r_pivot:
		ear_r_pivot.rotation_degrees.y = lerpf(ear_r_pivot.rotation_degrees.y, target_ear_r_y, k)
	if trunk_base:
		trunk_base.rotation_degrees = trunk_base.rotation_degrees.lerp(target_t0, k)
	if trunk_mid:
		trunk_mid.rotation_degrees = trunk_mid.rotation_degrees.lerp(target_t1, k)
	if trunk_tip:
		trunk_tip.rotation_degrees = trunk_tip.rotation_degrees.lerp(target_t2, k)
	if tail_pivot:
		tail_pivot.rotation_degrees.z = lerpf(tail_pivot.rotation_degrees.z, tail_z, k)

func _update_water_spray(delta: float) -> void:
	var calm := GameState.reduced_motion
	# Reveal soft translucent rainbow mist gently through the spray (NOT an opaque flat arc!)
	if _rainbow_arc_root:
		if anim_state == AnimState.CELEBRATE_SPRAY and _state_time >= 0.32 and _state_time <= 3.35:
			_rainbow_arc_root.visible = true
			var grow := clampf((_state_time - 0.32) / 0.55, 0.0, 1.0)
			var fade := clampf((3.35 - _state_time) / 0.65, 0.0, 1.0)
			var vis_s := lerpf(0.75, 1.0, ease(grow, 0.45))
			_rainbow_arc_root.scale = Vector3(vis_s, vis_s, vis_s)
			var target_a := 0.24 if calm else 0.36
			for m in _rainbow_arc_mats:
				m.albedo_color.a = target_a * grow * fade
		else:
			_rainbow_arc_root.visible = false

	# Emit narrow sparkling water jet tapering into fine mist spray directly from WaterSprayOrigin!
	if anim_state == AnimState.CELEBRATE_SPRAY and _state_time >= 0.14 and _state_time <= 3.05 and is_instance_valid(water_origin):
		var interval := 0.042 if calm else 0.012
		_spray_spawn_acc += delta
		while _spray_spawn_acc >= interval:
			_spray_spawn_acc -= interval
			_spawn_jet_droplet(calm)

	if _drops.is_empty():
		if _drop_mm:
			_drop_mm.visible_instance_count = 0
		return

	if _drops.size() > _drop_mm.instance_count:
		_drop_mm.instance_count = maxi(_drops.size(), _drop_mm.instance_count * 2)

	var live := 0
	for d in _drops:
		d["age"] = float(d["age"]) + delta
		var t: float = float(d["age"]) / float(d["life"])
		if t >= 1.0:
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= 7.6 * delta
		# Gentle aerodynamic mist spread after the initial tight water jet!
		if not bool(d["is_splash"]) and t > 0.28:
			vel.x += float(d["mist_drift_x"]) * delta
			vel.z += float(d["mist_drift_z"]) * delta
		d["vel"] = vel
		var pos: Vector3 = d["pos"] + vel * delta
		if pos.y <= 0.06 and not bool(d["landed"]):
			pos.y = 0.06
			d["landed"] = true
			if not bool(d["is_splash"]):
				_trigger_landing_splash(pos, calm)
			vel.y = absf(vel.y) * 0.24
			vel.x *= 0.45
			vel.z *= 0.45
			d["vel"] = vel
		d["pos"] = pos

		# Start as a tight narrow water jet droplet, then taper into fine shimmering mist!
		var base_r: float = float(d["radius"])
		var rad := base_r * (0.72 + t * 0.45) * (1.0 - t * 0.55)
		var col: Color = d["color"]
		if not bool(d["is_splash"]) and t > 0.28:
			var mist_blend := clampf((t - 0.28) / 0.40, 0.0, 1.0)
			col = col.lerp(d["mist_color"], mist_blend * 0.72)
		col.a *= (1.0 - t * 0.85)

		# Elongate fast jet droplets along their velocity slightly so the stream reads like real water!
		var sx := rad
		var sy := rad * (1.45 if (not bool(d["is_splash"]) and t < 0.32) else 1.0)
		var sz := rad
		_drop_mm.set_instance_transform(live, Transform3D(Basis.IDENTITY.scaled(Vector3(sx, sy, sz)), pos))
		_drop_mm.set_instance_color(live, col)
		_drops[live] = d
		live += 1
	_drops.resize(live)
	_drop_mm.visible_instance_count = live

func _spawn_jet_droplet(calm: bool) -> void:
	var origin := water_origin.global_position
	# Aim graceful water arc slightly left/forward across the sunny clearing from the lifted trunk!
	var jet_dir := (global_basis.z * 0.36 - global_basis.x * 0.62 + Vector3.UP * 1.15).normalized()
	var right := global_basis.x.normalized()
	var fwd := global_basis.z.normalized()
	var cone := 0.08 if calm else 0.14
	var spd := _rng.randf_range(4.4, 5.2) if calm else _rng.randf_range(5.0, 6.2)
	var vel := (jet_dir + right * _rng.randf_range(-cone, cone) + fwd * _rng.randf_range(-cone, cone)).normalized() * spd
	var jet_col: Color = JET_WATER_COLORS[_rng.randi() % JET_WATER_COLORS.size()]
	var mist_col: Color = MIST_RAINBOW_COLORS[_rng.randi() % MIST_RAINBOW_COLORS.size()]
	_drops.append({
		"pos": origin + Vector3(_rng.randf_range(-0.02, 0.02), 0.02, _rng.randf_range(-0.02, 0.02)),
		"vel": vel,
		"radius": _rng.randf_range(0.052, 0.078),
		"color": jet_col,
		"mist_color": mist_col,
		"mist_drift_x": _rng.randf_range(-0.9, 0.9),
		"mist_drift_z": _rng.randf_range(-0.6, 0.6),
		"age": 0.0,
		"life": _rng.randf_range(0.95, 1.32),
		"landed": false,
		"is_splash": false,
	})

func _trigger_landing_splash(pos: Vector3, calm: bool) -> void:
	if _splash_cooldown > 0.0:
		return
	_splash_cooldown = 0.28 if calm else 0.14
	# Spawn 1 small water splash ring on the grass
	for sr in _splash_rings:
		if not bool(sr["active"]):
			sr["active"] = true
			sr["age"] = 0.0
			sr["life"] = 0.42
			var node: MeshInstance3D = sr["node"]
			node.visible = true
			node.global_position = Vector3(pos.x, 0.05, pos.z)
			node.scale = Vector3(0.12, 0.22, 0.12)
			break
	# And 3 tiny upward splash droplets!
	var count := 2 if calm else 3
	for _k in range(count):
		var a := _rng.randf_range(0.0, TAU)
		var sp := _rng.randf_range(0.7, 1.4)
		_drops.append({
			"pos": Vector3(pos.x, 0.08, pos.z),
			"vel": Vector3(cos(a) * sp, _rng.randf_range(1.2, 2.0), sin(a) * sp),
			"radius": _rng.randf_range(0.032, 0.048),
			"color": Color(0.84, 0.96, 1.0, 0.90),
			"mist_color": Color(0.95, 0.99, 1.0, 0.75),
			"mist_drift_x": 0.0,
			"mist_drift_z": 0.0,
			"age": 0.0,
			"life": 0.34,
			"landed": true,
			"is_splash": true,
		})

func _update_splash_rings(delta: float) -> void:
	for sr in _splash_rings:
		if not bool(sr["active"]):
			continue
		sr["age"] = float(sr["age"]) + delta
		var t := float(sr["age"]) / float(sr["life"])
		var node: MeshInstance3D = sr["node"]
		var mat: StandardMaterial3D = sr["mat"]
		if t >= 1.0:
			sr["active"] = false
			node.visible = false
		else:
			var r := lerpf(0.12, 0.58, ease(t, 0.45))
			node.scale = Vector3(r, 0.20, r)
			mat.albedo_color.a = 0.58 * (1.0 - t)
