extends Node

# Automated headless verification suite for Activity 5 · Rainbow Train.
# Tests real movement, complete 2x2 pairing matrix per rule (normal + reversed),
# wrong-then-right with same follower, bench return, no accidental swap,
# repeated door contact hysteresis, two distinct seats, switching rules mid-escort,
# durable save + re-entry + backup recovery, rainbow ride (normal & reduced motion),
# held touch cancellation, Labrador silence-until-tapped, and Home during action/ride.

const TrainScene := preload("res://activities/train/main.tscn")
const TrainSave := preload("res://activities/train/train_save.gd")

var train: Node3D
var hero: MiraController
var passed: int = 0
var failed: int = 0
var test_save_path: String = ""

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)

func walk_to(target: Vector3, max_ticks: int = 240, tolerance: float = 0.22) -> void:
	for _i in range(max_ticks):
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
	await walk_to(Vector3(train.MIRA_SPAWN.x, 0.0, 1.4))
	await walk_to(train.passengers[t0].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers[t0], label_prefix + " joined " + t0)

	# Walk near the other waiting passenger while escorting -> must NOT swap!
	await walk_to(train.passengers[t1].global_position, 220, 0.60)
	check(train.escorted_passenger == train.passengers[t0], label_prefix + " no accidental swap near " + t1)

	# Approach wrong door -> soft mismatch, passenger stays, repeated contact stays quiet!
	var prev_mismatches: int = train.mismatch_count
	var wrong_pos := _wrong_door_pos_for(t0)
	await walk_to(Vector3(wrong_pos.x, 0.0, 0.05), 220, 0.45)
	check(train.mismatch_count == prev_mismatches + 1, label_prefix + " mismatch registered once")
	check(train.escorted_passenger == train.passengers[t0], label_prefix + " passenger stays after mismatch")
	# Hold still at wrong door for 10 physics frames -> must NOT spam mismatch!
	for _k in range(10):
		await get_tree().physics_frame
	check(train.mismatch_count == prev_mismatches + 1, label_prefix + " repeated door contact stays quiet")

	# Step back & walk to matching door -> boards into window!
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.40)
	var right_pos := _door_pos_for(t0)
	await walk_to(Vector3(right_pos.x, 0.0, 0.05), 220, 0.45)
	check(train.escorted_passenger == null, label_prefix + " escort cleared on boarding " + t0)
	var car0: Node3D = _carriage_for(t0)
	check(car0.occupied and car0.seated_passenger == train.passengers[t0], label_prefix + " seated " + t0)
	check(train.passengers[t0].get_current_animation_name() in ["Waving", "Cheer"], label_prefix + " waving/cheer clip playing for " + t0)

	# 2. Pick up second passenger & board into second distinct seat!
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.40)
	await walk_to(train.passengers[t1].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers[t1], label_prefix + " joined " + t1)

	# Try already-occupied door first -> must not double-board or steal seat!
	await walk_to(Vector3(right_pos.x, 0.0, 0.05), 220, 0.45)
	check(train.escorted_passenger == train.passengers[t1], label_prefix + " occupied seat protected")
	check(car0.seated_passenger == train.passengers[t0], label_prefix + " first seat preserved")

	# Now walk to second passenger's matching door!
	await walk_to(Vector3(0.0, 0.0, 1.35), 200, 0.40)
	var right_pos1 := _door_pos_for(t1)
	await walk_to(Vector3(right_pos1.x, 0.0, 0.05), 220, 0.45)
	var car1: Node3D = _carriage_for(t1)
	check(car1.occupied and car1.seated_passenger == train.passengers[t1], label_prefix + " seated " + t1)
	check(car0 != car1, label_prefix + " two distinct seats reserved")
	check(train.is_all_boarded(), label_prefix + " all passengers boarded")

func _ready() -> void:
	SaveManager.save_enabled = false
	test_save_path = "user://mira_train_test_%d.json" % OS.get_process_id()
	var cleanup_store := TrainSave.new(test_save_path)
	cleanup_store.delete_files()

	train = await _spawn_train()
	var fixed_cam: Transform3D = train.camera.global_transform
	check(not AudioManager.is_voice_actually_playing() or AudioManager.current_line == "train.color", "Only the color introduction may play on fresh Train entry")

	# 1. Screen-aligned movement sanity check
	var p0 := hero.position
	hero.test_input_override = Vector2(0.0, -1.0)
	for _i in range(12):
		await get_tree().physics_frame
	hero.test_input_override = Vector2.ZERO
	check(hero.position.z < p0.z - 0.3, "Up input moves visibly toward top (-Z)")

	# 2. Complete 2x2 pairing matrix across all 3 rules (normal + reversed)
	for rule in ["color", "shape", "size"]:
		await _test_rule_matrix(rule, 0)
		await _test_rule_matrix(rule, 1)

	# 3. Returning a traveler to the starting bench
	train.select_rule("color", 0)
	await get_tree().physics_frame
	await walk_to(Vector3(-1.85, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["blue_waves"].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers["blue_waves"], "Joined blue_waves for bench return")
	# Step away from bench first to clear initial pickup bench guard, then walk to bench
	await walk_to(Vector3(-1.85, 0.0, 1.0), 180, 0.35)
	await walk_to(train.BENCH_POS, 220, 0.65)
	check(train.escorted_passenger == null, "Bench drop-off returned traveler")
	check(train.passengers["blue_waves"].state == 0, "Returned traveler is back in WAITING state")

	# 4. Switching rules mid-escort (via walking to shape pedestal!)
	await walk_to(Vector3(-1.85, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["gold_dots"].global_position, 220, 0.55)
	check(train.escorted_passenger == train.passengers["gold_dots"], "Escorting gold_dots before mode switch")
	await walk_to(train.MODE_POSITIONS["shape"], 240, 0.65)
	check(train.current_rule == "shape", "Walking to shape pedestal switched rule mid-escort")
	check(train.escorted_passenger == null, "Mid-escort rule switch cleared previous escort")
	check(train.passengers.has("circle") and not train.passengers.has("gold_dots"), "Zero cross-mode passengers")

	# 5. Labrador deliberate tap requests matching rule cue (no auto-coaching!)
	AudioManager.last_requested_line = ""
	# Finish any automatic clip before testing a deliberate tap.
	AudioManager.clear_dialogue_queue()
	train.labrador.request_help()
	check(AudioManager.last_requested_line == "train.shape", "Labrador help requests train.shape in shape mode")

	# 6. Durable save & re-entry + backup recovery
	# Board one passenger ("circle") in shape mode, then destroy & re-instantiate!
	await walk_to(Vector3(-1.85, 0.0, 1.35), 200, 0.35)
	await walk_to(train.passengers["circle"].global_position, 220, 0.55)
	var circle_door := _door_pos_for("circle")
	await walk_to(Vector3(circle_door.x, 0.0, 0.05), 220, 0.45)
	check(train.boarded_ids.has("circle"), "Boarded circle saved in memory")

	train.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	train = await _spawn_train()
	check(train.current_rule == "shape", "Re-entry restored chosen rule (shape)")
	check(train.boarded_ids.has("circle"), "Re-entry restored stable boarded ID (circle)")
	check(_carriage_for("circle").occupied, "Re-entry restored boarded passenger in window")

	# Corrupt primary save -> verify .bak recovery!
	train.select_rule("size", 0)
	await get_tree().physics_frame
	train._persist_state()
	train._persist_state() # Second write ensures .bak exists
	var bad := FileAccess.open(test_save_path, FileAccess.WRITE)
	bad.store_string("{corrupt json")
	bad.close()
	var recovered: Dictionary = TrainSave.new(test_save_path).load_state()
	check(str(recovered.get("rule", "")) == "size", "Backup recovery restored valid state from .bak")

	# 7. Completion help returns train.bell with bell pulse (NOT home.exit!) + Rainbow ride payoff
	await _test_rule_matrix("color", 0)
	check(train._get_train_help_cue() == "train.bell", "Completion help provider returns train.bell")
	train.last_help_cue_id = ""
	var prev_pulses: int = train.bell_pulse_count
	# Finish any automatic clip before testing a deliberate tap.
	AudioManager.clear_dialogue_queue()
	train.labrador.request_help()
	check(train.last_help_cue_id == "train.bell", "Labrador completion tap emits train.bell (not home.exit)")
	check(train.bell_pulse_count == prev_pulses + 1, "Labrador completion tap triggers bell pulse")
	check(train._bell_swing_timer > 0.0, "Bell swings visibly on train.bell help")

	# Verify forgiving separation between all three mode pedestals
	var m_color: Vector3 = train.MODE_POSITIONS["color"]
	var m_shape: Vector3 = train.MODE_POSITIONS["shape"]
	var m_size: Vector3 = train.MODE_POSITIONS["size"]
	check(m_color.distance_to(m_shape) >= 2.5 and m_shape.distance_to(m_size) >= 2.5 and m_color.distance_to(m_size) >= 2.5, "All three mode pedestals are generously separated (>= 2.5 units)")

	var bell_ok: bool = false
	await walk_to(Vector3(0.0, 0.0, 1.25), 200, 0.40)
	await walk_to(train.BELL_POS, 240, 0.70)
	bell_ok = train.is_riding
	check(bell_ok, "Walking to bell started rainbow ride payoff")
	await get_tree().create_timer(0.6).timeout
	check(train.train_root.position.x > 0.1, "Train moves along track during normal rainbow ride")

	# Test Home / cancel during active rainbow ride + held touch release!
	train._set_dir_hold("move_right", 1, true)
	check(Input.is_action_pressed("move_right"), "Simulated touch hold pressed move_right")
	train._cancel_ride_effects()
	train._clear_touch_holds()
	check(not train.is_riding, "Leaving/canceling during ride stops ride cleanly")
	check(not Input.is_action_pressed("move_right"), "Held touch released on exit")

	# Test reduced motion rainbow ride (stationary illuminated train!)
	GameState.reduced_motion = true
	var started_rm: bool = train.trigger_rainbow_ride()
	check(started_rm, "Reduced motion rainbow ride triggered")
	await get_tree().create_timer(0.3).timeout
	check(is_zero_approx(train.train_root.position.x), "Reduced motion keeps train stationary")
	train._cancel_ride_effects()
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
