extends Node

func _ready() -> void:
	SaveManager.save_enabled = false
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	main.mira.use_test_input = true
	var center := Vector3(0,0.85,1.8)
	await get_tree().create_timer(0.8).timeout
	for plugin in [false,true]:
		var frames := PackedFloat64Array()
		for cycle in 3:
			var effect = main.vfx.spawn_rescue(center,plugin)
			print("Requested plugin ",plugin," active ",effect.used_plugin)
			var start := Time.get_ticks_usec()
			var last := start
			var saved := false
			while last-start < 2000000:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				if cycle > 0:
					frames.append((now-last)*0.001)
				last = now
				if OS.has_feature("editor") and cycle == 0 and not saved and now-start > 650000:
					get_viewport().get_texture().get_image().save_png("res://build/rescue_%s.png"%str(plugin))
					saved = true
		frames.sort()
		print("Plugin ",plugin," frames ",frames.size()," p95 ms ",frames[int(frames.size()*0.95)])
	get_tree().quit()
