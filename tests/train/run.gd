extends Node

# Automated headless verification suite for Activity 5 · Rainbow Train (Round 3).
# Tests:
# - Zero walk-on world mode pads; walking over all former pad spots mid-escort causes zero state change
# - Complete 2x2 pairing matrix per rule (color, shape, size) with normal & reversed targets
# - Wrong-then-right boarding with same follower, repeated door contact hysteresis, two distinct seats
# - Bench drop-off return, no accidental swaps
# - Intentional select_rule(String): no-op on same rule, preserves separate boarded progress,
#   reversal, and safe escort resume per mode — including across full scene reload + .bak recovery
# - joy(world_pos, finale) signal: once per real boarding (finale=false), once per finale ride (finale=true),
#   zero on load/idle/mismatch/duplicate
# - Magical bell ride with Mira's actual model aboard, passenger reactions, reduced motion,
#   control/position restoration, and Home/cancel mid-ride with held touch release

const TrainScene := preload("res://activities/train/main.tscn")
const TrainSave := preload("res://activities/train/train_save.gd")

const FORMER_MODE_PADS := [
	Vector3(-7.15, 0.0, 0.15),
	Vector3(-7.15, 0.0, 3.65),
	Vector3(-4.55, 0.0, 4.20),
]

var train: Node3D
var hero: MiraController
var passed: int = 0
var failed: int = 0
var test_save_path: String = ""
var joy_events: Array[Dictionary] = []

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)

func _on_joy(world_pos: Vector3, finale: bool) -> void:
	joy_events.append({"pos": world_pos, "finale": finale})

func walk_to(target: Vector3, max_ticks: int = 240, tolerance: float = 0.22) -> void:
	for _i in range(max_ticks):
		if not hero.is_physics_processing():
			break
		var dx := target.x - hero.position.x
		var dz := target.z - hero.position.z
		var dist := Vector2(dx, dz).length()
		if dist <= tolerance:
			break
		var dir := Vector2(dx, dz).normalized()
		hero.test_input_override = dir
		await get_tree().physics_frame
	hero.test_input_override = Vector2.ZERO
	for _j in range(3):
		await get_tree().physics_frame

func _spawn_train() -> Node3D:
	var inst := TrainScene.instantiate()
	inst.custom_save_path = test_save_path
	inst.joy.connect(_on_joy)
	add_child(inst)
	await get_tree().physics_frame
	await get_tree().physics_frame
	hero = inst.mira
	hero.use_test_input = true
	return inst

func _door_pos_for(trait_val: String) -> Vector3:
	for car in train.carriages:
		if car.target_trait == trait_val:
			return car.get_door_world_pos()
	return Vector3.ZERO

func _wrong_door_pos_for(trait_val: String) -> Vector3:
	for car in train.carriages:
		if car.target_trait != trait_val:
			return car.get_door_world_pos()
	return Vector3.ZERO

func _carriage_for(trait_val: String) -> Node3D:
	for car in train.carriages:
		if car.target_trait == trait_val:
			return car
	return null

func _test_rule_matrix(rule: String, rev_flag: int) -> void:
	var label_prefix := "%s[rev=%d]" % [rule, rev_flag]
	train.select_rule(rule, rev_flag)
	await get_tree().physics_frame
	check(train.current_rule == rule, label_prefix + " active rule")
	check(train.reversed_targets == (rev_flag == 1), label_prefix + " target ordering")
	var traits: Array = train.RULE_TRAITS[rule]
	var t0 := str(traits[0])
	var t1 := str(traits[1])

	# 1. Pick up first passenger, try WRONG door first, stay to verify hysteresis, then board RIGHT door!
	await get_tree().create_timer(0.4).timeout
	await walk_to(Vector3(train.MIRA_SPAWN.x, 0.0, 1.4))
	await walk_to(train.passengers[t0].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers[t0], label_prefix + " joined " + t0)

	# Walk near the other waiting passenger while escorting -> must NOT swap!
	await walk_to(train.passengers[t1].global_position, 220, 0.60)
	check(train.escorted_passenger == train.passengers[t0], label_prefix + " no accidental swap near " + t1)

	# Approach wrong door -> soft mismatch, passenger stays, no joy emitted, repeated contact stays quiet!
	var prev_mismatches: int = train.mismatch_count
	var prev_joy: int = joy_events.size()
	var wrong_pos := _wrong_door_pos_for(t0)
	await walk_to(Vector3(wrong_pos.x, 0.0, wrong_pos.z + 0.35), 260, 0.45)
	check(train.mismatch_count == prev_mismatches + 1, label_prefix + " mismatch registered once")
	check(train.escorted_passenger == train.passengers[t0], label_prefix + " passenger stays after mismatch")
	check(joy_events.size() == prev_joy, label_prefix + " no joy emitted on mismatch")
	for _k in range(10):
		await get_tree().physics_frame
	check(train.mismatch_count == prev_mismatches + 1, label_prefix + " repeated door contact stays quiet")

	# Step back & walk to matching door -> boards into window and emits joy(pos, false) once!
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.40)
	var right_pos := _door_pos_for(t0)
	await walk_to(Vector3(right_pos.x, 0.0, right_pos.z + 0.35), 260, 0.45)
	check(train.escorted_passenger == null, label_prefix + " escort cleared on boarding " + t0)
	var car0: Node3D = _carriage_for(t0)
	check(car0.occupied and car0.seated_passenger == train.passengers[t0], label_prefix + " seated " + t0)
	check(train.passengers[t0].get_current_animation_name() in ["Waving", "Cheer"], label_prefix + " waving/cheer clip playing for " + t0)
	check(joy_events.size() == prev_joy + 1 and not bool(joy_events[-1]["finale"]), label_prefix + " joy emitted once on boarding " + t0)

	# 2. Pick up second passenger & board into second distinct seat!
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.40)
	await walk_to(train.passengers[t1].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers[t1], label_prefix + " joined " + t1)

	# Try already-occupied door first -> must not double-board or steal seat!
	var joy_before_dup := joy_events.size()
	await walk_to(Vector3(right_pos.x, 0.0, right_pos.z + 0.35), 260, 0.45)
	check(train.escorted_passenger == train.passengers[t1], label_prefix + " occupied seat protected")
	check(car0.seated_passenger == train.passengers[t0], label_prefix + " first seat preserved")
	check(joy_events.size() == joy_before_dup, label_prefix + " no joy emitted on occupied seat")

	# Now walk to second passenger's matching door!
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.40)
	var right_pos1 := _door_pos_for(t1)
	await walk_to(Vector3(right_pos1.x, 0.0, right_pos1.z + 0.35), 260, 0.45)
	var car1: Node3D = _carriage_for(t1)
	check(car1.occupied and car1.seated_passenger == train.passengers[t1], label_prefix + " seated " + t1)
	check(car0 != car1, label_prefix + " two distinct seats reserved")
	check(train.is_all_boarded(), label_prefix + " all passengers boarded")
	check(joy_events.size() == joy_before_dup + 1 and not bool(joy_events[-1]["finale"]), label_prefix + " joy emitted once on boarding " + t1)

func _ready() -> void:
	SaveManager.save_enabled = false
	test_save_path = "user://mira_train_test_%d.json" % OS.get_process_id()
	var cleanup_store := TrainSave.new(test_save_path)
	cleanup_store.delete_files()

	train = await _spawn_train()
	var fixed_cam: Transform3D = train.camera.global_transform
	check(joy_events.is_empty(), "No joy emitted on initial load")
	check(train.find_children("ModePedestal*", "", true, false).is_empty(), "All walk-on world mode pedestals removed")

	# 1. Screen-aligned movement sanity check
	var p0 := hero.position
	hero.test_input_override = Vector2(0.0, -1.0)
	for _i in range(12):
		await get_tree().physics_frame
	hero.test_input_override = Vector2.ZERO
	check(hero.position.z < p0.z - 0.3, "Up input moves visibly toward top (-Z)")

	# 2. Walking over ALL former rule pads mid-escort causes ZERO mode switch or lost escort!
	await walk_to(Vector3(train.MIRA_SPAWN.x, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["blue_waves"].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers["blue_waves"], "Joined blue_waves before walking former pads")
	for pad_pos in FORMER_MODE_PADS:
		await walk_to(pad_pos, 260, 0.35)
	check(train.current_rule == "color", "Walking over all former mode pads kept color rule")
	check(train.escorted_passenger == train.passengers["blue_waves"], "Walking over former mode pads kept active escort")

	# 3. Complete 2x2 pairing matrix across all 3 rules (normal + reversed)
	for rule in ["color", "shape", "size"]:
		await _test_rule_matrix(rule, 0)
		await _test_rule_matrix(rule, 1)

	# 4. Returning a traveler to the starting bench
	train.select_rule("color", 0)
	await get_tree().create_timer(0.4).timeout
	await walk_to(Vector3(-1.85, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["blue_waves"].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers["blue_waves"], "Joined blue_waves for bench return")
	await walk_to(Vector3(-1.85, 0.0, 1.0), 180, 0.35)
	await walk_to(train.BENCH_POS, 220, 0.65)
	check(train.escorted_passenger == null, "Bench drop-off returned traveler")
	check(train.passengers["blue_waves"].state == 0, "Returned traveler is back in WAITING state")

	# 5. Intentional mode switching: no-op same rule + separate boarded, reversal & escort resume + reload!
	train.select_rule("color", 1) # color reversed
	await get_tree().create_timer(0.4).timeout
	await walk_to(Vector3(-1.85, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["blue_waves"].global_position, 220, 0.55)
	var blue_door := _door_pos_for("blue_waves")
	await walk_to(Vector3(blue_door.x, 0.0, blue_door.z + 0.35), 260, 0.45)
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["gold_dots"].global_position, 220, 0.55)
	check(train.boarded_ids == ["blue_waves"] and train.escorted_passenger == train.passengers["gold_dots"], "Color has 1 boarded + 1 active escort")

	# Same-rule select_rule("color") MUST be a true no-op!
	train.select_rule("color")
	await get_tree().physics_frame
	check(train.reversed_targets == true, "Same-rule select_rule preserved reversed_targets")
	check(train.boarded_ids == ["blue_waves"], "Same-rule select_rule preserved boarded_ids")
	check(train.escorted_passenger == train.passengers["gold_dots"], "Same-rule select_rule preserved escort")

	# Switch intentionally to shape (fresh unreversed), step clear, board circle
	train.select_rule("shape", 0)
	await walk_to(Vector3(-1.85, 0.0, 1.35), 200, 0.35)
	await get_tree().create_timer(0.4).timeout
	await walk_to(train.passengers["circle"].global_position, 220, 0.55)
	var circle_door := _door_pos_for("circle")
	await walk_to(Vector3(circle_door.x, 0.0, circle_door.z + 0.35), 260, 0.45)
	check(train.boarded_ids == ["circle"], "Shape mode boarded circle")

	# Switch back to color -> MUST restore color's boarded blue_waves, reversed=true, and escort gold_dots!
	train.select_rule("color")
	await get_tree().physics_frame
	check(train.current_rule == "color" and train.reversed_targets == true, "Mode switch back restored color reversal")
	check(train.boarded_ids == ["blue_waves"] and _carriage_for("blue_waves").occupied, "Mode switch back restored color boarded seat")
	check(train.escorted_passenger != null and train.escorted_passenger.passenger_id == "gold_dots", "Mode switch back safely resumed color escort")

	# Labrador deliberate tap requests matching rule cue (after any offer_once finishes)
	AudioManager.clear_dialogue_queue()
	train.last_help_cue_id = ""
	train.labrador.request_help()
	check(train.last_help_cue_id == "train.color", "Labrador help requests train.color in color mode")

	# Reload full scene from disk -> MUST preserve BOTH color (boarded + reversal + escort) AND shape (boarded)!
	var joy_before_reload := joy_events.size()
	train.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	train = await _spawn_train()
	check(joy_events.size() == joy_before_reload, "Reload emitted zero joy signals")
	check(train.current_rule == "color" and train.reversed_targets == true, "Reload restored active color rule and reversal")
	check(train.boarded_ids == ["blue_waves"] and _carriage_for("blue_waves").occupied, "Reload restored color boarded passenger")
	check(train.escorted_passenger != null and train.escorted_passenger.passenger_id == "gold_dots", "Reload safely resumed color escort")
	train.select_rule("shape")
	await get_tree().physics_frame
	check(train.boarded_ids == ["circle"] and _carriage_for("circle").occupied, "Reload preserved separate shape boarded progress")

	# Corrupt primary save -> verify .bak recovery!
	train.select_rule("size", 0)
	await get_tree().physics_frame
	train._persist_state()
	train._persist_state()
	var bad := FileAccess.open(test_save_path, FileAccess.WRITE)
	bad.store_string("{corrupt json")
	bad.close()
	var recovered: Dictionary = TrainSave.new(test_save_path).load_state()
	check(str(recovered.get("rule", "")) == "size", "Backup recovery restored valid state from .bak")

	# 6. Completion help returns train.bell + bell pulse, AND magical bell ride with Mira aboard!
	await _test_rule_matrix("color", 0)
	check(train._get_train_help_cue() == "train.bell", "Completion help provider returns train.bell")
	AudioManager.clear_dialogue_queue()
	train.last_help_cue_id = ""
	var prev_pulses: int = train.bell_pulse_count
	train.labrador.request_help()
	check(train.last_help_cue_id == "train.bell", "Labrador completion tap emits train.bell (not home.exit)")
	check(train.bell_pulse_count == prev_pulses + 1, "Labrador completion tap triggers bell pulse")
	check(train._bell_swing_timer > 0.0, "Bell swings visibly on train.bell help")

	# Walk to bell -> Mira's actual model boards train, rolls through Rainbow Arch, emits joy(finale=true)!
	check(not train._tunnel_node.visible, "No rainbow while sorting")
	check(train.PLAY_MAX.y - train.PLAY_MIN.y > 9.5, "Long open platform")
	var joy_before_ride := joy_events.size()
	await walk_to(Vector3(0.0, 0.0, 1.25), 200, 0.40)
	await walk_to(train.BELL_POS, 240, 0.70)
	check(train._tunnel_node.visible, "Rainbow appears when riding")
	check(train.is_riding, "Walking to bell started magical rainbow ride")
	check(train.mira_on_train and hero.get_parent() == train._mira_ride_anchor, "Mira's actual model boarded locomotive deck")
	check(not hero.is_physics_processing(), "Ground physics paused cleanly while Mira rides train")
	await get_tree().create_timer(1.0).timeout
	check(train.train_root.position.x > 0.1, "Train moves along track with Mira aboard")

	# Wait for Rainbow Arch passage -> joy(finale=true) emitted!
	await get_tree().create_timer(1.4).timeout
	var saw_finale := false
	for idx in range(joy_before_ride, joy_events.size()):
		if bool(joy_events[idx]["finale"]):
			saw_finale = true
	check(saw_finale, "Rainbow Arch passage emitted joy(world_pos, true) finale")

	# Mid-ride Home / cancel + held touch release -> safely restores Mira's parent, position & controls!
	train._set_dir_hold("move_right", 1, true)
	check(Input.is_action_pressed("move_right"), "Simulated touch hold pressed move_right")
	train._cancel_ride_effects()
	train._clear_touch_holds()
	check(not train._tunnel_node.visible, "Rainbow retires when ride stops")
	check(not train.is_riding and not train.mira_on_train, "Mid-ride exit/cancel stopped ride cleanly")
	check(hero.get_parent() == train, "Mira reparented back to station root on mid-ride exit")
	check(hero.is_physics_processing(), "Mira controls restored after mid-ride exit")
	check(not Input.is_action_pressed("move_right"), "Held touch released on mid-ride exit")

	# Reduced motion rainbow ride: stationary illuminated train with Mira aboard + joy(finale=true)!
	GameState.reduced_motion = true
	var joy_before_rm := joy_events.size()
	var started_rm: bool = train.trigger_rainbow_ride()
	check(started_rm and train.mira_on_train, "Reduced motion ride boarded Mira onto stationary train")
	check(joy_events.size() == joy_before_rm + 1 and bool(joy_events[-1]["finale"]), "Reduced motion ride emitted finale joy once")
	await get_tree().create_timer(0.3).timeout
	check(is_zero_approx(train.train_root.position.x), "Reduced motion keeps train stationary")
	train._cancel_ride_effects()
	check(hero.get_parent() == train and hero.is_physics_processing(), "Reduced motion cleanup restored Mira cleanly")
	GameState.reduced_motion = false

	# Verify camera never drifted
	check(train.camera.global_transform == fixed_cam, "Camera stayed fixed throughout all interactions")

	# Clean up audio & temporary test files
	cleanup_store.delete_files()
	for audio in AudioManager.find_children("*", "AudioStreamPlayer", true, false):
		audio.stop()
	OS.delay_msec(150)
	train.queue_free()
	await get_tree().process_frame

	print("RAINBOW_TRAIN_TESTS passed=%d failed=%d total=%d" % [passed, failed, passed + failed])
	get_tree().quit(int(failed > 0))
