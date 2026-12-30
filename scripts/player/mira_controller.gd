class_name MiraController
extends CharacterBody3D

enum FlightState {
	GROUNDED,
	TAKING_OFF,
	FLYING,
	LANDING,
	SAFE_LANDING_SEARCH,
}

signal flight_state_changed(new_state: int)
signal first_move_started()

@export var walk_speed: float = 6.2
@export var fly_speed: float = 8.4
@export var flight_altitude: float = 3.1
@export var allow_powers: bool = true
const Layout := preload("res://scripts/world/valley_layout.gd")
@export var world_min := -Layout.HALF
@export var world_max := Layout.HALF

var flight_state: int = FlightState.GROUNDED
var is_assisted_flight: bool = false
var _assisted_flight_target := Vector3.ZERO
var _safe_land_target := Vector3.ZERO
var _state_timer: float = 0.0
var _trail_timer: float = 0.0
var _ripple_timer: float = 0.0
var _step_timer: float = 0.0
var _prev_pos := Vector3.ZERO
var _shallow_hold_timer: float = 0.0
var _ouch_invuln_timer: float = 0.0
var _knockback_vel := Vector3.ZERO

# Scripted input override for automated acceptance tests & demos
var test_input_override: Vector2 = Vector2.ZERO
var use_test_input: bool = false

var animator: MiraAnimator
var tree_assist: TreeAssist
var hammer: HammerController
var vfx: VFXManager
var shadow_blob: MeshInstance3D
var shadow_mat: StandardMaterial3D
var ground_collision_shape: CollisionShape3D
var _flight_toggle_cooldown: float = 0.0

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 # World solids + river barrier when grounded

	# Rounded player capsule collider
	ground_collision_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.35
	ground_collision_shape.shape = cap
	ground_collision_shape.position = Vector3(0, 0.68, 0)
	add_child(ground_collision_shape)

	if "--cartoon-motion" in OS.get_cmdline_user_args():
		var motion := load("res://scripts/player/cartoon_motion.gd") as Script
		if motion and motion.can_instantiate():
			animator = motion.new()
	if animator == null:
		animator = MiraAnimator.new()
	animator.name = "MiraAnimator"
	add_child(animator)

	tree_assist = TreeAssist.new()
	tree_assist.name = "TreeAssist"
	add_child(tree_assist)

	hammer = HammerController.new()
	hammer.name = "HammerController"
	add_child(hammer)

	# Ground-projected soft shadow blob (stays on ground even during flight!)
	shadow_blob = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.58
	cyl.bottom_radius = 0.58
	cyl.height = 0.02
	shadow_blob.mesh = cyl
	shadow_mat = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.10, 0.16, 0.12, 0.36)
	shadow_blob.material_override = shadow_mat
	shadow_blob.top_level = true
	add_child(shadow_blob)

	_prev_pos = global_position

var boundary: Node3D

func setup_world_refs(p_vfx: VFXManager) -> void:
	boundary = preload("res://scripts/world/play_boundary.gd").new()
	boundary.name = "PlayBoundary"
	add_child(boundary)
	boundary.top_level = true
	boundary.global_transform = Transform3D.IDENTITY
	boundary.setup(self,world_min,world_max,not allow_powers)
	vfx = p_vfx
	hammer.setup(self, animator, vfx)

func _unhandled_input(event: InputEvent) -> void:
	if not allow_powers:
		return
	if event is InputEventKey and event.echo:
		return # Ignore key-repeat for power toggles!
	if event.is_action_pressed("toggle_flight"):
		toggle_flight_manual()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fire_lightning"):
		fire_lightning_manual()
		get_viewport().set_input_as_handled()

func toggle_flight_manual() -> void:
	if not allow_powers:
		return
	if _flight_toggle_cooldown > 0.0:
		return
	_flight_toggle_cooldown = 0.28
	is_assisted_flight = false
	if flight_state == FlightState.GROUNDED:
		_start_takeoff(false)
	elif flight_state == FlightState.FLYING or flight_state == FlightState.TAKING_OFF:
		_request_landing()
	elif flight_state == FlightState.SAFE_LANDING_SEARCH:
		# Cancel landing search and stay hovering!
		_set_flight_state(FlightState.FLYING)

func fire_lightning_manual() -> bool:
	if not allow_powers:
		return false
	return hammer.trigger_manual_fire()

func on_creature_ouch(attacker_pos: Vector3) -> void:
	# Playful "Ouch!" reaction — NO HP bar on Mira, NEVER dies! Just turns red & hops back!
	if _ouch_invuln_timer > 0.0:
		return
	_ouch_invuln_timer = 1.25
	var away := Vector3(global_position.x - attacker_pos.x, 0.0, global_position.z - attacker_pos.z)
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.BACK
	_knockback_vel = away * 7.5
	if animator:
		animator.trigger_ouch(0.50)
	AudioManager.play_sfx("impact_soft_heavy_000", 0.9, 1.15)
	if vfx:
		vfx.spawn_burst(global_position + Vector3(0, 0.85, 0), [Color(1.0, 0.25, 0.22), Color(1.0, 0.65, 0.25)], 12, 3.2, 0.45, 0.08, 2.2)

func _start_takeoff(assisted: bool, target_land: Vector3 = Vector3.ZERO) -> void:
	is_assisted_flight = assisted
	_assisted_flight_target = target_land
	_set_flight_state(FlightState.TAKING_OFF)
	_state_timer = 0.22
	GameState.total_takeoffs += 1
	collision_mask = 0 # Fly freely above river, bushes, rocks, fences, and trees!
	AudioManager.play_sfx("takeoff_whoosh", 0.9)
	if not assisted:
		AudioManager.queue_dialogue("takeoff", 1, 12.0)
	if vfx:
		vfx.spawn_takeoff_swirl(Vector3(global_position.x, 0.05, global_position.z))
	tree_assist.reset()

func _request_landing() -> void:
	if _is_ground_safe_to_land(global_position):
		_set_flight_state(FlightState.LANDING)
	else:
		var safe := _find_nearest_safe_landing(global_position)
		if safe != Vector3.INF:
			_safe_land_target = safe
			_set_flight_state(FlightState.SAFE_LANDING_SEARCH)
			if vfx:
				vfx.spawn_ring(Vector3(safe.x, 0.06, safe.z), Color(0.45, 0.95, 0.55, 0.9), 0.3, 1.35, 0.85)
		else:
			# No safe spot nearby -> stay hovering calmly!
			_set_flight_state(FlightState.FLYING)

func _set_flight_state(st: int) -> void:
	if flight_state == st:
		return
	flight_state = st
	AudioManager.set_flight_hum(st == FlightState.FLYING or st == FlightState.SAFE_LANDING_SEARCH)
	flight_state_changed.emit(st)

func _get_raw_input_vec() -> Vector2:
	if use_test_input:
		return test_input_override
	var v := Vector2.ZERO
	if Input.is_action_pressed("move_right"):
		v.x += 1.0
	if Input.is_action_pressed("move_left"):
		v.x -= 1.0
	if Input.is_action_pressed("move_down"):
		v.y += 1.0
	if Input.is_action_pressed("move_up"):
		v.y -= 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v

func _physics_process(delta: float) -> void:
	if _flight_toggle_cooldown > 0.0:
		_flight_toggle_cooldown = maxf(0.0, _flight_toggle_cooldown - delta)
	if _ouch_invuln_timer > 0.0:
		_ouch_invuln_timer = maxf(0.0, _ouch_invuln_timer - delta)
	if _knockback_vel.length_squared() > 0.05:
		global_position.x += _knockback_vel.x * delta
		global_position.z += _knockback_vel.z * delta
		_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, clampf(delta * 9.0, 0.0, 1.0))

	var raw_2d := _get_raw_input_vec()
	var raw_dir := Vector3(raw_2d.x, 0.0, raw_2d.y)
	# A held key against a limit must not keep walking or start a tree detour.
	if (position.x <= world_min.x and raw_dir.x < 0) or (position.x >= world_max.x and raw_dir.x > 0):
		raw_dir.x = 0
	if (position.z <= world_min.y and raw_dir.z < 0) or (position.z >= world_max.y and raw_dir.z > 0):
		raw_dir.z = 0
	if raw_dir.length_squared() > 0.01:
		raw_dir = raw_dir.normalized()
		if not GameState.has_started_move:
			GameState.has_started_move = true
			first_move_started.emit()

	var disp := global_position - _prev_pos
	_prev_pos = global_position

	match flight_state:
		FlightState.GROUNDED:
			_process_grounded(raw_dir, disp, delta)
		FlightState.TAKING_OFF:
			_process_taking_off(raw_dir, delta)
		FlightState.FLYING:
			_process_flying(raw_dir, delta)
		FlightState.SAFE_LANDING_SEARCH:
			_process_safe_landing_search(raw_dir, delta)
		FlightState.LANDING:
			_process_landing(delta)

	# Keep inside world bounds
	global_position.x = clampf(global_position.x, world_min.x, world_max.x)
	global_position.z = clampf(global_position.z, world_min.y, world_max.y)

	if boundary:
		boundary.contact(global_position, world_min, world_max, raw_2d)
	# Update ground shadow blob
	_update_shadow()
	# Update animator flags
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var max_spd := fly_speed if flight_state != FlightState.GROUNDED else walk_speed
	animator.move_speed_ratio = clampf(horiz_speed / max_spd, 0.0, 1.0)
	animator.is_flying = flight_state == FlightState.FLYING or flight_state == FlightState.SAFE_LANDING_SEARCH
	animator.is_taking_off = flight_state == FlightState.TAKING_OFF
	animator.is_landing = flight_state == FlightState.LANDING

func _process_grounded(raw_dir: Vector3, disp: Vector3, delta: float) -> void:
	global_position.y = 0.0
	var move_dir := raw_dir
	if allow_powers:
		move_dir = tree_assist.compute_assisted_direction(self, raw_dir, disp, walk_speed, delta, vfx, animator)
		# Check shallow crossing assisted flight (Section 8)
		_check_shallow_crossing_assist(raw_dir, delta)
		# Offer assisted flight over stubborn obstacle after long blocked intent (Section 9.6)
		if tree_assist.wants_assisted_flight and raw_dir.length_squared() > 0.01:
			var land_probe := global_position + raw_dir * 4.8
			if _is_ground_safe_to_land(land_probe):
				_start_takeoff(true, land_probe)
				return

	if move_dir.length_squared() > 0.01:
		velocity.x = move_dir.x * walk_speed
		velocity.z = move_dir.z * walk_speed
		velocity.y = 0.0
		var target_yaw := atan2(move_dir.x, move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 13.0, 0.0, 1.0))
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.30
			_play_footstep()
	else:
		# Prompt stop on release!
		velocity = Vector3.ZERO

	move_and_slide()
	global_position.y = 0.0

func _process_taking_off(raw_dir: Vector3, delta: float) -> void:
	_state_timer -= delta
	if _state_timer > 0.0:
		velocity = Vector3.ZERO
		return
	global_position.y = move_toward(global_position.y, flight_altitude, delta * 9.5)
	if raw_dir.length_squared() > 0.01:
		velocity.x = raw_dir.x * (fly_speed * 0.5)
		velocity.z = raw_dir.z * (fly_speed * 0.5)
		global_position.x += velocity.x * delta
		global_position.z += velocity.z * delta
	if global_position.y >= flight_altitude - 0.05:
		global_position.y = flight_altitude
		_set_flight_state(FlightState.FLYING)

func _process_flying(raw_dir: Vector3, delta: float) -> void:
	# Gentle hover bob
	var hover_y := flight_altitude + sin(Time.get_ticks_msec() * 0.004) * 0.14
	global_position.y = lerpf(global_position.y, hover_y, clampf(delta * 6.0, 0.0, 1.0))

	if is_assisted_flight:
		# Yield immediately if child steers in a different direction!
		var to_dest := Vector3(_assisted_flight_target.x - global_position.x, 0.0, _assisted_flight_target.z - global_position.z)
		if raw_dir.length_squared() > 0.01 and to_dest.length() > 0.5 and raw_dir.dot(to_dest.normalized()) < 0.2:
			is_assisted_flight = false
		else:
			if to_dest.length() < 0.65:
				is_assisted_flight = false
				_request_landing()
				return
			var dir := to_dest.normalized()
			velocity = dir * (fly_speed * 0.85)
			global_position.x += velocity.x * delta
			global_position.z += velocity.z * delta
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 10.0, 0.0, 1.0))
	else:
		if raw_dir.length_squared() > 0.01:
			velocity.x = raw_dir.x * fly_speed
			velocity.z = raw_dir.z * fly_speed
			velocity.y = 0.0
			var target_yaw := atan2(raw_dir.x, raw_dir.z)
			var diff := wrapf(target_yaw - rotation.y, -PI, PI)
			animator.bank_angle = clampf(diff * 2.2, -1.0, 1.0)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))
			global_position.x += velocity.x * delta
			global_position.z += velocity.z * delta
		else:
			# Hover cleanly in place on release!
			velocity = Vector3.ZERO
			animator.bank_angle = lerpf(animator.bank_angle, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	# Flight sparkle trail
	_trail_timer -= delta
	if _trail_timer <= 0.0 and Vector2(velocity.x, velocity.z).length() > 1.0:
		_trail_timer = 0.09 if GameState.reduced_motion else 0.05
		if vfx:
			vfx.spawn_flight_trail_dot(global_position + Vector3(0, 0.6, 0))

	# Water ripples when flying over Crystal River!
	_ripple_timer -= delta
	if _ripple_timer <= 0.0 and _is_over_water(global_position):
		_ripple_timer = 0.28
		if vfx:
			vfx.spawn_ring(Vector3(global_position.x, 0.06, global_position.z), Color(0.85, 0.96, 1.0, 0.78), 0.35, 2.3, 0.75)
		AudioManager.play_sfx("water_splash", 0.38, randf_range(0.95, 1.15))
		GameState.register_reaction("flight_water_ripples")

func _process_safe_landing_search(raw_dir: Vector3, delta: float) -> void:
	# Allow steering override!
	if raw_dir.length_squared() > 0.01:
		_set_flight_state(FlightState.FLYING)
		return
	var to_safe := Vector3(_safe_land_target.x - global_position.x, 0.0, _safe_land_target.z - global_position.z)
	if to_safe.length() < 0.45:
		_set_flight_state(FlightState.LANDING)
		return
	var dir := to_safe.normalized()
	velocity = dir * (fly_speed * 0.75)
	global_position.x += velocity.x * delta
	global_position.z += velocity.z * delta
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 10.0, 0.0, 1.0))

func _process_landing(delta: float) -> void:
	velocity = Vector3.ZERO
	global_position.y = move_toward(global_position.y, 0.0, delta * 9.5)
	if global_position.y <= 0.02:
		global_position.y = 0.0
		collision_mask = 1
		_set_flight_state(FlightState.GROUNDED)
		AudioManager.play_sfx("land_soft", 0.85)
		if vfx:
			vfx.spawn_ring(Vector3(global_position.x, 0.05, global_position.z), Color(0.55, 0.92, 0.48, 0.8), 0.35, 2.0, 0.48)
			vfx.spawn_burst(global_position + Vector3(0, 0.15, 0), [Color(1.0, 0.92, 0.55), Color(0.55, 0.92, 0.48)], 10, 2.2, 0.45, 0.07, 1.6)
		GameState.register_reaction("landing_grass_ring")

func _update_shadow() -> void:
	if not shadow_blob:
		return
	shadow_blob.global_position = Vector3(global_position.x, 0.04, global_position.z)
	var alt_ratio := clampf(global_position.y / flight_altitude, 0.0, 1.0)
	var s := lerpf(1.0, 0.62, alt_ratio)
	shadow_blob.scale = Vector3(s, 1.0, s)
	shadow_mat.albedo_color.a = lerpf(0.38, 0.16, alt_ratio)

func _is_over_water(pos: Vector3) -> bool:
	for w in get_tree().get_nodes_in_group("water_zones"):
		if w.has_method("contains_xz") and w.call("contains_xz", pos.x, pos.z):
			return true
	return false

func _is_on_bridge(pos: Vector3) -> bool:
	for b in get_tree().get_nodes_in_group("bridges"):
		if b.has_method("contains_xz") and b.call("contains_xz", pos.x, pos.z):
			return true
	return false

func _is_ground_safe_to_land(pos: Vector3) -> bool:
	if _is_over_water(pos) and not _is_on_bridge(pos):
		return false
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var shape := SphereShape3D.new()
	shape.radius = 0.55
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.75, pos.z))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return space.intersect_shape(q, 1).is_empty()

func _find_nearest_safe_landing(origin: Vector3) -> Vector3:
	for radius in [1.6, 2.8, 4.2, 6.0, 8.2]:
		for i in range(12):
			var a := float(i) * TAU / 12.0
			var cand := Vector3(
				clampf(origin.x + cos(a) * radius, world_min.x + 1.0, world_max.x - 1.0),
				0.0,
				clampf(origin.z + sin(a) * radius, world_min.y + 1.0, world_max.y - 1.0)
			)
			if _is_ground_safe_to_land(cand):
				return cand
	return Vector3.INF

func _check_shallow_crossing_assist(raw_dir: Vector3, delta: float) -> void:
	if raw_dir.length_squared() < 0.01:
		_shallow_hold_timer = 0.0
		return
	var probe := global_position + raw_dir * 1.4
	if _is_over_water(probe) and not _is_on_bridge(probe):
		_shallow_hold_timer += delta * GameState.assist_strength
		if _shallow_hold_timer >= 0.45:
			# Find far bank along raw_dir
			for d in [5.5, 6.8, 8.0, 9.2]:
				var far: Vector3 = global_position + raw_dir * float(d)
				if _is_ground_safe_to_land(far):
					_shallow_hold_timer = 0.0
					_start_takeoff(true, far)
					return
	else:
		_shallow_hold_timer = 0.0

func _play_footstep() -> void:
	if _is_on_bridge(global_position):
		AudioManager.play_sfx("impact_wood_light_001", 0.55, randf_range(0.95, 1.12))
		GameState.register_reaction("bridge_wood_footsteps")
	else:
		AudioManager.play_sfx("footstep_snow_000", 0.32, randf_range(1.15, 1.35))
		GameState.register_reaction("grass_rustle")
