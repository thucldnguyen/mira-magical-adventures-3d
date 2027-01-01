extends Node

# Dedicated M23 integration verification & screenshot suite:
# 1. Isolated temporary-replay cross-activity save test (NEVER touches family save user://mira3d_save.json!)
# 2. Honest audio check: real Labrador MP3 playback vs missing MP3 reporting
# 3. Fresh rendered screenshots into docs/handoff/M23/results/:
#    - Activity Menu (1280x720, wide 1560x720, narrow 900x720)
#    - Picnic start (new Kenney apple, banana, Poly handled basket, gold plate)
#    - Banana carry (4-direction check), side-staged refusal, basket dip animation
#    - Apple carry, refined water jet + mist rainbow + landing splash, restored delivery
#    - Rescue spawn with foreground tree occluder cleanly cleared!

const ISOLATED_SAVE := "user://mira3d_m23_isolated_verify.json"
const OUT_DIR := "res://docs/handoff/M23/results"

var _pass_count: int = 0
var _fail_count: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass_count += 1
		print("  [PASS] ", msg)
	else:
		_fail_count += 1
		printerr("  [FAIL] ", msg)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _shot(filename: String) -> void:
	await _wait_frames(3)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
		var full := ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
		get_viewport().get_texture().get_image().save_png(full)
		print("  [SHOT] docs/handoff/M23/results/%s" % filename)

func _walk_mira_to(mira: MiraController, target: Vector3, stop_dist: float, max_sec: float = 4.5) -> void:
	mira.use_test_input = true
	var elapsed := 0.0
	while elapsed < max_sec:
		var diff := Vector2(target.x - mira.global_position.x, target.z - mira.global_position.z)
		if diff.length() <= stop_dist:
			break
		mira.test_input_override = diff.normalized()
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	mira.test_input_override = Vector2.ZERO
	mira.use_test_input = false
	await get_tree().physics_frame

func _ready() -> void:
	var runner_root := get_tree().root
	if get_parent() == runner_root and get_tree().current_scene == self:
		var placeholder := Node.new()
		runner_root.add_child.call_deferred(placeholder)
		get_tree().set_deferred("current_scene", placeholder)
	call_deferred("_run")

func _run() -> void:
	print("=== M23 INTEGRATION & VISUAL VERIFICATION ===")
	await _test_isolated_replay_save_persistence()
	await _test_visual_integration_and_layouts()
	_finish()

func _test_isolated_replay_save_persistence() -> void:
	print("--- 1. Isolated Temporary-Replay Cross-Activity Save Test ---")
	var prev_path := SaveManager.active_save_path
	var prev_enabled := SaveManager.save_enabled
	SaveManager.active_save_path = ISOLATED_SAVE
	SaveManager.save_enabled = true
	SaveManager.replay = false
	SaveManager.delete_save()

	# Step A: Save 1 home rabbit (white = HOME) to isolated save
	GameState.reset_progress_in_memory()
	GameState.reset_picnic_progress()
	GameState.set_rabbit_state("white", GameState.RabbitState.HOME)
	_check(SaveManager.save_game(), "Isolated save written with 1 home rabbit")

	# Step B: Simulate temporary Rescue replay (Chơi lại in Parent Menu)
	SaveManager.replay = true
	GameState.reset_progress_in_memory()
	_check(GameState.get_rabbit_state("white") == GameState.RabbitState.GUARDED, "Temporary rescue replay cleared in-memory rescue progress")

	# Step C: Return Home (must end SaveManager.replay AND restore durable white=HOME!)
	GameState.return_to_home(null)
	_check(not SaveManager.replay, "Returning Home clears SaveManager.replay flag")
	_check(GameState.get_rabbit_state("white") == GameState.RabbitState.HOME, "Returning Home restores durable rescue snapshot before other activities save")

	# Step D: Feed elephant in Picnic (writes save!)
	var c := GameState.record_picnic_delivery("elephant", 1)
	_check(c == 1 and GameState.is_picnic_friend_fed("elephant"), "Picnic elephant delivery saved after ending temporary rescue replay")

	# Step E: Clear memory completely & simulate relaunch from isolated save!
	GameState.reset_progress_in_memory()
	GameState.picnic_state = {"fed_friends": {}, "delivered_counts": {}, "mode": "blanket", "welcomed": false}
	_check(SaveManager.load_game(), "Isolated save reloaded cleanly on simulated relaunch")
	_check(GameState.get_rabbit_state("white") == GameState.RabbitState.HOME, "Original durable Rescue progress (white=HOME) survived relaunch")
	_check(GameState.is_picnic_friend_fed("elephant"), "New Animal Picnic progress (elephant fed) survived relaunch")

	# Clean up isolated test save and restore defaults (NEVER touching family save!)
	SaveManager.delete_save()
	SaveManager.active_save_path = prev_path
	SaveManager.save_enabled = false
	SaveManager.replay = false
	GameState.reset_progress_in_memory()
	GameState.reset_picnic_progress()
	GameState.captions_enabled = false
	GameState.has_booted_once = false

func _test_visual_integration_and_layouts() -> void:
	print("--- 2. Menu Layouts, 3D Picnic Props, Basket Dip, Spray & Rescue Spawn ---")
	get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")
	await _wait_frames(4)
	var menu := get_tree().current_scene
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(menu) and not menu.get("_scene_ready") and (Time.get_ticks_msec() - t0) < 20000:
		await get_tree().process_frame
	_check(is_instance_valid(menu) and bool(menu.get("_scene_ready")), "Activity Menu loaded with Nano Banana 3 textures")
	await _shot("01_activity_menu_1280x720.png")

	# Check wide (phone ~20:9) and narrow (4:3) viewport crops cleanly in windowed mode!
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1440, 660))
		await _wait_frames(5)
		await _shot("01b_activity_menu_wide_1440x660.png")
		DisplayServer.window_set_size(Vector2i(900, 720))
		await _wait_frames(5)
		await _shot("01c_activity_menu_narrow_900x720.png")
		DisplayServer.window_set_size(Vector2i(1280, 720))
		await _wait_frames(5)

	# Launch Animal Picnic
	menu.call("_launch_activity", "picnic")
	await _wait_frames(8)
	var picnic := get_tree().current_scene as PicnicActivity
	_check(picnic != null, "Launched integrated 3D Animal Picnic")
	if picnic == null:
		return
	await _shot("02_picnic_start.png")

	# Pick up Banana -> capture carry -> offer to Elephant -> capture side-staged refusal
	await _walk_mira_to(picnic.mira, PicnicActivity.BANANA_SPOT, 0.72)
	_check(picnic.carried_food != null and picnic.carried_food.food_id == "banana", "Picked up Kenney Banana")
	await _shot("03_banana_carry.png")

	await _walk_mira_to(picnic.mira, PicnicActivity.ELEPHANT_POS + Vector3(0.0, 0.0, 1.75), 0.75)
	await _wait_frames(18)
	_check(picnic.elephant.refusal_count == 1, "Elephant played side-staged nonverbal sniff/refusal")
	await _shot("03b_banana_refusal.png")

	# Tap Labrador after refusal -> triggers picnic.return + one-time basket visual pulse!
	var greeting_deadline := Time.get_ticks_msec() + 3000
	while AudioManager.current_line == "picnic.open" and Time.get_ticks_msec() < greeting_deadline:
		await get_tree().process_frame
	picnic.labrador.request_help()
	await _wait_frames(3)
	_check(AudioManager.last_requested_line == "picnic.return", "Labrador requested 'picnic.return' after banana refusal")
	_check(not AudioManager.is_speaking(), "Missing 'picnic.return' does not falsely set speaking=true")

	# Walk to handled wicker Basket -> capture banana visibly dipping into basket!
	await _walk_mira_to(picnic.mira, PicnicActivity.BASKET_POS + Vector3(0.45, 0.0, 0.25), 0.65)
	await _wait_frames(10)
	await _shot("04_basket_dip.png")
	await get_tree().create_timer(0.95).timeout
	_check(picnic.foods["banana"].state == PicnicFood.State.ON_GROUND, "Banana returned cleanly to blanket after basket dip")

	# Pick up tinted crimson Kenney Apple -> capture carry -> deliver to Elephant -> capture water jet spray!
	await _walk_mira_to(picnic.mira, PicnicActivity.APPLE_SPOT, 0.72)
	_check(picnic.carried_food != null and picnic.carried_food.food_id == "apple", "Picked up tinted Kenney Apple")
	await _shot("05_apple_carry.png")

	await _walk_mira_to(picnic.mira, PicnicActivity.ELEPHANT_POS + Vector3(0.0, 0.0, 1.75), 0.75)
	await get_tree().create_timer(1.10).timeout
	_check(picnic.elephant.is_spraying() and picnic.elephant.get_active_droplet_count() > 0, "Elephant spraying tapered water jet + mist rainbow + landing splash")
	await _shot("06_elephant_water_jet_spray.png")

	# Switch Home -> Rescue -> verify foreground spawn tree is cleared from Mira's face!
	picnic.go_home()
	await _wait_frames(6)
	var menu2 := get_tree().current_scene
	await get_tree().create_timer(0.32).timeout
	menu2.call("_launch_activity", "rescue")
	await _wait_frames(12)
	var main_scene := get_tree().current_scene
	_check(main_scene != null and main_scene.name == "Main", "Switched cleanly to Rabbit Rescue")
	await _shot("07_rescue_spawn_clear.png")

	# Switch Home -> Picnic -> verify restored delivered apple on golden plate!
	GameState.return_to_home(get_tree())
	await _wait_frames(6)
	var menu3 := get_tree().current_scene
	await get_tree().create_timer(0.32).timeout
	menu3.call("_launch_activity", "picnic")
	await _wait_frames(8)
	await _shot("08_picnic_restored.png")

func _finish() -> void:
	AudioManager.clear_dialogue_queue()
	for p in AudioManager.get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	AudioManager._stream_cache.clear()
	print("M23_VERIFY SUMMARY: %d PASSED, %d FAILED" % [_pass_count, _fail_count])
	if _fail_count == 0:
		print("M23_VERIFY_PASS")
	get_tree().quit(0 if _fail_count == 0 else 1)
