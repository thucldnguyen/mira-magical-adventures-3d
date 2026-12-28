extends Node

# Real 65-75 second gameplay playthrough for Godot --write-movie (30 FPS + real game audio).
# Shows BOTH powers in the opening 20s, tree contact & detour recovery, takeoff, steering,
# water ripples, airborne lightning, all 3 transformations, repeatable magic, rescues, return & rainbow celebration!

var main: Node3D
var mira: MiraController
var valley: RainbowValley

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.reset_progress_in_memory()
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	main = main_scene.instantiate()
	add_child(main)
	mira = main.mira
	valley = main.valley
	mira.use_test_input = true
	call_deferred("_run_playthrough")

func _steer_to(target: Vector3, stop_dist: float = 0.9, max_sec: float = 8.0) -> void:
	var elapsed := 0.0
	while elapsed < max_sec:
		var diff := Vector2(target.x - mira.global_position.x, target.z - mira.global_position.z)
		if diff.length() <= stop_dist:
			break
		mira.test_input_override = diff.normalized()
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	mira.test_input_override = Vector2.ZERO

func _hold_dir(dir: Vector2, sec: float) -> void:
	mira.test_input_override = dir.normalized() if dir.length_squared() > 0.01 else Vector2.ZERO
	await _wait(sec)
	mira.test_input_override = Vector2.ZERO

func _wait(sec: float) -> void:
	var elapsed := 0.0
	while elapsed < sec:
		await get_tree().process_frame
		elapsed += get_process_delta_time()

func _run_playthrough() -> void:
	# 0-8s: Mother Rabbit's Cottage intro -> approach closed Magic Flowers -> assisted lightning blooms them!
	await _wait(3.2)
	await _steer_to(Vector3(-4.4, 0.0, 2.6), 0.7, 3.0)
	await _wait(2.2) # Assisted lightning blooms Magic Flowers + butterflies!

	# 8-15s: Push apple & walk squarely into CentralTestTree -> bump, leaf burst, smooth detour!
	await _steer_to(Vector3(-2.4, 0.0, 4.6), 0.8, 2.5)
	await _steer_to(Vector3(0.0, 0.0, 8.2), 0.6, 3.0)
	await _hold_dir(Vector2(0.0, -1.0), 3.2)

	# 15-26s: Kick ball -> Space takeoff -> steer over Crystal River (water ripples!) -> AIRBORNE lightning on Bubble Mischief!
	await _steer_to(Vector3(3.4, 0.0, 2.4), 0.9, 2.5)
	await _steer_to(Vector3(6.8, 0.0, 4.8), 0.8, 2.5)
	mira.toggle_flight_manual()
	await _wait(1.0)
	await _steer_to(Vector3(12.0, 0.0, 4.8), 0.8, 2.5)
	await _steer_to(Vector3(12.0, 0.0, 1.5), 0.8, 2.0) # Extra ripples along Crystal River!
	await _steer_to(Vector3(17.5, 0.0, 1.5), 1.0, 2.5)
	mira.fire_lightning_manual()
	await _wait(1.8)

	# 26-36s: Land safely, recruit Golden Rabbit, zap Magic Stone (repeatable magic!)
	mira.toggle_flight_manual()
	await _wait(1.1)
	await _steer_to(Vector3(24.2, 0.0, 1.5), 1.6, 3.0)
	await _wait(1.5)
	await _steer_to(Vector3(22.5, 0.0, -4.5), 1.2, 3.0)
	mira.fire_lightning_manual()
	await _wait(1.4)

	# 36-49s: Walk across Wide Wooden Bridge -> fly to Whispering Mushroom Grove -> wobble mushroom -> zap Forest Puff -> recruit White Rabbit!
	await _steer_to(Vector3(16.0, 0.0, 1.5), 1.0, 3.5)
	await _steer_to(Vector3(6.5, 0.0, 1.5), 1.0, 3.5)
	mira.toggle_flight_manual()
	await _wait(0.8)
	await _steer_to(Vector3(-18.5, 0.0, -9.8), 1.2, 5.0)
	mira.fire_lightning_manual()
	await _wait(1.6)
	mira.toggle_flight_manual()
	await _wait(1.0)
	await _steer_to(Vector3(-19.5, 0.0, -6.8), 1.2, 2.5) # Brush wobbling mushroom!
	await _steer_to(Vector3(-24.8, 0.0, -10.5), 1.6, 3.0)
	await _wait(1.5)

	# 49-60s: Fly south to Sunflower Hill (past Windmill) -> zap Grumpy Cloud -> recruit Gray Rabbit!
	mira.toggle_flight_manual()
	await _wait(0.8)
	await _steer_to(Vector3(-12.0, 0.0, 13.5), 1.2, 5.0)
	mira.fire_lightning_manual()
	await _wait(1.6)
	mira.toggle_flight_manual()
	await _wait(1.0)
	await _steer_to(Vector3(-10.5, 0.0, 20.0), 1.6, 3.0)
	await _wait(1.5)

	# 60-72s: Lead all 3 rescued rabbits home -> Garden gate opens -> Rainbow Reunion & post-ending celebration magic!
	await _steer_to(Vector3(0.0, 0.0, 3.0), 1.2, 6.0)
	await _steer_to(Vector3(0.0, 0.0, -1.6), 0.9, 3.0)
	await _wait(4.2)
	mira.fire_lightning_manual()
	await _wait(3.0)

	get_tree().quit(0)
