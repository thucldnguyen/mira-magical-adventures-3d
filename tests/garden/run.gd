extends Node

# Automated headless + rendered verification for Game 3: Mira's Little Garden.
# Exercises every scenario in docs/parallel/garden/BRIEF.md and docs/parallel/README.md.
# Uses an isolated temporary save file; never touches Mira's family save.

const GARDEN_SCENE := "res://activities/garden/main.tscn"
const GardenSave := preload("res://activities/garden/garden_save.gd")
const ISOLATED_SAVE := "user://mira_garden_test_isolated_v1.json"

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

func _wait_physics(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _shot_png(rel_path: String) -> void:
	await _wait_frames(3)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var abs_path := ProjectSettings.globalize_path(rel_path)
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		get_viewport().get_texture().get_image().save_png(abs_path)
		print("  [SHOT] ", rel_path)

func _shot_jpg(rel_path: String, quality: float = 0.86) -> void:
	await _wait_frames(3)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var abs_path := ProjectSettings.globalize_path(rel_path)
		DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		get_viewport().get_texture().get_image().save_jpg(abs_path, quality)
		print("  [SHOT] ", rel_path)

func _collect_visible_child_text(node: Node, out: Array[String]) -> void:
	if node is Control:
		var ctrl := node as Control
		if not ctrl.is_visible_in_tree():
			return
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

func _walk_to(mira: MiraController, target: Vector3, stop_dist: float = 0.55, max_frames: int = 240) -> void:
	mira.use_test_input = true
	for _f in range(max_frames):
		var diff := Vector2(target.x - mira.global_position.x, target.z - mira.global_position.z)
		if diff.length() <= stop_dist:
			break
		mira.test_input_override = diff.normalized()
		await get_tree().physics_frame
	mira.test_input_override = Vector2.ZERO
	mira.use_test_input = false
	await get_tree().physics_frame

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

func _mount_garden(isolated_path: String) -> Node3D:
	var packed := load(GARDEN_SCENE) as PackedScene
	var g := packed.instantiate() as Node3D
	g.set("save_path_override", isolated_path)
	get_tree().root.add_child(g)
	get_tree().current_scene = g
	return g

func _ready() -> void:
	var runner_root := get_tree().root
	if get_parent() == runner_root and get_tree().current_scene == self:
		var placeholder := Node.new()
		runner_root.add_child.call_deferred(placeholder)
		get_tree().set_deferred("current_scene", placeholder)
	SaveManager.save_enabled = false
	# Mounting Garden directly skips the silent first boot. Model a player
	# entering from the ready menu so Escape uses the normal return path.
	GameState.has_booted_once = true
	GameState.captions_enabled = false
	GameState.reduced_motion = false
	call_deferred("_run")

func _run() -> void:
	print("=== LITTLE GARDEN (GAME 3) VERIFICATION ===")
	var saver := GardenSave.new()
	saver.save_path_override = ISOLATED_SAVE
	saver.delete_save()

	# 1. Launch Little Garden cleanly with isolated save
	var g := _mount_garden(ISOLATED_SAVE)
	var joy_events: Array[Dictionary] = []
	g.joy.connect(func(pos: Vector3, finale: bool): joy_events.append({"pos": pos, "finale": finale}))
	await _wait_frames(5)
	_check(is_instance_valid(g) and g.get("mira") != null, "Little Garden scene instantiated cleanly")
	_check(joy_events.is_empty(), "Zero joy signal emitted on scene load")
	var mira: MiraController = g.get("mira")
	var cam: Camera3D = g.get("camera")
	var beds: Dictionary = g.get("beds")

	# Zero child-facing text/numerals check
	var texts: Array[String] = []
	_collect_visible_child_text(g, texts)
	_check(texts.is_empty(), "Zero visible text/numerals in Little Garden child HUD (found: %s)" % str(texts))
	var hud_node: Node = g.get("hud_layer")
	_check(hud_node.find_child("ReplayButton", true, false) != null, "Garden replay beside Home")
	_check(g.CARROT_SEED_POS.distance_to(g.CORN_SEED_POS) >= 4.0, "Carrot and Corn seed crates flank an open lower-center spawn lane (>= 4.0m apart)")
	var dpad_node: Control = hud_node.find_child("RightArrowPad", true, false) as Control
	var can_screen := cam.unproject_position(g.CAN_STAND_POS)
	_check(dpad_node != null and not dpad_node.get_global_rect().has_point(can_screen), "Watering can lower-right position is clear of bottom-right touch D-pad")

	# Wide camera framing check: all 3 beds, both seed crates, can, basket inside viewport!
	var vp := get_viewport().get_visible_rect().size
	var pts := [
		g.BED_LAYOUT[0]["pos"], g.BED_LAYOUT[1]["pos"], g.BED_LAYOUT[2]["pos"],
		g.CARROT_SEED_POS, g.CORN_SEED_POS, g.CAN_STAND_POS, g.BASKET_POS
	]
	var all_in_frame := true
	for pt in pts:
		var sp := cam.unproject_position(pt)
		if sp.x < 40.0 or sp.x > vp.x - 40.0 or sp.y < 40.0 or sp.y > vp.y - 40.0:
			all_in_frame = false
	_check(all_in_frame, "Fixed wide camera frames all 3 beds, both seed crates, watering can, and basket cleanly")

	# Capture start still (1280x720) + multi-aspect renders in build/
	await _shot_jpg("res://docs/parallel/garden/01_start.jpg")
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1440, 660))
		await _wait_frames(4)
		await _shot_png("res://build/garden_1440x660.png")
		DisplayServer.window_set_size(Vector2i(900, 720))
		await _wait_frames(4)
		await _shot_png("res://build/garden_900x720.png")
		DisplayServer.window_set_size(Vector2i(1280, 720))
		await _wait_frames(4)

	# 2. Screen-aligned 4-direction movement check
	for dt in [
		{"vec": Vector2(0, -1), "name": "Up",    "expect": Vector2(0, -1)},
		{"vec": Vector2(0,  1), "name": "Down",  "expect": Vector2(0,  1)},
		{"vec": Vector2(-1, 0), "name": "Left",  "expect": Vector2(-1, 0)},
		{"vec": Vector2( 1, 0), "name": "Right", "expect": Vector2( 1, 0)},
	]:
		var p0 := cam.unproject_position(mira.global_position)
		mira.use_test_input = true
		mira.test_input_override = dt["vec"]
		await _wait_physics(10)
		mira.test_input_override = Vector2.ZERO
		mira.use_test_input = false
		var p1 := cam.unproject_position(mira.global_position)
		var dot := (p1 - p0).normalized().dot(dt["expect"])
		_check(dot > 0.85, "Screen-aligned direction %s matches visible axis (dot=%.2f)" % [dt["name"], dot])

	# 3. Wrong attempt: Watering can on empty ground -> calm no-op!
	await _walk_to(mira, g.CAN_STAND_POS, 0.55)
	_check(g.get("carried_item") == "watering_can", "Picked up bright Watering Can")
	await _walk_to(mira, beds["bed_center"].global_position + Vector3(0, 0, 0.85), 0.55)
	await _wait_physics(8)
	_check(beds["bed_center"].growth_state == "empty", "Watering empty ground is a calm no-op")
	# Return can to stand
	await _walk_to(mira, g.CAN_STAND_POS, 0.55)
	_check(g.get("carried_item") == "", "Returning watering can to stand parks it cleanly")

	# 4. Switch seeds: Carrot -> Corn -> Carrot, then plant in middle bed!
	await _walk_to(mira, g.CARROT_SEED_POS, 0.55)
	_check(g.get("carried_item") == "seed_carrot", "Picked up Carrot seed")
	await _walk_to(mira, g.CORN_SEED_POS, 0.55)
	_check(g.get("carried_item") == "seed_corn", "Walking to Corn seed swaps carried seed cleanly")
	await _walk_to(mira, g.CARROT_SEED_POS, 0.55)
	_check(g.get("carried_item") == "seed_carrot", "Swapped back to Carrot seed cleanly")
	# Walk cleanly through open center lane to bed_center and plant Carrot
	var joy_before_plant := joy_events.size()
	await _walk_to(mira, Vector3(0.0, 0.0, 1.0), 0.55)
	await _walk_to(mira, beds["bed_center"].global_position + Vector3(0, 0, 0.85), 0.45)
	_check(beds["bed_center"].growth_state == "dry" and beds["bed_center"].crop_id == "carrot", "Middle bed planted with dry Carrot sprout")
	_check(g.get("carried_item") == "", "Planting frees Mira's hands")
	_check(beds["bed_center"].is_droplet_indicator_visible() and beds["bed_center"].get_filled_droplet_count() == 0 and beds["bed_center"].get_pulsing_droplet_index() == 0, "Planted bed shows 3 outlined water droplets with droplet #1 pulsing")
	_check(joy_events.size() == joy_before_plant + 1 and not bool(joy_events[-1]["finale"]), "Planting emits joy(world_pos, false) once")

	# 5. Wrong attempt: Seed on occupied dry bed -> calm no-op!
	await _walk_to(mira, g.CORN_SEED_POS, 0.55)
	_check(g.get("carried_item") == "seed_corn", "Picked up Corn seed to test occupied bed")
	# Walk cleanly around bed_left to bed_center and plant Carrot
	await _walk_to(mira, Vector3(-2.0, 0.0, 1.35), 0.55)
	await _walk_to(mira, beds["bed_center"].global_position + Vector3(0, 0, 0.85), 0.45)
	_check(beds["bed_center"].growth_state == "dry" and beds["bed_center"].crop_id == "carrot", "Seed on occupied bed does not overwrite existing sprout")
	_check(g.get("carried_item") == "seed_corn", "Seed stays in Mira's hands on occupied bed")

	# 6. Water middle bed 3 times with 3-second soak cooldown + touch release + NO auto-harvest!
	await _walk_to(mira, Vector3(0.0, 0.0, 1.2), 0.55)
	await _walk_to(mira, g.CAN_STAND_POS, 0.55)
	_check(g.get("carried_item") == "watering_can", "Swapped seed for Watering Can cleanly")
	# Simulate touch D-pad press & release during watering #1!
	var joy_before_water := joy_events.size()
	g.call("_set_dir_hold", "move_up", 7, true)
	await _walk_to(mira, beds["bed_center"].global_position + Vector3(0, 0, 0.85), 0.45)
	await _wait_physics(16)
	_check(beds["bed_center"].water_count == 1 and beds["bed_center"].growth_state == "dry", "Watering #1 advances sprout stage (1/3) and stays dry")
	_check(beds["bed_center"].get_filled_droplet_count() == 1 and beds["bed_center"].get_pulsing_droplet_index() == 1, "Watering #1 fills 1st droplet and pulses 2nd droplet")
	_check(beds["bed_center"].water_cooldown > 1.5, "Watering #1 starts 3-second soak cooldown")
	_check(g.get("watering_can").is_pouring() and g.get("watering_can").get_active_droplets() > 0, "Watering can tips and emits droplets from spout")
	await _shot_jpg("res://docs/parallel/garden/02_watering_action.jpg")
	g.call("_set_dir_hold", "move_up", 7, false)
	_check(not Input.is_action_pressed("move_up"), "Touch release during pour cleanly releases move_up")

	# Standing at bed during 3s cooldown does NOT trigger watering #2 early!
	await _wait_physics(60)
	_check(beds["bed_center"].water_count == 1, "3-second soak cooldown blocks premature second watering")

	# Wait out remainder of 3-second cooldown -> triggers watering #2 automatically when ready!
	await _wait_physics(135)
	_check(beds["bed_center"].water_count == 2 and beds["bed_center"].growth_state == "dry", "Watering #2 triggers after 3-second cooldown (2/3)")
	_check(beds["bed_center"].get_filled_droplet_count() == 2 and beds["bed_center"].get_pulsing_droplet_index() == 2, "Watering #2 fills 2nd droplet and pulses 3rd droplet")
	_check(beds["bed_center"].water_cooldown > 1.5, "Watering #2 starts second 3-second soak cooldown")

	# Verify partial watering (2/3) is persisted on disk right away!
	var disk_partial := saver.load_state()
	_check(int(disk_partial["beds"]["bed_center"]["water_count"]) == 2 and disk_partial["beds"]["bed_center"]["state"] == "dry", "Partial watering progress (2/3) persists to disk immediately")

	# Wait out second 3-second cooldown -> triggers watering #3 -> ripens into Carrot!
	await _wait_physics(195)
	await _wait_physics(75)
	_check(beds["bed_center"].water_count == 3 and beds["bed_center"].is_ready_to_harvest(), "Watering #3 ripens middle bed into visible Carrot")
	_check(not beds["bed_center"].is_droplet_indicator_visible() and beds["bed_center"].is_harvest_cue_visible(), "Ripe bed swaps 3 droplets for gentle golden harvest cue")
	_check(joy_events.size() == joy_before_water + 3, "Three real waterings emitted joy exactly 3 times")
	_check((g.get("_state")["basket_crops"] as Array).is_empty(), "Holding still after 3rd watering does NOT auto-harvest")

	# 7. Leave middle bed and return (while still carrying can!) -> fresh approach parks can & harvests ONCE!
	await _walk_to(mira, Vector3(0.0, 0.0, 2.5), 0.45)
	_check(not beds["bed_center"].mira_in_zone, "Leaving middle bed clears hysteresis zone")
	await _walk_to(mira, beds["bed_center"].global_position + Vector3(0, 0, 0.85), 0.45)
	_check(beds["bed_center"].growth_state == "empty", "Fresh approach harvests middle bed and clears soil for reuse")
	_check(g.get("carried_item") == "", "Harvesting while holding watering can automatically parks the can")
	_check((g.get("_state")["basket_crops"] as Array) == ["carrot"], "Exactly one carrot added to basket")

	# Duplicate contact while standing at cleared bed does nothing
	await _wait_physics(15)
	_check((g.get("_state")["basket_crops"] as Array).size() == 1, "Repeated contact on harvested bed does not duplicate crop")

	# 8. Cross two dry beds in reverse order (bed_right corn, bed_left carrot), harvest ONLY bed_right,
	#    leave Home MID-POP, reopen and verify bed_left ripe carrot & both basket crops survive!
	await _walk_to(mira, g.CORN_SEED_POS, 0.55)
	await _walk_to(mira, beds["bed_right"].global_position + Vector3(0, 0, 0.9), 0.55)
	await _walk_to(mira, g.CARROT_SEED_POS, 0.55)
	await _walk_to(mira, beds["bed_left"].global_position + Vector3(0, 0, 0.9), 0.55)
	_check(beds["bed_right"].growth_state == "dry" and beds["bed_left"].growth_state == "dry", "Two beds planted (Corn right, Carrot left)")

	# Water in reverse order: bed_right then bed_left (3 waterings each)!
	await _walk_to(mira, g.CAN_STAND_POS, 0.55)
	await _walk_to(mira, beds["bed_right"].global_position + Vector3(0, 0, 0.85), 0.45)
	for _w in range(2):
		beds["bed_right"].water_cooldown = 0.0
		beds["bed_right"].is_watering_visual = false
		await _wait_physics(4)
	await _walk_to(mira, beds["bed_left"].global_position + Vector3(0, 0, 0.85), 0.45)
	for _w in range(2):
		beds["bed_left"].water_cooldown = 0.0
		beds["bed_left"].is_watering_visual = false
		await _wait_physics(4)
	await _wait_physics(80)
	_check(beds["bed_right"].is_ready_to_harvest() and beds["bed_left"].is_ready_to_harvest(), "Both beds ripened after reverse-order 3x watering")

	# 9. Test persistence of BOTH ripe plants (Carrot + Corn) and harvest basket after
	#    accidental non-destructive replay, unconfirmed parent reset tap, and full re-entry!
	g.call("replay_garden")
	await _wait_frames(3)
	_check(beds["bed_left"].growth_state == "ripe" and beds["bed_right"].growth_state == "ripe", "Non-destructive replay preserves both ripe Carrot and ripe Corn")
	_check((g.get("_state")["basket_crops"] as Array) == ["carrot"], "Non-destructive replay preserves harvested basket contents")

	# Open Parent Controls, tap Reset once (must only show confirmation, NOT erase!), tap Cancel, close
	g.call("_toggle_parent_menu")
	await _wait_frames(2)
	var parent_reset_btn: Button = g.get("_parent_reset_btn")
	var confirm_box: Control = g.get("_reset_confirm_box")
	var cancel_reset_btn: Button = g.get("_parent_cancel_reset_btn")
	parent_reset_btn.emit_signal("pressed")
	await _wait_frames(2)
	_check(confirm_box.visible, "Tapping Parent Reset reveals adult confirmation without erasing yet")
	var disk_mid := saver.load_state()
	_check(disk_mid["beds"]["bed_left"]["state"] == "ripe" and disk_mid["beds"]["bed_right"]["state"] == "ripe", "Unconfirmed Parent Reset leaves saved ripe plants intact on disk")
	cancel_reset_btn.emit_signal("pressed")
	await _wait_frames(2)
	_check(not confirm_box.visible, "Canceling adult reset hides confirmation cleanly")
	g.call("_toggle_parent_menu")
	await _wait_frames(2)

	# Return Home and re-enter Little Garden -> verify BOTH ripe crops and harvest basket survived!
	_send_key(KEY_ESCAPE)
	await _wait_frames(5)
	var prev_home_1 := get_tree().current_scene
	if is_instance_valid(prev_home_1):
		_check(prev_home_1.get("_scene_ready") == true, "Home ready before Garden re-entry")
		prev_home_1.queue_free()
	await _wait_frames(2)

	var g_re := _mount_garden(ISOLATED_SAVE)
	await _wait_frames(6)
	var mira_re: MiraController = g_re.get("mira")
	var beds_re: Dictionary = g_re.get("beds")
	_check(beds_re["bed_left"].growth_state == "ripe" and beds_re["bed_left"].crop_id == "carrot", "Re-entry after accidental tap preserves ripe Carrot in bed_left")
	_check(beds_re["bed_right"].growth_state == "ripe" and beds_re["bed_right"].crop_id == "corn", "Re-entry after accidental tap preserves ripe Corn in bed_right")
	_check((g_re.get("_state")["basket_crops"] as Array) == ["carrot"], "Re-entry after accidental tap preserves harvested Carrot in basket")

	# Verify zero unsolicited idle Labrador prompts
	var reqs_before := AudioManager.total_dialogue_requests
	await _wait_physics(45)
	_check(AudioManager.total_dialogue_requests == reqs_before, "Zero unsolicited idle Labrador prompts")

	# Harvest bed_left (Carrot) so ONLY Corn is ripe -> verify crop-neutral harvest help!
	await _walk_to(mira_re, beds_re["bed_left"].global_position + Vector3(0, 0, 0.85), 0.45)
	_check(beds_re["bed_left"].growth_state == "empty", "Harvested bed_left (Carrot) cleanly")
	# Finish any automatic clip before testing a deliberate tap.
	AudioManager.clear_dialogue_queue()
	g_re.get("labrador").request_help()
	await _wait_frames(2)
	_check(AudioManager.last_requested_line == "garden.harvest" and AudioManager.last_cue_had_audio == AudioManager.has_voice_clip("garden.harvest"), "Labrador requests crop-neutral 'garden.harvest' when only Corn is ripe")

	# Harvest bed_right (Corn), then immediately trigger Home (Esc) MID-POP with held touch!
	await _walk_to(mira_re, Vector3(3.2, 0.0, 2.2), 0.45)
	await _walk_to(mira_re, beds_re["bed_right"].global_position + Vector3(0, 0, 0.85), 0.45)
	_check(beds_re["bed_right"].growth_state == "empty", "Harvested bed_right (Corn) cleanly")
	g_re.call("_set_dir_hold", "move_right", 9, true)
	_send_key(KEY_ESCAPE)
	await _wait_frames(6)
	_check(not Input.is_action_pressed("move_right"), "Esc mid-pop releases held touch movement cleanly")
	_check(get_tree().current_scene != null and get_tree().current_scene.name == "StartScreen", "Esc mid-pop returns directly to Home menu")

	# 10. Reopen Little Garden from isolated save -> verify bed_right empty & basket has Carrot + Corn!
	var prev_menu := get_tree().current_scene
	if is_instance_valid(prev_menu):
		prev_menu.queue_free()
	await _wait_frames(2)
	var g2 := _mount_garden(ISOLATED_SAVE)
	await _wait_frames(6)
	var beds2: Dictionary = g2.get("beds")
	_check(beds2["bed_right"].growth_state == "empty", "Reopen keeps harvested bed_right empty after mid-pop exit")
	_check((g2.get("_state")["basket_crops"] as Array) == ["carrot", "carrot", "corn"], "Reopen preserves all harvested crops (Carrots + Corn) in basket")

	# Capture close-up still of the woven harvest basket filled with real Carrot & Corn produce!
	var cam2: Camera3D = g2.get("camera")
	cam2.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam2.fov = 36.0
	cam2.global_position = g2.BASKET_POS + Vector3(-0.75, 2.35, 2.45)
	cam2.look_at(g2.BASKET_POS + Vector3(0.04, 0.64, 0.04), Vector3.UP)
	await _shot_jpg("res://docs/parallel/garden/03_harvest_basket_closeup.jpg")

	# Verify save backup recovery works cleanly on corrupt primary JSON
	var bad_f := FileAccess.open(ISOLATED_SAVE, FileAccess.WRITE)
	if bad_f:
		bad_f.store_string("{corrupt_json")
		bad_f.close()
	var recovered := saver.load_state()
	_check((recovered["basket_crops"] as Array) == ["carrot", "carrot"], "Corrupt primary garden save recovers cleanly from .bak")

	# 10b. Verify 10-harvest Grand Celebration (rainbows, balloons & fireworks!) + joy(finale=true) + large storage!
	var g2_joys: Array[Dictionary] = []
	g2.joy.connect(func(pos: Vector3, finale: bool): g2_joys.append({"pos": pos, "finale": finale}))
	var st10: Dictionary = g2.get("_state")
	var bc10: Array = st10["basket_crops"]
	while bc10.size() < 9:
		bc10.append("carrot" if bc10.size() % 2 == 0 else "corn")
	st10["basket_crops"] = bc10
	beds2["bed_center"].apply_state_instant("ripe", "corn", 3)
	beds2["bed_center"].mira_in_zone = false
	var mira2: MiraController = g2.get("mira")
	await _walk_to(mira2, beds2["bed_center"].global_position + Vector3(0, 0, 0.85), 0.45)
	await _wait_physics(16)
	_check((g2.get("_state")["basket_crops"] as Array).size() == 10, "Storage basket holds 10+ produce cleanly")
	_check(bool(g2.get("_celebration_active")) and int(g2.get("_celebration_count")) == 1, "10th harvest triggers grand rainbow + balloons + fireworks celebration")
	_check(g2_joys.size() == 1 and bool(g2_joys[0]["finale"]), "10th harvest emits joy(world_pos, true) finale signal once")

	# 10c. Verify reloading a bed with 2/3 waterings restores 2 filled droplets without emitting joy!
	beds2["bed_left"].apply_state_instant("dry", "carrot", 2)
	g2.call("_persist_current_state")
	g2.queue_free()
	await _wait_frames(3)
	var g3 := _mount_garden(ISOLATED_SAVE)
	var g3_joys: Array[Dictionary] = []
	g3.joy.connect(func(pos: Vector3, finale: bool): g3_joys.append({"pos": pos, "finale": finale}))
	await _wait_frames(6)
	var beds3: Dictionary = g3.get("beds")
	_check(beds3["bed_left"].water_count == 2 and beds3["bed_left"].get_filled_droplet_count() == 2 and beds3["bed_left"].get_pulsing_droplet_index() == 2, "Reload restores 2/3 filled droplets and pulses 3rd droplet cleanly")
	_check(g3_joys.is_empty(), "Reloading saved progress does NOT emit joy")

	g3.find_child("ReplayButton",true,false).pressed.emit()
	await _wait_frames(2)
	_check(g3.get("_state").basket_crops.size() == 10, "Quick replay keeps harvest")
	_check(g3.get("beds")["bed_left"].growth_state == "empty", "Quick replay clears beds")

	# 11. Adult-confirmed full reset inside Parent Controls wipes garden & save cleanly!
	g3.call("_toggle_parent_menu")
	await _wait_frames(2)
	(g3.get("_parent_reset_btn") as Button).emit_signal("pressed")
	await _wait_frames(2)
	(g3.get("_parent_confirm_reset_btn") as Button).emit_signal("pressed")
	await _wait_frames(3)
	_check(not get_tree().paused and (g3.get("_state")["basket_crops"] as Array).is_empty(), "Adult-confirmed Parent Reset clears basket and unpauses cleanly")
	var disk_after := saver.load_state()
	_check((disk_after["basket_crops"] as Array).is_empty() and disk_after["beds"]["bed_left"]["state"] == "empty", "Adult-confirmed Parent Reset persists clean empty garden on disk")

	# Cleanup isolated test save & audio
	saver.delete_save()
	AudioManager.clear_dialogue_queue()
	for p in AudioManager.get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	AudioManager._stream_cache.clear()

	print("GARDEN_TEST SUMMARY: %d PASSED, %d FAILED" % [_pass_count, _fail_count])
	if _fail_count == 0:
		print("GARDEN_TEST_PASS")
	get_tree().quit(0 if _fail_count == 0 else 1)
