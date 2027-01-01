extends Node

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.has_booted_once = true
	AudioManager.prepare_home_audio()
	AudioManager.start_home_audio()
	var player := AudioManager._music_player
	var previous := 0.0
	var loops := 0
	var misses := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec()-start < 224000:
		await get_tree().create_timer(0.3).timeout
		var pos := player.get_playback_position()
		if not player.playing or pos == previous:
			misses += 1
		if previous > pos + 1.0:
			loops += 1
			print("Music wrapped ",loops," at ",Time.get_ticks_msec()-start)
		previous = pos
	player.stop()
	await get_tree().create_timer(1.3).timeout
	print("Music check ",loops," wraps, ",misses," stalls, recovery ",player.playing)
	get_tree().quit(int(loops < 6 or misses > 0 or not player.playing))
