class_name VFXManager
extends Node3D

# Reusable effects interface (native Godot procedural meshes + particles,
# with optional Effekseer hook checked at startup).
var effekseer_available: bool = false
var spells := preload("res://scripts/vfx/spell_effects.gd").new()
var _active_bolts: Array[Dictionary] = []
var _active_rings: Array[Dictionary] = []
var _active_particles: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _batch := MultiMesh.new()
var _rng := RandomNumberGenerator.new()

# Pre-created shared meshes & materials to prevent OpenGL shader compilation freezes on Space/Enter!
var _shared_spark_mesh: SphereMesh
var _shared_ring_mesh: TorusMesh
var _shared_charge_mat_gold: StandardMaterial3D
var _shared_charge_mat_cyan: StandardMaterial3D
var _shared_bolt_core_mat: StandardMaterial3D
var _shared_bolt_halo_mat: StandardMaterial3D
var _ring_pool: Array[Dictionary] = []
var _prewarmed: bool = false

func _ready() -> void:
	add_child(spells)
	_rng.randomize()
	_init_shared_vfx_resources()
	var shape := SphereMesh.new()
	shape.radial_segments = 8
	shape.rings = 4
	shape.radius = 1.0
	shape.height = 2.0
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/sparks.gdshader")
	shape.material = material
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_colors = true
	_batch.mesh = shape
	_batch.instance_count = 64
	_batch.visible_instance_count = 0
	var batch_node := MultiMeshInstance3D.new()
	batch_node.multimesh = _batch
	batch_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch_node)
	effekseer_available = ClassDB.class_exists("EffekseerEmitter3D")

func _init_shared_vfx_resources() -> void:
	_shared_spark_mesh = SphereMesh.new()
	_shared_spark_mesh.radial_segments = 8
	_shared_spark_mesh.rings = 4
	_shared_spark_mesh.radius = 0.065
	_shared_spark_mesh.height = 0.13

	_shared_ring_mesh = TorusMesh.new()
	_shared_ring_mesh.inner_radius = 0.82
	_shared_ring_mesh.outer_radius = 1.0
	_shared_ring_mesh.rings = 20
	_shared_ring_mesh.ring_segments = 6

	_shared_charge_mat_gold = StandardMaterial3D.new()
	_shared_charge_mat_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_charge_mat_gold.albedo_color = Color(1.0, 0.90, 0.35)
	_shared_charge_mat_gold.emission_enabled = true
	_shared_charge_mat_gold.emission = Color(1.0, 0.90, 0.35)
	_shared_charge_mat_gold.emission_energy_multiplier = 2.2

	_shared_charge_mat_cyan = StandardMaterial3D.new()
	_shared_charge_mat_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_charge_mat_cyan.albedo_color = Color(0.45, 0.92, 1.0)
	_shared_charge_mat_cyan.emission_enabled = true
	_shared_charge_mat_cyan.emission = Color(0.45, 0.92, 1.0)
	_shared_charge_mat_cyan.emission_energy_multiplier = 2.2

	_shared_bolt_core_mat = StandardMaterial3D.new()
	_shared_bolt_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_bolt_core_mat.albedo_color = Color(0.92, 0.98, 1.0, 1.0)
	_shared_bolt_core_mat.emission_enabled = true
	_shared_bolt_core_mat.emission = Color(0.85, 0.96, 1.0)
	_shared_bolt_core_mat.emission_energy_multiplier = 3.2
	_shared_bolt_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_shared_bolt_halo_mat = StandardMaterial3D.new()
	_shared_bolt_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_bolt_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_bolt_halo_mat.albedo_color = Color(0.06, 0.6, 1.0, 0.48)
	_shared_bolt_halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Pre-allocate 10 reusable pooled ground rings so landing/ripples/impacts NEVER allocate!
	for _i in range(10):
		var rm := MeshInstance3D.new()
		rm.mesh = _shared_ring_mesh
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(0.32, 0.88, 1.0, 0.85)
		rmat.emission_enabled = true
		rmat.emission = Color(0.32, 0.88, 1.0)
		rmat.emission_energy_multiplier = 1.6
		rm.material_override = rmat
		rm.visible = false
		rm.position = Vector3(0, -120, 0)
		add_child(rm)
		_ring_pool.append({"node": rm, "mat": rmat, "busy": false})

# The menu parks Rescue with processing disabled, so queued particles alone
# cannot warm the spark shader. Submit a transparent instance immediately.
# Repeat on direct re-entry when the original Rescue world has been freed.
func warm_rescue_materials(point: Vector3) -> void:
	_add_spark(point, Vector3.ZERO, 0.01, Color.TRANSPARENT, 0.25, false)
	_update_sparks(0.0)
	spawn_ring(point, Color.TRANSPARENT, 0.001, 0.001, 0.1)
	var sample := preload("res://scripts/vfx/rescue.gd").new()
	add_child(sample)
	sample.start(point, false)
	sample.scale = Vector3.ONE * 0.0001
	RenderingServer.frame_post_draw.connect(sample.queue_free, CONNECT_ONE_SHOT)

func prewarm() -> void:
	if _prewarmed:
		return
	_prewarmed = true
	if spells and spells.has_method("prewarm"):
		spells.prewarm()
	# Render 1 in-frustum frame (behind the Start Screen overlay!) so OpenGL/Metal/WebGL
	# compiles EVERY VFX shader during the loading bar — zero stutter on first Space or Z!
	var cam_spot := Vector3(0.0, 1.0, 0.0)
	spawn_ring(cam_spot, Color(0.32, 0.88, 1.0, 0.5), 0.05, 0.08, 0.08)
	var src := Node3D.new()
	src.position = cam_spot
	add_child(src)
	spawn_lightning_bolt(src, null, cam_spot + Vector3(0.05, 0.0, 0.05), 0.08)
	spawn_burst(cam_spot, [Color(1.0, 0.9, 0.35)], 2, 0.2, 0.08, 0.04, 0.2)
	get_tree().create_timer(0.14).timeout.connect(src.queue_free)

func _process(delta: float) -> void:
	_update_bolts(delta)
	_update_rings(delta)
	_update_particles(delta)
	_update_sparks(delta)

# ---------------------------------------------------------------------------
# 1. HAMMER CHARGE SWIRL (200-350 ms inward sparks + crystal glow)
# ---------------------------------------------------------------------------
func spawn_charge(source_node: Node3D, duration: float = 0.26) -> void:
	if not GameState.reduced_motion:
		spells.charge(source_node,duration)
	var count := 4 if GameState.reduced_motion else 6
	for i in range(count):
		var m := MeshInstance3D.new()
		m.mesh = _shared_spark_mesh
		m.material_override = _shared_charge_mat_gold if i % 2 == 0 else _shared_charge_mat_cyan
		add_child(m)
		var angle := float(i) * TAU / float(count)
		var start_offset := Vector3(cos(angle) * 0.95, sin(angle * 2.0) * 0.45, sin(angle) * 0.95)
		m.global_position = source_node.global_position + start_offset
		_active_particles.append({
			"node": m,
			"mode": "inward",
			"target_node": source_node,
			"offset": start_offset,
			"age": 0.0,
			"life": duration,
		})

# ---------------------------------------------------------------------------
# 2. BRANCHING LIGHTNING BOLT (live-anchored to hammer head & moving target)
# ---------------------------------------------------------------------------
func spawn_lightning_bolt(source_node: Node3D, target_node: Node3D, fallback_target: Vector3, duration: float = 0.34) -> void:
	spells.impact(fallback_target)
	var core_mi := MeshInstance3D.new()
	var core_im := ImmediateMesh.new()
	core_mi.mesh = core_im
	core_mi.material_override = _shared_bolt_core_mat
	add_child(core_mi)

	var halo_mi := MeshInstance3D.new()
	var halo_im := ImmediateMesh.new()
	halo_mi.mesh = halo_im
	halo_mi.material_override = _shared_bolt_halo_mat
	add_child(halo_mi)

	var bolt := {
		"core_mi": core_mi,
		"core_im": core_im,
		"halo_mi": halo_mi,
		"halo_im": halo_im,
		"source_node": source_node,
		"target_node": target_node,
		"fallback_target": fallback_target,
		"age": 0.0,
		"life": duration,
		"jitter_timer": 0.0,
	}
	_rebuild_bolt_mesh(bolt)
	_active_bolts.append(bolt)

func _update_bolts(delta: float) -> void:
	for i in range(_active_bolts.size() - 1, -1, -1):
		var b: Dictionary = _active_bolts[i]
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) >= float(b["life"]):
			b["core_mi"].queue_free()
			b["halo_mi"].queue_free()
			_active_bolts.remove_at(i)
			continue
		b["jitter_timer"] = float(b["jitter_timer"]) + delta
		var step := 0.08 if GameState.reduced_motion else 0.045
		if float(b["jitter_timer"]) >= step:
			b["jitter_timer"] = 0.0
			_rebuild_bolt_mesh(b)

func _rebuild_bolt_mesh(b: Dictionary) -> void:
	var p0: Vector3 = b["source_node"].global_position if is_instance_valid(b["source_node"]) else Vector3.ZERO
	var p1: Vector3 = b["fallback_target"]
	if is_instance_valid(b["target_node"]):
		p1 = b["target_node"].global_position + Vector3(0, 0.75, 0)
	var dist := p0.distance_to(p1)
	if dist < 0.05:
		return
	var dir := (p1 - p0).normalized()
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	else:
		side = side.normalized()
	var up_perp := side.cross(dir).normalized()

	var segs := clampi(int(dist * 2.2), 6, 16)
	var pts: Array[Vector3] = []
	for s in range(segs + 1):
		var t := float(s) / float(segs)
		var base := p0.lerp(p1, t)
		if s > 0 and s < segs:
			var amp := sin(t * PI) * minf(0.55, dist * 0.09)
			base += side * _rng.randf_range(-amp, amp) + up_perp * _rng.randf_range(-amp * 0.7, amp * 0.7)
		pts.append(base)

	var branches: Array = []
	var branch_count := 2 if GameState.reduced_motion else 4
	for _br in range(branch_count):
		var idx := _rng.randi_range(1, max(1, segs - 2))
		var origin := pts[idx]
		var b_dir := (dir + side * _rng.randf_range(-0.9, 0.9) + up_perp * _rng.randf_range(-0.4, 0.5)).normalized()
		var b_len := _rng.randf_range(0.7, 1.9)
		var b_mid := origin + b_dir * (b_len * 0.5) + side * _rng.randf_range(-0.25, 0.25)
		var b_end := origin + b_dir * b_len
		branches.append([origin, b_mid, b_end])

	var alpha_fade := clampf(1.0 - float(b["age"]) / float(b["life"]), 0.2, 1.0)
	_draw_ribbon_chain(b["core_im"], pts, branches, 0.049 * alpha_fade)
	_draw_ribbon_chain(b["halo_im"], pts, branches, 0.135 * alpha_fade)

func _draw_ribbon_chain(im: ImmediateMesh, main_pts: Array[Vector3], branches: Array, width: float) -> void:
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_ribbon_strip(im, main_pts, width)
	for br in branches:
		_emit_ribbon_strip(im, br, width * 0.55)
	im.surface_end()

func _emit_ribbon_strip(im: ImmediateMesh, pts: Array, width: float) -> void:
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg := (b - a).normalized()
		# Crossed ribbons (horizontal + vertical) so bolt is bold from top-down camera!
		for axis in [Vector3.UP, Vector3.RIGHT]:
			var n := seg.cross(axis)
			if n.length_squared() < 0.01:
				n = seg.cross(Vector3.FORWARD)
			n = n.normalized() * width
			im.surface_add_vertex(a - n)
			im.surface_add_vertex(a + n)
			im.surface_add_vertex(b + n)
			im.surface_add_vertex(a - n)
			im.surface_add_vertex(b + n)
			im.surface_add_vertex(b - n)

# ---------------------------------------------------------------------------
# 3. GROUND-ALIGNED RINGS (Impact, Landing grass ripple, Water ripple)
# ---------------------------------------------------------------------------
func spawn_ring(pos: Vector3, color: Color, start_r: float = 0.35, end_r: float = 2.4, duration: float = 0.48) -> void:
	var slot: Dictionary = {}
	for entry in _ring_pool:
		if not bool(entry["busy"]):
			slot = entry
			break
	if slot.is_empty():
		if _ring_pool.is_empty():
			return
		slot = _ring_pool[0]
	slot["busy"] = true
	var m: MeshInstance3D = slot["node"]
	var mat: StandardMaterial3D = slot["mat"]
	mat.albedo_color = color
	mat.emission = color
	m.visible = true
	m.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	m.scale = Vector3(start_r, 0.25, start_r)
	_active_rings.append({
		"slot": slot,
		"node": m,
		"mat": mat,
		"start_r": start_r,
		"end_r": end_r,
		"age": 0.0,
		"life": duration,
		"base_alpha": color.a,
	})

func _update_rings(delta: float) -> void:
	for i in range(_active_rings.size() - 1, -1, -1):
		var r: Dictionary = _active_rings[i]
		r["age"] = float(r["age"]) + delta
		var t := float(r["age"]) / float(r["life"])
		if t >= 1.0:
			r["node"].visible = false
			r["node"].position = Vector3(0, -120, 0)
			if r.has("slot"):
				r["slot"]["busy"] = false
			_active_rings.remove_at(i)
			continue
		var rad := lerpf(float(r["start_r"]), float(r["end_r"]), ease(t, 0.45))
		r["node"].scale = Vector3(rad, 0.22, rad)
		r["mat"].albedo_color.a = float(r["base_alpha"]) * (1.0 - t)

# ---------------------------------------------------------------------------
# 4. BURST PARTICLES (Impact, Transform, Takeoff swirl, Leaves, Stars, Trail)
# ---------------------------------------------------------------------------
func spawn_burst(pos: Vector3, colors: Array[Color], count: int = 16, speed: float = 3.8, life: float = 0.65, radius: float = 0.09, upward_bias: float = 2.4) -> void:
	var n: int = maxi(4, count / 2) if GameState.reduced_motion else count
	for i in range(n):
		var start := pos + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(0.0, 0.3), _rng.randf_range(-0.2, 0.2))
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(speed * 0.45, speed)
		var vel := Vector3(cos(ang) * spd, _rng.randf_range(upward_bias * 0.5, upward_bias), sin(ang) * spd)
		_add_spark(start, vel, radius, colors[i % colors.size()], life * _rng.randf_range(0.8, 1.15), true)

func _add_spark(pos: Vector3, vel: Vector3, radius: float, tint: Color, life: float, ballistic: bool) -> void:
	_sparks.append({"pos": to_local(pos), "vel": vel, "radius": radius, "tint": tint,
		"life": life, "age": 0.0, "ballistic": ballistic})

func _update_sparks(delta: float) -> void:
	if _sparks.is_empty():
		return
	if _sparks.size() > _batch.instance_count:
		_batch.instance_count = maxi(_sparks.size(), _batch.instance_count * 2)
	# Pack survivors into the visible prefix. No scene-tree churn on a strike.
	var live := 0
	for spark in _sparks:
		spark.age += delta
		var t: float = spark.age / spark.life
		if t >= 1:
			continue
		if spark.ballistic:
			spark.vel.y -= 6.5 * delta
		spark.pos += spark.vel * delta
		var size: float = spark.radius * (maxf(0.05, 1.0-t) if spark.ballistic else 1.0-t*0.35)
		var tint: Color = spark.tint
		tint.a *= 1.0-t
		_batch.set_instance_transform(live, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), spark.pos))
		_batch.set_instance_color(live, tint)
		_sparks[live] = spark
		live += 1
	_sparks.resize(live)
	_batch.visible_instance_count = live

func spawn_takeoff_swirl(pos: Vector3) -> void:
	spells.takeoff(pos)
	spawn_ring(pos, Color(1.0, 0.88, 0.36, 0.85), 0.4, 2.2, 0.55)
	spawn_burst(pos + Vector3(0, 0.3, 0), [Color(1.0, 0.90, 0.35), Color(0.45, 0.88, 1.0), Color(1.0, 1.0, 0.9)], 18, 2.6, 0.7, 0.08, 4.2)

func spawn_flight_trail_dot(pos: Vector3) -> void:
	spells.trail(pos)
	spawn_glitter_dot(pos)

func spawn_glitter_dot(pos: Vector3) -> void:
	var col := Color.from_hsv(fposmod(Time.get_ticks_msec() / 1600.0, 1.0), 0.56, 1.0, 0.82)
	_add_spark(pos, Vector3(0,0.15,0), 0.11, col, 0.45, false)

func spawn_leaf_burst(pos: Vector3) -> void:
	spawn_burst(pos + Vector3(0, 1.8, 0), [Color(0.32, 0.72, 0.28), Color(0.55, 0.82, 0.30), Color(0.95, 0.82, 0.32)], 12, 2.4, 0.95, 0.10, 1.6)

func spawn_footprints(from_pos: Vector3, to_pos: Vector3, steps: int = 5) -> void:
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var p := from_pos.lerp(to_pos, t)
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.16
		cyl.height = 0.05
		m.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.90, 0.35, 0.88)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.85, 0.25)
		mat.emission_energy_multiplier = 2.0
		m.material_override = mat
		add_child(m)
		m.global_position = Vector3(p.x, 0.09, p.z)
		_active_particles.append({
			"node": m,
			"mat": mat,
			"mode": "fade",
			"vel": Vector3.ZERO,
			"age": 0.0,
			"life": 2.4,
		})

func spawn_rainbow(center: Vector3, instant: bool = false) -> void:
	var finale := preload("res://scripts/vfx/finale.gd").new()
	finale.name = "CelebrationRainbow"
	add_child(finale)
	finale.start(center,spells,instant)

func _update_particles(delta: float) -> void:
	for i in range(_active_particles.size() - 1, -1, -1):
		var p: Dictionary = _active_particles[i]
		p["age"] = float(p["age"]) + delta
		var t := float(p["age"]) / float(p["life"])
		if t >= 1.0:
			if is_instance_valid(p["node"]):
				p["node"].queue_free()
			_active_particles.remove_at(i)
			continue
		var node: Node3D = p["node"]
		var mode: String = p["mode"]
		if mode == "inward":
			if is_instance_valid(p["target_node"]):
				var target_pos: Vector3 = p["target_node"].global_position
				var ang := t * TAU * 1.5
				var off: Vector3 = p["offset"] * (1.0 - t)
				var rot_off := Vector3(off.x * cos(ang) - off.z * sin(ang), off.y, off.x * sin(ang) + off.z * cos(ang))
				node.global_position = target_pos + rot_off
				node.scale = Vector3.ONE * (1.0 - t * 0.5)
		elif mode == "fade":
			node.global_position += Vector3(p["vel"]) * delta
			node.scale = Vector3.ONE * (1.0 - t * 0.35)
			if p.has("mat"):
				p["mat"].albedo_color.a = clampf(1.0 - t, 0.0, 1.0)

func spawn_rescue(center: Vector3, use_plugin: bool = false) -> Node3D:
	var rescue := preload("res://scripts/vfx/rescue.gd").new()
	add_child(rescue)
	rescue.start(center,use_plugin and effekseer_available)
	if not rescue.used_plugin and not GameState.reduced_motion:
		spawn_ring(Vector3(center.x,0.04,center.z),Color("ffd97b"),0.45,2.2,0.8)
	return rescue
