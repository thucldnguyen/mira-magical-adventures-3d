class_name HammerController
extends Node

signal lightning_fired(target_node: Node3D, impact_pos: Vector3)

@export var creature_range: float = 11.5
@export var prop_range: float = 8.5
@export var charge_duration: float = 0.25
@export var cooldown_duration: float = 0.65
@export var assist_pause_time: float = 0.55

var is_charging: bool = false
var _charge_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _swing_timer: float = 0.0
var _locked_target: Node3D = null
var _fallback_pos: Vector3 = Vector3.ZERO
var _assist_timer: float = 0.0
var _assist_candidate: Node3D = null

var mira: CharacterBody3D
var animator: MiraAnimator
var vfx: VFXManager

func setup(p_mira: CharacterBody3D, p_animator: MiraAnimator, p_vfx: VFXManager) -> void:
	mira = p_mira
	animator = p_animator
	vfx = p_vfx

func can_fire() -> bool:
	return not is_charging and _cooldown_timer <= 0.0

func trigger_manual_fire() -> bool:
	if not can_fire():
		return false
	var target := _find_best_target()
	_begin_charge(target)
	return true

func _begin_charge(target: Node3D) -> void:
	is_charging = true
	_charge_timer = charge_duration
	_locked_target = target
	var fwd := Vector3(sin(mira.rotation.y), 0.0, cos(mira.rotation.y))
	_fallback_pos = Vector3(mira.global_position.x, 0.4, mira.global_position.z) + fwd * 6.5

	# Turn Mira toward target automatically!
	if is_instance_valid(_locked_target):
		var to_t := _locked_target.global_position - mira.global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.01:
			mira.rotation.y = atan2(to_t.x, to_t.z)

	if animator:
		animator.set_hammer_state("charge")
		animator.set_crystal_glow(4.5)
	AudioManager.play_sfx("hammer_charge", 0.9)
	if vfx and animator and animator.hammer_emit_point:
		vfx.spawn_charge(animator.hammer_emit_point, charge_duration)

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)

	if _swing_timer > 0.0:
		_swing_timer -= delta
		if _swing_timer <= 0.0 and animator:
			animator.set_hammer_state("idle")
			animator.set_crystal_glow(1.2)

	if is_charging:
		# Track moving target gently while charging (never freezes Mira's movement!)
		if is_instance_valid(_locked_target):
			var to_t := _locked_target.global_position - mira.global_position
			to_t.y = 0.0
			if to_t.length_squared() > 0.01:
				mira.rotation.y = lerp_angle(mira.rotation.y, atan2(to_t.x, to_t.z), clampf(delta * 14.0, 0.0, 1.0))
		_charge_timer -= delta
		if _charge_timer <= 0.0:
			_execute_strike()
	else:
		_update_assisted_casting(delta)

func _execute_strike() -> void:
	is_charging = false
	_cooldown_timer = cooldown_duration
	_swing_timer = 0.36
	GameState.total_lightning_casts += 1

	if animator:
		animator.set_hammer_state("swing")
		animator.set_crystal_glow(3.2)

	var emit_node: Node3D = animator.hammer_emit_point if (animator and animator.hammer_emit_point) else mira
	var impact_pos := _fallback_pos
	var valid_target: Node3D = null
	if is_instance_valid(_locked_target):
		valid_target = _locked_target
		impact_pos = valid_target.global_position

	# Spawn live-anchored branching lightning bolt + impact ring + sound!
	if vfx:
		vfx.spawn_lightning_bolt(emit_node, valid_target, impact_pos + Vector3(0, 0.4, 0), 0.34)
		vfx.spawn_ring(Vector3(impact_pos.x, 0.05, impact_pos.z), Color(0.32, 0.88, 1.0, 0.92), 0.35, 2.8, 0.5)
		vfx.spawn_burst(impact_pos + Vector3(0, 0.5, 0), [Color(0.55, 0.95, 1.0), Color(1.0, 0.90, 0.35), Color(1.0, 1.0, 1.0)], 18, 4.4, 0.65, 0.09, 2.8)
	AudioManager.play_sfx("lightning_strike", 0.95, randf_range(0.95, 1.06))

	# Apply world state change (never harms rabbits or Mother Rabbit!)
	if valid_target and valid_target.has_method("on_lightning_hit"):
		valid_target.call("on_lightning_hit", mira)
	else:
		# Harmless shower of stars ahead + happy reaction from nearby rabbits!
		if vfx:
			vfx.spawn_burst(impact_pos + Vector3(0, 0.8, 0), [Color(1.0, 0.92, 0.35), Color(0.98, 0.55, 0.88), Color(0.45, 0.92, 1.0)], 22, 3.6, 0.85, 0.11, 3.5)
		for r in get_tree().get_nodes_in_group("rabbits"):
			if r is Node3D and r.global_position.distance_to(impact_pos) < 8.0 and r.has_method("on_harmless_magic_nearby"):
				r.call("on_harmless_magic_nearby")

	lightning_fired.emit(valid_target, impact_pos)
	_locked_target = null

func _find_best_target() -> Node3D:
	if not is_instance_valid(mira):
		return null
	var mpos := mira.global_position
	# Priority 1: Active (untransformed) troublemakers
	var best_creature: Node3D = null
	var best_c_dist := creature_range
	for c in get_tree().get_nodes_in_group("troublemakers"):
		if c is Node3D and c.has_method("is_active_troublemaker") and c.call("is_active_troublemaker"):
			var d := Vector2(c.global_position.x - mpos.x, c.global_position.z - mpos.z).length()
			if d < best_c_dist:
				best_c_dist = d
				best_creature = c
	if best_creature:
		return best_creature

	# Priority 2: Reactive props (closed magic flowers, magic stones, mushrooms)
	var best_prop: Node3D = null
	var best_p_dist := prop_range
	for p in get_tree().get_nodes_in_group("lightning_reactors"):
		if p is Node3D and (not p.has_method("can_react_to_lightning") or p.call("can_react_to_lightning")):
			var d := Vector2(p.global_position.x - mpos.x, p.global_position.z - mpos.z).length()
			if d < best_p_dist:
				best_p_dist = d
				best_prop = p
	return best_prop

func _update_assisted_casting(delta: float) -> void:
	if not is_instance_valid(mira) or not can_fire():
		_assist_timer = 0.0
		return
	var mpos := mira.global_position
	var candidate: Node3D = null
	var min_d := 6.8

	# Check nearby active troublemaker first
	for c in get_tree().get_nodes_in_group("troublemakers"):
		if c is Node3D and c.has_method("is_active_troublemaker") and c.call("is_active_troublemaker"):
			var d := Vector2(c.global_position.x - mpos.x, c.global_position.z - mpos.z).length()
			if d < 7.2 and d < min_d:
				min_d = d
				candidate = c

	# Otherwise check closed magic flower (for delightful first-30-seconds discovery!)
	if candidate == null and GameState.has_started_move:
		for f in get_tree().get_nodes_in_group("assist_flowers"):
			if f is Node3D and f.has_method("can_assist_bloom") and f.call("can_assist_bloom"):
				var d := Vector2(f.global_position.x - mpos.x, f.global_position.z - mpos.z).length()
				if d < 4.8:
					candidate = f
					break

	if candidate != null:
		# Glow the hammer crystal as visual cue!
		if animator:
			animator.set_crystal_glow(2.8 + sin(Time.get_ticks_msec() * 0.012) * 0.8)
		var speed_xz := Vector2(mira.velocity.x, mira.velocity.z).length()
		if speed_xz < 1.2:
			if _assist_candidate == candidate:
				_assist_timer += delta * GameState.assist_strength
				if _assist_timer >= assist_pause_time:
					_assist_timer = 0.0
					_assist_candidate = null
					AudioManager.queue_dialogue("hammer", 2, 10.0)
					_begin_charge(candidate)
			else:
				_assist_candidate = candidate
				_assist_timer = 0.0
		else:
			_assist_timer = maxf(0.0, _assist_timer - delta)
	else:
		_assist_candidate = null
		_assist_timer = 0.0
		if animator and _swing_timer <= 0.0:
			animator.set_crystal_glow(1.2)
