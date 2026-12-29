extends Node

var failed := 0
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failed += 1

func wait(n: int) -> void:
	for frame in n:
		await get_tree().physics_frame

func shot(label: String) -> void:
	if DisplayServer.get_name() != "headless" and OS.has_feature("editor"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/%s.png"%label)

func _ready() -> void:
	SaveManager.save_enabled = false
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	var hero: MiraController = main.mira
	var spells = main.vfx.spells
	var rendered := DisplayServer.get_name() != "headless"
	hero.use_test_input = true
	await wait(36)
	if rendered:
		check(spells.effects.size()==4,"Four Effekseer resources available")
	hero.fire_lightning_manual()
	await wait(9)
	check(spells.get_child_count()>1,"Hammer charging")
	await shot("charge")
	await wait(11)
	check(main.vfx._active_bolts.size()==1,"Live bolt")
	if rendered:
		check(spells.active.size()==2,"Lightning and impact layers")
	await shot("strike")
	await wait(55)
	hero.toggle_flight_manual()
	await wait(16)
	await shot("lift")
	hero.test_input_override = Vector2.RIGHT
	await wait(54)
	if rendered:
		check(is_instance_valid(spells.flight),"Flight emitter")
	check(spells.wake.points.size()>2,"Flight ribbon samples")
	await shot("flight")
	hero.fire_lightning_manual()
	await wait(22)
	await shot("airbolt")
	hero.test_input_override = Vector2.ZERO
	hero.toggle_flight_manual()
	await wait(75)
	check(spells.get_child_count()==1 and spells.wake.points.is_empty(),"Flight and strike cleanup")
	hero.position = Vector3(0,0,-1.5)
	await wait(40)
	for rid in GameState.RABBIT_IDS:
		GameState.set_rabbit_state(rid,GameState.RabbitState.HOME)
		main.valley.rabbits[rid].sync_position_from_state()
	await wait(90)
	await shot("family")
	await wait(51)
	await shot("hearts")
	await wait(270)
	check(spells.get_child_count()==1 and spells.wake.points.is_empty(),"Fireworks cleanup")
	var finale = main.vfx.get_node("CelebrationRainbow")
	check(not finale.is_processing() and finale.arch.get_surface_count()==1,"Rainbow persists quietly")
	main.vfx.spawn_rainbow(Vector3.ZERO,true)
	var restored: Node = main.vfx.get_child(-1)
	check(not restored.is_processing() and spells.active.is_empty(),"Saved reunion stays quiet")
	restored.queue_free()
	GameState.apply_settings({"reduced_motion":true})
	main.vfx.spawn_charge(hero.animator.hammer_emit_point)
	spells.takeoff(hero.position)
	spells.trail(hero.position)
	spells.impact(hero.position)
	check(spells.get_child_count()==1 and spells.wake.points.is_empty(),"No arcs or emitters in reduced motion")
	main.queue_free()
	AudioManager.clear_dialogue_queue()
	for player in AudioManager.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await wait(10)
	print("Spell failures ",failed)
	get_tree().quit(1 if failed else 0)
