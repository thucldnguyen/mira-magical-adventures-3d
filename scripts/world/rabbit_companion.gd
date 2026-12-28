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
var nav_agent: NavigationAgent3D
var rescue_bubble: MeshInstance3D = null

var _time: float = 0.0
var _hop_phase: float = 0.0
var _call_cooldown: float = 0.0
var greeting_time := 0.0
var hug_time := 0.0
var _happy_timer: float = 0.0
var _stall_timer: float = 0.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _is_bubble_riding: bool = false
var _nav_update_timer: float = 0.0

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
		model_node.scale = Vector3.ONE * 1.15
		add_child(model_node)

	nav_agent = NavigationAgent3D.new()
	nav_agent.path_desired_distance = 0.7
	nav_agent.target_desired_distance = 0.65
	nav_agent.radius = 0.45
	add_child(nav_agent)

	# Visible magical bubble ride if ever genuinely stranded (never invisible teleport!)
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

func sync_position_from_state() -> void:
	var st := GameState.get_rabbit_state(rabbit_id)
	if st == GameState.RabbitState.HOME:
		global_position = home_slot_pos
	elif st == GameState.RabbitState.FOLLOWING and is_instance_valid(mira):
		global_position = Vector3(mira.global_position.x, 0.0, mira.global_position.z) + follow_offset
	elif st == GameState.RabbitState.RETURNING_HOME:
		# Resume smoothly from midway toward home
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
	_happy_timer = 1.4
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

	# Expressive idle/hop animation
	if model_node:
		if greeting_time > 0 and rabbit_id == "white":
			pass
		elif _is_bubble_riding:
			model_node.position.y = 0.25 + sin(_time * 5.0) * 0.12
		elif is_moving:
			_hop_phase += delta * 11.5
			model_node.position.y = absf(sin(_hop_phase)) * 0.32
		elif _happy_timer > 0.0:
			model_node.position.y = absf(sin(_time * 13.0)) * 0.36
		elif st == GameState.RabbitState.GUARDED:
			# Worried shiver / shy peek
			model_node.position.y = 0.0
			model_node.rotation.z = sin(_time * 14.0) * 0.05
		else:
			model_node.rotation.z = lerpf(model_node.rotation.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			if rabbit_id == "white":
				model_node.position.y = absf(sin(_time * 4.0)) * 0.16 # Joyful little hops
			elif rabbit_id == "golden":
				model_node.position.y = 0.0
				model_node.rotation.x = sin(_time * 2.4) * 0.12 # Curious flower-sniffing nod
			else:
				model_node.position.y = 0.0 # Shy calm peek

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
	# Automatic recruitment on approach (even from flight!)
	if d < 3.6:
		GameState.set_rabbit_state(rabbit_id, GameState.RabbitState.FOLLOWING)
		greeting_time = 0.0 if GameState.reduced_motion else 1.6
		_happy_timer = 1.5
		AudioManager.cancel_line("guide_" + rabbit_id)
		AudioManager.play_sfx("rabbit_hop", 0.85, 1.15)
		AudioManager.cancel_line("discovery_" + rabbit_id)
		AudioManager.queue_dialogue("rabbit_thanks", 3, 2.0)
		if vfx:
			vfx.spawn_burst(global_position + Vector3(0, 0.9, 0), [Color(1.0, 0.45, 0.65), Color(1.0, 0.88, 0.35)], 14, 2.8, 0.75, 0.09, 3.0)

func _process_following(delta: float) -> bool:
	if not is_instance_valid(mira):
		return false
	if greeting_time > 0:
		greeting_time = maxf(0, greeting_time - delta)
		var t := 1.0 - greeting_time / 1.6
		if global_position.distance_to(mira.global_position) < 4.0:
			if rabbit_id == "white":
				_happy_timer = 0
				model_node.position.y = absf(sin(t*PI*3)) * 0.6
			elif rabbit_id == "golden":
				var orbit := Vector3(cos(TAU*t),0,sin(TAU*t))*1.25
				global_position = global_position.move_toward(Vector3(mira.position.x,0,mira.position.z)+orbit,delta*7)
				if greeting_time == 0:
					vfx.spawn_burst(global_position,[Color.PINK, Color.GOLD],12,2,0.7,0.09,3)
			else:
				_happy_timer = 0
				global_position = global_position.move_toward(Vector3(mira.position.x+0.75,0,mira.position.z),delta*2)
			return false
	var target_xz := Vector3(mira.global_position.x + follow_offset.x, 0.0, mira.global_position.z + follow_offset.z)
	var dist := Vector2(target_xz.x - global_position.x, target_xz.z - global_position.z).length()
	if dist < 1.2:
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
		# Count ONLY on actual arrival at resting place!
		GameState.set_rabbit_state(rabbit_id, GameState.RabbitState.HOME)
		_happy_timer = 2.5
		if vfx:
			vfx.spawn_burst(global_position + Vector3(0, 0.8, 0), [Color(1.0, 0.88, 0.32), Color(1.0, 0.50, 0.72), Color(0.55, 0.95, 0.65)], 18, 3.2, 0.85, 0.10, 3.2)
		return false
	return _navigate_toward(home_slot_pos, delta, catchup_speed * 0.95, true)

func _process_home(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, 0, delta * 5)
	if hug_time > 0:
		hug_time -= delta
		return
	# Play happily around Mother Rabbit!
	var orbit := home_slot_pos + Vector3(cos(_time * 1.1 + float(rabbit_id.length())) * 0.35, 0.0, sin(_time * 1.1) * 0.35)
	global_position = global_position.lerp(orbit, clampf(delta * 3.0, 0.0, 1.0))

func _navigate_toward(dest: Vector3, delta: float, spd: float, is_returning: bool) -> bool:
	# If genuinely stranded/stalled, ride a visible glowing magical bubble gently across!
	if _is_bubble_riding:
		rescue_bubble.visible = true
		var to_d := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
		if to_d.length() < 1.5:
			_is_bubble_riding = false
			rescue_bubble.visible = false
			global_position.y = 0.0
			return false
		var dir := to_d.normalized()
		global_position.x += dir.x * (spd * 1.25) * delta
		global_position.z += dir.z * (spd * 1.25) * delta
		global_position.y = lerpf(global_position.y, 1.65, clampf(delta * 5.0, 0.0, 1.0))
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 8.0, 0.0, 1.0))
		return true

	# Staggered NavMesh target updates
	_nav_update_timer -= delta
	if _nav_update_timer <= 0.0:
		_nav_update_timer = 0.18
		nav_agent.target_position = dest

	var next_pt := nav_agent.get_next_path_position()
	var step := Vector3(next_pt.x - global_position.x, 0.0, next_pt.z - global_position.z)
	if step.length_squared() < 0.04:
		step = Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
	if step.length_squared() < 0.01:
		return false

	var move_dir := step.normalized()
	global_position.x += move_dir.x * spd * delta
	global_position.z += move_dir.z * spd * delta
	global_position.y = 0.0
	rotation.y = lerp_angle(rotation.y, atan2(move_dir.x, move_dir.z), clampf(delta * 10.0, 0.0, 1.0))

	# Detect lack of progress (e.g. stranded across river or blocked) -> magical bubble ride!
	var moved := global_position.distance_to(_last_check_pos)
	if moved < 0.015:
		_stall_timer += delta
		if _stall_timer > (1.8 if is_returning else 2.6):
			_is_bubble_riding = true
			_stall_timer = 0.0
	else:
		_stall_timer = maxf(0.0, _stall_timer - delta * 2.0)
	_last_check_pos = global_position
	return true
