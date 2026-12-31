extends Node

var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ",what)

func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func snap(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await wait_frames(4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/"+label+".png")

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.reset_picnic_progress()
	GameState.reduced_motion = false
	call_deferred("run")

func run() -> void:
	for id in ["train","toys","picnic","garden","treehouse"]:
		var path: String = "res://scenes/PicnicActivity.tscn" if id=="picnic" else "res://activities/"+id+"/main.tscn"
		var a = load(path).instantiate()
		add_child(a)
		a.mira.use_test_input = true
		await wait_frames(5)
		var fx = a.get_node("PlayFeedback")
		check(fx.showpiece.events.is_empty(), id+" quiet entry")
		await snap(id)
		if id in ["train","toys"]:
			var s = fx.selector
			var train: bool = id == "train"
			if train:
				a.mira.position = a.WAIT_SLOTS[0]
				await wait_frames(30) # Wait out the station's 0.35 second join guard.
				check(a.escorted_passenger != null,"joined passenger")
			else:
				await wait_frames(580)
				check(a.swaps_completed == 3 and a.baskets.size()==3,"three baskets and three exchanges")
				check(a.phase==a.Phase.SEARCH,"in search")
			if train and a.escorted_passenger == null:
				get_tree().quit(1)
				return
			var original = a.escorted_passenger.passenger_id if train and a.escorted_passenger != null else [a.toy_index,a.target_basket_id]
			a.mira.position = Vector3(-4.55,0,4.2) if train else Vector3(-6.75,0,2.05)
			await wait_frames(3)
			check(s._current()==(0 if train else 2),id+" unchanged by walking")
			Input.action_press("move_up")
			s.trigger.pressed.emit()
			check(get_tree().paused and s.shade.visible and not Input.is_action_pressed("move_up"),id+" pauses and releases")
			await snap(id+"_menu")
			s.cards[0 if train else 2].pressed.emit()
			check(not get_tree().paused and s._current()==(0 if train else 2),id+" same picture resumes")
			s.open()
			s.cards[1].pressed.emit()
			check(s._current()==1 and not get_tree().paused,id+" second picture selected")
			s.open()
			s.cards[0 if train else 2].pressed.emit()
			await wait_frames(2)
			if train:
				check(a.escorted_passenger!=null and a.escorted_passenger.passenger_id==original,"escort resumes")
			else:
				check(a.phase==a.Phase.SEARCH and original==[a.toy_index,a.target_basket_id],"same toy search resumes")
		if id=="picnic":
			var bunny = a.guests.bunny
			bunny.respond(false)
			await wait_frames(10)
			check(bunny.player.current_animation=="picnic/No","authored head shake")
			var skeleton = bunny.player.get_node(bunny.player.root_node).get_node("Person/Skeleton3D")
			var bone = skeleton.find_bone("head")
			var rot = skeleton.get_bone_pose_rotation(bone)
			await wait_frames(12)
			check(rot.angle_to(skeleton.get_bone_pose_rotation(bone))>0.1,"visible head movement")
			a.joy.emit(bunny.global_position,true)
			await wait_frames(73)
			check(fx.showpiece.events.size()==1,"one celebration")
			await snap("party")
			a.replay_picnic()
			check(fx.showpiece.events.is_empty(),"replay clears celebration")
		if id=="garden":
			a.beds["bed_left"].apply_state_instant("dry","carrot",1)
			a.beds["bed_center"].apply_state_instant("dry","corn",2)
			a.beds["bed_right"].apply_state_instant("ripe","carrot",3)
			await snap("drops")
		GameState.reduced_motion = true
		a.joy.emit(a.mira.position,true)
		await wait_frames(3)
		check(not fx.showpiece.events.is_empty(),id+" reduced motion reward")
		GameState.reduced_motion = false
		a.queue_free()
		await wait_frames(3)
	AudioManager.clear_dialogue_queue()
	print("JOY SUMMARY ",checks," checks, ",failures," failures")
	get_tree().quit(int(failures>0))
