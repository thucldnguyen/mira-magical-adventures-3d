extends Node

# No access to trail coordinates. Walk one cardinal direction at a time
# using the visible butterfly, pausing when it hovers close to Mira.
func _ready() -> void:
	SaveManager.save_enabled = false
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	var hero: MiraController = main.mira
	var guide: Node3D = main.valley.get_node("ButterflyGuide")
	hero.use_test_input = true
	for tick in 9000:
		await get_tree().physics_frame
		if GameState.reunion_completed:
			break
		if tick%12:
			continue
		var offset := guide.position-hero.position
		var direction := Vector2(offset.x,offset.z)
		if tick%300==0:
			print(tick," ",hero.position," ",guide.destination," ",direction)
		if not guide.visible or direction.length()<1.7:
			hero.test_input_override = Vector2.ZERO
		elif absf(direction.x)>absf(direction.y):
			hero.test_input_override = Vector2(signf(direction.x),0)
		else:
			hero.test_input_override = Vector2(0,signf(direction.y))
	var success := GameState.reunion_completed
	print("Guide reunion ",success)
	main.queue_free()
	AudioManager.clear_dialogue_queue()
	for player in AudioManager.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	for i in 8:
		await get_tree().process_frame
	get_tree().quit(0 if success else 1)
