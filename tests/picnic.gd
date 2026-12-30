extends Node

func shot(label: String) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/picnic_"+label+".png")

func click(b: Button) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = b.get_global_rect().get_center()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		get_viewport().push_input(e,true)
	await get_tree().process_frame

func tap(b: Button) -> void:
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = get_viewport().get_final_transform() * b.get_global_rect().get_center()
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	SaveManager.save_enabled = false
	var start := preload("res://scenes/StartScreen.tscn").instantiate()
	add_child(start)
	while not start._scene_ready:
		await get_tree().process_frame
	await shot("menu")
	await tap(start._picnic_btn)
	var game = start._picnic
	assert(game != null)
	await shot("match")
	await click(game.cards[game.choices.find(game.wishes[1])])
	assert(game.hint and game.step == 0)
	for stage in 3:
		assert(game.act == stage)
		for n in (2 if stage == 2 else 3):
			if n == 1:
				await shot(str(stage))
			var index: int = [2,0,1][n] if stage == 1 else game.choices.find(game.wishes[n])
			if stage == 1 and n == 1:
				await click(game.cards[2])
				assert(game.hint and game.served.count(true) == 1)
			await tap(game.cards[index])
			assert(game.waiting)
			game.choose(index)
			await get_tree().create_timer(0.82).timeout
	assert(game.act == 3)
	await shot("party")
	await click(game.replay)
	assert(game.act == 0 and not game.served.has(true))
	game._process(6.1)
	assert(game.hint and game.step == 0)
	await click(game.home)
	await get_tree().process_frame
	assert(start._scene_ready and start._start_btn.visible)
	await click(start._start_btn)
	assert(get_tree().current_scene is Node3D)
	AudioManager.clear_dialogue_queue()
	for player in AudioManager.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	AudioManager._stream_cache.clear()
	await get_tree().create_timer(0.3).timeout
	print("PICNIC PASS")
	get_tree().quit()
