extends Node

# Automated acceptance + rendered screenshot verification for M21 vertical slice:
# Shared Activity Menu, Home/Esc navigation, Labrador anti-nagging guide,
# 3D Animal Picnic Elephant interaction (apple spray + banana refusal + return basket),
# mid-action Home switches, independent persistence, and zero child-facing text/numerals.

var _fail_count: int = 0
var _pass_count: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass_count += 1
		print("  [PASS] ", msg)
	else:
		_fail_count += 1
		printerr("  [FAIL] ", msg)

func _shot(label: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://build/slice_%s.png" % label))
		print("  [SHOT] build/slice_%s.png" % label)

func _collect_visible_child_text(node: Node, out: Array[String]) -> void:
	if node is Control:
		var ctrl := node as Control
		if not ctrl.is_visible_in_tree():
			return
		# Skip adult-only ParentOverlay and optional CaptionPanel (hidden by default)
		if ctrl.name == "ParentOverlay":
			return
		if ctrl is Label:
			var t := (ctrl as Label).text.strip_edges()
			if not t.is_empty():
				out.append("%s: '%s'" % [ctrl.get_path(), t])
		elif ctrl is Button:
			var bt := (ctrl as Button).text.strip_edges()
			if not bt.is_empty():
				out.append("%s: '%s'" % [ctrl.get_path(), bt])
	for c in node.get_children():
		_collect_visible_child_text(c, out)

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

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.reset_progress_in_memory()
	GameState.reset_picnic_progress()
	GameState.captions_enabled = false
	GameState.has_booted_once = false
	GameState.picnic_state["welcomed"] = false
	# Keep the test runner alive on root across change_scene_to_file() transitions!
	var runner_root := get_tree().root
	if get_parent() == runner_root and get_tree().current_scene == self:
		var placeholder := Node.new()
		runner_root.add_child.call_deferred(placeholder)
		get_tree().set_deferred("current_scene", placeholder)
	call_deferred("_run")

func _run() -> void:
	print("=== M21 PLAYGROUND VERTICAL SLICE CHECK ===")

	# 1. Load Shared Activity Menu (fresh save)
	get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")
	await _wait_frames(4)
	var menu := get_tree().current_scene
	var start_ms := Time.get_ticks_msec()
	while is_instance_valid(menu) and not menu.get("_scene_ready") and (Time.get_ticks_msec() - start_ms) < 20000:
		await get_tree().process_frame

	_check(is_instance_valid(menu) and bool(menu.get("_scene_ready")), "Activity Menu ready on fresh save")
	var menu_cards: Array = menu.get("_activity_cards")
	var ids := []
	var occupied := [menu.get("_labrador").get_global_rect(), menu.get("_parent_btn").get_global_rect()]
	for card in menu_cards:
		ids.append(card.id)
		var button: Button = card.btn
		var bounds := button.get_global_rect()
		var clear: bool = get_viewport().get_visible_rect().encloses(bounds)
		for reserved in occupied:
			clear = clear and not bounds.intersects(reserved)
		occupied.append(bounds)
		var painting := button.get_child(0).get_child(0) as TextureRect
		_check(clear and not button.disabled and painting != null and painting.texture != null,
			"%s has a picture and a separate reachable button" % card.id)
	_check(ids == ["rescue", "picnic", "garden", "toys", "train", "treehouse"], "All six games in reading order")
	var menu_texts: Array[String] = []
	_collect_visible_child_text(menu, menu_texts)
	_check(menu_texts.is_empty(), "Zero visible text/numerals on Activity Menu (found: %s)" % str(menu_texts))
	await _shot("01_activity_menu")

	# Arrow right selects Picnic, Enter launches PicnicActivity!
	_send_key(KEY_RIGHT)
	await _wait_frames(2)
	_check(int(menu.get("_selected_index")) == 1, "Arrow Right moves Activity Menu highlight to Animal Picnic")
	_send_key(KEY_ENTER)
	await _wait_frames(6)

	var picnic := get_tree().current_scene as PicnicActivity
	_check(picnic != null, "Enter opens 3D Animal Picnic directly from fresh save")
	if picnic == null:
		_finish()
		return

	_check(picnic.elephant.has_valid_trunk_rig(), "Elephant GLB rig verified (Head, TrunkBase/Mid/Tip, WaterSprayOrigin)")
	var picnic_texts: Array[String] = []
	_collect_visible_child_text(picnic, picnic_texts)
	_check(picnic_texts.is_empty(), "Zero visible text/numerals in Animal Picnic child HUD (found: %s)" % str(picnic_texts))
	await _shot("02_picnic_start")

	# 2. Verify screen-aligned 4-direction movement from fixed camera!
	var finished := [false]
	AudioManager._voice_player.finished.connect(func(): finished[0] = true, CONNECT_ONE_SHOT)
	var cam := picnic.camera
	var mira := picnic.mira
	var dir_tests := [
		{"vec": Vector2(0, -1), "name": "Up",    "expect": Vector2(0, -1)},
		{"vec": Vector2(0,  1), "name": "Down",  "expect": Vector2(0,  1)},
		{"vec": Vector2(-1, 0), "name": "Left",  "expect": Vector2(-1, 0)},
		{"vec": Vector2( 1, 0), "name": "Right", "expect": Vector2( 1, 0)},
	]
	for dt in dir_tests:
		var p0 := cam.unproject_position(mira.global_position)
		mira.use_test_input = true
		mira.test_input_override = dt["vec"]
		for _f in range(10):
			await get_tree().physics_frame
		mira.test_input_override = Vector2.ZERO
		mira.use_test_input = false
		var p1 := cam.unproject_position(mira.global_position)
		var delta_px := (p1 - p0).normalized()
		var dot := delta_px.dot(dt["expect"])
		_check(dot > 0.85, "Screen-aligned direction %s moves visibly in expected screen axis (dot=%.2f)" % [dt["name"], dot])

	_check(finished[0] or AudioManager.current_line == "picnic.open", "Walking keeps the rabbit greeting intact")
	var deadline := Time.get_ticks_msec() + 3200
	while not finished[0] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(finished[0], "Rabbit greeting reaches natural audio completion")

	# 3. Walk to Banana -> auto pickup -> offer to Elephant -> nonverbal refusal!
	await _walk_mira_to(mira, PicnicActivity.BANANA_SPOT, 0.75)
	_check(picnic.carried_food != null and picnic.carried_food.food_id == "banana", "Auto-picked up Banana on approach")

	var reqs_before_refusal := AudioManager.total_dialogue_requests
	await _walk_mira_to(mira, PicnicActivity.ELEPHANT_POS + Vector3(0.0, 0.0, 1.75), 0.75)
	await _wait_frames(18)
	_check(picnic.elephant.refusal_count == 1, "Elephant triggers warm nonverbal sniff/head-shake refusal on Banana")
	_check(picnic.carried_food != null and picnic.carried_food.food_id == "banana", "Mira keeps carrying Banana after refusal")
	_check(GameState.get_picnic_delivery_count("elephant") == 0, "Wrong offer does NOT increment delivery count")
	_check(AudioManager.total_dialogue_requests == reqs_before_refusal, "Banana refusal stays completely quiet/nonverbal")
	await _shot("03_banana_refusal")

	# 4. Walk to Return Basket -> food dips into basket and returns cleanly to blanket!
	await _walk_mira_to(mira, PicnicActivity.BASKET_POS + Vector3(0.4, 0.0, 0.2), 0.65)
	await _wait_frames(8)
	_check(picnic.carried_food == null, "Return basket releases carried Banana cleanly")
	var banana_node: PicnicFood = picnic.foods["banana"]
	_check(banana_node.state == PicnicFood.State.RETURNING_BASKET or banana_node.state == PicnicFood.State.ON_GROUND, "Banana visibly dips into basket before returning to blanket")
	await get_tree().create_timer(0.95).timeout
	_check(banana_node.state == PicnicFood.State.ON_GROUND, "Banana settles back in reach on blanket after basket dip")

	# 5. Idle + anti-nagging check + deliberate Labrador help (honest missing-audio check!) + double-tap ignore!
	var reqs_before_idle := AudioManager.total_dialogue_requests
	for _idle in range(30):
		await get_tree().physics_frame
	_check(AudioManager.total_dialogue_requests == reqs_before_idle, "Zero recurring/idle voice coaching while idle")

	picnic.labrador.request_help()
	await _wait_frames(2)
	_check(AudioManager.last_requested_line == "picnic.pick", "Deliberate Labrador tap triggers context cue 'picnic.pick'")
	_check(AudioManager.is_voice_actually_playing() == AudioManager.has_voice_clip("picnic.pick"), "Honest audio status matches actual MP3 availability for 'picnic.pick'")
	if not AudioManager.has_voice_clip("picnic.pick"):
		_check(not AudioManager.is_speaking() and AudioManager.missing_audio_cues.has("picnic.pick"), "Missing 'picnic.pick' MP3 reported as missing without fake speaking state")
	var reqs_after_help := AudioManager.total_dialogue_requests
	picnic.labrador.request_help() # Accidental double-tap within guard
	_check(AudioManager.total_dialogue_requests == reqs_after_help, "Accidental double-tap on Labrador is ignored")

	# Wait for brief tap guard to expire before next deliberate test tap
	await get_tree().create_timer(0.70).timeout

	# 6. Mid-carry switch to Home -> Rescue (verify REAL Labrador MP3 playback & Esc cancellation!) -> back to Picnic!
	await _walk_mira_to(mira, Vector3(-2.0, 0.0, 4.55), 0.55)
	await _walk_mira_to(mira, PicnicActivity.APPLE_SPOT, 0.65)
	_check(picnic.carried_food != null and picnic.carried_food.food_id == "apple", "Auto-picked up Red Apple on approach")
	picnic.labrador.request_help()
	await _wait_frames(2)
	_check(AudioManager.last_requested_line == "picnic.carry", "Deliberate Labrador tap while carrying triggers 'picnic.carry'")

	# Hit Esc mid-carry!
	_send_key(KEY_ESCAPE)
	await _wait_frames(6)
	_check(not AudioManager.is_speaking(), "Home/Esc keeps speech stopped cleanly")
	var menu2 := get_tree().current_scene
	_check(menu2 != null and menu2.name == "StartScreen", "Esc returns directly from Picnic to Activity Menu")
	_check(float(menu2.get("_input_guard_timer")) > 0.0, "Exit-tap guard active on Home return to prevent accidental launch underneath")

	# Wait out exit guard, enter Rabbit Rescue to verify Home + Labrador + REAL MP3 voice start & Esc stop!
	await get_tree().create_timer(0.32).timeout
	menu2.call("_launch_activity", "rescue")
	await _wait_frames(12)
	var main_scene := get_tree().current_scene
	_check(main_scene != null and main_scene.name == "Main", "Direct switch Home -> Rabbit Rescue works cleanly")
	if main_scene and main_scene.get("hud"):
		var rescue_hud = main_scene.get("hud")
		_check(is_instance_valid(rescue_hud.get("_home_btn")), "Rescue HUD has always-reachable Home button")
		_check(is_instance_valid(rescue_hud.get("_labrador")), "Rescue HUD has Labrador 2D portrait guide")
		var rescue_texts: Array[String] = []
		_collect_visible_child_text(rescue_hud, rescue_texts)
		_check(rescue_texts.is_empty(), "Zero visible text/numerals in Rescue child HUD (found: %s)" % str(rescue_texts))
		# Verify REAL auditioned Labrador MP3 actually starts playing and stops immediately on Esc!
		AudioManager.clear_dialogue_queue()
		await _wait_frames(2)
		var rescue_lab: LabradorGuide = rescue_hud.get("_labrador")
		rescue_lab.request_help()
		await _wait_frames(3)
		_check(AudioManager.has_voice_clip("intro_mother") and AudioManager.is_voice_actually_playing(), "Verified Labrador MP3 ('intro_mother') actually plays in AudioStreamPlayer")
	await _shot("04_rescue_home_labrador")

	# Switch Rescue -> Home mid-speech -> verify real voice playback stops immediately!
	_send_key(KEY_ESCAPE)
	await _wait_frames(6)
	_check(not AudioManager.is_voice_actually_playing(), "Esc immediately stops real playing Labrador MP3")
	var menu3 := get_tree().current_scene
	_check(menu3 != null and menu3.name == "StartScreen", "Esc returns directly from Rabbit Rescue to Activity Menu")
	await get_tree().create_timer(0.32).timeout
	menu3.call("_launch_activity", "picnic")
	await _wait_frames(8)

	# 7. Apple delivery -> rainbow water spray -> mid-spray Home switch -> independent persistence & replay!
	var picnic2 := get_tree().current_scene as PicnicActivity
	_check(picnic2 != null, "Returned to 3D Animal Picnic smoothly")
	if picnic2 == null:
		_finish()
		return
	var apple_node: PicnicFood = picnic2.foods["apple"]
	_check(apple_node.state == PicnicFood.State.ON_GROUND, "Undelivered Apple placed back in reach on blanket after mid-carry exit")

	await _walk_mira_to(picnic2.mira, PicnicActivity.APPLE_SPOT, 0.75)
	_check(picnic2.carried_food != null and picnic2.carried_food.food_id == "apple", "Picked up Apple for Elephant")
	await _walk_mira_to(picnic2.mira, PicnicActivity.ELEPHANT_POS + Vector3(0.0, 0.0, 1.75), 0.75)
	await get_tree().create_timer(0.75).timeout

	_check(GameState.get_picnic_delivery_count("elephant") == 1, "Elephant apple delivery counted exactly once")
	_check(picnic2.elephant.is_spraying(), "Elephant lifts trunk and enters rainbow water spray celebration")
	_check(picnic2.elephant.get_active_droplet_count() > 0, "Sparkling rainbow water arc droplets emitted from trunk tip")
	_check(not picnic2.replay_btn.visible, "Picnic remains open for three hungry friends")
	await _shot("05_elephant_rainbow_spray")

	# Mid-spray Esc switch back Home!
	_send_key(KEY_ESCAPE)
	await _wait_frames(6)
	var menu4 := get_tree().current_scene
	_check(menu4 != null and menu4.name == "StartScreen", "Home/Esc works immediately even mid-spray animation")

	# Re-enter Picnic and confirm completed delivery persisted + Replay resets ONLY Picnic!
	await get_tree().create_timer(0.32).timeout
	menu4.call("_launch_activity", "picnic")
	await _wait_frames(8)
	var picnic3 := get_tree().current_scene as PicnicActivity
	_check(picnic3 != null and picnic3.elephant.is_fed and not picnic3.replay_btn.visible, "Elephant delivery persists while the other plates remain open")

	GameState.set_rabbit_state("white", GameState.RabbitState.HOME)
	picnic3.replay_picnic()
	await _wait_frames(3)
	_check(not GameState.is_picnic_friend_fed("elephant") and not picnic3.elephant.is_fed, "Picnic Replay resets Elephant cleanly for another go")
	_check(GameState.get_rabbit_state("white") == GameState.RabbitState.HOME, "Picnic Replay NEVER resets Rabbit Rescue progress")

	_finish()

func _finish() -> void:
	AudioManager.clear_dialogue_queue()
	for p in AudioManager.get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	AudioManager._stream_cache.clear()
	print("PLAYGROUND_SLICE SUMMARY: %d PASSED, %d FAILED" % [_pass_count, _fail_count])
	if _fail_count == 0:
		print("PLAYGROUND_SLICE_PASS")
	get_tree().quit(0 if _fail_count == 0 else 1)
