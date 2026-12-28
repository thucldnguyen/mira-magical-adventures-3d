extends "res://tools/gameplay_demo.gd"

var samples := PackedFloat64Array()
var calls := 0
var primitives := 0
var last := 0
var started := 0

func _ready() -> void:
	seed(321)
	super()
	print("BENCH scene_ms=", Time.get_ticks_msec())
	RenderingServer.frame_post_draw.connect(_measure)

func _run_playthrough() -> void:
	await RenderingServer.frame_post_draw
	if "quick" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	await super()

func _wait(sec: float) -> void:
	# Hold the final scene long enough for the wall-clock sampler to finish.
	await super(90.0 if is_equal_approx(sec, 4.2) else sec)

func _measure() -> void:
	var now := Time.get_ticks_usec()
	if started == 0:
		print("BENCH first_ms=", now / 1000.0)
		started = now
		last = now
		return
	samples.append((now-last)/1000.0)
	last = now
	calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	primitives += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if now-started >= 60000000:
		RenderingServer.frame_post_draw.disconnect(_measure)
		samples.sort()
		var n := float(samples.size())
		print("BENCH ", {"fps": n*1e6/(now-started), "p50":samples[int(n*.5)], "p95":samples[int(n*.95)], "p99":samples[int(n*.99)], "draws":calls/n, "primitives":primitives/n, "home":GameState.get_home_count(), "casts":GameState.total_lightning_casts})
		get_tree().quit()
