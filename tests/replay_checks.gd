extends Node
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",label)

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.has_booted_once = true
	call_deferred("run")

func run() -> void:
	for id in ["rescue","picnic","garden","toys","train","treehouse"]:
		var path := "res://activities/%s/main.tscn" % id
		if id == "rescue":
			path = "res://scenes/Main.tscn"
		if id == "picnic":
			path = "res://scenes/PicnicActivity.tscn"
		AudioManager.clear_dialogue_queue()
		GameState.mobile_controls = true
		var a = load(path).instantiate()
		add_child(a)
		a.mira.use_test_input = true
		await get_tree().process_frame
		var pad = a.find_child("RightArrowPad",true,false)
		check(pad != null and pad.get_child(1).custom_minimum_size.x == 112,id+" touch")
		var home = a.find_child("HomeButton",true,false)
		var replay = a.find_child("ReplayButton",true,false)
		check(replay != null and replay.visible and replay.position.y == home.position.y and replay.position.x > home.position.x, id+" quick replay")
		if id == "rescue":
			var powers = a.find_child("LeftActionPad",true,false)
			for power in powers.get_children():
				check(power.size == pad.get_child(1).size, "powers match touch pad")
		for round_id in 4:
			var cue := ""
			match id:
				"rescue":
					var guide = a.valley.get_node("ButterflyGuide")
					guide.goal(a.mira.position)
					var old: String = guide.destination
					GameState.rescue_route = GameState.new_rescue_route()
					guide.goal(a.mira.position)
					check(guide.destination != old,"new route")
					AudioManager.clear_dialogue_queue()
					a.begin_adventure()
					cue = "intro_mother"
					check(AudioManager._dialogue_queue.size()==1 and AudioManager._dialogue_queue[0].id=="intro_mira","Mira response")
				"picnic":
					var before := {}
					for key in a.foods:
						before[key] = a.foods[key].home_pos
					replay.pressed.emit()
					cue = "picnic.open"
					for key in a.foods:
						check(before[key] != a.foods[key].home_pos and a.foods[key].position == a.foods[key].home_pos,key)
					var saved = JSON.parse_string(JSON.stringify(GameState.export_state_dict()))
					var layout = GameState.picnic_state.slots.duplicate()
					GameState.import_state_dict(saved)
					check(layout == GameState.picnic_state.slots,"saved blanket")
				"garden":
					var before: Vector3 = a._station(2)
					replay.pressed.emit()
					cue = "garden.seed"
					check(before != a._station(2) and a.watering_can.stand_pos.x == a._station(2).x,"watering station")
					check(a._carrot_stand_node.global_position.is_equal_approx(a._station(0)) and a._corn_stand_node.global_position.is_equal_approx(a._station(1)),"seed stations")
					check(a._save.sanitize_state(a._state).stations == a._state.stations,"saved stations")
				"toys":
					var old := [a.target_basket_id,a.toy_index]
					replay.pressed.emit()
					check(old != [a.target_basket_id,a.toy_index],"new hide")
					cue = "toys.observe"
				"train":
					var old: bool = a.passengers_swapped != a.reversed_targets
					replay.pressed.emit()
					check(old != (a.passengers_swapped != a.reversed_targets),"different route")
					cue = "train."+a.current_rule
				"treehouse":
					var old = a.builder.supply_positions.duplicate()
					replay.pressed.emit()
					for key in old:
						check(a.builder._supply_nodes[key].position != old[key],"new part "+key)
					cue = "treehouse.fit"
			check(AudioManager.current_line == cue and AudioManager._voice_player.playing and AudioManager.last_cue_had_audio,id+" "+cue+" got "+AudioManager.current_line)
			await get_tree().process_frame
		print("REPLAY ",id," cumulative failures ",failures)
		a.queue_free()
		await get_tree().process_frame
	AudioManager.clear_dialogue_queue()
	# Run two real scene reloads without disturbing the family save.
	var temp := "user://check_replay_%d.json" % OS.get_process_id()
	SaveManager.active_save_path = temp
	SaveManager.save_enabled = true
	GameState.mobile_controls = false
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	for attempt in 2:
		main.find_child("ReplayButton",true,false).pressed.emit()
		await get_tree().scene_changed
		main = get_tree().current_scene
		check(SaveManager.replay and AudioManager.current_line == "intro_mother","repeated Rescue restart")
		check(main.find_child("RightArrowPad",true,false).get_child(1).custom_minimum_size.x == 62,"desktop pad")
	SaveManager.replay = false
	SaveManager.save_enabled = false
	SaveManager.active_save_path = SaveManager.SAVE_PATH
	AudioManager.clear_dialogue_queue()
	print("REPLAY FINAL failures ",failures)
	get_tree().quit(int(failures > 0))
