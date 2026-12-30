extends Node

var results: Array[Dictionary] = []
var passed_count: int = 0
var failed_count: int = 0

func record(cat: String, name: String, ok: bool, detail: String = "") -> void:
	results.append({"category": cat, "name": name, "status": "PASS" if ok else "FAIL", "detail": detail})
	if ok:
		passed_count += 1
		print("[PASS] %s :: %s %s" % [cat, name, ("(" + detail + ")" if not detail.is_empty() else "")])
	else:
		failed_count += 1
		print("[FAIL] %s :: %s (%s)" % [cat, name, detail])

func _ready() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	SaveManager.save_enabled = false
	_test_rescue_24_combinations()
	_test_persistence_scenarios()
	await _test_live_world_scenarios()
	await _test_arrow_route()
	AudioManager.clear_dialogue_queue()
	for player in AudioManager.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	AudioManager._stream_cache.clear()
	for i in range(12):
		OS.delay_msec(12)
		await get_tree().process_frame
	if "--report" in OS.get_cmdline_user_args():
		_write_report()
	print("\n=== SUMMARY: %d PASSED, %d FAILED ===" % [passed_count, failed_count])
	get_tree().quit(0 if failed_count == 0 else 1)

# ---------------------------------------------------------------------------
# 1. ALL 24 RESCUE ORDER + GROUPING COMBINATIONS (6 orders x 4 groupings)
# ---------------------------------------------------------------------------
func _test_rescue_24_combinations() -> void:
	var perms := [
		["white", "golden", "gray"],
		["white", "gray", "golden"],
		["golden", "white", "gray"],
		["golden", "gray", "white"],
		["gray", "white", "golden"],
		["gray", "golden", "white"],
	]
	var groupings := [
		[1, 1, 1],
		[1, 2],
		[2, 1],
		[3],
	]
	var all_ok := true
	var tested := 0
	for p in perms:
		for g in groupings:
			tested += 1
			GameState.reset_progress_in_memory()
			var hit_box := [0]
			var cb := func(): hit_box[0] += 1
			GameState.reunion_triggered.connect(cb)

			# Returning empty-handed first must be valid & keep count 0
			if GameState.get_home_count() != 0:
				all_ok = false

			var idx := 0
			for batch in g:
				for _b in range(batch):
					var rid: String = p[idx]
					var cid: String = GameState.RABBIT_CREATURE_MAP[rid]
					GameState.mark_creature_cleared(cid)
					# Duplicate clear must return false
					if GameState.mark_creature_cleared(cid):
						all_ok = false
					GameState.set_rabbit_state(rid, GameState.RabbitState.FOLLOWING)
					idx += 1
				# Send batch home
				for rid in GameState.get_following_rabbits():
					GameState.set_rabbit_state(rid, GameState.RabbitState.RETURNING_HOME)
					GameState.set_rabbit_state(rid, GameState.RabbitState.HOME)
					# Attempt duplicate HOME count
					GameState.set_rabbit_state(rid, GameState.RabbitState.HOME)

			if GameState.get_home_count() != 3 or hit_box[0] != 1 or GameState.arrived_order.size() != 3:
				all_ok = false
			GameState.reunion_triggered.disconnect(cb)

	record("Rescue", "All 24 combinations (6 orders x 4 groupings) + empty-hand + no duplicates", all_ok, "%d combos verified" % tested)

# ---------------------------------------------------------------------------
# 2. PERSISTENCE & RECOVERY SCENARIOS
# ---------------------------------------------------------------------------
func _test_persistence_scenarios() -> void:
	var tmp := "user://mira3d_test_save.json"

	# A. 1 rescue + 2 followers
	GameState.reset_progress_in_memory()
	GameState.mark_creature_cleared("forest_puff")
	GameState.set_rabbit_state("white", GameState.RabbitState.HOME)
	GameState.mark_creature_cleared("bubble_mischief")
	GameState.set_rabbit_state("golden", GameState.RabbitState.FOLLOWING)
	GameState.mark_creature_cleared("grumpy_cloud")
	GameState.set_rabbit_state("gray", GameState.RabbitState.FOLLOWING)
	var saved := SaveManager.save_game(tmp)
	GameState.reset_progress_in_memory()
	var loaded := SaveManager.load_game(tmp)
	record("Persistence", "Reload 1 home + 2 followers", saved and loaded and GameState.get_home_count() == 1 and GameState.get_following_rabbits().size() == 2)

	# B. Return in progress (RETURNING_HOME) + 2 home
	GameState.reset_progress_in_memory()
	GameState.mark_creature_cleared("forest_puff")
	GameState.set_rabbit_state("white", GameState.RabbitState.HOME)
	GameState.mark_creature_cleared("bubble_mischief")
	GameState.set_rabbit_state("golden", GameState.RabbitState.HOME)
	GameState.mark_creature_cleared("grumpy_cloud")
	GameState.set_rabbit_state("gray", GameState.RabbitState.RETURNING_HOME)
	SaveManager.save_game(tmp)
	GameState.reset_progress_in_memory()
	SaveManager.load_game(tmp)
	record("Persistence", "Reload 2 home + 1 RETURNING_HOME", GameState.get_home_count() == 2 and GameState.get_rabbit_state("gray") == GameState.RabbitState.RETURNING_HOME)

	# C. All home -> reload must NOT trigger duplicate reunion
	GameState.set_rabbit_state("gray", GameState.RabbitState.HOME)
	SaveManager.save_game(tmp)
	var dup_box := [false]
	var cb := func(): dup_box[0] = true
	GameState.reunion_triggered.connect(cb)
	GameState.reset_progress_in_memory()
	SaveManager.load_game(tmp)
	GameState.reunion_triggered.disconnect(cb)
	record("Persistence", "Reload all home without duplicate reunion", GameState.reunion_completed and GameState.get_home_count() == 3 and not dup_box[0])

	# D. Corrupt save recovery
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("{corrupt_json!!!")
	f.close()
	GameState.reset_progress_in_memory()
	var corrupt_res := SaveManager.load_game(tmp)
	record("Persistence", "Recover previous checkpoint from backup", corrupt_res and GameState.get_home_count() == 2)

	# E. Deliberate reset
	SaveManager.delete_save(tmp)
	record("Persistence", "Deliberate reset removes save file", not FileAccess.file_exists(tmp))

# ---------------------------------------------------------------------------
# 3. LIVE WORLD SIMULATION TESTS (Tree Problem, Flight, Lightning, Reactions)
# ---------------------------------------------------------------------------
func _test_live_world_scenarios() -> void:
	GameState.reset_progress_in_memory()
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	var main := main_scene.instantiate()
	get_tree().root.add_child(main)
	await _wait_frames(5)

	var mira: MiraController = main.mira
	var valley: RainbowValley = main.valley
	mira.use_test_input = true

	# Check the bound skeleton changes pose, even when the animal root moves.
	var poses := {}
	for id in GameState.CREATURE_IDS:
		var creature: Troublemaker = valley.creatures[id]
		var sk: Skeleton3D = creature.model_node.find_children("*","Skeleton3D",true,false)[0]
		poses[id] = []
		for joint in sk.get_bone_count():
			poses[id].append(sk.get_bone_pose_rotation(joint))
	await _wait_frames(9)
	for id in GameState.CREATURE_IDS:
		var creature: Troublemaker = valley.creatures[id]
		var sk: Skeleton3D = creature.model_node.find_children("*","Skeleton3D",true,false)[0]
		var moved := false
		for joint in sk.get_bone_count():
			if sk.get_bone_pose_rotation(joint).angle_to(poses[id][joint])>0.015:
				moved = true
		var mesh: MeshInstance3D = creature.model_node.find_children("*","MeshInstance3D",true,false)[0]
		record("Animals",creature.MODELS[id]+" moves its rig",moved and mesh.skin!=null and mesh.get_node(mesh.skeleton)==sk)
	record("Trees","Four textured canopy variants loaded",valley.woodland.foliage.size()==4)
	# --- TEST A: THE TREE PROBLEM (Hold Up squarely against CentralTestTree at (2.65,0,6.2)) ---
	mira.global_position = Vector3(2.65, 0.0, 8.2)
	mira.test_input_override = Vector2(0.0, -1.0) # Straight Up into tree center!
	await _wait_seconds(3.6)
	var detoured_past := mira.global_position.z < 5.2
	var tree_bumped := GameState.reactions_triggered.has("tree_bump_shake_leaves")
	record("Movement", "Tree Problem: Hold Up squarely against tree -> bump & detour past", detoured_past and tree_bumped, "final_z=%.2f detours=%d" % [mira.global_position.z, GameState.total_tree_detours])

	# Release stops immediately!
	mira.test_input_override = Vector2.ZERO
	await _wait_frames(3)
	var stopped_speed := Vector2(mira.velocity.x, mira.velocity.z).length()
	record("Movement", "Immediate stop on key release", stopped_speed < 0.05, "speed=%.3f" % stopped_speed)

	# --- TEST B: FLIGHT (Takeoff, steer over river, water ripples, midair lightning, safe landing over water) ---
	mira.global_position = Vector3(7.0, 0.0, 8.5)
	mira.toggle_flight_manual()
	await _wait_seconds(0.8)
	var is_airborne := mira.flight_state == MiraController.FlightState.FLYING and mira.global_position.y > 2.5
	record("Flight", "Single-press Space takeoff to real altitude", is_airborne, "y=%.2f" % mira.global_position.y)

	# Fly east over Crystal River (x = 12.0)
	mira.test_input_override = Vector2(1.0, 0.0)
	await _wait_seconds(0.75)
	mira.test_input_override = Vector2.ZERO
	var has_ripples := GameState.reactions_triggered.has("flight_water_ripples")
	record("Flight", "Steer over Crystal River & trigger water ripples", has_ripples, "x=%.2f" % mira.global_position.x)

	# Fire lightning while airborne!
	var casts_before := GameState.total_lightning_casts
	mira.fire_lightning_manual()
	await _wait_seconds(0.45)
	record("Lightning", "Midair lightning cast while hovering", GameState.total_lightning_casts > casts_before, "casts=%d" % GameState.total_lightning_casts)

	record("Magic","Water cast makes fish jump",GameState.reactions_triggered.has("fish_jump"))
	mira.global_position = Vector3(12.0, mira.flight_altitude, 1.5)
	await _wait_frames(4)
	record("Magic", "Collect star while flying over bridge", GameState.reactions_triggered.has("sky_star"))

	# Request landing directly over river -> must enter SAFE_LANDING_SEARCH and glide to dry bank!
	mira.global_position = Vector3(12.0, mira.flight_altitude, 9.0)
	mira.toggle_flight_manual()
	await _wait_seconds(1.8)
	var landed_safely := mira.flight_state == MiraController.FlightState.GROUNDED and not mira._is_over_water(mira.global_position)
	record("Flight", "Safe landing search over water glides to dry bank", landed_safely, "landed_x=%.2f" % mira.global_position.x)

	# --- TEST C: LIGHTNING ON CREATURE, FLOWER, STONE & NO-DUPLICATE ---
	mira.global_position = RainbowValley.CREATURE_SPAWNS.forest_puff + Vector3.RIGHT*2
	await _wait_seconds(0.2)
	mira.fire_lightning_manual()
	await _wait_seconds(0.55)
	var spider_cleared := GameState.is_creature_cleared("forest_puff")
	var white_avail := GameState.get_rabbit_state("white") == GameState.RabbitState.AVAILABLE
	record("Lightning", "Befriend the spider & unlock White Rabbit", spider_cleared and white_avail)

	# Second strike on cleared creature must not error or double-count
	await _wait_seconds(0.35)
	mira.fire_lightning_manual()
	await _wait_seconds(0.45)
	record("Lightning", "Cleared encounter remains friendly without duplicate transform", GameState.is_creature_cleared("forest_puff"))

	# Assisted bloom on Magic Flower near cottage
	mira.global_position = Vector3(-4.6, 0.0, 3.2)
	mira.test_input_override = Vector2.ZERO
	await _wait_seconds(1.3)
	record("Accessibility", "Arrows-only assisted lightning opens Magic Flower", GameState.reactions_triggered.has("lightning_opens_flower"))

	# Trigger remaining world reactions for Polish check (12+ reactions!)
	# Magic stone
	mira.global_position = Vector3(-16.0, 0.0, -14.5)
	await _wait_seconds(0.35)
	mira.fire_lightning_manual()
	await _wait_seconds(0.45)
	# Wobble mushroom
	mira.global_position = Vector3(-19.5, 0.0, -6.5)
	await _wait_seconds(0.25)
	# Garden gate
	mira.global_position = Vector3(0.0, 0.0, -3.6)
	await _wait_seconds(0.25)
	# Kick ball & roll apple
	mira.global_position = Vector3(3.2, 0.0, 2.4)
	await _wait_seconds(0.25)
	mira.global_position = Vector3(-2.5, 0.0, 4.6)
	await _wait_seconds(0.25)
	# Bird, butterfly, fish, firefly
	mira.global_position = Vector3(17.5, 0.0, 4.5)
	await _wait_seconds(0.25)
	mira.global_position = Vector3(-8.5, 0.0, 18.5)
	await _wait_seconds(0.25)
	mira.global_position = Vector3(-23.0, 0.0, -7.0)
	await _wait_seconds(0.25)
	# Bridge wood footsteps
	mira.global_position = Vector3(12.0, 0.0, 1.5)
	mira.test_input_override = Vector2(1.0, 0.0)
	await _wait_seconds(0.45)
	mira.test_input_override = Vector2.ZERO

	var rcount := GameState.reactions_triggered.size()
	record("Polish", "At least 12 distinct player-triggered world reactions", rcount >= 12, "%d triggered: %s" % [rcount, str(GameState.reactions_triggered.keys())])

	for item in [
		[Vector3(0,0,4.2), "apple_rain"],
		[Vector3(-16,0,19), "windmill_petals"],
		[Vector3(28,0,24), "flower_garden"],
		[RainbowValley.CREATURE_SPAWNS.grumpy_cloud,"rainbow_rain"]
	]:
		mira.position = item[0]
		await _wait_frames(46)
		mira.fire_lightning_manual()
		await _wait_frames(24)
		record("Magic", item[1], GameState.reactions_triggered.has(item[1]))

	# Reduced motion toggle works cleanly
	GameState.apply_settings({"reduced_motion": true})
	record("Polish", "Reduced motion setting toggles cleanly", GameState.reduced_motion == true)
	GameState.apply_settings({"reduced_motion": false})

	main.queue_free()
	await _wait_frames(3)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _wait_seconds(sec: float) -> void:
	var elapsed := 0.0
	while elapsed < sec:
		await get_tree().physics_frame
		elapsed += 1.0 / 60.0

func _write_report() -> void:
	var md := "# Automated Acceptance Test Results\n\n"
	md += "- **Passed**: %d\n- **Failed**: %d\n\n" % [passed_count, failed_count]
	md += "| Category | Test | Status | Details |\n|---|---|---|---|\n"
	for r in results:
		md += "| %s | %s | **%s** | %s |\n" % [r["category"], r["name"], r["status"], r["detail"]]
	var f := FileAccess.open("res://artifacts/test-results/automated_results.md", FileAccess.WRITE)
	if f:
		f.store_string(md)
		f.close()

func _press(key: Key, ticks: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await _wait_frames(ticks)
	event.pressed = false
	Input.parse_input_event(event)
	await _wait_frames(1)

func _test_arrow_route() -> void:
	GameState.reset_progress_in_memory()
	AudioManager.clear_dialogue_queue()
	var main := preload("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait_frames(10)
	var guide = main.valley.get_node("ButterflyGuide")
	var mother: Node3D = main.valley.mother_rabbit
	record("Family", "Mother outside cottage", mother.position.distance_to(Vector3(0,0,-8.2)) > 3.5)
	GameState.apply_settings({"reduced_motion":true})
	await _wait_frames(6)
	record("Guide", "Reduced motion holds wings steady", is_equal_approx(guide.wings[0].rotation.y,0.15))
	GameState.apply_settings({"reduced_motion":false})
	var framing := {"samples":0, "misses":0}
	var sample := func():
		var camera: Camera3D = main.camera
		var viewport := camera.get_viewport().get_visible_rect()
		for height in [0.0, 1.9]:
			var point: Vector3 = main.mira.global_position + Vector3.UP * height
			if camera.is_position_behind(point) or not viewport.has_point(camera.unproject_position(point)):
				framing.misses += 1
		framing.samples += 1
	get_tree().physics_frame.connect(sample)
	var layout := preload("res://scripts/world/valley_layout.gd")
	var nav: RID = main.valley.nav_region.get_navigation_map()
	for rid in ["golden","white","gray"]:
		var route: Array = layout.TRAILS[rid]
		var den := layout.den(rid)
		var path := NavigationServer3D.map_get_path(nav,layout.ground(layout.START),den,true)
		var ray := PhysicsRayQueryParameters3D.create(den+Vector3.UP,main.valley.home_center+Vector3.UP,1)
		# The ring of trees may intercept the ray before the ridge.
		var ignored: Array[RID] = []
		for tree in get_tree().get_nodes_in_group("apple_trees"):
			ignored.append(tree.get_rid())
		ray.exclude = ignored
		var hit: Dictionary = main.valley.get_world_3d().direct_space_state.intersect_ray(ray)
		record("Valley",rid+" has a sheltered, reachable den",path.size()>2 and path[-1].distance_to(den)<0.5 and not hit.is_empty() and hit.collider.is_in_group("valley_ridges"))
		for i in range(1,route.size()):
			await _walk_leg(main.mira,route[i]-route[i-1])
		await _wait_frames(115)
		var animal: Troublemaker = main.valley.creatures[GameState.RABBIT_CREATURE_MAP[rid]]
		var released := not animal.trick.visible if rid!="gray" else animal.trick.position.distance_to(den+Vector3(1.6,0,0))<0.01
		var tinted := false
		for part in animal.model_node.find_children("*","MeshInstance3D",true,false):
			for surface in part.mesh.get_surface_count():
				tinted = tinted or part.get_surface_override_material(surface)!=null
		record("Animals",animal.MODELS[animal.creature_id]+" releases the rabbit and changes color",animal.is_friendly and released and tinted and animal.bubble_cage==null)
		record("Keyboard",rid+" follows and guide leads home",GameState.get_following_rabbits().has(rid) and guide.returning,str(main.mira.position))
		for i in range(route.size()-1,0,-1):
			await _walk_leg(main.mira,route[i-1]-route[i])
		await _wait_frames(185)
		record("Keyboard",rid+" reaches home", GameState.get_rabbit_state(rid) == GameState.RabbitState.HOME,str(main.mira.position))
	var family: Array[Node3D] = [mother]
	var clear := true
	for rabbit in main.valley.rabbits.values():
		for other in family:
			clear = clear and rabbit.position.distance_to(other.position)>1.6
		family.append(rabbit)
	for member in family:
		clear = clear and absf(member.position.x)<3.2 and member.position.z < -4.35
	record("Family","Four separate places inside the open fence",clear and main.valley.get_node("CottageGardenGate")._is_open)
	record("Keyboard","Arrow keys alone complete reunion",GameState.reunion_completed and not guide.visible)
	get_tree().physics_frame.disconnect(sample)
	record("Camera","Mira stays in frame through the rescue route",framing.samples > 2000 and framing.misses == 0,str(framing))
	main.valley._on_home_count_changed(2,"white")
	main.valley._on_home_count_changed(3,"gray")
	record("Voice","Final count interrupts old speech", AudioManager.current_line == "home_3" and AudioManager._dialogue_queue.size() == 1 and AudioManager._dialogue_queue[0].id == "mother_all")
	main.queue_free()
	await _wait_frames(3)

func _walk_leg(hero: MiraController, travel: Vector2) -> void:
	var key := KEY_UP if travel.y<0 else KEY_DOWN
	if travel.x!=0:
		key = KEY_RIGHT if travel.x>0 else KEY_LEFT
	await _press(key,roundi(60.0*travel.length()/hero.walk_speed))
