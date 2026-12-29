extends Node

func _ready() -> void:
	SaveManager.save_enabled = false
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	main.mira.use_test_input = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/valley"))
	for spot in [["cottage",0,1.8],["grove",-24,-20],["ridge",34,13],["white",-50,-31],["golden",51,-7],["gray",-34,49],["reunion",0,1.8]]:
		main.mira.position = Vector3(spot[1],0,spot[2])
		main.camera.set_target(main.mira,true)
		if spot[0]=="reunion":
			for rid in GameState.RABBIT_IDS:
				GameState.set_rabbit_state(rid,GameState.RabbitState.HOME)
				main.valley.rabbits[rid].sync_position_from_state()
		for i in (100 if spot[0]=="reunion" else 15):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/valley/%s.png"%spot[0])
	get_tree().quit()
