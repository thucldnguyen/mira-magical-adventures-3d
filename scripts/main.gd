extends Node3D

var vfx: VFXManager
var camera: FixedTopDownCamera
var occlusion_fader: OcclusionFader
var mira: MiraController
var valley: RainbowValley
var hud: HUDController

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if "--smoke" in OS.get_cmdline_user_args():
		SaveManager.save_enabled = false
		_smoke_test()
	SaveManager.load_game()
	AudioManager.apply_volumes()

	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)

	occlusion_fader = OcclusionFader.new()
	occlusion_fader.name = "OcclusionFader"
	add_child(occlusion_fader)

	mira = MiraController.new()
	mira.name = "Mira"
	mira.position = Vector3(0.0, 0.0, 1.8)
	add_child(mira)
	mira.setup_world_refs(vfx)

	camera = FixedTopDownCamera.new()
	camera.name = "FixedTopDownCamera"
	add_child(camera)
	camera.current = true
	camera.set_target(mira, true)

	occlusion_fader.camera = camera
	occlusion_fader.target = mira

	valley = RainbowValley.new()
	valley.name = "RainbowValley"
	add_child(valley)
	valley.build_world(mira, vfx, occlusion_fader)

	hud = HUDController.new()
	hud.name = "HUD"
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	hud.setup(mira)

	GameState.game_reset_requested.connect(_on_reset_or_replay.bind(false))
	GameState.replay_requested.connect(_on_reset_or_replay.bind(true))

	# Warm Vietnamese greeting right at the start (non-blocking, Mira can move immediately!)
	if not GameState.reunion_completed and GameState.get_home_count() == 0 and GameState.get_following_rabbits().is_empty():
		AudioManager.queue_dialogue("intro_mother", 3)
		AudioManager.queue_dialogue("intro_mira", 2)

func _on_reset_or_replay(temporary: bool) -> void:
	if not SaveManager.save_enabled:
		return
	if temporary and SaveManager.replay:
		SaveManager.replay = false
	elif temporary:
		SaveManager.replay = true
	else:
		SaveManager.replay = false
	if not temporary:
		SaveManager.delete_save()
	GameState.reset_progress_in_memory()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	get_tree().paused = false
	get_tree().reload_current_scene()

# Optional launch check for the local release. Never read or write family progress.
func _smoke_test() -> void:
	await RenderingServer.frame_post_draw
	print("Mira first frame (ms) ", Time.get_ticks_msec())
	var start := Time.get_ticks_usec()
	for tick in range(90):
		await RenderingServer.frame_post_draw
	var ok := is_instance_valid(mira.animator.skeleton) and is_instance_valid(valley.mother_rabbit) and valley.has_node("ButterflyGuide")
	print("Mira smoke ", ok, " opening FPS ", 90000000.0/(Time.get_ticks_usec()-start))
	get_tree().quit(0 if ok else 1)
