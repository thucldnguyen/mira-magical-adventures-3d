class_name RabbitCompanion
extends Node3D

@export var rabbit_id: String = "white"
@export var follow_speed: float = 5.6
@export var catchup_speed: float = 8.0

var home_slot_pos: Vector3 = Vector3.ZERO
var spawn_pos: Vector3 = Vector3.ZERO
var follow_offset: Vector3 = Vector3(-1.5, 0.0, 1.5)
var mira: Node3D
var vfx: VFXManager
var model_node: Node3D
var anim_player: AnimationPlayer
var nav_agent: NavigationAgent3D
var rescue_bubble: MeshInstance3D = null

var _time: float = 0.0
var _call_cooldown: float = 0.0
var _happy_timer: float = 0.0
var _stall_timer: float = 0.0
var _progress_window := 0.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _is_bubble_riding: bool = false
var _nav_update_timer: float = 0.0
var _current_anim: String = ""

func setup(p_id: String, p_spawn: Vector3, p_home_slot: Vector3, p_mira: Node3D, p_vfx: VFXManager, p_follow_offset: Vector3) -> void:
	rabbit_id = p_id
	spawn_pos = p_spawn
	home_slot_pos = p_home_slot
	mira = p_mira
	vfx = p_vfx
	follow_offset = p_follow_offset
	add_to_group("rabbits")

	var model_path := "res://assets/models/rabbit_%s.glb" % rabbit_id
	var scene := load(model_path) as PackedScene
	if scene:
		model_node = scene.instantiate() as Node3D
		# Real cartoon Cast Bunny is 2.1 units tall -> scale 0.56 = cute baby rabbit beside Mira!
		model_node.scale = Vector3.ONE * 0.56
		add_child(model_node)
		anim_player = _find_anim_player(model_node)
		if anim_player:
			for nm in anim_player.get_animation_list():
				var a := anim_player.get_animation(nm)
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
			_play_anim("Idle_A")

	nav_agent = NavigationAgent3D.new()
	nav_agent.path_desired_distance = 0.24
	nav_agent.target_desired_distance = 0.65
	nav_agent.radius = 0.45
	add_child(nav_agent)

	rescue_bubble = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.88
	sph.height = 1.76
	rescue_bubble.mesh = sph
	var bmat := StandardMaterial3D.new()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.75, 0.94, 1.0, 0.42)
	bmat.emission_enabled = true
	bmat.emission = Color(0.60, 0.92, 1.0)
	bmat.emission_energy_multiplier = 0.65
	rescue_bubble.material_override = bmat
	rescue_bubble.position = Vector3(0, 0.75, 0)
	rescue_bubble.visible = false
	add_child(rescue_bubble)

	sync_position_from_state()
	_last_check_pos = global_position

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
	anim_player.play(anim_name, 0.15)

func sync_position_from_state() -> void:
	var st := GameState.get_rabbit_state(rabbit_id)
	if st == GameState.RabbitState.HOME:
		global_position = home_slot_pos
	elif st == GameState.RabbitState.FOLLOWING and is_instance_valid(mira):
		global_position = Vector3(mira.global_position.x, 0.0, mira.global_position.z) + follow_offset
	elif st == GameState.RabbitState.RETURNING_HOME:
		global_position = spawn_pos.lerp(home_slot_pos, 0.55)
		global_position.y = 0.0
	else:
		global_position = spawn_pos

func send_home() -> void:
	var st := GameState.get_rabbit_state(rabbit_id)
	if st == GameState.RabbitState.FOLLOWING:
		GameState.set_rabbit_state(rabbit_id, GameState.RabbitState.RETURNING_HOME)
		_stall_timer = 0.0

func on_harmless_magic_nearby() -> void:
	_happy_timer = 1.5
	AudioManager.play_sfx("rabbit_hop", 0.55, randf_range(1.15, 1.35))
	GameState.register_reaction("rabbit_happy_magic")

func _physics_process(delta: float) -> void:
	_time += delta
	_call_cooldown = maxf(0.0, _call_cooldown - delta)
	_happy_timer = maxf(0.0, _happy_timer - delta)

	var st := GameState.get_rabbit_state(rabbit_id)
	var is_moving := false

	match st:
		GameState.RabbitState.GUARDED:
			_process_guarded(delta)
		GameState.RabbitState.AVAILABLE:
			_process_available(delta)
		GameState.RabbitState.FOLLOWING:
			is_moving = _process_following(delta)
		GameState.RabbitState.RETURNING_HOME:
			is_moving = _process_returning_home(delta)
		GameState.RabbitState.HOME:
			_process_home(delta)

	# Drive real KayKit animations on the 3D cartoon bunny!
	if _is_bubble_riding:
		_play_anim("Jump_Full_Short", 0.7)
	elif is_moving:
		_play_anim("Running_A", 1.25)
	elif _happy_timer > 0.0 or st == GameState.RabbitState.HOME:
		_play_anim("Cheer" if _happy_timer > 0.0 else "Waving", 1.0)
	elif st == GameState.RabbitState.GUARDED:
		_play_anim("Waving", 1.35)
	else:
		_play_anim("Idle_A", 1.0)

func _process_guarded(_delta: float) -> void:
	if is_instance_valid(mira):
		var d := Vector2(mira.global_position.x - global_position.x, mira.global_position.z - global_position.z).length()
		if d < 10.5 and _call_cooldown <= 0.0:
			_call_cooldown = 16.0
			AudioManager.queue_dialogue("discovery_" + rabbit_id, 2, 12.0)

func _process_available(_delta: float) -> void:
	if not is_instance_valid(mira):
		return
	var d := Vector2(mira.global_position.x - global_position.x, mira.global_position.z - global_position.z).length()
	if d < 3.6:
		GameState.set_rabbit_state(rabbit_id, GameState.RabbitState.FOLLOWING)
		if vfx:
			vfx.spawn_rescue(global_position + Vector3.UP*0.85)
		_happy_timer = 1.6
		AudioManager.play_sfx("rabbit_hop", 0.85, 1.15)
		AudioManager.queue_dialogue("rabbit_thanks", 3, 2.0)

func _process_following(delta: float) -> bool:
	if not is_instance_valid(mira):
		return false
	var target_xz := Vector3(mira.global_position.x + follow_offset.x, 0.0, mira.global_position.z + follow_offset.z)
	var dist := Vector2(target_xz.x - global_position.x, target_xz.z - global_position.z).length()
	if dist < 1.2 and not _is_bubble_riding:
		_is_bubble_riding = false
		rescue_bubble.visible = false
		_stall_timer = 0.0
		return false
	return _navigate_toward(target_xz, delta, catchup_speed if dist > 7.0 else follow_speed, false)

func _process_returning_home(delta: float) -> bool:
	var dist := Vector2(home_slot_pos.x - global_position.x, home_slot_pos.z - global_position.z).length()
	if dist < 0.85:
		global_position = home_slot_pos
		_is_bubble_riding = false
		rescue_bubble.visible = false
		GameState.set_rabbit_state(rabbit_id, GameState.RabbitState.HOME)
		_happy_timer = 2.8
		if vfx:
			vfx.spawn_burst(global_position + Vector3(0, 0.8, 0), [Color(1.0, 0.88, 0.32), Color(1.0, 0.50, 0.72), Color(0.55, 0.95, 0.65)], 18, 3.2, 0.85, 0.10, 3.2)
		return false
	return _navigate_toward(home_slot_pos, delta, catchup_speed * 0.95, true)

func _process_home(delta: float) -> void:
	var orbit := home_slot_pos + Vector3(cos(_time * 1.1 + float(rabbit_id.length())) * 0.32, 0.0, sin(_time * 1.1) * 0.32)
	global_position = global_position.lerp(orbit, clampf(delta * 3.0, 0.0, 1.0))

func _navigate_toward(dest: Vector3, delta: float, spd: float, is_returning: bool) -> bool:
	var nav_map := nav_agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return false
	if _is_bubble_riding or _nav_update_timer <= delta:
		dest = NavigationServer3D.map_get_closest_point(nav_map, dest)
		if not is_returning and global_position.distance_to(dest) < 0.7 and not _is_bubble_riding:
			_stall_timer = 0
			return false
	if _is_bubble_riding:
		rescue_bubble.visible = true
		var to_d := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
		if to_d.length() < 0.55:
			_is_bubble_riding = false
			rescue_bubble.visible = false
			global_position = dest
			_nav_update_timer = 0
			return false
		var dir := to_d.normalized()
		global_position.x += dir.x * (spd * 1.25) * delta
		global_position.z += dir.z * (spd * 1.25) * delta
		global_position.y = lerpf(global_position.y, 1.65, clampf(delta * 5.0, 0.0, 1.0))
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 8.0, 0.0, 1.0))
		return true

	_nav_update_timer -= delta
	if _nav_update_timer <= 0.0:
		_nav_update_timer = 0.18
		var goal := dest
		if goal.distance_squared_to(nav_agent.target_position) > 0.04 or nav_agent.is_navigation_finished():
			nav_agent.target_position = goal

	# Measure displacement over a window, including frames with no path.
	# A direct step toward an unreachable destination can cross the river.
	_progress_window += delta
	if _progress_window >= 0.45:
		if global_position.distance_to(_last_check_pos) < 0.25:
			_stall_timer += _progress_window
		else:
			_stall_timer = 0.0
		_progress_window = 0.0
		_last_check_pos = global_position
		if _stall_timer > (1.8 if is_returning else 2.6):
			_stall_timer = 0.0
			_is_bubble_riding = true
			rescue_bubble.visible = true
			GameState.register_reaction("rabbit_bubble_rescue")
			return false

	var next_pt := nav_agent.get_next_path_position()
	if nav_agent.is_navigation_finished():
		return false
	next_pt.y = 0
	var step := next_pt - global_position
	if step.length_squared() < 0.0001:
		return false
	global_position = global_position.move_toward(next_pt, spd * delta)
	rotation.y = lerp_angle(rotation.y, atan2(step.x,step.z), clampf(delta * 10.0, 0.0, 1.0))
	return true
