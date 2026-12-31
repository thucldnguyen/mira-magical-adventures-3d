extends Node3D

# Rainbow Train Passenger — uses the approved rabbit_white.glb model family exclusively
# and plays ONLY its supplied baked KayKit animations (Idle_A, Walking_A, Waving, Cheer).
# NEVER sculpts, rigs, or manually poses animal bones!

const Props := preload("res://activities/train/train_props.gd")
const RABBIT_MODEL_PATH := "res://assets/models/rabbit_white.glb"

enum State {
	WAITING,
	FOLLOWING,
	BOARDED,
}

var passenger_id: String = ""
var rule_id: String = "color"
var trait_value: String = ""
var state: int = State.WAITING
var wait_pos: Vector3 = Vector3.ZERO
var base_scale: float = 0.64

var model_root: Node3D
var anim_player: AnimationPlayer
var _marker_root: Node3D
var _escort_ring: MeshInstance3D
var _current_anim: String = ""
var _follow_speed: float = 5.4
var _cheer_timer: float = 0.0

func setup(p_rule: String, p_trait: String, p_wait_pos: Vector3) -> void:
	rule_id = p_rule
	trait_value = p_trait
	passenger_id = p_trait
	wait_pos = p_wait_pos
	name = "Passenger_" + p_trait
	position = p_wait_pos
	state = State.WAITING

	base_scale = 0.64
	if rule_id == "size":
		base_scale = 0.46 if trait_value == "small" else 0.90

	var packed := load(RABBIT_MODEL_PATH) as PackedScene
	if packed:
		model_root = packed.instantiate() as Node3D
		model_root.scale = Vector3.ONE * base_scale
		add_child(model_root)
		anim_player = _find_anim_player(model_root)
		if anim_player:
			for nm in anim_player.get_animation_list():
				var a := anim_player.get_animation(nm)
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
			_play_anim("Idle_A")

	# Obvious ground escort ring (visible when following Mira!)
	_escort_ring = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.48 * (base_scale / 0.64)
	rm.outer_radius = 0.62 * (base_scale / 0.64)
	_escort_ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.88, 0.28)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.84, 0.22)
	rmat.emission_energy_multiplier = 1.4
	_escort_ring.material_override = rmat
	_escort_ring.position = Vector3(0.0, 0.04, 0.0)
	_escort_ring.visible = false
	_escort_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_escort_ring)

	_build_rule_marker()

func _build_rule_marker() -> void:
	_marker_root = Node3D.new()
	_marker_root.name = "RuleMarker"
	add_child(_marker_root)

	if rule_id == "color":
		# Prominent patterned hat sitting cleanly above the rabbit's head (clear of ears!)
		var hat := Props.build_patterned_hat(trait_value)
		hat.scale = Vector3.ONE * 0.76
		hat.position = Vector3(0.0, 1.05 * (base_scale / 0.64), 0.0)
		_marker_root.add_child(hat)
	elif rule_id == "shape":
		# Matching-color shaped suitcase held visibly at the rabbit's side
		var bag := Props.build_shaped_suitcase(trait_value)
		bag.scale = Vector3.ONE * 0.92
		bag.position = Vector3(0.58, 0.06, 0.24)
		_marker_root.add_child(bag)
	# In size mode: NO hat and NO suitcase — scale alone is the single visible cue!

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null

func _play_anim(anim_name: String, speed: float = 1.0) -> void:
	if not anim_player or not anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	anim_player.speed_scale = speed
	anim_player.play(anim_name, 0.14)

func get_current_animation_name() -> String:
	return _current_anim

func start_following() -> void:
	if state == State.BOARDED:
		return
	state = State.FOLLOWING
	if _escort_ring:
		_escort_ring.visible = true

func return_to_bench() -> void:
	if state == State.BOARDED:
		return
	state = State.WAITING
	position = wait_pos
	rotation.y = 0.0
	if _escort_ring:
		_escort_ring.visible = false
	_play_anim("Idle_A")

func board_into_window(seat_parent: Node3D) -> void:
	state = State.BOARDED
	if _escort_ring:
		_escort_ring.visible = false
	if get_parent() != seat_parent:
		if get_parent():
			get_parent().remove_child(self)
		seat_parent.add_child(self)
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	# Keep hat visible in window; tuck suitcase slightly closer so it stays framed beside the window
	if _marker_root and rule_id == "shape":
		for c in _marker_root.get_children():
			c.position = Vector3(0.46, 0.20, 0.18)
			c.scale = Vector3.ONE * 0.72
	_cheer_timer = 2.4
	if anim_player and anim_player.has_animation("Waving"):
		_play_anim("Waving", 1.0)
	elif anim_player and anim_player.has_animation("Cheer"):
		_play_anim("Cheer", 1.0)

func play_ride_cheer() -> void:
	if state != State.BOARDED:
		return
	_cheer_timer = 2.2
	if anim_player and anim_player.has_animation("Cheer"):
		_play_anim("Cheer", 1.15)
	elif anim_player and anim_player.has_animation("Waving"):
		_play_anim("Waving", 1.15)

func update_follow(delta: float, target_pos: Vector3, play_min: Vector2, play_max: Vector2) -> void:
	if state == State.BOARDED:
		if _cheer_timer > 0.0:
			_cheer_timer -= delta
			if _cheer_timer <= 0.0 and anim_player and anim_player.has_animation("Waving"):
				_play_anim("Waving", 0.9)
		return
	if state != State.FOLLOWING:
		_play_anim("Idle_A")
		return

	var to_target := Vector3(target_pos.x - position.x, 0.0, target_pos.z - position.z)
	var dist := to_target.length()
	var stop_dist := 1.28
	if dist > stop_dist:
		var dir := to_target / dist
		var step := minf(dist - stop_dist, _follow_speed * delta)
		position.x = clampf(position.x + dir.x * step, play_min.x, play_max.x)
		position.z = clampf(position.z + dir.z * step, play_min.y, play_max.y)
		var target_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))
		_play_anim("Walking_A", 1.15)
	else:
		# Wait calmly when Mira stops
		if dist > 0.15:
			var look_yaw := atan2(to_target.x, to_target.z)
			rotation.y = lerp_angle(rotation.y, look_yaw, clampf(delta * 6.0, 0.0, 1.0))
		_play_anim("Idle_A", 1.0)
