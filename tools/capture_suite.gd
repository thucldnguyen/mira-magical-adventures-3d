extends Node

# Runs the REAL rendered Main.tscn at 1280x720, captures all required gameplay
# screenshots in artifacts/screenshots/, and logs real FPS / frame-time / memory metrics.

var main: Node3D
var mira: MiraController
var valley: RainbowValley
var frame_times_ms: Array[float] = []
var ready_ms: int = 0

func _ready() -> void:
	SaveManager.save_enabled = false
	GameState.reset_progress_in_memory()
	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	main = main_scene.instantiate()
	add_child(main)
	mira = main.mira
	valley = main.valley
	mira.use_test_input = true
	await RenderingServer.frame_post_draw
	ready_ms = Time.get_ticks_msec()
	call_deferred("_run_capture_tour")

func _process(delta: float) -> void:
	if ready_ms > 0:
		frame_times_ms.append(delta * 1000.0)

func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://artifacts/screenshots/" + filename)
	img.save_png(path)
	print("CAPTURED: ", filename)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _run_capture_tour() -> void:
	await _wait(0.8)
	# 1. Cottage spawn & first discovery view
	await _snap("01_cottage_spawn.png")

	# 2. Walking in sunlit central meadow
	mira.test_input_override = Vector2(0.0, 1.0)
	await _wait(0.55)
	await _snap("02_walking_meadow.png")
	mira.test_input_override = Vector2.ZERO

	# 3. Tree bump + leaf burst!
	mira.global_position = Vector3(0.0, 0.0, 7.6)
	mira.test_input_override = Vector2(0.0, -1.0)
	await _wait(0.32)
	await _snap("03_tree_bump.png")

	# 4. Tree detour in progress!
	await _wait(0.85)
	await _snap("04_tree_detour.png")
	mira.test_input_override = Vector2.ZERO

	# 5. Flight over Crystal River with trail, ground shadow & water ripples!
	mira.global_position = Vector3(8.5, 0.0, 6.5)
	mira.toggle_flight_manual()
	await _wait(0.55)
	mira.test_input_override = Vector2(1.0, 0.0)
	await _wait(0.65)
	await _snap("05_takeoff_flight.png")
	mira.test_input_override = Vector2.ZERO

	# 6. Hammer charge + 7. Branching lightning strike on Bubble Mischief (airborne!)
	mira.global_position = valley.rabbit_spawns.golden + Vector3(-1,mira.flight_altitude,5)
	main.camera.set_target(mira,true)
	await _wait(0.35)
	mira.fire_lightning_manual()
	await _wait(0.12)
	await _snap("06_hammer_charge.png")
	await _wait(0.20)
	await _snap("07_branching_lightning.png")
	await _wait(0.6)

	# 9. Crystal River & Wide Wooden Bridge
	mira.toggle_flight_manual()
	await _wait(0.9)
	mira.global_position = Vector3(15.0, 0.0, 1.5)
	await _wait(0.4)
	await _snap("09_crystal_river_bridge.png")

	# 8. Whispering Mushroom Grove + Forest Puff transformation!
	mira.global_position = valley.rabbit_spawns.white + Vector3(0,0,5)
	await _wait(0.4)
	mira.fire_lightning_manual()
	await _wait(0.55)
	await _snap("08_mushroom_grove_transform.png")

	# 10. Sunflower clearing + Grumpy Cloud + Gray Rabbit!
	mira.global_position = valley.rabbit_spawns.gray + Vector3(0,0,4)
	await _wait(0.45)
	await _snap("10_sunflower_hill.png")
	mira.fire_lightning_manual()
	await _wait(0.55)

	# 11. Three followers hopping behind Mira!
	for rid in GameState.RABBIT_IDS:
		GameState.set_rabbit_state(rid, GameState.RabbitState.FOLLOWING)
		valley.rabbits[rid].sync_position_from_state()
	mira.global_position = Vector3(0.0, 0.0, 3.8)
	for rid in GameState.RABBIT_IDS:
		valley.rabbits[rid].sync_position_from_state()
	mira.test_input_override = Vector2(0.0, -1.0)
	await _wait(0.55)
	await _snap("11_three_followers.png")
	mira.test_input_override = Vector2.ZERO

	# 12. Reunion & Rainbow Celebration at Mother Rabbit's Cottage!
	mira.global_position = Vector3(0.0, 0.0, -1.2)
	for rid in GameState.RABBIT_IDS:
		GameState.set_rabbit_state(rid, GameState.RabbitState.HOME)
		valley.rabbits[rid].sync_position_from_state()
	await _wait(1.2)
	await _snap("12_reunion_celebration.png")

	_write_perf_report()
	get_tree().quit(0)

func _write_perf_report() -> void:
	if frame_times_ms.is_empty():
		return
	var sorted := frame_times_ms.duplicate()
	sorted.sort()
	var total := 0.0
	for ft in frame_times_ms:
		total += ft
	var avg_ms := total / float(frame_times_ms.size())
	var avg_fps := 1000.0 / maxf(avg_ms, 0.001)
	var p95_ms := float(sorted[int(sorted.size() * 0.95)])
	var max_ms := float(sorted[sorted.size() - 1])
	var mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	var peak_mb := float(OS.get_static_memory_peak_usage()) / (1024.0 * 1024.0)
	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))

	var md := "# Rendered Performance Measurements (2019 Intel MacBook Pro)\n\n"
	md += "- **Renderer**: `%s` (1280×720)\n" % renderer
	md += "- **Physics**: Jolt Physics\n"
	md += "- **Engine start to first rendered frame**: %d ms\n" % ready_ms
	md += "- **Frames Sampled**: %d\n" % frame_times_ms.size()
	md += "- **Average capture frame time**: %.2f ms (**%.1f FPS**)\n" % [avg_ms, avg_fps]
	md += "- **95th Percentile Frame Time**: %.2f ms (%.1f FPS)\n" % [p95_ms, 1000.0 / maxf(p95_ms, 0.001)]
	md += "- **Max engine delta (includes screenshot overhead)**: %.2f ms\n" % max_ms
	md += "- **Static Memory Usage**: %.1f MB (Peak: %.1f MB)\n" % [mem_mb, peak_mb]

	var f := FileAccess.open("res://artifacts/test-results/performance_report.md", FileAccess.WRITE)
	if f:
		f.store_string(md)
		f.close()
	print(md)
