extends Node3D

# Game 4 · Missing Toys — Sunny Cottage Grove hide-and-seek for Mira (age 3, nonreader).
# - Fixed, slightly elevated orthogonal 3D camera (no steering, no cuts).
# - Screen-aligned movement (Up=-Z, Down=+Z, Left=-X, Right=+X), arrows & touch.
# - Watch toy -> settle into open basket -> all lids close together -> (optional slow swap) -> search -> playful toy reunion.
# - Identical baskets, zero target-specific cues/glow/shadow/sound, gentle butterfly on empty baskets.
# - Mode selection via select_variant(String) / variant API (no world walk-on or click pads).
# - Preserves exact toy, draw, swap, and search state independently per variant, including across reload.
# - Emits joy(world_pos: Vector3, finale: bool) on discovery (false) and reunion finale (true).

signal joy(world_pos: Vector3, finale: bool)

const ToyBasketScript := preload("res://activities/toys/toy_basket.gd")
const ToyButterflyScript := preload("res://activities/toys/toy_butterfly.gd")
const ToysSaveScript := preload("res://activities/toys/toys_save.gd")
const ToysHUDScript := preload("res://activities/toys/toys_hud.gd")

enum Phase {
	IDLE,
	SHOW_TOY,
	HIDE_FLIGHT,
	CLOSE_LIDS,
	SWAP,
	SEARCH,
	REUNION,
	FOUND,
}

const PLAY_MIN := Vector2(-8.2, -4.9)
const PLAY_MAX := Vector2(8.2, 5.7)

const MIRA_SPAWN := Vector3(0.0, 0.0, 3.85)
const RABBIT_POS := Vector3(0.0, 0.0, -3.15)
const TOY_SHOWCASE_POS := Vector3(0.0, 1.55, -1.95)
const TOY_REUNION_POS := Vector3(1.38, 0.42, -2.55)

const SLOTS_TWO := [Vector3(-2.95, 0.0, 0.35), Vector3(2.95, 0.0, 0.35)]
const SLOTS_THREE := [Vector3(-3.95, 0.0, 0.35), Vector3(0.0, 0.0, 0.35), Vector3(3.95, 0.0, 0.35)]

const TOY_DEFS := [
	{
		"id": "ball",
		"model": "res://assets/models/ball.glb",
		"showcase_scale": 1.38,
		"rest_scale": 1.05,
		"y_offset": 0.36,
		"yaw_deg": 0.0,
	},
	{
		"id": "toy_car",
		"model": "res://activities/toys/assets/toy_car.glb",
		"showcase_scale": 0.46,
		"rest_scale": 0.35,
		"y_offset": 0.04,
		"yaw_deg": 32.0,
	},
]

# Injectable before entering tree for isolated tests
var custom_save_path: String = ""
var auto_start: bool = true

var vfx: VFXManager
var mira: MiraController
var camera: Camera3D
var hud: CanvasLayer
var save_store: RefCounted

var phase: int = Phase.IDLE
var variant: String = "two" # "two" | "three" | "swap"
var toy_index: int = 0
var target_basket_id: int = 0
var swap_pair: Array[int] = [0, 1]
var swap_dir: int = 1 # +1 or -1 (which basket arcs forward vs backward)
var rounds_played: int = 0

var baskets: Array[Node3D] = []
var _basket_container: Node3D
var _toy_root: Node3D
var _toy_model: Node3D
var _toy_meshes: Array[MeshInstance3D] = []
var _rabbit_node: Node3D
var _rabbit_player: AnimationPlayer
var _rabbit_clips: Dictionary = {}
var _rabbit_anim_serial: int = 0
var _heart_node: Node3D = null

var _shared_lid_mat: StandardMaterial3D
var _shared_rim_mat: StandardMaterial3D
var _shared_inner_mat: StandardMaterial3D

var _variant_states: Dictionary = {} # variant -> saved per-variant round state
var _swapped_this_round: bool = false
var _active_tweens: Array[Tween] = []
var _phase_serial: int = 0
var _reward_claimed: bool = false
var _reunion_count: int = 0
var _butterfly_count: int = 0
var _last_basket_sound: String = ""
var _last_playful_toy_id: String = ""
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	GameState.active_activity = "toys"
	GameState.release_all_gameplay_inputs()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	AudioManager.apply_volumes()
	_rng.randomize()

	save_store = ToysSaveScript.new(custom_save_path)
	_init_empty_variant_states()
	_create_shared_basket_materials()
	_build_lighting_and_grove()
	_build_rabbit()
	_build_mira()
	_build_camera()
	_build_hud()

	_basket_container = Node3D.new()
	_basket_container.name = "Baskets"
	add_child(_basket_container)

	_toy_root = Node3D.new()
	_toy_root.name = "ActiveToy"
	add_child(_toy_root)

	if auto_start:
		_restore_or_begin()

func _exit_tree() -> void:
	_cancel_active_phase()
	if is_instance_valid(hud):
		hud.clear_touch_holds()

func _init_empty_variant_states() -> void:
	_variant_states = {}
	for v in ["two", "three", "swap"]:
		_variant_states[v] = save_store.default_variant_state(v)

# ---------------------------------------------------------------------------
# WORLD & CHARACTERS (Sunny Cottage Grove, zero scenery occlusion)
# ---------------------------------------------------------------------------
func _create_shared_basket_materials() -> void:
	# Every basket uses these EXACT shared StandardMaterial3D instances (identical fairness!).
	# Matte non-glare values tuned for both Vulkan and WebGL gl_compatibility.
	_shared_lid_mat = StandardMaterial3D.new()
	_shared_lid_mat.albedo_color = Color(0.58, 0.36, 0.17)
	_shared_lid_mat.roughness = 0.95
	_shared_lid_mat.metallic_specular = 0.0

	_shared_rim_mat = StandardMaterial3D.new()
	_shared_rim_mat.albedo_color = Color(0.40, 0.22, 0.10)
	_shared_rim_mat.roughness = 0.95
	_shared_rim_mat.metallic_specular = 0.0

	_shared_inner_mat = StandardMaterial3D.new()
	_shared_inner_mat.albedo_color = Color(0.15, 0.09, 0.04)
	_shared_inner_mat.roughness = 1.0
	_shared_inner_mat.metallic_specular = 0.0

func _build_lighting_and_grove() -> void:
	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.54, 0.82, 0.99)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.84, 0.89, 0.94)
	e.ambient_light_energy = 0.38
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.84
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.08
	e.adjustment_contrast = 1.03
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.84
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.40
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 36.0
	sun.rotation_degrees = Vector3(-46.0, -24.0, 0.0)
	add_child(sun)

	# Lush sunlit meadow ground reusing Rainbow Valley's terrain shader
	var ground := StaticBody3D.new()
	ground.name = "GroveGround"
	ground.collision_layer = 1
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(72.0, 64.0)
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	mi.mesh = plane
	var tmat := ShaderMaterial.new()
	tmat.shader = load("res://shaders/terrain.gdshader")
	var empty_mask := Image.create(8, 8, false, Image.FORMAT_R8)
	tmat.set_shader_parameter("trails", ImageTexture.create_from_image(empty_mask))
	mi.material_override = tmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(mi)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(72.0, 1.0, 64.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(col)
	add_child(ground)

	# Warm matte woven floor strip beneath the baskets — rich earthy tan with zero WebGL white glare!
	var strip_border := MeshInstance3D.new()
	strip_border.name = "PlayStripBorder"
	var border_mesh := BoxMesh.new()
	border_mesh.size = Vector3(11.6, 0.03, 3.4)
	strip_border.mesh = border_mesh
	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = Color(0.42, 0.28, 0.16)
	border_mat.roughness = 0.98
	border_mat.metallic_specular = 0.0
	strip_border.material_override = border_mat
	strip_border.position = Vector3(0.0, 0.01, 0.35)
	strip_border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip_border)

	var strip := MeshInstance3D.new()
	strip.name = "PlayStrip"
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(11.2, 0.04, 3.0)
	strip.mesh = strip_mesh
	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color(0.56, 0.45, 0.29)
	strip_mat.roughness = 0.98
	strip_mat.metallic_specular = 0.0
	strip.material_override = strip_mat
	strip.position = Vector3(0.0, 0.018, 0.35)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)

	# Sunny cottage grove background framing (strictly outside play bounds, zero occlusion!)
	_spawn_scenery("res://assets/kaykit/buildings/red/building_home_B_red.gltf", Vector3(-6.2, 0.0, -9.8), 3.9, 0.30)
	_spawn_scenery("res://assets/kaykit/buildings/red/building_well_red.gltf", Vector3(5.6, 0.0, -8.8), 2.2, -0.35)
	_spawn_scenery("res://assets/quaternius/CherryBlossom_5.gltf", Vector3(-10.2, 0.0, -4.6), 1.8, 0.4)
	_spawn_scenery("res://assets/quaternius/CommonTree_3.gltf", Vector3(10.2, 0.0, -5.2), 1.7, -0.6)
	_spawn_scenery("res://assets/quaternius/CommonTree_5.gltf", Vector3(10.6, 0.0, 0.8), 1.55, 1.0)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(-9.4, 0.0, -1.8), 1.35, 0.2)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(9.4, 0.0, -2.0), 1.35, 1.7)
	for stone in [
		Vector3(-9.6, 0.0, -4.4), Vector3(-3.2, 0.0, -8.2), Vector3(3.2, 0.0, -8.0),
		Vector3(9.7, 0.0, 3.2), Vector3(-9.4, 0.0, 5.2), Vector3(6.8, 0.0, 7.2),
	]:
		var rock := _spawn_scenery("res://assets/quaternius/Rock_Big_1.gltf", stone, 0.30 if stone.z > 0.0 else 0.48, stone.x)
		_disable_shadows(rock)
	for fp in [Vector3(-8.8, 0.0, 2.8), Vector3(-4.8, 0.0, -6.2), Vector3(8.8, 0.0, 1.6), Vector3(3.8, 0.0, -6.0)]:
		_spawn_scenery("res://assets/quaternius/Flower_3_Group.gltf", fp, 1.35, fp.x)
	for hx in [-18.0, -6.0, 6.0, 18.0]:
		var hill := _spawn_scenery("res://assets/kaykit/decoration/nature/hills_A_trees.gltf", Vector3(hx, 0.0, -19.5), 4.2, hx * 0.1)
		_disable_shadows(hill)

func _spawn_scenery(path: String, pos: Vector3, scl: float, rot_y: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if not packed:
		return null
	var node := packed.instantiate() as Node3D
	node.position = pos
	node.scale = Vector3.ONE * scl
	node.rotation.y = rot_y
	add_child(node)
	return node

func _disable_shadows(node: Node) -> void:
	if node == null:
		return
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows(c)

func _build_rabbit() -> void:
	# Familiar approved white rabbit using ONLY supplied authored clips (Idle_A, Waving, Cheer).
	var holder := Node3D.new()
	holder.name = "RabbitOwner"
	holder.position = RABBIT_POS
	add_child(holder)

	var packed := load("res://assets/models/rabbit_white.glb") as PackedScene
	if packed:
		_rabbit_node = packed.instantiate() as Node3D
		_rabbit_node.scale = Vector3.ONE * 0.96
		_rabbit_node.rotation.y = 0.0 # Faces +Z toward Mira and the baskets
		holder.add_child(_rabbit_node)
		var players := _rabbit_node.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			_rabbit_player = players[0] as AnimationPlayer
			for clip in _rabbit_player.get_animation_list():
				_rabbit_clips[clip.get_slice("|", clip.count("|"))] = clip
			_rabbit_player.animation_finished.connect(_on_rabbit_anim_finished)
			_play_rabbit_idle()

	# Soft collider around the rabbit so Mira can walk around and behind them
	var body := StaticBody3D.new()
	body.name = "RabbitCollider"
	body.collision_layer = 1
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.56
	cyl.height = 1.6
	col.shape = cyl
	col.position = Vector3(0.0, 0.8, 0.0)
	body.add_child(col)
	holder.add_child(body)

func _play_rabbit_idle() -> void:
	if is_instance_valid(_rabbit_player) and _rabbit_clips.has("Idle_A"):
		_rabbit_player.play(_rabbit_clips["Idle_A"], 0.14)

func _on_rabbit_anim_finished(clip_name: StringName) -> void:
	if is_instance_valid(_rabbit_player) and _rabbit_clips.has("Idle_A"):
		if str(clip_name) == str(_rabbit_clips["Idle_A"]):
			_rabbit_player.play(_rabbit_clips["Idle_A"])

func _play_rabbit_clip(short_name: String) -> void:
	if not is_instance_valid(_rabbit_player) or not _rabbit_clips.has(short_name):
		return
	var full_clip: String = _rabbit_clips[short_name]
	_rabbit_player.play(full_clip, 0.12)
	var cycle := _rabbit_player.get_animation(full_clip).length
	_rabbit_anim_serial += 1
	var my_serial := _rabbit_anim_serial
	var t := get_tree().create_timer(maxf(0.4, cycle))
	t.timeout.connect(func():
		if my_serial == _rabbit_anim_serial and is_inside_tree():
			_play_rabbit_idle()
	)

func _build_mira() -> void:
	mira = MiraController.new()
	mira.name = "Mira"
	mira.allow_powers = false
	mira.walk_speed = 5.8
	mira.world_min = PLAY_MIN
	mira.world_max = PLAY_MAX
	mira.position = MIRA_SPAWN
	mira.rotation.y = PI # Facing toward the baskets & rabbit
	add_child(mira)
	mira.setup_world_refs(vfx)
	if mira.animator:
		mira.animator.set_hammer_visible(false)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "ToysFixedCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_fit_camera()
	get_viewport().size_changed.connect(_fit_camera)
	camera.near = 0.3
	camera.far = 110.0
	add_child(camera)
	camera.global_position = Vector3(0.0, 10.9, 13.5)
	camera.look_at(Vector3(0.0, 0.75, 0.45), Vector3.UP)
	camera.current = true

func _fit_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	camera.size = maxf(11.7, 20.8 * vp.y / vp.x)

# ---------------------------------------------------------------------------
# HUD & LABRADOR HELP
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud = ToysHUDScript.new()
	add_child(hud)
	hud.home_pressed.connect(go_home)
	hud.watch_again_pressed.connect(replay_current_round)
	hud.new_round_pressed.connect(start_new_round)
	hud.parent_new_round_pressed.connect(start_new_round)
	hud.labrador.help_provider = _get_toys_help_cue
	hud.labrador.help_requested.connect(_on_labrador_help_requested)

func _get_toys_help_cue() -> String:
	# Standing rule:
	# - The watch cue is neutral across all toys (never teddy-specific for ball or car).
	# - Use toys.find ONLY during search.
	# - Keep help completely distinct from starting a different round!
	if phase == Phase.SEARCH:
		return "toys.find"
	if phase == Phase.SHOW_TOY or phase == Phase.HIDE_FLIGHT:
		return "toys.observe"
	if phase == Phase.FOUND:
		return "toys.found"
	return ""

func _on_labrador_help_requested(cue_id: String, _has_audio: bool) -> void:
	# Nonverbal demonstration without EVER giving away the answer:
	# During search, gently bob ALL closed baskets identically!
	if cue_id == "toys.find" and phase == Phase.SEARCH:
		for b in baskets:
			if not b.is_open:
				b.play_gentle_hint_bob()

# ---------------------------------------------------------------------------
# ROUND LIFECYCLE, PER-VARIANT STATE PERSISTENCE & SEEDING
# ---------------------------------------------------------------------------
func get_active_toy_id() -> String:
	return str(TOY_DEFS[clampi(toy_index, 0, TOY_DEFS.size() - 1)]["id"])

func _capture_current_variant_snapshot(round_state_override: String = "") -> Dictionary:
	var rs := round_state_override
	if rs.is_empty():
		rs = "found" if (phase == Phase.FOUND or phase == Phase.REUNION) else "active"
	var open_ids: Array[int] = []
	for b in baskets:
		if is_instance_valid(b) and b.is_open and b.opened_during_search:
			open_ids.append(int(b.basket_id))
	return {
		"initialized": true,
		"toy_index": toy_index,
		"target_basket_id": target_basket_id,
		"swap_pair": [swap_pair[0], swap_pair[1]],
		"swap_dir": swap_dir,
		"round_state": rs,
		"open_baskets": open_ids,
		"swapped": _swapped_this_round and (variant == "swap"),
		"in_search": (phase == Phase.SEARCH) and (rs == "active"),
	}

func _sync_and_persist(round_state_override: String = "") -> void:
	if phase != Phase.IDLE or bool(_variant_states.get(variant, {}).get("initialized", false)):
		_variant_states[variant] = _capture_current_variant_snapshot(round_state_override)
	var cur: Dictionary = _variant_states.get(variant, save_store.default_variant_state(variant))
	save_store.save_state({
		"version": 1,
		"variant": variant,
		"toy_index": int(cur.get("toy_index", toy_index)),
		"target_basket_id": int(cur.get("target_basket_id", target_basket_id)),
		"swap_pair": cur.get("swap_pair", [swap_pair[0], swap_pair[1]]),
		"swap_dir": int(cur.get("swap_dir", swap_dir)),
		"round_state": str(cur.get("round_state", "active")),
		"rounds_played": rounds_played,
		"welcomed": true,
		"variant_states": _variant_states,
	})

func _restore_or_begin() -> void:
	var saved: Dictionary = save_store.load_state()
	variant = str(saved.get("variant", "two"))
	rounds_played = maxi(0, int(saved.get("rounds_played", 0)))
	var saved_vs = saved.get("variant_states", {})
	_init_empty_variant_states()
	if typeof(saved_vs) == TYPE_DICTIONARY:
		for v in ["two", "three", "swap"]:
			if (saved_vs as Dictionary).has(v):
				_variant_states[v] = (saved_vs as Dictionary)[v].duplicate(true)
	_apply_variant_state(variant, true)

func _apply_variant_state(target_variant: String, is_initial_load: bool) -> void:
	variant = target_variant
	var entry: Dictionary = _variant_states.get(variant, save_store.default_variant_state(variant))
	var initialized := bool(entry.get("initialized", false))
	var rs := str(entry.get("round_state", "active"))

	if not initialized or (is_initial_load and rs == "found"):
		# Fresh variant or returning to a completed round on fresh load -> start a new round cleanly
		_draw_independent_round_params(variant)
		_start_demonstration(true)
		return

	var count := _basket_count_for_variant(variant)
	toy_index = clampi(int(entry.get("toy_index", 0)), 0, TOY_DEFS.size() - 1)
	target_basket_id = clampi(int(entry.get("target_basket_id", 0)), 0, count - 1)
	var sp = entry.get("swap_pair", [0, 1])
	swap_pair = [clampi(int(sp[0]), 0, count - 1), clampi(int(sp[1]), 0, count - 1)]
	if swap_pair[0] == swap_pair[1]:
		swap_pair = [0, 1]
	swap_dir = -1 if int(entry.get("swap_dir", 1)) < 0 else 1

	if rs == "found":
		# Restoring a completed variant after intentional switch -> preserve completed display quietly (no joy re-emit!)
		_restore_found_display_quietly(entry)
		_sync_and_persist("found")
	elif bool(entry.get("in_search", false)):
		# Restoring an active search -> preserve exact toy, draw, swap positions, and open empty lids!
		_restore_search_display_quietly(entry)
		_sync_and_persist("active")
	else:
		# Restoring an unfinished demonstration -> replay its exact demonstration!
		_start_demonstration(true)

func _restore_search_display_quietly(entry: Dictionary) -> void:
	_cancel_active_phase()
	_reward_claimed = false
	_swapped_this_round = bool(entry.get("swapped", false)) and (variant == "swap")
	_rebuild_baskets()
	_rebuild_toy_mesh()

	# Apply final swapped basket positions if swap already occurred
	if _swapped_this_round and baskets.size() >= 2:
		var idx_a := clampi(swap_pair[0], 0, baskets.size() - 1)
		var idx_b := clampi(swap_pair[1], 0, baskets.size() - 1)
		if idx_a != idx_b:
			var tmp_pos := baskets[idx_a].position
			baskets[idx_a].position = baskets[idx_b].position
			baskets[idx_b].position = tmp_pos
			var tmp_slot: int = baskets[idx_a].slot_index
			baskets[idx_a].slot_index = baskets[idx_b].slot_index
			baskets[idx_b].slot_index = tmp_slot

	var open_ids: Array = entry.get("open_baskets", [])
	for b in baskets:
		var was_open := open_ids.has(int(b.basket_id)) and int(b.basket_id) != target_basket_id
		b.opened_during_search = was_open
		b.set_lid_open(was_open, true)
		if is_instance_valid(mira):
			b.needs_fresh_approach = (_dist_xz(mira.global_position, b.global_position) <= ToyBasketScript.ENTRY_RADIUS)
		else:
			b.needs_fresh_approach = false

	var tb := _get_basket_by_id(target_basket_id)
	if is_instance_valid(tb) and is_instance_valid(_toy_root):
		_toy_root.global_position = tb.get_toy_rest_world_pos()
	_set_toy_hidden_completely(true)

	phase = Phase.SEARCH
	if is_instance_valid(hud):
		hud.set_round_controls(true, false)
		hud.labrador.stop_speech()

func _restore_found_display_quietly(entry: Dictionary) -> void:
	_cancel_active_phase()
	_reward_claimed = true
	_swapped_this_round = bool(entry.get("swapped", false)) and (variant == "swap")
	_rebuild_baskets()
	_rebuild_toy_mesh()

	if _swapped_this_round and baskets.size() >= 2:
		var idx_a := clampi(swap_pair[0], 0, baskets.size() - 1)
		var idx_b := clampi(swap_pair[1], 0, baskets.size() - 1)
		if idx_a != idx_b:
			var tmp_pos := baskets[idx_a].position
			baskets[idx_a].position = baskets[idx_b].position
			baskets[idx_b].position = tmp_pos
			var tmp_slot: int = baskets[idx_a].slot_index
			baskets[idx_a].slot_index = baskets[idx_b].slot_index
			baskets[idx_b].slot_index = tmp_slot

	var open_ids: Array = entry.get("open_baskets", [])
	for b in baskets:
		var should_open := open_ids.has(int(b.basket_id)) or int(b.basket_id) == target_basket_id
		b.opened_during_search = should_open
		b.set_lid_open(should_open, true)
		b.needs_fresh_approach = false

	var def: Dictionary = TOY_DEFS[clampi(toy_index, 0, TOY_DEFS.size() - 1)]
	var rest_scl := float(def["rest_scale"])
	var final_pos := TOY_REUNION_POS + Vector3(0.0, float(def["y_offset"]) - 0.36, 0.0)
	_set_toy_hidden_completely(false)
	_toy_root.global_position = final_pos
	_toy_root.scale = Vector3.ONE * rest_scl
	_toy_root.rotation = Vector3.ZERO
	_play_rabbit_idle()

	phase = Phase.FOUND
	if is_instance_valid(hud):
		hud.set_round_controls(false, true)
		hud.labrador.stop_speech()

func seed_round(p_variant: String, p_target_id: int, p_toy_index: int = -1, p_swap_dir: int = 1, p_swap_pair: Array = [0, 1]) -> void:
	# Deterministic entry point for tests & scripted verification.
	variant = p_variant if p_variant in ["two", "three", "swap"] else "two"
	var count := _basket_count_for_variant(variant)
	target_basket_id = clampi(p_target_id, 0, count - 1)
	if p_toy_index >= 0:
		toy_index = clampi(p_toy_index, 0, TOY_DEFS.size() - 1)
	swap_dir = -1 if p_swap_dir < 0 else 1
	if p_swap_pair.size() == 2:
		swap_pair = [clampi(int(p_swap_pair[0]), 0, count - 1), clampi(int(p_swap_pair[1]), 0, count - 1)]
	else:
		swap_pair = [0, 1]
	_start_demonstration(true)

func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value

func _draw_independent_round_params(v: String) -> void:
	# Unbiased, independent uniform draws — allows true consecutive repeats
	# for locations, toys, and swap directions so nothing is predictable!
	var count := _basket_count_for_variant(v)
	target_basket_id = _rng.randi_range(0, count - 1)
	toy_index = _rng.randi_range(0, TOY_DEFS.size() - 1)
	swap_pair = [0, 1]
	swap_dir = 1 if _rng.randi_range(0, 1) == 0 else -1

func select_variant(new_variant: String) -> void:
	# Public API for Astra's shared mode selector.
	# Selecting the same variant is a strict no-op (never resets active round!).
	# Switching to another variant preserves the outgoing variant's exact state and restores the target variant's state.
	if new_variant not in ["two", "three", "swap"]:
		return
	if new_variant == variant:
		return
	# Preserve outgoing variant's exact state before switching!
	if phase != Phase.IDLE:
		_variant_states[variant] = _capture_current_variant_snapshot()
	AudioManager.play_sfx("stone_chime", 0.55, 1.15)
	_apply_variant_state(new_variant, false)

func start_new_round() -> void:
	# Starts a fresh hide with independent uniform draws (repeats allowed for location, toy, and swap dir!).
	rounds_played += 1
	_draw_independent_round_params(variant)
	AudioManager.play_sfx("flower_bloom", 0.55, 1.1)
	_start_demonstration(true)

func replay_current_round() -> void:
	# Illustrated replay action: repeats the EXACT same hiding and swap
	# without revealing the answer after closure!
	AudioManager.play_sfx("rabbit_hop", 0.52, 1.15)
	_start_demonstration(true)

func _basket_count_for_variant(v: String) -> int:
	return 3 if v == "three" else 2

func _slot_positions_for_variant(v: String) -> Array:
	return SLOTS_THREE if v == "three" else SLOTS_TWO

func _cancel_active_phase() -> void:
	_phase_serial += 1
	for tw in _active_tweens:
		if is_instance_valid(tw):
			tw.kill()
	_active_tweens.clear()
	for b in baskets:
		if is_instance_valid(b):
			b.stop_animations()
	if is_instance_valid(_heart_node):
		_heart_node.queue_free()
		_heart_node = null

func _track_tween() -> Tween:
	var tw := create_tween()
	_active_tweens.append(tw)
	return tw

func _rebuild_baskets() -> void:
	for c in _basket_container.get_children():
		c.queue_free()
	baskets.clear()
	var slots := _slot_positions_for_variant(variant)
	for i in range(slots.size()):
		var b: Node3D = ToyBasketScript.new()
		b.setup(i, i, _shared_lid_mat, _shared_rim_mat, _shared_inner_mat)
		b.position = slots[i]
		_basket_container.add_child(b)
		baskets.append(b)

func _rebuild_toy_mesh() -> void:
	for c in _toy_root.get_children():
		c.queue_free()
	_toy_model = null
	_toy_meshes.clear()
	var def: Dictionary = TOY_DEFS[clampi(toy_index, 0, TOY_DEFS.size() - 1)]
	var packed := load(str(def["model"])) as PackedScene
	if packed:
		_toy_model = packed.instantiate() as Node3D
		_toy_model.rotation_degrees.y = float(def["yaw_deg"])
		_toy_root.add_child(_toy_model)
		for m in _toy_model.find_children("*", "MeshInstance3D", true, false):
			_toy_meshes.append(m as MeshInstance3D)

func _set_toy_hidden_completely(hidden: bool) -> void:
	# Hide EVERY trace of the toy AND its shadow while concealed!
	_toy_root.visible = not hidden
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for m in _toy_meshes:
		if is_instance_valid(m):
			m.cast_shadow = mode

func _get_basket_by_id(bid: int) -> Node3D:
	for b in baskets:
		if is_instance_valid(b) and b.basket_id == bid:
			return b
	return baskets[0] if not baskets.is_empty() else null

func _start_demonstration(save_now: bool) -> void:
	_cancel_active_phase()
	var serial := _phase_serial
	_reward_claimed = false
	_swapped_this_round = false
	_rebuild_baskets()
	_rebuild_toy_mesh()

	if is_instance_valid(hud):
		hud.set_round_controls(true, false)
		hud.labrador.stop_speech()

	# Open all lids wide for the demonstration
	for b in baskets:
		b.opened_during_search = false
		b.needs_fresh_approach = false
		b.set_lid_open(true, true)

	# 1. SHOW_TOY — keep toy large long enough to recognize!
	phase = Phase.SHOW_TOY
	if save_now:
		_sync_and_persist("active")
	var def: Dictionary = TOY_DEFS[clampi(toy_index, 0, TOY_DEFS.size() - 1)]
	var show_scl := float(def["showcase_scale"])
	var rest_scl := float(def["rest_scale"])
	_set_toy_hidden_completely(false)
	_toy_root.global_position = TOY_SHOWCASE_POS
	_toy_root.scale = Vector3.ONE * show_scl
	_toy_root.rotation = Vector3.ZERO
	_play_rabbit_clip("Waving")
	AudioManager.play_sfx("rabbit_hop", 0.50, 1.2)

	if is_instance_valid(hud):
		hud.labrador.offer_once("toys.observe")

	var show_dur := 1.45 if GameState.reduced_motion else 1.15
	var show_tw := _track_tween()
	if not GameState.reduced_motion:
		show_tw.tween_property(_toy_root, "position:y", TOY_SHOWCASE_POS.y + 0.18, show_dur * 0.5).set_trans(Tween.TRANS_SINE)
		show_tw.tween_property(_toy_root, "position:y", TOY_SHOWCASE_POS.y, show_dur * 0.5).set_trans(Tween.TRANS_SINE)
	else:
		show_tw.tween_interval(show_dur)
	await show_tw.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	# 2. HIDE_FLIGHT — visibly arc from showcase down into the open target basket
	phase = Phase.HIDE_FLIGHT
	var target_basket := _get_basket_by_id(target_basket_id)
	var start_p := _toy_root.global_position
	var end_p: Vector3 = target_basket.get_toy_rest_world_pos()
	var arc_h := 1.75 if GameState.reduced_motion else 2.25
	var flight_dur := 1.65 if GameState.reduced_motion else 1.25
	var flight_tw := _track_tween()
	flight_tw.tween_method(func(t: float):
		if not is_instance_valid(_toy_root):
			return
		var pos := start_p.lerp(end_p, t)
		pos.y += sin(t * PI) * arc_h
		_toy_root.global_position = pos
		# Stay large for the first 75% of flight, then tuck neatly into the basket
		var scl_t := clampf((t - 0.72) / 0.28, 0.0, 1.0)
		var s := lerpf(show_scl, rest_scl * 0.72, scl_t)
		_toy_root.scale = Vector3.ONE * s
	, 0.0, 1.0, flight_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await flight_tw.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	# Brief settle pause inside the open basket so Mira sees it clearly land
	var settle_tw := _track_tween()
	settle_tw.tween_interval(0.28)
	await settle_tw.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	# 3. CLOSE_LIDS — hide toy & shadow completely as ALL lids close together
	phase = Phase.CLOSE_LIDS
	_set_toy_hidden_completely(true)
	var close_dur := 0.48
	for b in baskets:
		b.set_lid_open(false, false, close_dur)
	_last_basket_sound = "impact_wood_light_000"
	AudioManager.play_sfx(_last_basket_sound, 0.55, 1.0)
	var close_tw := _track_tween()
	close_tw.tween_interval(close_dur + 0.12)
	await close_tw.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	# 4. SWAP (optional slow visible exchange on separated non-occluding arcs!)
	if variant == "swap" and baskets.size() >= 2:
		phase = Phase.SWAP
		var pause_tw := _track_tween()
		pause_tw.tween_interval(0.35)
		await pause_tw.finished
		if serial != _phase_serial or not is_inside_tree():
			return

		var idx_a := clampi(swap_pair[0], 0, baskets.size() - 1)
		var idx_b := clampi(swap_pair[1], 0, baskets.size() - 1)
		if idx_a == idx_b:
			idx_b = (idx_a + 1) % baskets.size()
		var ba: Node3D = baskets[idx_a]
		var bb: Node3D = baskets[idx_b]
		var pos_a: Vector3 = ba.position
		var pos_b: Vector3 = bb.position
		var arc_depth := 1.45
		var dir_sign := 1.0 if swap_dir >= 0 else -1.0
		var swap_dur := 3.4 if GameState.reduced_motion else 2.25

		var swap_tw := _track_tween()
		swap_tw.tween_method(func(t: float):
			var s := sin(t * PI)
			var pa := pos_a.lerp(pos_b, t)
			pa.z += s * arc_depth * dir_sign
			var pb := pos_b.lerp(pos_a, t)
			pb.z -= s * arc_depth * dir_sign
			if is_instance_valid(ba):
				ba.position = pa
			if is_instance_valid(bb):
				bb.position = pb
			# Keep hidden toy synced inside its basket throughout the swap
			var tb := _get_basket_by_id(target_basket_id)
			if is_instance_valid(tb) and is_instance_valid(_toy_root):
				_toy_root.global_position = tb.get_toy_rest_world_pos()
		, 0.0, 1.0, swap_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await swap_tw.finished
		if serial != _phase_serial or not is_inside_tree():
			return

		# Swap recorded slot indices while preserving basket_id internally!
		var tmp_slot: int = ba.slot_index
		ba.slot_index = bb.slot_index
		bb.slot_index = tmp_slot
		_swapped_this_round = true

	# 5. ENTER SEARCH — require a fresh approach if Mira is already beside any basket!
	_enter_search_phase()

func _enter_search_phase() -> void:
	AudioManager.cancel_line("toys.observe")
	phase = Phase.SEARCH
	var tb := _get_basket_by_id(target_basket_id)
	if is_instance_valid(tb) and is_instance_valid(_toy_root):
		_toy_root.global_position = tb.get_toy_rest_world_pos()
	_set_toy_hidden_completely(true)
	for b in baskets:
		b.opened_during_search = false
		if is_instance_valid(mira):
			var d := _dist_xz(mira.global_position, b.global_position)
			b.needs_fresh_approach = (d <= ToyBasketScript.ENTRY_RADIUS)
		else:
			b.needs_fresh_approach = false
	_sync_and_persist("active")

# ---------------------------------------------------------------------------
# REAL-TIME INTERACTION (Walking & Basket Triggers — zero world mode pads!)
# ---------------------------------------------------------------------------
func _physics_process(_delta: float) -> void:
	if not is_instance_valid(mira):
		return
	var edge := smoothstep(5.0, 8.2, absf(mira.position.x))
	mira.world_min.y = PLAY_MIN.y + 2.0 * edge
	mira.world_max.y = PLAY_MAX.y - 2.2 * edge

	if Vector2(mira.velocity.x, mira.velocity.z).length() > 0.35 and is_instance_valid(hud):
		hud.labrador.notify_player_action()

	if phase == Phase.SEARCH:
		_check_basket_triggers()

func _check_basket_triggers() -> void:
	var best: Node3D = null
	var best_d := ToyBasketScript.ENTRY_RADIUS
	for b in baskets:
		var d := _dist_xz(mira.global_position, b.global_position)
		if b.needs_fresh_approach:
			if d >= ToyBasketScript.EXIT_RADIUS:
				b.needs_fresh_approach = false
			continue
		if b.is_open or b.opened_during_search:
			continue
		if d <= best_d:
			best_d = d
			best = b
	if best != null:
		_open_basket(best)

func _open_basket(basket: Node3D) -> void:
	if phase != Phase.SEARCH or basket.is_open or basket.opened_during_search:
		return
	basket.opened_during_search = true
	basket.set_lid_open(true, false, 0.36)
	AudioManager.cancel_line("toys.find")
	_last_basket_sound = "impact_wood_light_001"
	AudioManager.play_sfx(_last_basket_sound, 0.55, 1.05)

	if basket.basket_id == target_basket_id:
		_trigger_reunion(basket)
	else:
		# Empty basket: release a butterfly once, leave lid open, persist open lid, no shame or reset!
		_spawn_empty_butterfly(basket)
		_sync_and_persist("active")

func _spawn_empty_butterfly(basket: Node3D) -> void:
	_butterfly_count += 1
	var bf := ToyButterflyScript.new()
	var origin := basket.global_position + Vector3(0.0, 0.72, 0.0)
	var drift := -1.0 if basket.global_position.x > 0.0 else 1.0
	bf.setup(origin, vfx, drift)
	add_child(bf)
	AudioManager.play_sfx("bird_chirp", 0.48, 1.15)
	if vfx:
		vfx.spawn_burst(origin, [Color("ff8fc4"), Color("ffe270"), Color("8ae2ff")], 8, 2.0, 0.48, 0.06, 1.8)

# ---------------------------------------------------------------------------
# JOYFUL DISCOVERY & DISTINCT PER-TOY INTERACTION WITH MIRA AND BUNNY
# ---------------------------------------------------------------------------
func _trigger_reunion(basket: Node3D) -> void:
	if _reward_claimed:
		return
	_reward_claimed = true
	_reunion_count += 1
	phase = Phase.REUNION
	var toy_id := get_active_toy_id()
	_last_playful_toy_id = toy_id
	hud.labrador.offer_once("toys.found")
	var serial := _phase_serial

	var def: Dictionary = TOY_DEFS[clampi(toy_index, 0, TOY_DEFS.size() - 1)]
	var rest_scl := float(def["rest_scale"])
	var show_scl := float(def["showcase_scale"])
	var lift_start: Vector3 = basket.get_toy_rest_world_pos()
	var lift_peak := lift_start + Vector3(0.0, 1.45, 0.0)
	var final_pos := TOY_REUNION_POS + Vector3(0.0, float(def["y_offset"]) - 0.36, 0.0)

	_set_toy_hidden_completely(false)
	_toy_root.global_position = lift_start
	_toy_root.scale = Vector3.ONE * (rest_scl * 0.75)
	_toy_root.rotation = Vector3.ZERO

	# 1. Discovery celebration + emit joy(world_pos, false) once!
	joy.emit(basket.global_position + Vector3(0.0, 0.9, 0.0), false)
	AudioManager.play_sfx("flower_bloom", 0.70, 1.12)
	AudioManager.play_sfx("transform_sparkle", 0.58, 1.08)
	if vfx:
		vfx.spawn_ring(basket.global_position + Vector3(0.0, 0.06, 0.0), Color("ffe066"), 0.45, 2.2, 0.55)
		vfx.spawn_burst(lift_start + Vector3(0.0, 0.5, 0.0), [Color.GOLD, Color.WHITE, Color("ff8ab8"), Color("7ae8ff")], 20, 3.4, 0.72, 0.08, 2.8)
	if mira.animator:
		mira.animator.trigger_celebrate(1.6)
	_play_rabbit_clip("Waving")

	var lift_tw := _track_tween()
	lift_tw.set_parallel(true)
	lift_tw.tween_property(_toy_root, "global_position", lift_peak, 0.46).set_trans(Tween.TRANS_BACK if not GameState.reduced_motion else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift_tw.tween_property(_toy_root, "scale", Vector3.ONE * show_scl, 0.42).set_trans(Tween.TRANS_SINE)
	await lift_tw.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	# 2. Distinct playful toy interaction with Mira & bunny!
	if toy_id == "ball":
		await _play_ball_catch_with_mira_and_bunny(serial, lift_peak, final_pos, show_scl, rest_scl)
	else:
		await _play_car_victory_lap_with_mira_and_bunny(serial, lift_peak, final_pos, show_scl, rest_scl)
	if serial != _phase_serial or not is_inside_tree():
		return

	# 3. Joyful reunion finale with bunny Cheer, rising heart, layered sounds & joy(..., true)!
	_play_rabbit_clip("Cheer")
	_spawn_reunion_heart()
	AudioManager.play_sfx("reunion_fanfare", 0.52, 1.08)
	AudioManager.play_sfx("cheer", 0.56, 1.0)
	if vfx:
		vfx.spawn_ring(RABBIT_POS + Vector3(0.0, 0.08, 0.0), Color("ff8ab8"), 0.5, 2.6, 0.65)
		vfx.spawn_burst(RABBIT_POS + Vector3(0.0, 1.25, 0.0), [Color("ff6b9d"), Color.GOLD, Color.WHITE, Color("7ce8ff")], 24, 3.8, 0.90, 0.09, 3.4)
	joy.emit(RABBIT_POS + Vector3(0.0, 1.4, 0.0), true)

	phase = Phase.FOUND
	_sync_and_persist("found")
	if is_instance_valid(hud):
		hud.set_round_controls(false, true)

func _play_ball_catch_with_mira_and_bunny(serial: int, start_p: Vector3, final_pos: Vector3, show_scl: float, rest_scl: float) -> void:
	# Playful ball bounces cheerfully to Mira for a happy catch-boing, then arcs with sparkles to the bunny!
	var calm := GameState.reduced_motion
	var mira_catch := mira.global_position + Vector3(0.0, 1.05, -0.35) if is_instance_valid(mira) else Vector3(0.0, 1.05, 2.2)
	var hop1_dur := 0.55 if calm else 0.44
	var trail_tick := [0]
	var tw1 := _track_tween()
	tw1.tween_method(func(t: float):
		if not is_instance_valid(_toy_root):
			return
		var p := start_p.lerp(mira_catch, t)
		p.y += sin(t * PI) * (0.75 if calm else 1.25)
		_toy_root.global_position = p
		if not calm:
			_toy_root.rotation.x = t * TAU
			trail_tick[0] += 1
			if vfx and trail_tick[0] % 4 == 0:
				vfx.spawn_glitter_dot(p)
	, 0.0, 1.0, hop1_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw1.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	# Boing off Mira's happy cheer!
	AudioManager.play_sfx("impact_soft_medium_000", 0.68, 1.25)
	AudioManager.play_sfx("mushroom_chime", 0.52, 1.18)
	if vfx:
		vfx.spawn_ring(Vector3(mira_catch.x, 0.08, mira_catch.z), Color("7ce8ff"), 0.35, 1.8, 0.45)
		vfx.spawn_burst(mira_catch, [Color("7ce8ff"), Color.GOLD, Color.WHITE], 12, 2.6, 0.52, 0.07, 2.2)

	# Big joyful arc from Mira to the bunny!
	var hop2_dur := 0.85 if calm else 0.68
	var tw2 := _track_tween()
	tw2.tween_method(func(t: float):
		if not is_instance_valid(_toy_root):
			return
		var p := mira_catch.lerp(final_pos, t)
		p.y += sin(t * PI) * (1.15 if calm else 2.05)
		_toy_root.global_position = p
		_toy_root.scale = Vector3.ONE * lerpf(show_scl, rest_scl, t)
		if not calm:
			_toy_root.rotation.z = t * TAU * 1.5
			trail_tick[0] += 1
			if vfx and trail_tick[0] % 3 == 0:
				vfx.spawn_glitter_dot(p)
	, 0.0, 1.0, hop2_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw2.finished
	if serial != _phase_serial or not is_inside_tree():
		return
	if is_instance_valid(_toy_root):
		_toy_root.rotation = Vector3.ZERO
	AudioManager.play_sfx("land_soft", 0.62, 1.15)

func _play_car_victory_lap_with_mira_and_bunny(serial: int, start_p: Vector3, final_pos: Vector3, show_scl: float, rest_scl: float) -> void:
	# Playful toy car drops onto the sunny floor, zooms a cheerful curved lap past Mira, and parks beside the bunny!
	var calm := GameState.reduced_motion
	var drop_pos := Vector3(start_p.x, final_pos.y, start_p.z + 1.05)
	var tw_drop := _track_tween()
	tw_drop.set_parallel(true)
	tw_drop.tween_property(_toy_root, "global_position", drop_pos, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw_drop.tween_property(_toy_root, "scale", Vector3.ONE * rest_scl, 0.32)
	await tw_drop.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	AudioManager.play_sfx("impact_wood_light_001", 0.58, 1.25)
	AudioManager.play_sfx("takeoff_whoosh", 0.45, 1.35)
	if vfx:
		vfx.spawn_ring(Vector3(drop_pos.x, 0.06, drop_pos.z), Color("ffd866"), 0.30, 1.4, 0.40)

	# Curved victory lap past Mira toward the bunny (calm gentle glide in reduced motion)
	var mira_pt := mira.global_position if is_instance_valid(mira) else Vector3(0.0, 0.0, 2.5)
	var ctrl_a := Vector3(clampf(mira_pt.x + 1.7, -5.5, 5.5), final_pos.y, clampf(mira_pt.z - 0.5, -1.0, 4.2))
	var ctrl_b := Vector3(clampf(final_pos.x + 1.6, -5.0, 5.8), final_pos.y, -1.35)
	var lap_dur := 1.15 if calm else 0.95
	var last_p := drop_pos
	var trail_tick := [0]

	var tw_lap := _track_tween()
	tw_lap.tween_method(func(t: float):
		if not is_instance_valid(_toy_root):
			return
		var p: Vector3
		if calm:
			p = drop_pos.lerp(final_pos, t)
		else:
			# Cubic Bezier victory curve past Mira up to bunny!
			var u := 1.0 - t
			p = (u * u * u) * drop_pos + (3.0 * u * u * t) * ctrl_a + (3.0 * u * t * t) * ctrl_b + (t * t * t) * final_pos
			p.y = final_pos.y + absf(sin(t * TAU * 3.0)) * 0.06
		var vel := p - last_p
		if Vector2(vel.x, vel.z).length_squared() > 0.0001:
			_toy_root.rotation.y = atan2(vel.x, vel.z)
		_toy_root.global_position = p
		last_p = p
		if not calm:
			trail_tick[0] += 1
			if vfx and trail_tick[0] % 3 == 0:
				vfx.spawn_glitter_dot(p + Vector3(0.0, 0.15, 0.0))
	, 0.0, 1.0, lap_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_lap.finished
	if serial != _phase_serial or not is_inside_tree():
		return

	if is_instance_valid(_toy_root):
		_toy_root.global_position = final_pos
		_toy_root.rotation = Vector3.ZERO
	AudioManager.play_sfx("stone_chime", 0.62, 1.28)
	AudioManager.play_sfx("mushroom_chime", 0.50, 1.15)

func _spawn_reunion_heart() -> void:
	if is_instance_valid(_heart_node):
		_heart_node.queue_free()
	var heart := Node3D.new()
	heart.name = "ReunionHeart"
	heart.position = RABBIT_POS + Vector3(-0.62, 2.35, 0.15)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ff4f8b")
	# Simple warm geometric heart prop (2 spheres + diamond bottom)
	for off in [Vector3(-0.18, 0.12, 0.0), Vector3(0.18, 0.12, 0.0)]:
		var lobe := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.22
		sp.height = 0.44
		sp.radial_segments = 14
		sp.rings = 8
		lobe.mesh = sp
		lobe.material_override = mat
		lobe.position = off
		lobe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		heart.add_child(lobe)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.34
	cone.bottom_radius = 0.01
	cone.height = 0.42
	cone.radial_segments = 14
	tip.mesh = cone
	tip.material_override = mat
	tip.position = Vector3(0.0, -0.10, 0.0)
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heart.add_child(tip)
	add_child(heart)
	_heart_node = heart

	var tw := _track_tween()
	tw.set_parallel(true)
	tw.tween_property(heart, "position:y", heart.position.y + 0.95, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not GameState.reduced_motion:
		tw.tween_property(heart, "rotation:y", TAU, 1.5)
	tw.chain().tween_callback(func():
		if is_instance_valid(heart):
			heart.queue_free()
	)

# ---------------------------------------------------------------------------
# INPUT & SAFE HOME EXIT
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if is_instance_valid(hud) and hud.is_parent_menu_open():
				hud.toggle_parent_menu()
			else:
				go_home()
		elif event.keycode == KEY_P:
			get_viewport().set_input_as_handled()
			if is_instance_valid(hud):
				hud.toggle_parent_menu()

func go_home() -> void:
	_cancel_active_phase()
	if is_instance_valid(hud):
		hud.clear_touch_holds()
		hud.labrador.stop_speech()
	GameState.return_to_home(get_tree())

func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ---------------------------------------------------------------------------
# DIAGNOSTIC / TEST VERIFICATION HELPERS
# ---------------------------------------------------------------------------
func verify_closed_fairness() -> Dictionary:
	# Verifies zero target-specific material, glow, visibility, or shadow leak during SEARCH!
	var toy_hidden := (not _toy_root.visible)
	var toy_shadows_off := true
	for m in _toy_meshes:
		if is_instance_valid(m) and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			toy_shadows_off = false
	var identical_baskets := true
	if baskets.size() >= 2:
		var ref_cap := baskets[0].find_child("LidCap", true, false) as MeshInstance3D
		var ref_rim := baskets[0].find_child("LidRim", true, false) as MeshInstance3D
		for i in range(1, baskets.size()):
			var cap := baskets[i].find_child("LidCap", true, false) as MeshInstance3D
			var rim := baskets[i].find_child("LidRim", true, false) as MeshInstance3D
			if cap == null or rim == null or cap.material_override != ref_cap.material_override or rim.material_override != ref_rim.material_override:
				identical_baskets = false
			if baskets[i].scale != baskets[0].scale:
				identical_baskets = false
			if (baskets[i].find_child("LidCap", true, false) as GeometryInstance3D).cast_shadow != ref_cap.cast_shadow:
				identical_baskets = false
	return {
		"toy_hidden": toy_hidden,
		"toy_shadows_off": toy_shadows_off,
		"identical_baskets": identical_baskets,
	}
