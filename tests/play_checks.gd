extends Node

var failures := 0
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func wait_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _ready() -> void:
	SaveManager.save_enabled = false
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	var valley: RainbowValley = main.valley
	var hero: MiraController = main.mira
	hero.use_test_input = true
	hero.position = Vector3(-9,0,-8)
	await wait_frames(12)
	var polygons := valley.nav_region.navigation_mesh.get_polygon_count()
	check(polygons > 5,"Baked navigation polygons %d"%polygons)
	var ball: RigidBody3D = valley.get_node("KickBall")
	var apple: RigidBody3D = valley.get_node("FallenApple")
	ball.position = Vector3(2.65,0.45,4.0)
	apple.position = Vector3(5.2,0.33,-1.0)
	ball.linear_velocity = Vector3(0,0,7.5)
	apple.linear_velocity = Vector3(0,0,-6)
	var hit_tree := false
	var hit_fence := false
	for i in 65:
		await wait_frames(1)
		hit_tree = hit_tree or ball.linear_velocity.z < -0.2
		hit_fence = hit_fence or apple.linear_velocity.z > 0.1
	check(hit_tree and ball.position.z < 5.5,"Ball rebounds from tree")
	check(hit_fence and apple.position.z > -2.45,"Apple hits fence")
	check((hero.collision_mask & ball.collision_layer) == 0 and (hero.collision_mask & apple.collision_layer) == 0,"Toys cannot block Mira")
	ball.position = Vector3(69,0.5,0)
	ball.linear_velocity = Vector3(33,0,0)
	await wait_frames(5)
	check(ball.position.distance_to(Vector3(3.4,0.425,2.4)) < 0.2 and ball.linear_velocity.length() < 9,"Out-of-bounds recovery")
	var crossed := {}
	var dry := true
	var walked := true
	for rid in GameState.RABBIT_IDS:
		GameState.mark_creature_cleared(GameState.RABBIT_CREATURE_MAP[rid])
		GameState.set_rabbit_state(rid,GameState.RabbitState.FOLLOWING)
		valley.rabbits[rid].position = Vector3(24,0,9+crossed.size())
		crossed[rid] = false
	for tick in 480:
		await wait_frames(1)
		for rid in GameState.RABBIT_IDS:
			var rabbit: RabbitCompanion = valley.rabbits[rid]
			if absf(rabbit.position.x-12) < 2.8:
				crossed[rid] = true
				dry = dry and absf(rabbit.position.z-1.5) < 2.6
			walked = walked and not rabbit.rescue_bubble.visible
	check(not crossed.values().has(false) and dry and walked,"All three use the bridge without bubbles")
	var gray: RabbitCompanion = valley.rabbits.gray
	gray.position = Vector3(2.65,0,9)
	# Stay outside the automatic handoff zone.
	hero.position = Vector3(2.65,0,2.25)
	var clear := true
	for tick in 90:
		await wait_frames(1)
		clear = clear and gray.position.distance_to(Vector3(2.65,0,6.2)) > 0.65
	check(clear and gray.position.z < 6.2,"Follower takes a detour around a trunk")
	gray.nav_agent.navigation_layers = 2
	hero.position = Vector3(-20,0,12)
	await wait_frames(190)
	check(gray.rescue_bubble.visible,"Unreachable path activates the rescue bubble")
	gray.nav_agent.navigation_layers = 1
	await wait_frames(180)
	check(not gray.rescue_bubble.visible and gray.position.y < 0.1,"Bubble returns to ground")
	gray.position = Vector3(0,0,1)
	gray.send_home()
	var gate := false
	var grounded := true
	for tick in 145:
		await wait_frames(1)
		if absf(gray.position.z + 3.6) < 0.15 and absf(gray.position.x) < 3.8:
			gate = true
		grounded = grounded and not gray.rescue_bubble.visible
	check(gate and grounded and GameState.get_rabbit_state("gray") == GameState.RabbitState.HOME,"Gray walks through the gate to her mat")
	GameState.apply_settings({"reduced_motion":true})
	var calm = main.vfx.spawn_rescue(Vector3.UP,true)
	check(not calm.used_plugin and calm.get_child_count() == 4,"Reduced motion uses four quiet glints")
	await wait_frames(75)
	check(not is_instance_valid(calm),"Rescue visuals clean up")
	for rid in GameState.RABBIT_IDS:
		var id: String = GameState.RABBIT_CREATURE_MAP[rid]
		var restored := Troublemaker.new()
		add_child(restored)
		restored.setup(id,RainbowValley.CREATURE_SPAWNS[id],main.vfx,valley.rabbit_spawns[rid])
		await wait_frames(3)
		var ok := restored.is_friendly and restored.bubble_cage==null and restored.player.is_playing()
		if rid=="gray":
			ok = ok and restored.trick.global_position.distance_to(restored.den+Vector3(1.6,0,0))<0.01
		else:
			ok = ok and not restored.trick.visible
		check(ok,restored.MODELS[id]+" stays friendly on restore")
		restored.queue_free()
	hero.position = Vector3(0,0,hero.world_min.y + 2)
	hero.toggle_flight_manual()
	await wait_frames(60)
	hero.test_input_override = Vector2.UP
	await wait_frames(50)
	check(hero.position.y > 2.5 and is_equal_approx(hero.position.z, hero.world_min.y), "Flight stops at the outer ridge")
	hero.test_input_override = Vector2.DOWN
	await wait_frames(15)
	check(hero.position.z > hero.world_min.y + 1, "Can fly back into the valley")
	main.queue_free()
	AudioManager.clear_dialogue_queue()
	for player in AudioManager.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await wait_frames(8)
	print("Play failures ",failures)
	get_tree().quit(1 if failures else 0)
