extends Node

var picnic: PicnicActivity
var hero: MiraController
var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func walk(axis: int, destination: float) -> void:
	for i in 160:
		var distance := destination - hero.position[axis]
		if absf(distance) < 0.08:
			break
		hero.test_input_override = (Vector2.RIGHT if axis == 0 else Vector2.DOWN) * signf(distance)
		await get_tree().physics_frame
	hero.test_input_override = Vector2.ZERO
	await get_tree().physics_frame

func deliver(id: String, food: String, clip: String) -> void:
	await walk(2, 4.65)
	await walk(0, picnic.foods[food].home_pos.x)
	await walk(2, picnic.foods[food].home_pos.z - 0.15)
	check(picnic.carried_food == picnic.foods[food], "Picked up " + food)
	await walk(0, picnic.guests[id].position.x)
	await walk(2, -0.95)
	await get_tree().create_timer(0.45).timeout
	check(GameState.get_picnic_delivery_count(id) == 1, id + " received " + food)
	if not clip.is_empty():
		var player: AnimationPlayer = picnic.guests[id].player
		check(player.current_animation.ends_with(clip), id + " plays " + clip)

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.reset_picnic_progress()
	picnic = preload("res://scenes/PicnicActivity.tscn").instantiate()
	add_child(picnic)
	hero = picnic.mira
	hero.use_test_input = true
	var fixed := picnic.camera.global_transform
	await get_tree().create_timer(0.5).timeout
	await deliver("pig","watermelon","Idle_Eating")
	await deliver("monkey","banana","Cheer")
	await deliver("chicken","corn","Dance")
	await deliver("bunny","carrot","Cheer")
	check(picnic.replay_btn.visible and not picnic._all_fed(), "Replay available before final reward")
	await deliver("elephant","apple","")
	check(picnic.replay_btn.visible, "All five plates full")
	await walk(0, 0.0)
	await walk(2, -5.45)
	await walk(0, -5.85)
	check(hero.position.z < -4.8 and hero.position.x < -5.3, "Walk behind the pig")
	await walk(0, 5.85)
	check(hero.position.z < -4.8 and hero.position.x > 5.3, "Cross behind all five friends")
	await walk(0, 0.0)
	await walk(2, 4.65)
	check(hero.position.z > 4.2, "Walk back through the guests to the blanket")
	for dir in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		hero.test_input_override = dir
		for tick in 180:
			await get_tree().physics_frame
			if hero.boundary.direction == -dir:
				break
		check(hero.boundary.direction == -dir, "Inward cue for " + str(dir))
		hero.test_input_override = -dir
		await get_tree().physics_frame
		check(hero.boundary.direction.is_zero_approx(), "Turn clears cue")
	hero.test_input_override = Vector2.ZERO
	check(picnic.camera.global_transform == fixed, "Camera stayed fixed")
	picnic.replay_picnic()
	await get_tree().create_timer(0.5).timeout
	check(picnic.foods.banana.visible and picnic.foods.watermelon.visible, "Replay keeps both banana (monkey) and watermelon (pig) ready")
	await deliver("monkey","banana","Cheer")
	await get_tree().create_timer(3.0).timeout
	for audio in AudioManager.find_children("*","AudioStreamPlayer",true,false):
		audio.stop()
	# Allow the real audio thread to release playback during fixed-step tests.
	OS.delay_msec(150)
	picnic.queue_free()
	await get_tree().process_frame
	print("FRIENDS failures ", failures)
	get_tree().quit(int(failures > 0))
