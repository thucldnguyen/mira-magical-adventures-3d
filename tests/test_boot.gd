extends Node

func _ready() -> void:
	SaveManager.save_enabled = false
	call_deferred("run")

func run() -> void:
	var menu = load("res://scenes/StartScreen.tscn").instantiate()
	add_child(menu)
	var high := 0.0
	var steps := 0
	var start := Time.get_ticks_msec()
	while not menu._scene_ready:
		assert(Time.get_ticks_msec() - start < 30000)
		assert(not menu.visible and menu._loading_overlay.visible)
		for player in AudioManager.get_children():
			if player is AudioStreamPlayer:
				assert(not player.playing)
		for key in [KEY_P, KEY_H, KEY_ENTER, KEY_RIGHT]:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = true
			get_viewport().push_input(event)
			event.pressed = false
			get_viewport().push_input(event)
		assert(menu._selected_index == 0 and menu._launching_activity.is_empty())
		assert(not menu._parent_overlay or not menu._parent_overlay.visible)
		assert(menu._progress_bar.value >= high)
		if menu._progress_bar.value > high:
			steps += 1
			high = menu._progress_bar.value
		await get_tree().process_frame
	assert(high == 100 and steps >= 10)
	assert(menu.visible and menu._activity_cards.size() == 6)
	await get_tree().process_frame
	assert(AudioManager._music_player.playing and AudioManager._ambience_player.playing)
	print("PASS silent boot, input guard, ",steps," progress updates, ready menu with music")
	menu.queue_free()
	await get_tree().process_frame
	var home = load("res://scenes/StartScreen.tscn").instantiate()
	add_child(home)
	assert(home._scene_ready and home.visible and home._loading_overlay == null)
	print("PASS immediate return Home")
	get_tree().quit()
