extends Node

# Verifies StartScreen visually, checks zero dialogue before Start, clicks Start,
# then measures real frame times during Space (Flight) and Z (Left-Hand Lightning)!

var start_screen: Control
var max_flight_spike_ms: float = 0.0
var max_lightning_spike_ms: float = 0.0
var max_ouch_spike_ms: float = 0.0
var frame_times: Array[float] = []
var measuring: bool = false
var measure_phase: String = ""

func _ready() -> void:
	SaveManager.save_enabled = false
	var s := load("res://scenes/StartScreen.tscn") as PackedScene
	start_screen = s.instantiate() as Control
	add_child(start_screen)
	call_deferred("_run")

func _process(delta: float) -> void:
	if not measuring:
		return
	var ms := delta * 1000.0
	frame_times.append(ms)
	if measure_phase == "flight":
		max_flight_spike_ms = maxf(max_flight_spike_ms, ms)
	elif measure_phase == "lightning":
		max_lightning_spike_ms = maxf(max_lightning_spike_ms, ms)
	elif measure_phase == "ouch":
		max_ouch_spike_ms = maxf(max_ouch_spike_ms, ms)

func _run() -> void:
	# Wait for loading & shader prewarm to complete on StartScreen
	var waited := 0.0
	while not start_screen.get("_scene_ready") and waited < 12.0:
		await get_tree().process_frame
		waited += get_process_delta_time()

	var silent_before_start := not AudioManager._is_speaking and AudioManager._dialogue_queue.is_empty()
	print("START_SCREEN_READY in %.2fs | silent_before_start=%s" % [waited, str(silent_before_start)])

	# Capture real StartScreen screenshot!
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://artifacts/screenshots/00_start_screen.png"))
	print("CAPTURED: 00_start_screen.png")

	# Click Start!
	start_screen.call("_on_start_pressed")
	await get_tree().create_timer(0.6).timeout
	var main := get_tree().current_scene
	var spoke_after_start: bool = AudioManager._is_speaking or not AudioManager._dialogue_queue.is_empty()
	print("AFTER_START | dialogue_started=%s" % str(spoke_after_start))
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://artifacts/screenshots/01_cottage_spawn.png"))
	print("CAPTURED: 01_cottage_spawn.png")

	# Measure real gameplay FPS + Space (flight) + Z (left-hand lightning) frame spikes!
	measuring = true
	measure_phase = "idle"
	await get_tree().create_timer(1.0).timeout

	measure_phase = "flight"
	var ev_sp := InputEventKey.new()
	ev_sp.physical_keycode = KEY_SPACE
	ev_sp.pressed = true
	Input.parse_input_event(ev_sp)
	await get_tree().create_timer(1.2).timeout

	measure_phase = "lightning"
	var ev_z := InputEventKey.new()
	ev_z.physical_keycode = KEY_Z
	ev_z.pressed = true
	Input.parse_input_event(ev_z)
	await get_tree().create_timer(1.2).timeout
	measure_phase = "ouch"
	var mira := get_tree().get_first_node_in_group("player")
	if mira and mira.has_method("on_creature_ouch"):
		mira.call("on_creature_ouch", mira.global_position + Vector3(0.0, 0.0, -1.0))
	await get_tree().create_timer(0.8).timeout
	measuring = false

	var sum := 0.0
	for ft in frame_times:
		sum += ft
	var avg_ms := sum / maxf(1.0, float(frame_times.size()))
	print("PERF_AFTER_OPT | frames=%d | avg=%.2fms (%.1f FPS) | max_flight_frame=%.2fms | max_lightning_frame=%.2fms | max_ouch_frame=%.2fms | lightning_casts=%d | takeoffs=%d" % [
		frame_times.size(), avg_ms, 1000.0 / maxf(avg_ms, 0.001),
		max_flight_spike_ms, max_lightning_spike_ms, max_ouch_spike_ms,
		GameState.total_lightning_casts, GameState.total_takeoffs
	])
	get_tree().quit(0)
