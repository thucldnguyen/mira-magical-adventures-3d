extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	SaveManager.save_enabled = false
	var main := preload("res://scenes/Main.tscn").instantiate()
	add_child(main)
	var hero: MiraController = main.mira
	hero.use_test_input = true
	var anim = hero.animator
	await wait_frames(12)
	var sk: Skeleton3D = anim.skeleton
	if not sk or anim.get("current_clip") != "idle":
		check(false, "Missing cast skeleton or cartoon motion. Pass -- --cartoon-motion")
		get_tree().quit(1)
		return
	var leg := sk.find_bone("upperlegl")
	var bound := false
	for mesh in anim.model_root.find_children("*","MeshInstance3D",true,false):
		if not mesh.skin or mesh.get_node_or_null(mesh.skeleton) != sk:
			continue
		for b in mesh.skin.get_bind_count():
			if mesh.skin.get_bind_name(b) == &"upperlegl" or mesh.skin.get_bind_bone(b) == leg:
				bound = true
	check(bound, "Leg belongs to a skin connected to the animated skeleton")
	hero.test_input_override = Vector2.RIGHT
	await wait_frames(8)
	var a := sk.get_bone_pose_rotation(leg)
	await wait_frames(15)
	check(anim.current_clip == "walk" and a.angle_to(sk.get_bone_pose_rotation(leg)) > 0.15, "Walking bends the leg")
	await wait_frames(12)
	a = sk.get_bone_pose_rotation(leg)
	await wait_frames(14)
	check(anim.current_clip == "run" and a.angle_to(sk.get_bone_pose_rotation(leg)) > 0.15, "Running changes the leg pose")
	hero.test_input_override = Vector2.ZERO
	hero.toggle_flight_manual()
	await wait_frames(55)
	check(anim.current_clip == "hover", "Takeoff reaches hover")
	var hips := sk.find_bone("hips")
	a = sk.get_bone_pose_rotation(hips)
	hero.test_input_override = Vector2.RIGHT
	await wait_frames(24)
	check(anim.current_clip == "fly" and a.angle_to(sk.get_bone_pose_rotation(hips)) > 0.55, "Steering pitches the body into flight")
	var arm := sk.find_bone("upperarmr")
	hero.fire_lightning_manual()
	await wait_frames(12)
	a = sk.get_bone_pose_rotation(arm)
	await wait_frames(14)
	check(anim.current_clip == "fly" and a.angle_to(sk.get_bone_pose_rotation(arm)) > 0.3, "Hammer strikes during flight")
	main.queue_free()
	AudioManager.clear_dialogue_queue()
	for player in AudioManager.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await wait_frames(5)
	print("Motion failures ",failures)
	get_tree().quit(1 if failures else 0)
