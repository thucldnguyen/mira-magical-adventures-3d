class_name TreeAssist
extends Node

# Highest usability priority (Section 9):
# Solves a 3-year-old holding or tapping one arrow squarely into a tree, rock, or fence.

@export var blocked_threshold_sec: float = 0.48
@export var flight_offer_threshold_sec: float = 1.65
@export var tap_memory_sec: float = 0.65
@export var min_progress_ratio: float = 0.28
@export var probe_distance: float = 2.6

var blocked_time: float = 0.0
var committed_side: int = 0 # -1 = left of intent, +1 = right of intent, 0 = none
var last_intent_dir: Vector3 = Vector3.ZERO
var tap_decay_timer: float = 0.0
var _bump_cooldown: float = 0.0
var _footprint_cooldown: float = 0.0
var is_detouring: bool = false
var wants_assisted_flight: bool = false

func reset() -> void:
	blocked_time = 0.0
	committed_side = 0
	is_detouring = false
	wants_assisted_flight = false

func compute_assisted_direction(
	body: CharacterBody3D,
	raw_input_dir: Vector3,
	actual_displacement: Vector3,
	expected_speed: float,
	delta: float,
	vfx: VFXManager,
	animator: MiraAnimator
) -> Vector3:
	_bump_cooldown = maxf(0.0, _bump_cooldown - delta)
	_footprint_cooldown = maxf(0.0, _footprint_cooldown - delta)
	wants_assisted_flight = false

	# No input -> stop immediately, never coast, but keep brief tap history for repeated same-direction taps!
	if raw_input_dir.length_squared() < 0.01:
		is_detouring = false
		if tap_decay_timer > 0.0:
			tap_decay_timer -= delta
			if tap_decay_timer <= 0.0:
				blocked_time = 0.0
				committed_side = 0
		return Vector3.ZERO

	# If player changed direction significantly, cancel detour immediately!
	if last_intent_dir.length_squared() > 0.01 and raw_input_dir.dot(last_intent_dir) < 0.7:
		reset()
	last_intent_dir = raw_input_dir
	tap_decay_timer = tap_memory_sec

	# Check whether Mira actually made forward progress along her requested direction
	var expected_step := expected_speed * delta
	var forward_progress := actual_displacement.dot(raw_input_dir)
	var is_blocked := expected_step > 0.001 and (forward_progress < expected_step * min_progress_ratio)

	# Check collision feedback on first contact
	if body.get_slide_collision_count() > 0 and is_blocked:
		var col := body.get_slide_collision(0)
		var collider := col.get_collider()
		if _bump_cooldown <= 0.0:
			_bump_cooldown = 0.9
			_handle_contact_reaction(collider, col.get_position(), vfx, animator)

	var effective_threshold := blocked_threshold_sec / clampf(GameState.assist_strength, 0.5, 1.5)

	if is_blocked:
		blocked_time += delta
	else:
		# If currently detouring, check if straight path ahead is now clear!
		if committed_side != 0:
			if _is_path_clear(body, raw_input_dir, 1.4):
				blocked_time = maxf(0.0, blocked_time - delta * 4.0)
				if blocked_time <= 0.05:
					reset()
		else:
			blocked_time = maxf(0.0, blocked_time - delta * 3.0)

	# Not blocked long enough yet -> let natural physics sliding handle glancing angles
	if blocked_time < effective_threshold and committed_side == 0:
		is_detouring = false
		return raw_input_dir

	# Probe left and right perpendicular directions to pick the shortest safe detour side
	if committed_side == 0:
		committed_side = _choose_best_detour_side(body, raw_input_dir)
		if committed_side != 0:
			GameState.total_tree_detours += 1

	if committed_side != 0:
		is_detouring = true
		var perp := Vector3(-raw_input_dir.z, 0.0, raw_input_dir.x) * float(committed_side)
		# Blend perpendicular + slight forward bias so Mira arcs smoothly around the trunk/rock
		var steer := (perp * 0.85 + raw_input_dir * 0.35).normalized()
		# If even the detour is blocked for a long time, offer footprints + assisted flight
		if blocked_time > flight_offer_threshold_sec:
			_offer_footprints_or_flight(body, raw_input_dir, perp, vfx)
		return steer
	else:
		# No short safe detour found -> show sparkling footprints + spoken hint + offer assisted flight
		is_detouring = false
		var perp := Vector3(-raw_input_dir.z, 0.0, raw_input_dir.x)
		_offer_footprints_or_flight(body, raw_input_dir, perp, vfx)
		return raw_input_dir

func _handle_contact_reaction(collider: Object, hit_pos: Vector3, vfx: VFXManager, animator: MiraAnimator) -> void:
	if animator:
		animator.trigger_bump(0.32)
	if collider and collider.has_method("on_player_bump"):
		collider.call("on_player_bump", hit_pos)
	else:
		AudioManager.play_sfx("impact_wood_light_000", 0.6, randf_range(0.92, 1.08))
		if vfx:
			vfx.spawn_burst(hit_pos + Vector3(0, 0.6, 0), [Color(1.0, 0.92, 0.45), Color(0.65, 0.95, 0.55)], 6, 1.8, 0.4, 0.06, 1.5)

func _choose_best_detour_side(body: CharacterBody3D, dir: Vector3) -> int:
	var left_dir := Vector3(-dir.z, 0.0, dir.x)
	var right_dir := -left_dir
	var left_score := _evaluate_side_clearance(body, dir, left_dir)
	var right_score := _evaluate_side_clearance(body, dir, right_dir)
	if left_score <= 0.0 and right_score <= 0.0:
		return 0
	return 1 if left_score >= right_score else -1

func _evaluate_side_clearance(body: CharacterBody3D, forward: Vector3, side: Vector3) -> float:
	var space := body.get_world_3d().direct_space_state
	if space == null:
		return 0.0
	var shape := SphereShape3D.new()
	shape.radius = 0.42
	# Check step sideways (1.2m and 2.1m), then forward beyond obstacle (1.8m)
	for dist in [1.15, 1.95, probe_distance]:
		var d_f: float = float(dist)
		var side_pt: Vector3 = body.global_position + side * d_f + Vector3(0, 0.6, 0)
		var q1 := PhysicsShapeQueryParameters3D.new()
		q1.shape = shape
		q1.transform = Transform3D(Basis.IDENTITY, side_pt)
		q1.collision_mask = 1 # World solids & water
		q1.exclude = [body.get_rid()]
		if not space.intersect_shape(q1, 1).is_empty():
			continue
		var beyond_pt: Vector3 = side_pt + forward * 1.9
		var q2 := PhysicsShapeQueryParameters3D.new()
		q2.shape = shape
		q2.transform = Transform3D(Basis.IDENTITY, beyond_pt)
		q2.collision_mask = 1
		q2.exclude = [body.get_rid()]
		if space.intersect_shape(q2, 1).is_empty():
			# Prefer shorter detour!
			return 4.0 - d_f
	return 0.0

func _is_path_clear(body: CharacterBody3D, dir: Vector3, dist: float) -> bool:
	var space := body.get_world_3d().direct_space_state
	if space == null:
		return true
	var shape := SphereShape3D.new()
	shape.radius = 0.42
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, body.global_position + dir * dist + Vector3(0, 0.6, 0))
	q.collision_mask = 1
	q.exclude = [body.get_rid()]
	return space.intersect_shape(q, 1).is_empty()

func _offer_footprints_or_flight(body: CharacterBody3D, forward: Vector3, perp: Vector3, vfx: VFXManager) -> void:
	if _footprint_cooldown <= 0.0:
		_footprint_cooldown = 3.2
		if vfx:
			vfx.spawn_footprints(body.global_position, body.global_position + perp * 2.4 + forward * 1.4, 5)
		AudioManager.queue_dialogue("tree_detour", 1, 14.0)
	if blocked_time >= flight_offer_threshold_sec:
		wants_assisted_flight = true
