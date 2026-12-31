extends Node

# Automated headless verification suite for Game 4 · Missing Toys (Round 3).
# Run: /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/toys/run.tscn

const ToysScene := preload("res://activities/toys/main.tscn")
const ToysSaveScript := preload("res://activities/toys/toys_save.gd")

var activity: Node3D
var hero: MiraController
var passed: int = 0
var failures: int = 0
var temp_save_path: String = ""
var joy_events: Array[Dictionary] = []

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failures += 1
		print("FAIL ", label)

func _on_joy(world_pos: Vector3, finale: bool) -> void:
	joy_events.append({"pos": world_pos, "finale": finale})

func wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func wait_for_phase(target_phase: int, max_frames: int = 420) -> bool:
	for _i in range(max_frames):
		if is_instance_valid(activity) and activity.phase == target_phase:
			return true
		await get_tree().physics_frame
	return is_instance_valid(activity) and activity.phase == target_phase

func walk_to(dest: Vector3, max_frames: int = 240) -> void:
	for _i in range(max_frames):
		if not is_instance_valid(hero):
			break
		var diff := Vector2(dest.x - hero.position.x, dest.z - hero.position.z)
		if diff.length() < 0.14:
			break
		hero.test_input_override = diff.normalized()
		await get_tree().physics_frame
	if is_instance_valid(hero):
		hero.test_input_override = Vector2.ZERO
	await get_tree().physics_frame

func _ready() -> void:
	temp_save_path = "user://test_mira_toys_isolated_%d.json" % OS.get_process_id()
	var cleanup_store := ToysSaveScript.new(temp_save_path)
	cleanup_store.delete_save()
	var previous := cleanup_store._sanitize({"version":1,"variant":"two","target_basket_id":1,"toy_index":1})
	check(previous.variant=="swap" and previous.variant_states.two.target_basket_id==1 and previous.variant_states.two.toy_index==1,"Upgrade opens shuffle and keeps old two-basket draw")
	check(cleanup_store.default_state().variant=="swap","New saves start with three moving baskets")

	SaveManager.save_enabled = true
	SaveManager.replay = false
	GameState.reduced_motion = false

	activity = ToysScene.instantiate()
	activity.custom_save_path = temp_save_path
	activity.auto_start = false
	add_child(activity)
	activity.joy.connect(_on_joy)
	hero = activity.mira
	hero.use_test_input = true

	var fixed_cam: Transform3D = activity.camera.global_transform
	await wait_frames(4)

	# 1. Verify Mira spawns below demonstration, zero world mode pads, zero joy on boot/idle
	check(hero.position.z > 2.5, "Mira spawns below baskets so head never covers flight path")
	check(not hero.allow_powers, "Mira powers disabled in Missing Toys")
	check(activity.find_children("VariantDisplay_*", "", true, false).is_empty(), "All world mode pads removed")
	check(joy_events.is_empty(), "No joy emitted on load or idle")

	# 2. Seeded two-basket rounds for BOTH targets + ball playful interaction + joy(discovery & finale)
	for tid in [0, 1]:
		joy_events.clear()
		activity.seed_round("two", tid, 0, 1)
		check(await wait_for_phase(activity.Phase.SEARCH, 360), "Two-basket target %d reaches SEARCH" % tid)
		var fair: Dictionary = activity.verify_closed_fairness()
		check(fair["toy_hidden"] and fair["toy_shadows_off"] and fair["identical_baskets"],
			"Closed fairness verified for two-basket target %d" % tid)
		check(AudioManager.last_requested_line != "toys.watch", "toys.watch not played for ball")
		var tb: Node3D = activity._get_basket_by_id(tid)
		await walk_to(Vector3(tb.position.x, 0.0, tb.position.z + 0.95))
		check(await wait_for_phase(activity.Phase.FOUND, 340), "Found ball in two-basket target %d" % tid)
		check(activity._last_playful_toy_id == "ball", "Ball ran distinct playful catch interaction")
		check(joy_events.size() == 2 and not joy_events[0]["finale"] and joy_events[1]["finale"],
			"Ball discovery emitted joy(false) then reunion joy(true) once each (target %d)" % tid)
		await walk_to(Vector3(0.0, 0.0, 3.85))

	# 3. Three-basket round: ALL misses before success + toy_car victory lap + joy(discovery & finale)
	joy_events.clear()
	activity.seed_round("three", 2, 1, 1)
	check(activity.get_active_toy_id() == "toy_car", "Rotated in second prebuilt toy (toy_car)")
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Three-basket target 2 reaches SEARCH")
	var bf_before: int = activity._butterfly_count
	var b0: Node3D = activity._get_basket_by_id(0)
	var b1: Node3D = activity._get_basket_by_id(1)
	var b2: Node3D = activity._get_basket_by_id(2)

	# Miss 1: open empty basket 0
	await walk_to(Vector3(b0.position.x, 0.0, b0.position.z + 0.95))
	await wait_frames(6)
	check(b0.is_open, "Empty basket 0 stays open after miss")
	check(activity._butterfly_count == bf_before + 1, "Empty basket 0 released butterfly once")
	check(activity.phase == activity.Phase.SEARCH, "Miss does not reset round")
	check(not activity._toy_root.visible, "Toy stays hidden after miss")
	check(joy_events.is_empty(), "Empty basket miss does not emit joy")

	# Re-enter already open empty basket 0 -> duplicate protection
	await walk_to(Vector3(b0.position.x, 0.0, b0.position.z + 2.4))
	await walk_to(Vector3(b0.position.x, 0.0, b0.position.z + 0.95))
	await wait_frames(6)
	check(activity._butterfly_count == bf_before + 1, "Re-entering open empty basket does not duplicate butterfly")

	# Miss 2: open empty basket 1
	await walk_to(Vector3(b1.position.x, 0.0, b1.position.z + 0.95))
	await wait_frames(6)
	check(b1.is_open and b0.is_open, "Both empty baskets remain open")
	check(activity._butterfly_count == bf_before + 2, "Empty basket 1 released butterfly once")

	# Deliberate Labrador help during SEARCH requests toys.find and stays distinct from New Round
	var prev_rounds: int = activity.rounds_played
	activity.hud.labrador.request_help()
	await wait_frames(3)
	check(AudioManager.last_requested_line == "toys.find", "Labrador requests toys.find during SEARCH")
	check(activity.rounds_played == prev_rounds and activity.phase == activity.Phase.SEARCH, "Labrador help does not start a new round")

	# Now succeed at basket 2 -> toy_car playful lap + single reward + rabbit Cheer + joy(false, true)
	var rev_before: int = activity._reunion_count
	await walk_to(Vector3(b2.position.x, 0.0, b2.position.z + 0.95))
	check(await wait_for_phase(activity.Phase.FOUND, 360), "Three-basket target 2 found after all misses")
	check(activity._reunion_count == rev_before + 1, "Single reward counted exactly once")
	check(activity._last_playful_toy_id == "toy_car", "Toy car ran distinct victory lap interaction")
	check(joy_events.size() == 2 and not joy_events[0]["finale"] and joy_events[1]["finale"],
		"Toy car discovery emitted joy(false) then reunion joy(true) once each")
	check(activity.hud.new_round_btn.visible, "New Round button shown after reunion")
	var rclip: String = str(activity._rabbit_player.current_animation)
	check(rclip.ends_with("Cheer"), "Rabbit plays supplied Cheer clip on reunion")

	# 4. Walking over ALL former pad locations + clicking former pad during SEARCH does NOTHING!
	await walk_to(Vector3(0.0, 0.0, 3.85))
	activity.seed_round("two", 1, 0, 1)
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Two-basket round ready for former-pad walk test")
	for former_pad in [Vector3(-6.75, 0.0, -0.35), Vector3(-6.75, 0.0, 2.05), Vector3(-6.75, 0.0, 4.45)]:
		await walk_to(former_pad, 260)
		await wait_frames(4)
		check(activity.variant == "two" and activity.phase == activity.Phase.SEARCH and activity.target_basket_id == 1,
			"Walking over former pad %s does not switch mode or disrupt search" % str(former_pad))
	# Also test clicking former three-basket pad screen position
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	click_ev.position = activity.camera.unproject_position(Vector3(-6.75, 0.0, 2.05))
	activity._unhandled_input(click_ev)
	await wait_frames(3)
	check(activity.variant == "two" and activity.phase == activity.Phase.SEARCH, "Clicking former pad position does not switch mode")

	# 5. Stationary-at-closure requires fresh approach
	await walk_to(Vector3(-2.95, 0.0, 1.25))
	activity.seed_round("two", 0, 0, 1)
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Stationary-at-closure round reaches SEARCH")
	await wait_frames(20)
	check(activity.phase == activity.Phase.SEARCH and not activity._get_basket_by_id(0).is_open,
		"Waiting beside target basket at closure does NOT auto-open")
	await walk_to(Vector3(-2.95, 0.0, 2.85))
	await walk_to(Vector3(-2.95, 0.0, 1.25))
	check(await wait_for_phase(activity.Phase.FOUND, 340), "Fresh approach after stepping away opens target basket")

	# 6. Swap variant in BOTH directions (+1 and -1) + separated arcs + replay during swap
	await walk_to(Vector3(0.0, 0.0, 3.85))
	for sdir in [1, -1]:
		activity.seed_round("swap", 0, 1, sdir, [0, 1])
		check(await wait_for_phase(activity.Phase.SWAP, 360), "Swap dir %d reaches SWAP phase" % sdir)
		check(activity.baskets.size() == 3, "Swap shows three baskets")
		var max_z_sep := 0.0
		for _f in range(440):
			if activity.phase != activity.Phase.SWAP:
				break
			var sep := absf(activity.baskets[0].position.z - activity.baskets[1].position.z)
			max_z_sep = maxf(max_z_sep, sep)
			await get_tree().physics_frame
		check(activity.swaps_completed == 3, "Exactly three swaps before search")
		check(max_z_sep > 2.2, "Swap dir %d separates baskets on non-occluding arcs (max sep=%.2f)" % [sdir, max_z_sep])
		check(activity.phase == activity.Phase.SEARCH, "Swap dir %d transitions to SEARCH" % sdir)
		var moved_target: Node3D = activity._get_basket_by_id(0)
		check(moved_target.position.x > 2.0, "Swap dir %d moved target basket 0 to right slot" % sdir)
		await walk_to(Vector3(moved_target.position.x, 0.0, moved_target.position.z + 0.95))
		check(await wait_for_phase(activity.Phase.FOUND, 360), "Found swapped toy in dir %d" % sdir)
		await walk_to(Vector3(0.0, 0.0, 3.85))

	# The widest crossing must clear the stationary middle basket.
	GameState.reduced_motion = true
	activity.seed_round("swap", 2, 0, 1, [0,2])
	check(await wait_for_phase(activity.Phase.SWAP, 380),"Wide exchange begins")
	var separation := INF
	var history := []
	for frame in 560:
		if activity.phase != activity.Phase.SWAP:
			break
		for i in 3:
			for j in range(i+1,3):
				separation = minf(separation, activity.baskets[i].position.distance_to(activity.baskets[j].position))
		if history.size() < activity.swaps_completed:
			history.append([activity.baskets[0].slot_index,activity.baskets[1].slot_index,activity.baskets[2].slot_index])
		await get_tree().physics_frame
	check(separation>2.0, "All three baskets stay apart in reduced motion")
	check(activity.swaps_completed == 3 and activity.phase == activity.Phase.SEARCH,"Reduced motion retains all three exchanges")
	check(history.size() >= 2 and history[0]==[2,1,0] and history[1]==[1,2,0],"Ordered basket identities follow wide path")
	GameState.reduced_motion = false

	# Replay during swap repeats exact hide & swap without revealing answer
	activity.seed_round("swap", 1, 0, -1, [0, 1])
	check(await wait_for_phase(activity.Phase.SWAP, 360), "Entered SWAP for mid-swap replay check")
	await wait_frames(20)
	activity.replay_current_round()
	check(activity.phase == activity.Phase.SHOW_TOY, "Watch Again during swap restarts demonstration")
	check(activity.target_basket_id == 1 and activity.swap_dir == -1 and activity.toy_index == 0,
		"Watch Again preserves exact target, swap direction, and toy")
	check(await wait_for_phase(activity.Phase.SEARCH, 780), "Replayed swap finishes cleanly to SEARCH")
	check(not activity._toy_root.visible, "Replayed swap hides toy after closure")

	# 7. Per-variant preservation across intentional select_variant() switches AND reload + same-variant no-op!
	await walk_to(Vector3(0.0, 0.0, 3.85))
	activity.seed_round("two", 1, 0, 1)
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Set up two-basket search (target=1, ball)")
	# Open empty basket 0 in two-basket mode
	var two_empty: Node3D = activity._get_basket_by_id(0)
	await walk_to(Vector3(two_empty.position.x, 0.0, two_empty.position.z + 0.95))
	await wait_frames(6)
	check(two_empty.is_open, "Opened empty basket 0 in two-basket mode")
	await walk_to(Vector3(0.0, 0.0, 3.85))

	# Same-variant select_variant("two") must be a strict no-op!
	activity.select_variant("two")
	await wait_frames(3)
	check(activity.variant == "two" and activity.phase == activity.Phase.SEARCH and activity._get_basket_by_id(0).is_open,
		"select_variant(same) does not reset active search or open basket")

	# Switch to swap, run a seeded swap to SEARCH (target 2 moves to left slot!)
	activity.select_variant("swap")
	activity.seed_round("swap", 2, 1, -1, [2, 1])
	check(await wait_for_phase(activity.Phase.SEARCH, 780), "Swap mode reached SEARCH (target=2 in left slot, toy_car)")

	# Switch back to two -> restores exact target=1, ball, SEARCH, AND empty basket 0 still open, zero joy!
	joy_events.clear()
	activity.select_variant("two")
	await wait_frames(3)
	check(activity.variant == "two" and activity.phase == activity.Phase.SEARCH, "Switching back to two resumes SEARCH directly")
	check(activity.target_basket_id == 1 and activity.toy_index == 0, "Switching back to two preserved exact target and toy")
	check(activity._get_basket_by_id(0).is_open and not activity._get_basket_by_id(1).is_open,
		"Switching back to two preserved open empty basket 0 and closed target 1")
	check(joy_events.is_empty(), "Restoring variant does not emit joy")

	# Switch back to swap -> restores exact swapped basket 2 on left side, toy_car, swap_dir=-1!
	activity.select_variant("swap")
	await wait_frames(3)
	check(activity.variant == "swap" and activity.phase == activity.Phase.SEARCH, "Switching back to swap resumes SEARCH directly")
	check(activity.target_basket_id == 2 and activity.toy_index == 1 and activity.swap_dir == -1,
		"Switching back to swap preserved exact target, toy, and swap_dir")
	check(activity._get_basket_by_id(2).position.x < -2.0, "Switching back to swap preserved swapped basket position")

	# Reload entire scene from isolated save -> swap AND two BOTH preserved across reload!
	activity.queue_free()
	await wait_frames(4)
	joy_events.clear()
	activity = ToysScene.instantiate()
	activity.custom_save_path = temp_save_path
	activity.auto_start = true
	add_child(activity)
	activity.joy.connect(_on_joy)
	hero = activity.mira
	hero.use_test_input = true
	await wait_frames(4)
	check(activity.variant == "swap" and activity.phase == activity.Phase.SEARCH, "Reload restored active swap SEARCH")
	check(activity.target_basket_id == 2 and activity.toy_index == 1 and activity.swap_dir == -1,
		"Reload preserved swap target, toy, and swap_dir")
	check(activity._get_basket_by_id(2).position.x < -2.0, "Reload preserved swapped basket position")
	check(joy_events.is_empty(), "Reload does not emit joy")
	# Switch to two after reload -> two's exact search + open basket 0 STILL intact!
	activity.select_variant("two")
	await wait_frames(3)
	check(activity.variant == "two" and activity.phase == activity.Phase.SEARCH and activity.target_basket_id == 1 and activity.toy_index == 0,
		"After reload, switching back to two still preserves exact draw and search")
	check(activity._get_basket_by_id(0).is_open, "After reload, two-basket open empty lid is still preserved")

	# 8. Deterministic repeat-draw, unbiased 3-basket, toy/location independence & exact Watch Again
	activity.variant = "two"
	activity.set_rng_seed(20261230)
	var two_targets: Array[int] = []
	var two_toys: Array[int] = []
	var two_pairs := {}
	var two_loc_repeats := 0
	var two_toy_repeats := 0
	for _r in range(24):
		activity.start_new_round()
		if not two_targets.is_empty() and activity.target_basket_id == two_targets.back():
			two_loc_repeats += 1
		if not two_toys.is_empty() and activity.toy_index == two_toys.back():
			two_toy_repeats += 1
		two_targets.append(activity.target_basket_id)
		two_toys.append(activity.toy_index)
		two_pairs["%d_%d" % [activity.toy_index, activity.target_basket_id]] = true
	check(two_loc_repeats > 0 and two_loc_repeats < 23, "Two-basket draws allow consecutive location repeats (%d/23)" % two_loc_repeats)
	check(two_toy_repeats > 0 and two_toy_repeats < 23, "Toy draws allow consecutive toy repeats (%d/23)" % two_toy_repeats)
	check(two_pairs.size() == 4, "Toy and basket side are independent (4/4 pairs)")

	activity.variant = "three"
	activity.set_rng_seed(90909)
	var three_counts := [0, 0, 0]
	var three_repeats := 0
	var three_next_step := 0
	var prev_t3 := -1
	for _r in range(60):
		activity.start_new_round()
		three_counts[activity.target_basket_id] += 1
		if prev_t3 >= 0:
			if activity.target_basket_id == prev_t3:
				three_repeats += 1
			elif activity.target_basket_id == (prev_t3 + 1) % 3:
				three_next_step += 1
		prev_t3 = activity.target_basket_id
	check(three_counts[0] >= 12 and three_counts[1] >= 12 and three_counts[2] >= 12, "Three-basket draws cover all 3 slots evenly")
	check(three_repeats >= 10 and three_next_step <= 30, "Three-basket draws allow repeats without +1 bias")

	# 9. Touch D-Pad AND Arrow key movement routes (screen-aligned!)
	activity.seed_round("two", 1, 0, 1)
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Ready for touch & arrow movement test")
	await walk_to(Vector3(0.0, 0.0, 3.85))
	hero.use_test_input = false
	var start_z := hero.position.z
	var up_btn: Button = activity.hud.get_dir_button("move_up")
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 1
	touch_down.pressed = true
	touch_down.position = Vector2(20, 20)
	up_btn.gui_input.emit(touch_down)
	await wait_frames(18)
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 1
	touch_up.pressed = false
	touch_up.position = Vector2(20, 20)
	up_btn.gui_input.emit(touch_up)
	await wait_frames(2)
	check(hero.position.z < start_z - 0.35, "Touch D-pad Up moves visibly toward top of screen (-Z)")
	check(not Input.is_action_pressed("move_up"), "Releasing touch D-pad releases move_up")

	var start_x := hero.position.x
	Input.action_press("move_right")
	await wait_frames(18)
	Input.action_release("move_right")
	await wait_frames(2)
	check(hero.position.x > start_x + 0.35, "Arrow Right moves visibly right (+X)")
	hero.use_test_input = true

	# 10. Fixed camera check
	check(activity.camera.global_transform == fixed_cam, "Fixed camera never moved or cut")

	# 11. Returning Home MID-CELEBRATION cancels playful animation, releases held touch, and does NOT emit finale joy!
	joy_events.clear()
	var final_tb: Node3D = activity._get_basket_by_id(1)
	await walk_to(Vector3(final_tb.position.x, 0.0, final_tb.position.z + 0.95))
	check(await wait_for_phase(activity.Phase.REUNION, 40), "Entered REUNION celebration phase")
	check(joy_events.size() == 1 and not joy_events[0]["finale"], "Discovery joy(false) emitted before mid-celebration Home")
	var left_btn: Button = activity.hud.get_dir_button("move_left")
	var td2 := InputEventScreenTouch.new()
	td2.index = 2
	td2.pressed = true
	td2.position = Vector2(20, 20)
	left_btn.gui_input.emit(td2)
	check(Input.is_action_pressed("move_left"), "Touch hold active before mid-celebration Home")
	var tree := get_tree()
	GameState.has_booted_once = true
	activity.go_home()
	check(not Input.is_action_pressed("move_left"), "Mid-celebration Home released held touch input")
	check(GameState.active_activity == "home", "Mid-celebration Home returned cleanly to home state")
	check(not AudioManager.is_speaking(), "Mid-celebration Home left zero stale speech")
	check(joy_events.size() == 1, "Mid-celebration Home prevented late finale joy emission")

	# Clean up isolated test save and audio threads
	cleanup_store.delete_save()
	for audio in AudioManager.find_children("*", "AudioStreamPlayer", true, false):
		audio.stop()
	OS.delay_msec(150)

	print("TOYS_TESTS passed=%d failures=%d" % [passed, failures])
	tree.quit(int(failures > 0))
