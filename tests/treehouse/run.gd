extends Node

# Automated headless test suite for Activity 6: Mira's Treehouse.
# Run with:
#   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/treehouse/run.tscn

const TreehouseState := preload("res://activities/treehouse/treehouse_state.gd")
const TreehouseBuilder := preload("res://activities/treehouse/treehouse_builder.gd")
const TreehouseScene := preload("res://activities/treehouse/main.tscn")

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _test_save_base: String = ""

func _ready() -> void:
	_test_save_base = "user://mira_treehouse_test_%d" % Time.get_ticks_usec()
	call_deferred("_run_all")

func _expect(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(msg)
		push_error("FAIL: " + msg)

func _run_all() -> void:
	print("=== Treehouse Automated Test Suite ===")
	var orig_save_enabled := SaveManager.save_enabled
	var orig_reduced := GameState.reduced_motion
	SaveManager.save_enabled = false # Never touch family saves!
	GameState.reduced_motion = false

	_test_all_24_orders_and_sanitization()
	_test_backup_recovery_and_snapshot()
	await _test_physical_walk_and_interactions()
	await _test_reopen_after_two_and_home_during_snap()
	await _test_return_and_housewarming()
	await _test_legacy_replay_and_parent_restart()
	await _test_touch_dpad_and_hud_hygiene()

	# Clean up all temporary test save files
	for suffix in ["_24", "_bak", "_walk", "_two", "_done", "_touch", "_restart"]:
		TreehouseState.delete_save_files(_test_save_base + suffix + ".json")

	SaveManager.save_enabled = orig_save_enabled
	GameState.reduced_motion = orig_reduced
	GameState.release_all_gameplay_inputs()

	print("ASSERTIONS: %d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			print("  - " + f)
		get_tree().quit(1)
	else:
		print("TREEHOUSE TESTS PASSED")
		get_tree().quit(0)

func _permutations(arr: Array[String]) -> Array:
	if arr.size() <= 1:
		return [arr.duplicate()]
	var out: Array = []
	for i in range(arr.size()):
		var head := arr[i]
		var rest: Array[String] = []
		for j in range(arr.size()):
			if j != i:
				rest.append(arr[j])
		for sub in _permutations(rest):
			var row: Array[String] = [head]
			row.append_array(sub)
			out.append(row)
	return out

func _test_all_24_orders_and_sanitization() -> void:
	var perms := _permutations(TreehouseState.PART_IDS)
	_expect(perms.size() == 24, "Expected 24 permutations of 4 parts, got %d" % perms.size())
	var path := _test_save_base + "_24.json"
	for order in perms:
		TreehouseState.delete_save_files(path)
		var st := TreehouseState.new(path)
		# Verify wrong socket is rejected
		_expect(not st.try_place_part(order[0], order[1], false), "Wrong socket must fail")
		_expect(st.placed_parts.is_empty(), "Wrong socket must not add any part")
		for pid in order:
			_expect(st.try_place_part(pid, pid, false), "Placing %s must succeed" % pid)
			# Duplicate protection
			_expect(not st.try_place_part(pid, pid, false), "Duplicate %s must be rejected" % pid)
		_expect(st.is_complete(), "Order %s must complete treehouse" % str(order))
		_expect(st.placed_parts.size() == 4, "Exactly 4 unique parts required")

	for order in _permutations(TreehouseState.DECORATION_IDS):
		var house := TreehouseState.new(path)
		house.from_dict({"version":1,"placed_parts":TreehouseState.PART_IDS,"decoration":order[0]})
		_expect(house.decorations == [order[0]], "Import legacy single decoration")
		house.set_decoration(order[1], false)
		_expect(not house.is_finished() and not house.set_decoration(order[1], false), "Two unique deliveries do not finish")
		var saved := house.to_dict()
		house.reset_in_memory()
		house.from_dict(saved)
		_expect(house.set_decoration(order[2], false) and house.is_finished(), "Finish any order after reload")

	# Sanitize unknown IDs and deduplicate
	var st_san := TreehouseState.new(path)
	var ok := st_san.from_dict({
		"version": 1,
		"placed_parts": ["roof", "unknown_part", "roof", "window", 123],
		"decoration": "bogus_decor",
		"held_item": "ladder",
	})
	_expect(ok, "Sanitizing valid version 1 dict must succeed")
	_expect(st_san.placed_parts == ["roof", "window"], "Sanitized placed_parts should be ['roof', 'window'], got %s" % str(st_san.placed_parts))
	_expect(st_san.decoration == "", "Unknown decoration should sanitize to empty")
	var exported := st_san.to_dict()
	_expect(not exported.has("held_item"), "Exported save must never persist held item")
	_expect(exported.has("decorations"), "Save includes all installed decorations")

func _test_backup_recovery_and_snapshot() -> void:
	var path := _test_save_base + "_bak.json"
	TreehouseState.delete_save_files(path)
	var st := TreehouseState.new(path)
	_expect(st.try_place_part("platform", "platform", true), "Save #1 platform")
	_expect(st.set_decoration("planter", true), "Save #2 planter creates .bak with platform")
	_expect(st.try_place_part("roof", "roof", true), "Save #3 roof updates .bak with platform+planter")
	_expect(FileAccess.file_exists(path + ".bak"), "Backup file must exist after subsequent save")

	# Corrupt primary file
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{corrupt_json!!!")
	f.close()

	var rec := TreehouseState.new(path)
	_expect(rec.load_state(), "Should recover from backup when primary is damaged")
	_expect(rec.last_load_recovered_from_backup, "Flag should confirm backup recovery")
	_expect(rec.is_part_placed("platform"), "Recovered state must contain platform")
	_expect(rec.decoration == "planter", "Recovered state must contain planter")

	var snap := TreehouseState.get_valley_snapshot(path)
	_expect(int(snap["count"]) == 1 and str(snap["decoration"]) == "planter", "Read-only valley snapshot must recover cleanly")

func _spawn_activity(save_path: String) -> Node3D:
	var act := TreehouseScene.instantiate() as Node3D
	act.configure_save_path(save_path)
	add_child(act)
	return act

func _walk_to(act: Node3D, target: Vector3, max_frames: int = 340) -> bool:
	var mira: MiraController = act.mira
	for _i in range(max_frames):
		var dx := target.x - mira.global_position.x
		var dz := target.z - mira.global_position.z
		if Vector2(dx, dz).length() < 0.42:
			_release_dirs()
			await get_tree().physics_frame
			return true
		_set_action("move_left", dx < -0.18)
		_set_action("move_right", dx > 0.18)
		_set_action("move_up", dz < -0.18)
		_set_action("move_down", dz > 0.18)
		await get_tree().physics_frame
	_release_dirs()
	return false

func _set_action(action: String, pressed: bool) -> void:
	if pressed and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not pressed and Input.is_action_pressed(action):
		Input.action_release(action)

func _release_dirs() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)

func _test_physical_walk_and_interactions() -> void:
	var path := _test_save_base + "_walk.json"
	TreehouseState.delete_save_files(path)
	var act := _spawn_activity(path)
	var joy_events: Array[Dictionary] = []
	act.joy.connect(func(pos: Vector3, finale: bool): joy_events.append({"pos": pos, "finale": finale}))
	await get_tree().physics_frame
	await get_tree().physics_frame

	# Verify quiet Labrador and zero joy on initial load/idle
	_expect(not AudioManager.is_voice_actually_playing() or AudioManager.current_line == "treehouse.fit", "Only the fitting introduction may play on new Treehouse entry")
	_expect(act.mira.allow_powers == false, "Mira allow_powers must be false")
	_expect(joy_events.is_empty(), "No joy signal may emit on fresh load or idle")
	_expect(not act.builder._doorstep_pad.visible, "Doorstep visit pad stays hidden until treehouse is complete")

	# Nonstandard order: roof -> window -> platform -> ladder
	# 1. Walk to roof supply, pick it up
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["roof"]), "Walk to roof supply")
	_expect(act.carried_kind == "part" and act.carried_id == "roof", "Should pick up roof")

	# Verify stepping away and returning puts it down, then stepping away and returning picks it up again
	_expect(await _walk_to(act, Vector3(-0.6, 0.0, 1.8)), "Step away from roof supply")
	_expect(act.carried_id == "roof", "Still carrying roof after stepping away")
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["roof"]), "Return to roof supply to put down")
	_expect(act.carried_id == "" and act.putdown_count == 1, "Returning to own supply spot must put roof down")
	_expect(await _walk_to(act, Vector3(-0.6, 0.0, 1.8)), "Step away after put-down")
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["roof"]), "Re-enter roof supply")
	_expect(act.carried_id == "roof", "Should re-pickup roof after leaving spot")

	# 2. Wrong socket test: carry roof to platform socket -> stays with Mira!
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["platform"]), "Walk roof to wrong platform socket")
	_expect(act.mismatch_count == 1, "Wrong socket must record 1 mismatch")
	_expect(joy_events.is_empty(), "Mismatch must never emit joy")
	_expect(act.carried_id == "roof", "Mismatch must leave roof with Mira")
	_expect(not act.state.is_part_placed("platform") and not act.state.is_part_placed("roof"), "Mismatch must not place either part")

	# 3. Walk around front of treehouse to roof socket -> fits!
	_expect(await _walk_to(act, Vector3(3.15, 0.0, 2.2)), "Walk around front of treehouse")
	_expect(await _walk_to(act, Vector3(5.65, 0.0, 1.2)), "Walk around right side")
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["roof"]), "Walk to roof socket")
	_expect(act.state.is_part_placed("roof"), "Roof must be placed on matching socket")
	_expect(act.carried_id == "", "Roof must leave Mira's hands on fit")

	# 4. Walk to window supply -> window socket
	_expect(await _walk_to(act, Vector3(3.15, 0.0, 2.2)), "Clear right side")
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["window"]), "Walk to window supply")
	_expect(act.carried_id == "window", "Should pick up window")
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["window"]), "Walk to window socket")
	_expect(act.state.is_part_placed("window"), "Window must be placed")

	# 5. Walk around supply lane to platform supply -> platform socket
	_expect(await _walk_to(act, Vector3(-0.6, 0.0, 2.2)), "Step to open front lane")
	_expect(await _walk_to(act, Vector3(-6.6, 0.0, 2.0)), "Walk around left lane")
	_expect(await _walk_to(act, Vector3(-6.6, 0.0, -1.75)), "Align with platform")
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["platform"]), "Walk to platform supply")
	_expect(act.carried_id == "platform", "Should pick up platform")
	_expect(await _walk_to(act, Vector3(-5.15, 0.0, -3.4)), "Clear ladder supply via top lane")
	_expect(await _walk_to(act, Vector3(0.75, 0.0, -3.4)), "Cross top lane to platform socket")
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["platform"]), "Walk to platform socket")
	_expect(act.state.is_part_placed("platform"), "Platform must be placed")

	# 6. Walk to ladder supply -> ladder socket (completes treehouse!)
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["ladder"]), "Walk to ladder supply")
	_expect(act.carried_id == "ladder", "Should pick up ladder")
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["ladder"]), "Walk to ladder socket")
	_expect(act.state.is_part_placed("ladder"), "Ladder must be placed")
	_expect(act.state.is_complete(), "All 4 parts placed completes treehouse")
	_expect(act.fit_count == 4, "Exactly 4 fits recorded")
	_expect(joy_events.size() == 4, "Expected exactly 4 joy emissions for 4 fits, got %d" % joy_events.size())
	if joy_events.size() == 4:
		_expect(not bool(joy_events[0]["finale"]) and not bool(joy_events[1]["finale"]) and not bool(joy_events[2]["finale"]), "First 3 fits emit non-finale joy")
		_expect(not bool(joy_events[3]["finale"]), "Fourth fit starts decorating without an early finale")

	# Let snap finish and verify lived-in finish (window glow + resident rabbit + doorstep mat)
	for _f in range(45):
		await get_tree().physics_frame
	_expect(act.builder._window_light.visible, "Warm window light visible on completion")
	_expect(act.builder._resident_root.visible, "Golden Rabbit resident visible on completion")
	_expect(not act.builder._doorstep_pad.visible, "Keep porch the only target until decorated")

	act.queue_free()
	await get_tree().physics_frame

func _test_reopen_after_two_and_home_during_snap() -> void:
	var path := _test_save_base + "_two.json"
	TreehouseState.delete_save_files(path)
	var act := _spawn_activity(path)
	await get_tree().physics_frame

	# Fit 1st part (ladder) via open center lane
	_expect(await _walk_to(act, Vector3(-0.35, 0.0, -1.95)), "Walk up open center lane")
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["ladder"]), "Walk to ladder")
	_expect(await _walk_to(act, Vector3(-0.35, 0.0, -1.95)), "Step to center lane with ladder")
	_expect(await _walk_to(act, Vector3(-0.35, 0.0, 0.65)), "Walk down center lane")
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["ladder"]), "Fit ladder")
	_expect(act.state.is_part_placed("ladder"), "Ladder persisted")

	# Fit 2nd part (window) and IMMEDIATELY press Home mid-snap while holding a touch direction!
	_expect(await _walk_to(act, Vector3(-0.6, 0.0, 2.6)), "Clear roof supply via front lane")
	_expect(await _walk_to(act, Vector3(TreehouseBuilder.SUPPLY_POS["window"].x, 0.0, 2.6)), "Align below window supply")
	_expect(await _walk_to(act, TreehouseBuilder.SUPPLY_POS["window"]), "Walk to window")
	_expect(await _walk_to(act, Vector3(TreehouseBuilder.SUPPLY_POS["window"].x, 0.0, 2.6)), "Step to open lane carrying window")
	_expect(await _walk_to(act, Vector3(TreehouseBuilder.APPROACH_POS["window"].x, 0.0, 2.6)), "Walk to window socket lane")
	_expect(await _walk_to(act, TreehouseBuilder.APPROACH_POS["window"]), "Fit window")
	_expect(act._active_snap_count > 0 or act._hammer_flourish_timer > 0.0, "Snap/hammer flourish active right after fit")

	# Simulate held touch before Home
	act._set_dir_hold("move_right", 7, true)
	_expect(Input.is_action_pressed("move_right"), "Held touch presses move_right")

	# Trigger cleanup part of Home (without actually switching scene away from test runner)
	act._clear_touch_holds()
	act.builder.cancel_all_effects()
	if act.mira.animator:
		act.mira.animator.set_hammer_state("idle")
		act.mira.animator.set_hammer_visible(false)
	act.labrador.stop_speech()
	GameState.release_all_gameplay_inputs()

	_expect(not Input.is_action_pressed("move_right"), "Held touch must be released on Home")
	act.queue_free()
	await get_tree().physics_frame

	# Reopen fresh activity instance and verify 2 pieces persisted & 2 missing pieces on ground
	var act2 := _spawn_activity(path)
	await get_tree().physics_frame
	_expect(act2.state.placed_parts.size() == 2, "Reopened activity must restore 2 placed parts")
	_expect(act2.state.is_part_placed("ladder") and act2.state.is_part_placed("window"), "Ladder and window restored")
	_expect(not act2.state.is_part_placed("platform") and not act2.state.is_part_placed("roof"), "Platform and roof remain missing")
	_expect(act2.builder._supply_nodes["platform"].visible and act2.builder._supply_nodes["roof"].visible, "Missing pieces reappear on ground")
	_expect(not act2.builder._supply_nodes["ladder"].visible and not act2.builder._supply_nodes["window"].visible, "Placed pieces stay retired from supply")

	act2.queue_free()
	await get_tree().physics_frame

func _test_return_and_housewarming() -> void:
	var path := _test_save_base + "_done.json"
	TreehouseState.delete_save_files(path)
	var pre := TreehouseState.new(path)
	for pid in TreehouseState.PART_IDS:
		pre.try_place_part(pid, pid, false)
	pre.save()

	var act := _spawn_activity(path)
	var joy_events: Array[Dictionary] = []
	act.joy.connect(func(pos: Vector3, finale: bool): joy_events.append({"pos": pos, "finale": finale}))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_expect(act.state.is_complete(), "Returning after completion restores all 4 parts")
	_expect(act.builder._resident_root.visible and act.builder._window_light.visible, "Lived-in finish restored on revisit")
	_expect(not act.builder._doorstep_pad.visible, "Decorating resumes before visits")
	_expect(joy_events.is_empty(), "Reloading a completed treehouse must NOT emit joy")

	# Verify post-completion Labrador help uses treehouse.decorate (NOT home.exit) and matches visual hint!
	# Finish any automatic clip before testing a deliberate tap.
	AudioManager.clear_dialogue_queue()
	act.labrador.request_help()
	_expect(act.last_help_cue == "treehouse.decorate", "Completed treehouse help must request treehouse.decorate, got: %s" % act.last_help_cue)
	_expect(act.last_help_cue != "home.exit", "Completed treehouse help must not request home.exit")
	_expect(act.last_help_visual_mode == "decor", "Completed hands-empty help must pulse decorations, got: %s" % act.last_help_visual_mode)
	await get_tree().process_frame
	_expect(act.builder._porch_pulse_ring.visible, "Decoration help must show porch ring")

	# Decorate: planter -> replace with bunting (1st swap) -> replace with lantern (2nd swap)
	_expect(await _walk_to(act, Vector3(-5.15, 0.0, 1.8)), "Walk along open lane above decor stands")
	_expect(await _walk_to(act, TreehouseBuilder.DECOR_STAND_POS["planter"]), "Walk to planter")
	_expect(act.carried_kind == "decor" and act.carried_id == "planter", "Picked up planter")
	# Wait past Labrador tap guard (0.65s = 39 frames at 60fps) and test help while carrying a decoration
	for _w in range(44):
		await get_tree().physics_frame
	# Finish any automatic clip before testing a deliberate tap.
	AudioManager.clear_dialogue_queue()
	act.labrador.request_help()
	_expect(act.last_help_cue == "treehouse.decorate", "Carrying decor help must request treehouse.decorate")
	_expect(act.last_help_visual_mode == "porch_decor", "Carrying decor help must highlight porch pad")
	_expect(await _walk_to(act, Vector3(-5.15, 0.0, 1.8)), "Step into open lane with planter")
	_expect(await _walk_to(act, Vector3(3.15, 0.0, 1.8)), "Cross to porch lane")
	_expect(await _walk_to(act, TreehouseBuilder.PORCH_DECOR_POS), "Place planter on porch")
	_expect(act.state.decoration == "planter", "Planter active")

	_expect(await _walk_to(act, Vector3(3.15, 0.0, 1.8)), "Step to open lane")
	_expect(await _walk_to(act, Vector3(-3.05, 0.0, 1.8)), "Align above bunting")
	_expect(await _walk_to(act, TreehouseBuilder.DECOR_STAND_POS["bunting"]), "Walk to bunting")
	_expect(act.carried_id == "bunting", "Picked up bunting")
	_expect(await _walk_to(act, Vector3(-3.05, 0.0, 1.8)), "Step into open lane with bunting")
	_expect(await _walk_to(act, Vector3(3.15, 0.0, 1.8)), "Cross to porch lane")
	_expect(await _walk_to(act, TreehouseBuilder.PORCH_DECOR_POS), "Install bunting")
	_expect(act.state.decoration == "bunting", "Bunting installed")
	_expect(not act.builder._decor_stand_nodes["planter"].visible and act.builder._decor_porch_nodes["planter"].visible, "Planter stays installed")

	_expect(await _walk_to(act, Vector3(3.15, 0.0, 1.8)), "Step to open lane")
	_expect(await _walk_to(act, Vector3(-0.95, 0.0, 1.8)), "Align above lantern")
	_expect(await _walk_to(act, TreehouseBuilder.DECOR_STAND_POS["lantern"]), "Walk to lantern")
	_expect(act.carried_id == "lantern", "Picked up lantern")
	_expect(await _walk_to(act, TreehouseBuilder.PORCH_DECOR_POS), "Install lantern")
	_expect(act.state.decoration == "lantern", "Lantern installed")
	_expect(act.delivery_count == 3, "All 3 decoration placements recorded")
	_expect(act.state.is_complete(), "Installing decorations never loses treehouse structure")
	_expect(joy_events.size() == 3, "Each decoration placement emits joy (expected 3, got %d)" % joy_events.size())

	_expect(not joy_events[0].finale and not joy_events[1].finale and joy_events[2].finale, "Exactly one housewarming, after the third delivery")
	_expect(act.replay_btn.visible and not act.builder._porch_pad.visible, "Finished yard offers replay and retires the porch target")
	for id in TreehouseState.DECORATION_IDS:
		_expect(act.builder._decor_porch_nodes[id].visible, "Kept " + id)
	for guest in act.builder._guest_nodes:
		_expect(guest.root.visible, "Housewarming guest " + guest.id)
	# Reusable completed play space: doorstep visits cycle friendly existing guests & playful window light!
	_expect(act.doorstep_visit_count == 0, "Last delivery never triggers a visit")
	_expect(await _walk_to(act, Vector3(2.0,0,3.4)), "Move away after party before a visit")
	var initial_guest: String = act.builder.get_active_guest_id()
	var initial_theme: int = act.builder.get_window_theme_index()
	_expect(await _walk_to(act, TreehouseBuilder.DOORSTEP_VISIT_POS), "Walk onto doorstep welcome mat (visit 1)")
	_expect(act.doorstep_visit_count == 1, "First doorstep visit recorded")
	_expect(act.builder.get_active_guest_id() != initial_guest, "Doorstep visit invites next friendly guest")
	_expect(act.builder.get_window_theme_index() != initial_theme, "Doorstep visit cycles playful window light")
	_expect(joy_events.size() == 4 and not bool(joy_events[3]["finale"]), "Doorstep visit emits non-finale joy")

	# Staying idle on doorstep mat must NOT repeat visit
	for _idle in range(12):
		await get_tree().physics_frame
	_expect(act.doorstep_visit_count == 1, "Idle on doorstep mat must not repeat trigger")

	# Step away past exit radius and visit again (cycles to 3rd guest: Chicken!)
	_expect(await _walk_to(act, Vector3(1.2, 0.0, 2.2)), "Step away from doorstep mat")
	_expect(await _walk_to(act, TreehouseBuilder.DOORSTEP_VISIT_POS), "Return to doorstep mat (visit 2)")
	_expect(act.doorstep_visit_count == 2, "Second doorstep visit recorded after stepping away")
	_expect(act.builder.get_active_guest_id() == "chicken", "Second visit invites existing Chicken guest, got: %s" % act.builder.get_active_guest_id())
	_expect(joy_events.size() == 5, "Second doorstep visit emits joy once")

	# Home mid-visit/celebration releases held touch cleanly & preserves completed state
	act._set_dir_hold("move_left", 9, true)
	act._clear_touch_holds()
	act.builder.cancel_all_effects()
	act.labrador.stop_speech()
	GameState.release_all_gameplay_inputs()
	_expect(not Input.is_action_pressed("move_left"), "Home mid-visit releases held touch")
	_expect(act.state.is_complete() and act.state.decoration == "lantern", "Home mid-visit preserves completed treehouse & lantern")

	act.queue_free()
	await get_tree().physics_frame

	var restored := _spawn_activity(path)
	await get_tree().physics_frame
	_expect(restored.state.is_finished() and restored.replay_btn.visible, "All ornaments survive reload")
	_expect(restored.get_node("PlayFeedback").showpiece.events.is_empty(), "No duplicate party on reload")
	restored.replay_btn.pressed.emit()
	_expect(restored.state.placed_parts.is_empty() and restored.state.decorations.is_empty() and not restored.replay_btn.visible, "Build again starts clean")
	restored.queue_free()
	await get_tree().physics_frame

func _test_legacy_replay_and_parent_restart() -> void:
	var path := _test_save_base + "_restart.json"
	TreehouseState.delete_save_files(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1, "placed_parts":["roof","ladder","window","platform"], "decoration":"planter"}))
	file.close()
	var act := _spawn_activity(path)
	await get_tree().physics_frame
	_expect(act.replay_btn.is_visible_in_tree() and not act.state.is_finished(), "Legacy built house offers replay before housewarming")
	_expect(act.state.decorations == ["planter"], "Opening the old save keeps its flowerpot")
	act.replay_btn.pressed.emit()
	await get_tree().physics_frame
	var readback := TreehouseState.new(path)
	_expect(readback.load_state() and readback.placed_parts.is_empty() and readback.decorations.is_empty(), "Replay persists an empty treehouse")
	for id in TreehouseState.PART_IDS:
		_expect(act.builder._supply_nodes[id].visible, "Replay restores " + id)
	act._pick_up_item("part", "roof", TreehouseBuilder.SUPPLY_POS.roof)
	act._commit_part_fit("roof")
	_expect(act.state.is_part_placed("roof") and not act.replay_btn.visible, "One part fitted before parent restart")
	act._toggle_parent_menu()
	var restart := act._parent_overlay.find_child("RestartTreehouse", true, false) as Button
	_expect(restart.is_visible_in_tree(), "Parent restart available mid-build")
	restart.pressed.emit()
	_expect(not get_tree().paused and not act._parent_overlay.visible, "Parent restart resumes play")
	for i in 36:
		await get_tree().physics_frame
	_expect(act._active_snap_count == 0 and act.state.placed_parts.is_empty() and act.builder._supply_nodes.roof.visible, "No stale snap after restart")
	_expect(readback.load_state() and readback.placed_parts.is_empty(), "Parent restart survives reopening")
	act.queue_free()
	await get_tree().physics_frame

func _test_touch_dpad_and_hud_hygiene() -> void:
	var path := _test_save_base + "_touch.json"
	TreehouseState.delete_save_files(path)
	var act := _spawn_activity(path)
	await get_tree().physics_frame

	# 1. Verify real InputEventScreenTouch moves Mira via D-Pad
	var right_btn: Button = act._key_visuals["move_right"]["btn"]
	var start_x: float = act.mira.global_position.x
	var press_ev := InputEventScreenTouch.new()
	press_ev.index = 1
	press_ev.pressed = true
	right_btn.gui_input.emit(press_ev)
	for _i in range(18):
		await get_tree().physics_frame
	var release_ev := InputEventScreenTouch.new()
	release_ev.index = 1
	release_ev.pressed = false
	right_btn.gui_input.emit(release_ev)
	await get_tree().physics_frame
	_expect(act.mira.global_position.x > start_x + 0.5, "Touch D-pad right must physically move Mira +X")
	_expect(not Input.is_action_pressed("move_right"), "Releasing touch must release move_right")

	# 2. Verify distinct high-contrast landing pad silhouettes & reduced guide clutter
	var mesh_signatures: Dictionary = {}
	for pid in TreehouseState.PART_IDS:
		_expect(act.builder._socket_emblems.has(pid), "Pad silhouette must exist for %s" % pid)
		var emb: Node3D = act.builder._socket_emblems[pid]
		_expect(emb.get_child_count() > 0, "Pad silhouette for %s must have visible geometry" % pid)
		var sig := "%d:%s" % [emb.get_child_count(), emb.get_child(0).mesh.get_class()]
		mesh_signatures[pid] = sig
		var guide: Node3D = act.builder._socket_guides[pid]
		if pid == "ladder":
			_expect(guide.get_child_count() == 0, "Ladder pad must have zero extra guide clutter")
		else:
			_expect(guide.get_child_count() <= 4, "Elevated socket %s guide should have minimal beads (<=4)" % pid)
	_expect(mesh_signatures["platform"] != mesh_signatures["ladder"] and mesh_signatures["window"] != mesh_signatures["roof"], "Pad silhouettes must be visually distinct across parts")

	# 3. Verify Labrador help request uses treehouse.fit when incomplete
	# Finish any automatic clip before testing a deliberate tap.
	AudioManager.clear_dialogue_queue()
	act.labrador.request_help()
	_expect(act.last_help_cue == "treehouse.fit", "Labrador help must request treehouse.fit")
	_expect(AudioManager.last_requested_line == "treehouse.fit", "AudioManager must receive treehouse.fit")
	_expect(act.last_help_visual_mode == "supply", "Hands-empty incomplete help must pulse supply")

	# 4. Verify zero visible child words or numerals in HUD
	var visible_texts := _collect_visible_text(act.hud_layer)
	_expect(visible_texts.is_empty(), "Child HUD must have zero visible text/numerals, found: %s" % str(visible_texts))

	act.queue_free()
	await get_tree().physics_frame

func _collect_visible_text(node: Node) -> Array[String]:
	var out: Array[String] = []
	if node is Control and not (node as Control).visible:
		return out
	if node is Label:
		var t := (node as Label).text.strip_edges()
		if not t.is_empty():
			out.append(t)
	elif node is Button:
		var t := (node as Button).text.strip_edges()
		if not t.is_empty():
			out.append(t)
	for c in node.get_children():
		out.append_array(_collect_visible_text(c))
	return out
