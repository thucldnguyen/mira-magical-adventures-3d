class_name VFXManager
extends Node3D

# Reusable effects interface (native Godot procedural meshes + particles,
# with optional Effekseer hook checked at startup).
var effekseer_available: bool = false
var _active_bolts: Array[Dictionary] = []
var _active_rings: Array[Dictionary] = []
var _active_particles: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _batch := MultiMesh.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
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

func _process(delta: float) -> void:
	_update_bolts(delta)
	_update_rings(delta)
	_update_particles(delta)
	_update_sparks(delta)

# ---------------------------------------------------------------------------
# 1. HAMMER CHARGE SWIRL (200-350 ms inward sparks + crystal glow)
# ---------------------------------------------------------------------------
func spawn_charge(source_node: Node3D, duration: float = 0.26) -> void:
	var count := 6 if GameState.reduced_motion else 14
	for i in range(count):
		var m := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radial_segments = 8
		sph.rings = 4
		sph.radius = 0.065
		sph.height = 0.13
		m.mesh = sph
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.90, 0.35) if i % 2 == 0 else Color(0.45, 0.92, 1.0)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 2.2
		m.material_override = mat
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
	var core_mi := MeshInstance3D.new()
	var core_im := ImmediateMesh.new()
	core_mi.mesh = core_im
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.92, 0.98, 1.0, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.85, 0.96, 1.0)
	core_mat.emission_energy_multiplier = 3.2
	core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	core_mi.material_override = core_mat
	add_child(core_mi)

	var halo_mi := MeshInstance3D.new()
	var halo_im := ImmediateMesh.new()
	halo_mi.mesh = halo_im
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.albedo_color = Color(0.25, 0.82, 1.0, 0.55)
	halo_mat.emission_enabled = true
	halo_mat.emission = Color(0.20, 0.78, 1.0)
	halo_mat.emission_energy_multiplier = 2.0
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo_mi.material_override = halo_mat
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
	_draw_ribbon_chain(b["core_im"], pts, branches, 0.075 * alpha_fade)
	_draw_ribbon_chain(b["halo_im"], pts, branches, 0.24 * alpha_fade)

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
	var m := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 8
	m.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	m.material_override = mat
	add_child(m)
	m.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	m.scale = Vector3(start_r, 0.25, start_r)
	_active_rings.append({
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
			r["node"].queue_free()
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
	spawn_ring(pos, Color(1.0, 0.88, 0.36, 0.85), 0.4, 2.2, 0.55)
	spawn_burst(pos + Vector3(0, 0.3, 0), [Color(1.0, 0.90, 0.35), Color(0.45, 0.88, 1.0), Color(1.0, 1.0, 0.9)], 18, 2.6, 0.7, 0.08, 4.2)

func spawn_flight_trail_dot(pos: Vector3) -> void:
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

func spawn_rainbow(center: Vector3) -> void:
	var colors := [
		Color(0.98, 0.36, 0.36, 0.72),
		Color(1.00, 0.62, 0.24, 0.72),
		Color(1.00, 0.92, 0.32, 0.72),
		Color(0.42, 0.88, 0.46, 0.72),
		Color(0.34, 0.78, 0.98, 0.72),
		Color(0.56, 0.52, 0.96, 0.72),
		Color(0.88, 0.50, 0.94, 0.72),
	]
	var holder := Node3D.new()
	holder.name = "CelebrationRainbow"
	add_child(holder)
	holder.global_position = center + Vector3(0, 0.5, -3.5)
	for i in range(colors.size()):
		var r := 8.5 - float(i) * 0.38
		var m := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.19
		torus.outer_radius = r + 0.19
		torus.rings = 32
		torus.ring_segments = 8
		m.mesh = torus
		m.rotation_degrees = Vector3(90, 0, 0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = colors[i]
		mat.emission_enabled = true
		mat.emission = colors[i]
		mat.emission_energy_multiplier = 1.25
		m.material_override = mat
		holder.add_child(m)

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
