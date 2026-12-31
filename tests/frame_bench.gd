extends Node

# Run in a separate project copy with an isolated user data directory.
func _ready() -> void:
	SaveManager.save_enabled = false
	call_deferred("run")

func run() -> void:
	var start := Time.get_ticks_msec()
	var menu = load("res://scenes/StartScreen.tscn").instantiate()
	add_child(menu)
	while not menu._scene_ready:
		await get_tree().process_frame
	print("BENCH boot ", Time.get_ticks_msec()-start," ms ",get_viewport().get_texture().get_size())
	menu.queue_free()
	await get_tree().process_frame
	for id in ["rescue","picnic","garden","toys","train","treehouse"]:
		var path := "res://activities/%s/main.tscn" % id
		if id == "rescue":
			path = "res://scenes/Main.tscn"
		elif id == "picnic":
			path = "res://scenes/PicnicActivity.tscn"
		start = Time.get_ticks_msec()
		var a = load(path).instantiate()
		add_child(a)
		a.mira.use_test_input = true
		await RenderingServer.frame_post_draw
		print("BENCH ",id," entry ", Time.get_ticks_msec()-start)
		for phase in ["walk","reward"]:
			var frames := PackedFloat64Array()
			var slow := 0
			var last := Time.get_ticks_usec()
			if phase == "reward":
				if id == "rescue":
					a.vfx.spawn_rescue(a.mira.position,false)
				else:
					a.joy.emit(a.mira.position,true)
			for i in 90:
				a.mira.test_input_override = Vector2.RIGHT if i < 45 else Vector2.LEFT
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				frames.append((now-last)*0.001)
				if now-last > 34000:
					slow += 1
				last = now
			frames.sort()
			print("BENCH %s %s median %.1f p95 %.1f max %.1f slow %d draws %d tris %d mem %d" % [id,phase,frames[45],frames[85],frames[-1],slow,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.MEMORY_STATIC)/1000000])
		await get_tree().process_frame
		if id == "train":
			for rule in ["shape","size","color","shape"]:
				start = Time.get_ticks_msec()
				a.select_rule(rule,0)
				print("BENCH rule ",rule," ",Time.get_ticks_msec()-start)
				await get_tree().process_frame
		a.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		start = Time.get_ticks_msec()
		menu = load("res://scenes/StartScreen.tscn").instantiate()
		add_child(menu)
		await RenderingServer.frame_post_draw
		print("BENCH home ",Time.get_ticks_msec()-start)
		menu.queue_free()
		await get_tree().process_frame
	get_tree().quit()
