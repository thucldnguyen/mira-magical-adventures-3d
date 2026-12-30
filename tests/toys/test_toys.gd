extends Node

# Automated headless verification suite for Game 4 · Missing Toys.
# Run: /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --quit-after 12000 res://tests/toys/run.tscn

const ToysScene := preload("res://activities/toys/main.tscn")
const ToysSaveScript := preload("res://activities/toys/toys_save.gd")

var activity: Node3D
var hero: MiraController
var passed: int = 0
var failures: int = 0
var temp_save_path: String = ""

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failures += 1
		print("FAIL ", label)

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

	# Keep family saves untouched while allowing isolated toys save testing
	SaveManager.save_enabled = true
	SaveManager.replay = false
	GameState.reduced_motion = false

	activity = ToysScene.instantiate()
	activity.custom_save_path = temp_save_path
	activity.auto_start = false
	add_child(activity)
	hero = activity.mira
	hero.use_test_input = true

	var fixed_cam: Transform3D = activity.camera.global_transform
	await wait_frames(4)

	# 1. Verify Mira spawns below demonstration & hammer hidden & powers disabled
	check(hero.position.z > 2.5, "Mira spawns below baskets so head never covers flight path")
	check(not hero.allow_powers, "Mira powers disabled in Missing Toys")
	check(activity.get_active_toy_id() == "ball", "Starts with existing prebuilt ball toy")

	# 2. Seeded two-basket rounds for BOTH target indices (0 and 1)
	for tid in [0, 1]:
		activity.seed_round("two", tid, 0, 1)
		check(await wait_for_phase(activity.Phase.SEARCH, 360), "Two-basket target %d reaches SEARCH" % tid)
		var fair: Dictionary = activity.verify_closed_fairness()
		check(fair["toy_hidden"] and fair["toy_shadows_off"] and fair["identical_baskets"],
			"Closed fairness verified for two-basket target %d" % tid)
		check(AudioManager.last_requested_line != "toys.watch", "toys.watch not played for ball")
		var tb: Node3D = activity._get_basket_by_id(tid)
		await walk_to(Vector3(tb.position.x, 0.0, tb.position.z + 0.95))
		check(await wait_for_phase(activity.Phase.FOUND, 260), "Found toy in two-basket target %d" % tid)
		await walk_to(Vector3(0.0, 0.0, 3.65))

	# 3. Three-basket round: ALL misses before success + butterfly once + duplicate protection + single reward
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

	# Now succeed at basket 2 -> single reward + rabbit Cheer
	var rev_before: int = activity._reunion_count
	await walk_to(Vector3(b2.position.x, 0.0, b2.position.z + 0.95))
	check(await wait_for_phase(activity.Phase.FOUND, 260), "Three-basket target 2 found after all misses")
	check(activity._reunion_count == rev_before + 1, "Single reward counted exactly once")
	check(activity.hud.new_round_btn.visible, "New Round button shown after reunion")
	var rclip: String = str(activity._rabbit_player.current_animation)
	check(rclip.ends_with("Cheer"), "Rabbit plays supplied Cheer clip on reunion")

	# Test remaining three-basket target indices (0 and 1)
	for tid in [0, 1]:
		await walk_to(Vector3(0.0, 0.0, 3.65))
		activity.seed_round("three", tid, 0, 1)
		check(await wait_for_phase(activity.Phase.SEARCH, 360), "Three-basket target %d reaches SEARCH" % tid)
		var tb: Node3D = activity._get_basket_by_id(tid)
		await walk_to(Vector3(tb.position.x, 0.0, tb.position.z + 0.95))
		check(await wait_for_phase(activity.Phase.FOUND, 260), "Found toy in three-basket target %d" % tid)

	# 4. Remaining stationary beside correct basket at closure requires fresh approach!
	await walk_to(Vector3(-2.95, 0.0, 0.95))
	activity.seed_round("two", 0, 0, 1)
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Stationary-at-closure round reaches SEARCH")
	await wait_frames(20)
	check(activity.phase == activity.Phase.SEARCH and not activity._get_basket_by_id(0).is_open,
		"Waiting beside target basket at closure does NOT auto-open")
	# Step outside exit radius, then approach again
	await walk_to(Vector3(-2.95, 0.0, 2.55))
	await walk_to(Vector3(-2.95, 0.0, 0.95))
	check(await wait_for_phase(activity.Phase.FOUND, 260), "Fresh approach after stepping away opens target basket")

	# 5. Swap variant in BOTH directions (+1 and -1) + separated arcs + replay during swap
	await walk_to(Vector3(0.0, 0.0, 3.65))
	for sdir in [1, -1]:
		activity.seed_round("swap", 0, 1, sdir, [0, 1])
		check(await wait_for_phase(activity.Phase.SWAP, 360), "Swap dir %d reaches SWAP phase" % sdir)
		var max_z_sep := 0.0
		for _f in range(180):
			if activity.phase != activity.Phase.SWAP:
				break
			var sep := absf(activity.baskets[0].position.z - activity.baskets[1].position.z)
			max_z_sep = maxf(max_z_sep, sep)
			await get_tree().physics_frame
		check(max_z_sep > 2.2, "Swap dir %d separates baskets on non-occluding arcs (max sep=%.2f)" % [sdir, max_z_sep])
		check(activity.phase == activity.Phase.SEARCH, "Swap dir %d transitions to SEARCH" % sdir)
		var moved_target: Node3D = activity._get_basket_by_id(0)
		check(moved_target.position.x > 2.0, "Swap dir %d moved target basket 0 to right slot" % sdir)
		var fair_sw: Dictionary = activity.verify_closed_fairness()
		check(fair_sw["toy_hidden"] and fair_sw["toy_shadows_off"] and fair_sw["identical_baskets"],
			"Closed fairness holds after swap dir %d" % sdir)
		await walk_to(Vector3(moved_target.position.x, 0.0, moved_target.position.z + 0.95))
		check(await wait_for_phase(activity.Phase.FOUND, 260), "Found swapped toy in dir %d" % sdir)
		await walk_to(Vector3(0.0, 0.0, 3.65))

	# Replay during the swap repeats the exact same hide & swap without revealing answer!
	activity.seed_round("swap", 1, 0, -1, [0, 1])
	check(await wait_for_phase(activity.Phase.SWAP, 360), "Entered SWAP for mid-swap replay check")
	await wait_frames(20)
	activity.replay_current_round()
	check(activity.phase == activity.Phase.SHOW_TOY, "Watch Again during swap restarts demonstration")
	check(activity.target_basket_id == 1 and activity.swap_dir == -1 and activity.toy_index == 0,
		"Watch Again preserves exact target, swap direction, and toy")
	check(await wait_for_phase(activity.Phase.SEARCH, 500), "Replayed swap finishes cleanly to SEARCH")
	check(not activity._toy_root.visible, "Replayed swap hides toy after closure")

	# 6. Physical variant switching by walking onto variant display pad
	await walk_to(Vector3(-6.75, 0.0, 2.05)) # three-basket pad
	await wait_frames(4)
	check(activity.variant == "three" and activity.baskets.size() == 3, "Walking onto physical 3-basket pad switches variant")
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Switched 3-basket variant reaches SEARCH")

	# 6b. Deterministic repeat-draw, unbiased 3-basket, toy/location independence & exact Watch Again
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
		check(AudioManager.last_requested_line != "toys.watch", "Never requests teddy speech toys.watch on ball/car draw")
	check(two_loc_repeats > 0 and two_loc_repeats < 23, "Two-basket draws allow true consecutive location repeats (repeats=%d/23)" % two_loc_repeats)
	check(two_toy_repeats > 0 and two_toy_repeats < 23, "Toy draws allow true consecutive toy repeats (repeats=%d/23)" % two_toy_repeats)
	check(two_pairs.size() == 4, "Toy and basket side are independent (all 4 pairs observed: %d/4)" % two_pairs.size())

	# Swap mode: consecutive repeats for BOTH target location and swap direction
	activity.variant = "swap"
	activity.set_rng_seed(424242)
	var swap_loc_repeats := 0
	var swap_dir_repeats := 0
	var prev_st := -1
	var prev_sd := 0
	for _r in range(24):
		activity.start_new_round()
		if prev_st >= 0 and activity.target_basket_id == prev_st:
			swap_loc_repeats += 1
		if prev_sd != 0 and activity.swap_dir == prev_sd:
			swap_dir_repeats += 1
		prev_st = activity.target_basket_id
		prev_sd = activity.swap_dir
	check(swap_loc_repeats > 0 and swap_loc_repeats < 23, "Swap draws allow consecutive target repeats (repeats=%d/23)" % swap_loc_repeats)
	check(swap_dir_repeats > 0 and swap_dir_repeats < 23, "Swap draws allow consecutive swap_dir repeats (repeats=%d/23)" % swap_dir_repeats)

	# Watch Again preserves exact target, toy, and swap_dir without advancing RNG
	var wa_target: int = activity.target_basket_id
	var wa_toy: int = activity.toy_index
	var wa_dir: int = activity.swap_dir
	activity.replay_current_round()
	check(activity.target_basket_id == wa_target and activity.toy_index == wa_toy and activity.swap_dir == wa_dir,
		"Watch Again preserves exact target, toy, and swap_dir after independent draw")

	# Three-basket mode: unbiased draws across all 3 slots including repeats (no +1 bias)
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
	check(three_counts[0] >= 12 and three_counts[1] >= 12 and three_counts[2] >= 12,
		"Three-basket draws cover all 3 slots evenly (%s)" % str(three_counts))
	check(three_repeats >= 10, "Three-basket draws allow true consecutive repeats (%d/59)" % three_repeats)
	check(three_next_step <= 30, "Three-basket draws are not biased toward (prev+1)%%3 (%d/59)" % three_next_step)

	# Verify Labrador help never speaks teddy line during ball or toy_car demonstration
	for ti in [0, 1]:
		activity.seed_round("two", 0, ti, 1)
		await wait_frames(4)
		activity.hud.labrador.request_help()
		await wait_frames(2)
		check(AudioManager.last_requested_line != "toys.watch", "Labrador help never uses toys.watch for toy_index=%d" % ti)

	# 7. Real Touch D-Pad AND Arrow key movement routes (screen-aligned!)
	await walk_to(Vector3(0.0, 0.0, 3.65))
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

	# 8. Leaving with an empty lid open & re-entering restores unfinished round by replaying demonstration
	activity.seed_round("three", 2, 1, 1)
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Prepared unfinished round for leave-and-restore check")
	var empty_b: Node3D = activity._get_basket_by_id(0)
	await walk_to(Vector3(empty_b.position.x, 0.0, empty_b.position.z + 0.95))
	await wait_frames(6)
	check(empty_b.is_open, "Left an empty lid open before exiting")

	# Re-instantiate Missing Toys with same isolated save file -> must restore variant/target/toy & replay demo!
	activity.queue_free()
	await wait_frames(4)
	activity = ToysScene.instantiate()
	activity.custom_save_path = temp_save_path
	activity.auto_start = true
	add_child(activity)
	hero = activity.mira
	hero.use_test_input = true
	await wait_frames(4)
	check(activity.variant == "three" and activity.target_basket_id == 2 and activity.toy_index == 1,
		"Re-entering restores saved variant, target, and toy")
	check(activity.phase == activity.Phase.SHOW_TOY, "Unfinished round restores by replaying demonstration")
	check(await wait_for_phase(activity.Phase.SEARCH, 360), "Restored demonstration completes to SEARCH")

	# 9. Fixed camera check
	check(activity.camera.global_transform == fixed_cam, "Fixed camera never moved or cut")

	# 10. Returning Home DURING reunion while a touch direction is held cancels everything cleanly!
	var final_tb: Node3D = activity._get_basket_by_id(2)
	await walk_to(Vector3(final_tb.position.x, 0.0, final_tb.position.z + 0.95))
	check(await wait_for_phase(activity.Phase.REUNION, 40), "Entered REUNION phase")
	# Simulate held touch right before pressing Home
	var left_btn: Button = activity.hud.get_dir_button("move_left")
	var td2 := InputEventScreenTouch.new()
	td2.index = 2
	td2.pressed = true
	td2.position = Vector2(20, 20)
	left_btn.gui_input.emit(td2)
	check(Input.is_action_pressed("move_left"), "Touch hold active before mid-reunion Home")
	var tree := get_tree()
	GameState.has_booted_once = true
	activity.go_home()
	check(not Input.is_action_pressed("move_left"), "Mid-reunion Home released held touch input")
	check(GameState.active_activity == "home", "Mid-reunion Home returned cleanly to home state")
	check(not AudioManager.is_speaking(), "Mid-reunion Home left zero stale speech")

	# Clean up isolated test save and audio threads
	cleanup_store.delete_save()
	for audio in AudioManager.find_children("*", "AudioStreamPlayer", true, false):
		audio.stop()
	OS.delay_msec(150)

	print("TOYS_TESTS passed=%d failures=%d" % [passed, failures])
	tree.quit(int(failures > 0))
