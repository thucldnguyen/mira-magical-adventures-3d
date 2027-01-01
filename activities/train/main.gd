extends Node3D

# Rainbow Train — Activity 5 on the Crystal River platform.
# Teaches comparing one visible property at a time:
# - color: patterned hat <-> patterned carriage door (blue waves vs golden dots)
# - shape: shaped suitcase <-> shaped carriage door emblem (circle vs triangle)
# - size: small/large passenger <-> small/large carriage door (equal color & shape)
# Fixed, slightly elevated orthogonal 3D camera, screen-aligned 4-direction walking,
# zero child text/numerals, always-reachable Home/Esc, and silent-until-tapped Labrador.
# Mode selection is driven via select_rule(String) (no walk-on world rule pads).

signal joy(world_pos: Vector3, finale: bool)

const TrainSave := preload("res://activities/train/train_save.gd")
const Props := preload("res://activities/train/train_props.gd")
const PassengerScript := preload("res://activities/train/train_passenger.gd")
const CarriageScript := preload("res://activities/train/train_carriage.gd")

const LOCOMOTIVE_MODEL := "res://activities/train/assets/train-locomotive-a.glb"
const TRACK_MODEL := "res://activities/train/assets/track-detailed.glb"

const PLAY_MIN := Vector2(-8.6, -2.55)
const PLAY_MAX := Vector2(8.4, 7.35)

const MIRA_SPAWN := Vector3(-1.40, 0.0, 2.05)
const TRAIN_Z := -4.15
const CARRIAGE_X := [-4.30, 0.10]
const LOCOMOTIVE_X := 4.55
const TUNNEL_POS := Vector3(0.0, 1.8, 4.35)

const BENCH_POS := Vector3(-1.40, 0.0, 6.5)
const WAIT_SLOTS := [Vector3(-4.25, 0.0, 4.35), Vector3(1.45, 0.0, 4.35)]
const BELL_POS := Vector3(5.45, 0.0, -1.05)

const JOIN_RADIUS := 1.25
const BENCH_ENTRY_RADIUS := 1.20
const BENCH_EXIT_RADIUS := 1.85
const DOOR_ENTRY_RADIUS := 1.38
const DOOR_EXIT_RADIUS := 1.98
const BELL_ENTRY_RADIUS := 1.35
const BELL_EXIT_RADIUS := 1.95

const RULE_TRAITS := {
	"color": ["blue_waves", "gold_dots"],
	"shape": ["circle", "triangle"],
	"size": ["small", "large"],
}

# Injectable save path for isolated automated tests (never touches mira3d_save.json)
var custom_save_path: String = ""
var save_store: RefCounted

var vfx: VFXManager
var mira: MiraController
var camera: Camera3D

var train_root: Node3D
var locomotive_node: Node3D
var _mira_ride_anchor: Node3D
var carriages: Array = [] # Array of CarriageScript instances
var passengers: Dictionary = {} # passenger_id -> PassengerScript instance
var escorted_passenger: Node3D = null

var current_rule: String = "color"
var passengers_swapped := false
var reversed_targets: bool = false
var trip_index: int = 0
var boarded_ids: Array[String] = []
var mode_states: Dictionary = {} # rule_id -> {reversed_targets, trip_index, boarded_ids, escort_id}
var welcomed: bool = false

var is_riding: bool = false
var mira_on_train: bool = false
var ride_completed_count: int = 0
var mismatch_count: int = 0
var last_help_cue_id: String = ""
var bell_pulse_count: int = 0
var _ride_tween: Tween = null
var _steam_timer: float = 0.0
var _pre_ride_mira_pos: Vector3 = MIRA_SPAWN

var _bell_parts: Dictionary = {} # {root, pivot, brass_mat, glow_ring}
var _bell_swing_timer: float = 0.0
var _bench_node: Node3D
var _tunnel_node: Node3D

# Hysteresis & cooldown states so standing at a target never spam-triggers
var _in_door_slot: int = -1
var _in_bench: bool = false
var _in_bell: bool = false
var _drop_cooldown: float = 0.0
var _time: float = 0.0

# Word-free Child HUD (matching PicnicActivity conventions)
var hud_layer: CanvasLayer
var home_btn: Button
var replay_btn: Button
var labrador: LabradorGuide
var _parent_overlay: Control
var _caption_panel: PanelContainer
var _caption_label: Label
var _ui_font: Font
var _key_visuals: Dictionary = {}
var _touch_holds: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	GameState.active_activity = "train"
	# Keep the balloons and fireworks. The train supplies its own 3D rainbow.
	$PlayFeedback.showpiece.draw_rainbow = false
	GameState.release_all_gameplay_inputs()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	AudioManager.apply_volumes()

	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font

	save_store = TrainSave.new(custom_save_path)
	var loaded: Dictionary = save_store.load_state()
	current_rule = str(loaded.get("rule", "color"))
	welcomed = bool(loaded.get("welcomed", false))
	mode_states = (loaded.get("modes", {}) as Dictionary).duplicate(true)
	for r in RULE_TRAITS.keys():
		if not mode_states.has(r):
			mode_states[r] = save_store.default_mode_entry()
	_load_active_mode_fields()

	_build_lighting_and_station()
	_build_mira()
	_build_camera()
	_build_train_and_props()
	_build_hud()
	_setup_trip_entities(true)

	# One-time gentle welcome if an approved clip exists; never loops or repeats!
	if not welcomed and boarded_ids.is_empty() and AudioManager.has_voice_clip(_get_rule_cue(current_rule)):
		welcomed = true
		_persist_state()
		labrador.offer_once(_get_rule_cue(current_rule))

func _exit_tree() -> void:
	_cancel_ride_effects()
	_clear_touch_holds()
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)

func _build_lighting_and_station() -> void:
	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.52, 0.80, 0.98)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.84, 0.89, 0.94)
	e.ambient_light_energy = 0.34
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.78
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.02
	e.adjustment_contrast = 0.98
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.70
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.36
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-46.0, -24.0, 0.0)
	add_child(sun)

	# Calm, matte meadow ground (no specular glare or white right-side sand!)
	var ground := StaticBody3D.new()
	ground.name = "StationGround"
	ground.collision_layer = 1
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(76.0, 66.0)
	plane.subdivide_width = 16
	plane.subdivide_depth = 16
	mi.mesh = plane
	var tmat := ShaderMaterial.new()
	tmat.shader = load("res://activities/garden/garden_ground.gdshader")
	mi.material_override = tmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(mi)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(76.0, 1.0, 66.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(col)
	add_child(ground)

	# Generous honey-oak wooden station platform maximizing Mira's walking space!
	var plat := MeshInstance3D.new()
	plat.name = "StationPlatform"
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(18.6, 0.06, 10.5)
	plat.mesh = pmesh
	var plat_mat := StandardMaterial3D.new()
	plat_mat.albedo_texture = Props.get_platform_texture()
	plat_mat.uv1_scale = Vector3(8.5, 4.2, 1.0)
	plat_mat.roughness = 0.90
	plat.material_override = plat_mat
	plat.position = Vector3(-0.2, 0.01, 2.5)
	plat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plat)

	# Subtle warm brass-oak platform safety edge strip beside the track (calm, not screaming yellow!)
	var edge := MeshInstance3D.new()
	var emesh := BoxMesh.new()
	emesh.size = Vector3(18.6, 0.07, 0.28)
	edge.mesh = emesh
	edge.material_override = Props.make_solid_material(Color(0.64, 0.48, 0.24), 0.78)
	edge.position = Vector3(-0.2, 0.015, -2.72)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge)

	# Subtle distant river ribbon tucked cleanly behind the tracks
	var river := MeshInstance3D.new()
	river.name = "CrystalRiver"
	var rmesh := PlaneMesh.new()
	rmesh.size = Vector2(76.0, 2.2)
	rmesh.subdivide_width = 20
	rmesh.subdivide_depth = 6
	river.mesh = rmesh
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/water.gdshader")
	river.material_override = wmat
	river.position = Vector3(0.0, 0.04, -8.8)
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)

	# Distant riverbank scenery pushed well back behind the narrowed river
	_spawn_scenery("res://assets/kaykit/buildings/blue/building_watermill_blue.gltf", Vector3(-7.8, 0.0, -11.4), 3.4, 0.32)
	for lx in [-9.2, -3.5, 2.2, 7.8]:
		_spawn_scenery("res://assets/kaykit/decoration/nature/waterlily_A.gltf", Vector3(lx, 0.06, -8.6 + sin(lx) * 0.35), 1.4, lx)
	for rx in [-10.5, -5.8, -0.4, 5.2, 10.6]:
		_spawn_scenery("res://assets/kaykit/decoration/nature/waterplant_B.gltf", Vector3(rx, 0.02, -7.2), 1.25, rx * 0.5)

	_spawn_scenery("res://assets/quaternius/CommonTree_3.gltf", Vector3(-11.4, 0.0, -2.5), 1.7, 0.4)
	_spawn_scenery("res://assets/quaternius/CherryBlossom_5.gltf", Vector3(11.8, 0.0, -6.2), 1.85, -0.5)
	_spawn_scenery("res://assets/quaternius/CommonTree_5.gltf", Vector3(-11.0, 0.0, 3.6), 1.5, 1.1)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(-9.9, 0.0, 1.6), 1.25, 0.3)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(9.4, 0.0, 2.8), 1.25, 1.6)
	for fp in [Vector3(-9.5, 0.0, 4.4), Vector3(10.1, 0.0, 4.8)]:
		_spawn_scenery("res://assets/quaternius/Flower_3_Group.gltf", fp, 1.35, fp.x)

	for stone in [Vector3(-10.4, 0, -4.5), Vector3(-4.0, 0, -10.2), Vector3(4.5, 0, -10.2), Vector3(10.6, 0, 4.5), Vector3(-9.8, 0, 5.8)]:
		var rock := _spawn_scenery("res://assets/quaternius/Rock_Big_1.gltf", stone, 0.34 if stone.z > 0 else 0.52, stone.x)
		_disable_shadows(rock)

	for hx in [-18.0, -6.0, 6.0, 18.0]:
		var hill := _spawn_scenery("res://assets/kaykit/decoration/nature/hills_A_trees.gltf", Vector3(hx, 0.0, -19.5), 4.2, hx * 0.1)
		_disable_shadows(hill)

	# Kenney Train Kit tracks along z = TRAIN_Z (behind the open platform, never cutting off approaches!)
	var track_packed := load(TRACK_MODEL) as PackedScene
	if track_packed:
		for tx in range(-22, 24, 2):
			var seg := track_packed.instantiate() as Node3D
			seg.position = Vector3(float(tx), 0.0, TRAIN_Z)
			seg.scale = Vector3(2.0, 1.25, 1.85)
			seg.rotation.y = PI * 0.5
			add_child(seg)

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

func _build_mira() -> void:
	mira = MiraController.new()
	mira.name = "Mira"
	mira.allow_powers = false # Pure direct walking & automatic escort/boarding!
	mira.walk_speed = 5.8
	mira.world_min = PLAY_MIN
	mira.world_max = PLAY_MAX
	mira.position = MIRA_SPAWN
	mira.rotation.y = PI # Facing toward the train carriages!
	add_child(mira)
	mira.setup_world_refs(vfx)
	if mira.animator:
		mira.animator.set_hammer_visible(false)

func _build_camera() -> void:
	# Fixed, slightly elevated orthogonal camera — zero steering, zero cuts!
	camera = Camera3D.new()
	camera.name = "TrainFixedCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_fit_camera()
	get_viewport().size_changed.connect(_fit_camera)
	camera.near = 0.3
	camera.far = 110.0
	add_child(camera)
	camera.global_position = Vector3(0.0, 11.4, 14.0)
	camera.look_at(Vector3(0.0, 0.65, 0.65), Vector3.UP)
	camera.current = true

func _fit_camera() -> void:
	var viewport := get_viewport().get_visible_rect().size
	if viewport.x > 0.0:
		camera.size = maxf(11.6, 20.6 * viewport.y / viewport.x)

func _build_train_and_props() -> void:
	# 1. Rainbow Train assembly (moves smoothly along +X during the rainbow ride payoff)
	train_root = Node3D.new()
	train_root.name = "RainbowTrainRoot"
	train_root.position = Vector3(0.0, 0.08, TRAIN_Z)
	add_child(train_root)

	var loco_packed := load(LOCOMOTIVE_MODEL) as PackedScene
	if loco_packed:
		locomotive_node = loco_packed.instantiate() as Node3D
		locomotive_node.name = "Locomotive"
		locomotive_node.position = Vector3(LOCOMOTIVE_X, 0.0, 0.0)
		locomotive_node.scale = Vector3.ONE * 1.42
		locomotive_node.rotation.y = PI * 0.5
		train_root.add_child(locomotive_node)

	# Open golden observation deck beside the locomotive where Mira rides during the bell trip!
	_mira_ride_anchor = Node3D.new()
	_mira_ride_anchor.name = "MiraRideDeck"
	_mira_ride_anchor.position = Vector3(LOCOMOTIVE_X - 0.15, 0.62, 0.88)
	train_root.add_child(_mira_ride_anchor)

	var deck_floor := MeshInstance3D.new()
	var dfm := BoxMesh.new()
	dfm.size = Vector3(1.18, 0.12, 0.86)
	deck_floor.mesh = dfm
	deck_floor.material_override = Props.make_solid_material(Color(0.68, 0.48, 0.22), 0.55)
	deck_floor.position = Vector3(0.0, -0.06, 0.0)
	_mira_ride_anchor.add_child(deck_floor)

	var deck_rail := MeshInstance3D.new()
	var drm := BoxMesh.new()
	drm.size = Vector3(1.22, 0.10, 0.08)
	deck_rail.mesh = drm
	deck_rail.material_override = Props.make_solid_material(Color(0.92, 0.72, 0.20), 0.38, 0.35)
	deck_rail.position = Vector3(0.0, 0.36, 0.40)
	_mira_ride_anchor.add_child(deck_rail)

	for i in range(2):
		var car: Node3D = CarriageScript.new()
		car.position = Vector3(CARRIAGE_X[i], 0.0, 0.0)
		train_root.add_child(car)
		car.setup(i, current_rule, _get_slot_trait(i))
		carriages.append(car)

	# 2. The rainbow fills the empty platform when everyone rides.
	_tunnel_node = Props.build_rainbow_tunnel()
	_tunnel_node.position = TUNNEL_POS
	add_child(_tunnel_node)
	_tunnel_node.hide()

	# 3. Starting Drop-off Bench
	_bench_node = Props.build_station_bench()
	_bench_node.position = BENCH_POS
	add_child(_bench_node)

	# 4. Train Bell (illuminates once both passengers are seated; no walk-on world rule pads!)
	_bell_parts = Props.build_train_bell()
	var bell_root: Node3D = _bell_parts["root"]
	bell_root.position = BELL_POS
	add_child(bell_root)

func _get_slot_trait(slot_idx: int) -> String:
	var traits: Array = RULE_TRAITS[current_rule]
	if reversed_targets:
		return str(traits[1 - slot_idx])
	return str(traits[slot_idx])

func _clear_passengers() -> void:
	escorted_passenger = null
	for p in passengers.values():
		if is_instance_valid(p):
			p.queue_free()
	passengers.clear()

func _load_active_mode_fields() -> void:
	var entry: Dictionary = mode_states.get(current_rule, {})
	passengers_swapped = bool(entry.get("passengers_swapped", false))
	reversed_targets = bool(entry.get("reversed_targets", false))
	trip_index = int(entry.get("trip_index", 0))
	boarded_ids.clear()
	for bid in entry.get("boarded_ids", []):
		boarded_ids.append(str(bid))

func _snapshot_active_mode_fields() -> void:
	var escort_id := ""
	if is_instance_valid(escorted_passenger) and escorted_passenger.state == PassengerScript.State.FOLLOWING:
		escort_id = str(escorted_passenger.passenger_id)
	mode_states[current_rule] = {
		"reversed_targets": reversed_targets,
		"passengers_swapped": passengers_swapped,
		"trip_index": trip_index,
		"boarded_ids": boarded_ids.duplicate(),
		"escort_id": escort_id,
	}

func _setup_trip_entities(restore_saved: bool) -> void:
	_cancel_ride_effects()
	_clear_passengers()
	_in_door_slot = -1
	_in_bench = false
	_in_bell = false
	_drop_cooldown = 0.35
	train_root.position = Vector3(0.0, 0.08, TRAIN_Z)

	# Update carriages for the active rule & target ordering
	for i in range(carriages.size()):
		carriages[i].apply_rule_visual(current_rule, _get_slot_trait(i))

	# If Mira is already standing right at a door or bench when switching modes, guard against instant trigger
	if is_instance_valid(mira):
		for i in range(carriages.size()):
			if _dist_xz(mira.global_position, carriages[i].get_door_world_pos()) <= DOOR_ENTRY_RADIUS:
				_in_door_slot = i
				break
		if _dist_xz(mira.global_position, BENCH_POS) <= BENCH_ENTRY_RADIUS:
			_in_bench = true

	# Spawn two waiting passengers for this rule (same rabbit model family!)
	var traits: Array = RULE_TRAITS[current_rule]
	for idx in range(traits.size()):
		var t_val := str(traits[idx])
		var p: Node3D = PassengerScript.new()
		add_child(p)
		p.setup(current_rule, t_val, WAIT_SLOTS[1-idx if passengers_swapped else idx])
		passengers[t_val] = p

	# Restore any durably saved boarded passengers & safe escort for the active rule (zero joy emitted!)
	if restore_saved:
		for bid in boarded_ids:
			if passengers.has(bid):
				for car in carriages:
					if car.target_trait == bid and not car.occupied:
						car.seat_passenger(passengers[bid])
						break
		var saved_escort := str(mode_states.get(current_rule, {}).get("escort_id", ""))
		if not saved_escort.is_empty() and passengers.has(saved_escort) and not boarded_ids.has(saved_escort):
			var ep: Node3D = passengers[saved_escort]
			if ep.state == PassengerScript.State.WAITING:
				escorted_passenger = ep
				ep.start_following()
				if is_instance_valid(mira):
					ep.position = Vector3(
						clampf(mira.position.x, PLAY_MIN.x + 0.6, PLAY_MAX.x - 0.6),
						0.0,
						clampf(mira.position.z + 1.15, PLAY_MIN.y + 0.6, PLAY_MAX.y - 0.4)
					)
				_in_bench = true

	_refresh_bell_and_replay()

func is_all_boarded() -> bool:
	for car in carriages:
		if not car.occupied:
			return false
	return carriages.size() > 0

func _refresh_bell_and_replay() -> void:
	var ready := is_all_boarded()
	if _bell_parts.has("glow_ring"):
		_bell_parts["glow_ring"].visible = ready
	if _bell_parts.has("brass_mat"):
		(_bell_parts["brass_mat"] as StandardMaterial3D).emission_energy_multiplier = 0.85 if ready else 0.0
	if is_instance_valid(replay_btn):
		replay_btn.visible = ready or is_riding

func _persist_state() -> void:
	_snapshot_active_mode_fields()
	if save_store:
		save_store.save_state({
			"version": 1,
			"rule": current_rule,
			"reversed_targets": reversed_targets,
			"passengers_swapped": passengers_swapped,
			"trip_index": trip_index,
			"boarded_ids": boarded_ids.duplicate(),
			"welcomed": welcomed,
			"modes": mode_states.duplicate(true),
		})

# ---------------------------------------------------------------------------
# PUBLIC RULE & TRIP ACTIONS (connected to Astra's shared selector & tests)
# ---------------------------------------------------------------------------
func select_rule(new_rule: String, force_reversed: int = -1) -> void:
	if not RULE_TRAITS.has(new_rule):
		return
	# Selecting the already-active rule is a true no-op (preserves escort, seats, ride & reversal!)
	if new_rule == current_rule and force_reversed == -1:
		return
	if is_instance_valid(labrador):
		labrador.notify_player_action()
	AudioManager.clear_dialogue_queue()

	# Snapshot current mode's progress & escort before leaving it
	_snapshot_active_mode_fields()
	current_rule = new_rule
	if not mode_states.has(current_rule):
		mode_states[current_rule] = save_store.default_mode_entry()

	if force_reversed == 0 or force_reversed == 1:
		# Explicit deterministic reversal override (for matrix tests) starts a clean trip in this rule
		trip_index = int(mode_states[current_rule].get("trip_index", 0)) + 1
		passengers_swapped = false
		reversed_targets = (force_reversed == 1)
		boarded_ids.clear()
		mode_states[current_rule] = {
			"reversed_targets": reversed_targets,
			"passengers_swapped": passengers_swapped,
			"trip_index": trip_index,
			"boarded_ids": [],
			"escort_id": "",
		}
		_setup_trip_entities(false)
	else:
		# Intentional mode switch restores this mode's separate boarded seats, reversal & escort!
		_load_active_mode_fields()
		_setup_trip_entities(true)

	if is_instance_valid(labrador) and not is_all_boarded():
		labrador.offer_once(_get_rule_cue(current_rule))
	_persist_state()
	AudioManager.play_sfx("stone_chime", 0.65, 1.12)

func replay_trip() -> void:
	if is_instance_valid(labrador):
		labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	_clear_touch_holds()
	trip_index += 1
	# Change the matching route by swapping either the doors or the queue.
	if randi_range(0,1) == 0:
		reversed_targets = not reversed_targets
	else:
		passengers_swapped = not passengers_swapped
	$PlayFeedback.clear()
	labrador.restart_guidance(_get_rule_cue(current_rule))
	boarded_ids.clear()
	mode_states[current_rule] = {
		"reversed_targets": reversed_targets,
		"passengers_swapped": passengers_swapped,
		"trip_index": trip_index,
		"boarded_ids": [],
		"escort_id": "",
	}
	_setup_trip_entities(false)
	if is_instance_valid(mira):
		mira.global_position = MIRA_SPAWN
		mira.velocity = Vector3.ZERO
		if mira.boundary:
			mira.boundary.clear_contact()
	_persist_state()
	AudioManager.play_sfx("flower_bloom", 0.65, 1.15)

func _board_mira_onto_train() -> void:
	if not is_instance_valid(mira) or not is_instance_valid(_mira_ride_anchor):
		return
	_pre_ride_mira_pos = Vector3(
		clampf(mira.global_position.x, PLAY_MIN.x + 0.5, PLAY_MAX.x - 0.5),
		0.0,
		clampf(mira.global_position.z, PLAY_MIN.y + 0.4, PLAY_MAX.y - 0.4)
	)
	GameState.release_all_gameplay_inputs()
	_clear_touch_holds()
	mira.velocity = Vector3.ZERO
	mira.set_physics_process(false)
	if mira.shadow_blob:
		mira.shadow_blob.visible = false
	if mira.boundary:
		mira.boundary.clear_contact()
	if mira.get_parent() != _mira_ride_anchor:
		mira.reparent(_mira_ride_anchor, true)
	mira_on_train = true
	if GameState.reduced_motion:
		mira.position = Vector3.ZERO
		mira.rotation.y = 0.0
	if mira.animator:
		mira.animator.trigger_celebrate(5.5)

func _restore_mira_to_platform() -> void:
	if not is_instance_valid(mira) or not mira.is_inside_tree():
		mira_on_train = false
		return
	if mira.get_parent() != self:
		mira.reparent(self, true)
	mira.global_position = _pre_ride_mira_pos
	mira.rotation.y = PI
	mira.scale = Vector3.ONE
	mira.velocity = Vector3.ZERO
	mira.set_physics_process(true)
	if mira.shadow_blob:
		mira.shadow_blob.visible = true
	if mira.boundary:
		mira.boundary.clear_contact()
	mira_on_train = false

func _cheer_seated_passengers() -> void:
	for car in carriages:
		if is_instance_valid(car) and is_instance_valid(car.seated_passenger) and car.seated_passenger.has_method("play_ride_cheer"):
			car.seated_passenger.play_ride_cheer()

func trigger_rainbow_ride() -> bool:
	if not is_all_boarded() or is_riding:
		return false
	AudioManager.cancel_line("train.bell")
	is_riding = true
	_tunnel_node.show()
	_bell_swing_timer = 1.4
	AudioManager.play_sfx("reunion_fanfare", 0.72, 1.08)
	AudioManager.play_sfx("stone_chime", 0.58, 1.24)
	AudioManager.play_sfx("bird_chirp", 0.52, 0.82)
	if vfx:
		var bell_cols: Array[Color] = [Color(1.0, 0.90, 0.25), Color.WHITE, Color.CYAN]
		vfx.spawn_burst(BELL_POS + Vector3(0.3, 1.2, 0.0), bell_cols, 14, 3.0, 0.60, 0.08, 2.2)

	for car in carriages:
		car.set_illuminated(true)
		if not GameState.reduced_motion:
			car.set_mat_visible(false)

	# Board Mira's actual model onto the locomotive deck & cheer with both seated passengers!
	_board_mira_onto_train()
	_cheer_seated_passengers()

	if GameState.reduced_motion:
		# Reduced motion: stationary illuminated train with Mira aboard, cheering passengers & rainbow sparkle!
		AudioManager.play_sfx("transform_sparkle", 0.65, 1.08)
		if vfx:
			var rm_cols: Array[Color] = [Color.RED, Color.ORANGE, Color.YELLOW, Color.GREEN, Color.CYAN, Color.MAGENTA]
			vfx.spawn_burst(Vector3(0.0, 1.8, TRAIN_Z + 1.0), rm_cols, 24, 3.2, 0.85, 0.09, 2.6)
		joy.emit(Vector3(0.0, 1.8, TRAIN_Z + 0.5), true)
		_ride_tween = create_tween()
		_ride_tween.tween_interval(1.8)
		_ride_tween.tween_callback(_finish_rainbow_ride)
	else:
		# Normal motion: Mira hops aboard, train whistles and departs above the rainbow!
		_ride_tween = create_tween()
		_ride_tween.tween_property(mira, "position", Vector3.ZERO, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_ride_tween.parallel().tween_property(mira, "rotation:y", 0.0, 0.35)
		_ride_tween.tween_callback(func():
			AudioManager.play_sfx("takeoff_whoosh", 0.52, 1.15)
		)
		_ride_tween.tween_property(train_root, "position:x", 9.0, 1.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_ride_tween.tween_callback(func():
			# Rainbow Arch passage finale!
			AudioManager.play_sfx("transform_sparkle", 0.72, 1.10)
			AudioManager.play_sfx("flower_bloom", 0.62, 1.18)
			_cheer_seated_passengers()
			if vfx:
				var tun_cols: Array[Color] = [Color.RED, Color.ORANGE, Color.YELLOW, Color.GREEN, Color.CYAN, Color.VIOLET]
				vfx.spawn_burst(TUNNEL_POS, tun_cols, 28, 4.4, 0.90, 0.09, 3.0)
			joy.emit(TUNNEL_POS, true)
		)
		_ride_tween.tween_property(train_root, "position:x", 18.8, 1.15).set_trans(Tween.TRANS_LINEAR)
		_ride_tween.tween_callback(func():
			train_root.position.x = -19.5
		)
		_ride_tween.tween_property(train_root, "position:x", 0.0, 2.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_ride_tween.tween_callback(_finish_rainbow_ride)

	_refresh_bell_and_replay()
	return true

func _finish_rainbow_ride() -> void:
	if is_instance_valid(_tunnel_node):
		_tunnel_node.hide()
	is_riding = false
	ride_completed_count += 1
	_ride_tween = null
	train_root.position = Vector3(0.0, 0.08, TRAIN_Z)
	for car in carriages:
		car.set_illuminated(false)
		car.set_mat_visible(true)
	_restore_mira_to_platform()
	AudioManager.play_sfx("cheer", 0.56, 1.06)
	AudioManager.play_sfx("land_soft", 0.52, 1.12)
	_refresh_bell_and_replay()

func _cancel_ride_effects() -> void:
	if _ride_tween and _ride_tween.is_valid():
		_ride_tween.kill()
	_ride_tween = null
	var was_on_train := mira_on_train
	if is_instance_valid(_tunnel_node):
		_tunnel_node.hide()
	is_riding = false
	if is_instance_valid(train_root):
		train_root.position = Vector3(0.0, 0.08, TRAIN_Z)
	for car in carriages:
		if is_instance_valid(car):
			car.set_illuminated(false)
			car.set_mat_visible(true)
	if was_on_train:
		_restore_mira_to_platform()

func go_home() -> void:
	# Always reachable, even mid-escort, mid-boarding, or mid-ride!
	_cancel_ride_effects()
	_clear_touch_holds()
	if is_instance_valid(labrador):
		labrador.stop_speech()
	GameState.return_to_home(get_tree())

# ---------------------------------------------------------------------------
# GAMEPLAY LOOP (Escort, Bench Drop-Off, Door Evaluation, Mode Switch, Bell)
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if not is_instance_valid(mira):
		return
	if _drop_cooldown > 0.0:
		_drop_cooldown = maxf(0.0, _drop_cooldown - delta)

	if Vector2(mira.velocity.x, mira.velocity.z).length() > 0.35 and is_instance_valid(labrador):
		labrador.notify_player_action()

	# Update following passenger with supplied walk/idle clips
	for p in passengers.values():
		if is_instance_valid(p):
			p.update_follow(delta, mira.global_position, PLAY_MIN, PLAY_MAX)

	if is_riding:
		return

	_check_passenger_join()
	_check_bench_dropoff()
	_check_door_boarding()
	_check_train_bell()

func _check_passenger_join() -> void:
	# Never accidentally swap while Mira already has an escort!
	if escorted_passenger != null or _drop_cooldown > 0.0 or is_riding:
		return
	var best: Node3D = null
	var best_d := JOIN_RADIUS
	for p in passengers.values():
		if not is_instance_valid(p) or p.state != PassengerScript.State.WAITING:
			continue
		var d := _dist_xz(mira.global_position, p.global_position)
		if d < best_d:
			best_d = d
			best = p
	if best != null:
		escorted_passenger = best
		best.start_following()
		_in_bench = true # Prevent instant drop-off if picking up near the bench
		_persist_state()
		AudioManager.play_sfx("rabbit_hop", 0.60, 1.22)
		if vfx:
			var join_cols: Array[Color] = [Color(1.0, 0.92, 0.42), Color.WHITE]
			vfx.spawn_burst(best.global_position + Vector3(0, 0.45, 0), join_cols, 8, 2.0, 0.4, 0.06, 1.6)

func _check_bench_dropoff() -> void:
	var d := _dist_xz(mira.global_position, BENCH_POS)
	if _in_bench:
		if d > BENCH_EXIT_RADIUS:
			_in_bench = false
		return
	if escorted_passenger == null:
		return
	if d <= BENCH_ENTRY_RADIUS:
		_in_bench = true
		var returned := escorted_passenger
		escorted_passenger = null
		_drop_cooldown = 0.55
		returned.return_to_bench()
		_persist_state()
		AudioManager.play_sfx("land_soft", 0.55, 1.15)
		if vfx:
			vfx.spawn_ring(BENCH_POS + Vector3(0, 0.06, -0.55), Color(1.0, 0.90, 0.48), 0.35, 1.2, 0.42)

func _check_door_boarding() -> void:
	# Evaluate ONLY when approaching a door with an active escort!
	if _in_door_slot >= 0:
		var prev_car = carriages[_in_door_slot]
		if _dist_xz(mira.global_position, prev_car.get_door_world_pos()) > DOOR_EXIT_RADIUS:
			_in_door_slot = -1
		else:
			return

	if escorted_passenger == null or is_riding:
		return

	var best_idx := -1
	var best_d := DOOR_ENTRY_RADIUS
	for i in range(carriages.size()):
		var car = carriages[i]
		var d := _dist_xz(mira.global_position, car.get_door_world_pos())
		if d < best_d:
			best_d = d
			best_idx = i

	if best_idx < 0:
		return

	_in_door_slot = best_idx
	var target_car = carriages[best_idx]
	if target_car.occupied:
		return

	if escorted_passenger.trait_value != target_car.target_trait:
		# Soft gentle mismatch response: passenger stays with Mira, no buzzer, no answer hint!
		mismatch_count += 1
		target_car.play_soft_mismatch()
		AudioManager.play_sfx("impact_wood_light_000", 0.42, 0.95)
		if vfx:
			vfx.spawn_ring(target_car.get_door_world_pos() + Vector3(0, 0.06, 0), Color(1.0, 0.92, 0.68, 0.72), 0.25, 0.85, 0.38)
		return

	# Match! Reserve seat once, open door, seat waving passenger in the window!
	var boarding_p := escorted_passenger
	if not target_car.seat_passenger(boarding_p):
		return
	escorted_passenger = null
	if not boarded_ids.has(boarding_p.passenger_id):
		boarded_ids.append(boarding_p.passenger_id)
	_persist_state()

	# Joyful layered boarding reward (SFX + sparkles + celebrate + joy signal!)
	AudioManager.play_sfx("flower_bloom", 0.72, 1.12)
	AudioManager.play_sfx("transform_sparkle", 0.52, 1.18)
	AudioManager.play_sfx("stone_chime", 0.48, 1.25)
	if mira.animator:
		mira.animator.trigger_celebrate(1.05)
	var joy_pos: Vector3 = target_car.get_door_world_pos() + Vector3(0.0, 1.2, -0.4)
	if vfx:
		var board_cols: Array[Color] = [Color.GOLD, Color.WHITE, Color.CYAN, Color.PINK]
		vfx.spawn_burst(joy_pos, board_cols, 18, 3.6, 0.72, 0.08, 2.6)
	joy.emit(joy_pos, false)
	if is_all_boarded():
		AudioManager.cancel_line(_get_rule_cue(current_rule))
		labrador.offer_once("train.bell")
		AudioManager.play_sfx("cheer", 0.58, 1.04)
	_refresh_bell_and_replay()

func _check_train_bell() -> void:
	var d := _dist_xz(mira.global_position, BELL_POS)
	if _in_bell:
		if d > BELL_EXIT_RADIUS:
			_in_bell = false
		return
	if not is_all_boarded() or is_riding:
		return
	if d <= BELL_ENTRY_RADIUS:
		_in_bell = true
		trigger_rainbow_ride()

func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _get_rule_cue(rule: String) -> String:
	match rule:
		"color": return "train.color"
		"shape": return "train.shape"
		"size": return "train.size"
		_: return "train.color"

func _get_train_help_cue() -> String:
	if is_all_boarded():
		return "train.bell"
	return _get_rule_cue(current_rule)

func _on_labrador_help_requested(cue_id: String, has_audio: bool) -> void:
	last_help_cue_id = cue_id
	# On completion, always pulse the Train Bell to match the train.bell cue!
	if cue_id == "train.bell" or is_all_boarded():
		bell_pulse_count += 1
		_bell_swing_timer = 0.85
		if vfx:
			vfx.spawn_ring(BELL_POS + Vector3(0, 0.08, 0), Color(1.0, 0.88, 0.30), 0.35, 1.45, 0.6)
		return
	# If audio is missing mid-trip, gently pulse the active passenger (never the answer door!)
	if not has_audio and vfx:
		if is_instance_valid(escorted_passenger):
			vfx.spawn_ring(escorted_passenger.global_position + Vector3(0, 0.08, 0), Color(1.0, 0.88, 0.30), 0.35, 1.25, 0.6)
		else:
			for p in passengers.values():
				if is_instance_valid(p) and p.state == PassengerScript.State.WAITING:
					vfx.spawn_ring(p.global_position + Vector3(0, 0.08, 0), Color(1.0, 0.88, 0.30), 0.35, 1.25, 0.6)
					break

# ---------------------------------------------------------------------------
# WORD-FREE CHILD HUD (Home, Replay, Labrador, Parent Gear, Touch D-Pad)
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "TrainHUD"
	hud_layer.layer = 10
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_layer)

	# 1. Top-Left: Always-reachable Home button
	home_btn = Button.new()
	home_btn.name = "HomeButton"
	home_btn.icon = load("res://assets/ui/home_icon.svg") as Texture2D
	home_btn.expand_icon = true
	home_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_btn.focus_mode = Control.FOCUS_NONE
	home_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	home_btn.position = Vector2(18, 18)
	home_btn.size = Vector2(78, 78)
	var hsb := _make_btn_style(Color(0.11, 0.45, 0.42, 0.94), Color(1.0, 0.92, 0.54, 0.96), 24, 4)
	hsb.set_content_margin_all(14)
	var hsb_h := hsb.duplicate() as StyleBoxFlat
	hsb_h.bg_color = Color(0.14, 0.58, 0.54, 0.98)
	home_btn.add_theme_stylebox_override("normal", hsb)
	home_btn.add_theme_stylebox_override("hover", hsb_h)
	home_btn.add_theme_stylebox_override("pressed", hsb_h)
	home_btn.pressed.connect(go_home)
	hud_layer.add_child(home_btn)

	# 2. Top-Left beside Home: Pictorial Replay button (shown when trip is boarded/complete)
	replay_btn = Button.new()
	replay_btn.name = "ReplayButton"
	replay_btn.icon = load("res://assets/ui/replay_icon.svg") as Texture2D
	replay_btn.expand_icon = true
	replay_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	replay_btn.focus_mode = Control.FOCUS_NONE
	replay_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	replay_btn.position = Vector2(110, 18)
	replay_btn.size = Vector2(78, 78)
	var rsb := _make_btn_style(Color(0.92, 0.52, 0.16, 0.95), Color(1.0, 0.94, 0.62, 0.98), 24, 4)
	rsb.set_content_margin_all(14)
	var rsb_h := rsb.duplicate() as StyleBoxFlat
	rsb_h.bg_color = Color(1.0, 0.62, 0.20, 0.98)
	replay_btn.add_theme_stylebox_override("normal", rsb)
	replay_btn.add_theme_stylebox_override("hover", rsb_h)
	replay_btn.add_theme_stylebox_override("pressed", rsb_h)
	replay_btn.pressed.connect(replay_trip)
	replay_btn.visible = false
	hud_layer.add_child(replay_btn)

	# 3. Top-Right: Labrador 2D portrait help button + Adult Parent Gear
	labrador = LabradorGuide.new()
	labrador.anchor_left = 1.0
	labrador.anchor_right = 1.0
	labrador.anchor_top = 0.0
	labrador.anchor_bottom = 0.0
	labrador.offset_left = -196
	labrador.offset_right = -100
	labrador.offset_top = 18
	labrador.offset_bottom = 114
	labrador.help_provider = _get_train_help_cue
	labrador.help_requested.connect(_on_labrador_help_requested)
	hud_layer.add_child(labrador)

	var pbtn := Button.new()
	pbtn.name = "ParentGearButton"
	pbtn.icon = load("res://assets/ui/gear_icon.svg") as Texture2D
	pbtn.expand_icon = true
	pbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pbtn.focus_mode = Control.FOCUS_NONE
	pbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pbtn.anchor_left = 1.0
	pbtn.anchor_right = 1.0
	pbtn.offset_left = -78
	pbtn.offset_right = -20
	pbtn.offset_top = 34
	pbtn.offset_bottom = 92
	var psb := _make_btn_style(Color(0.28, 0.14, 0.48, 0.88), Color(1.0, 0.86, 0.30, 0.95), 29, 3)
	psb.set_content_margin_all(12)
	var psb_h := psb.duplicate() as StyleBoxFlat
	psb_h.bg_color = Color(0.42, 0.22, 0.66, 0.96)
	pbtn.add_theme_stylebox_override("normal", psb)
	pbtn.add_theme_stylebox_override("hover", psb_h)
	pbtn.add_theme_stylebox_override("pressed", psb_h)
	pbtn.pressed.connect(_toggle_parent_menu)
	hud_layer.add_child(pbtn)

	# 4. Bottom-Right: Touch & visual Arrow D-Pad
	var dpad := GridContainer.new()
	dpad.name = "RightArrowPad"
	dpad.columns = 3
	dpad.anchor_left = 1.0
	dpad.anchor_right = 1.0
	dpad.anchor_top = 1.0
	dpad.anchor_bottom = 1.0
	dpad.offset_left = -224
	dpad.offset_right = -20
	dpad.offset_top = -152
	dpad.offset_bottom = -18
	dpad.add_theme_constant_override("h_separation", 8)
	dpad.add_theme_constant_override("v_separation", 8)
	hud_layer.add_child(dpad)

	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(62, 62)
	sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dpad.add_child(sp1)
	_add_dir_key(dpad, "move_up", "res://assets/ui/arrow_up.svg")
	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(62, 62)
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dpad.add_child(sp2)
	_add_dir_key(dpad, "move_left", "res://assets/ui/arrow_left.svg")
	_add_dir_key(dpad, "move_down", "res://assets/ui/arrow_down.svg")
	_add_dir_key(dpad, "move_right", "res://assets/ui/arrow_right.svg")
	GameState.setup_mobile_pad(dpad, _clear_touch_holds)

	# 5. Optional Captions Bar (hidden unless enabled in Parent Menu)
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -290
	_caption_panel.offset_right = 290
	_caption_panel.offset_top = -78
	_caption_panel.offset_bottom = -18
	var csb := _make_btn_style(Color(0.14, 0.12, 0.26, 0.86), Color(1.0, 0.86, 0.34, 0.85), 18, 2)
	csb.set_content_margin_all(12)
	_caption_panel.add_theme_stylebox_override("panel", csb)
	_caption_panel.visible = false
	_caption_label = Label.new()
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_caption_label, 20)
	_caption_panel.add_child(_caption_label)
	hud_layer.add_child(_caption_panel)
	AudioManager.caption_changed.connect(_on_caption_changed)

	_build_parent_menu()

func _make_btn_style(bg: Color, border: Color, radius: int, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.06, 0.04, 0.14, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.set_content_margin_all(6)
	return sb

func _apply_font(ctrl: Control, sz: int) -> void:
	if _ui_font:
		ctrl.add_theme_font_override("font", _ui_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _add_dir_key(parent: Control, action: String, icon_path: String) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62, 62)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n_sb := _make_btn_style(Color(0.18, 0.16, 0.34, 0.80), Color(0.95, 0.92, 1.0, 0.88), 16, 3)
	var a_sb := _make_btn_style(Color(1.0, 0.82, 0.20, 0.98), Color(1.0, 1.0, 1.0, 1.0), 16, 4)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", n_sb)
	btn.add_theme_stylebox_override("pressed", a_sb)
	btn.add_theme_stylebox_override("focus", n_sb)
	_touch_holds[action] = {}
	btn.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenTouch:
			_set_dir_hold(action, ev.index, ev.pressed)
			btn.accept_event()
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_set_dir_hold(action, -1, ev.pressed)
			btn.accept_event()
	)
	btn.mouse_exited.connect(func():
		if _touch_holds[action].has(-1):
			_set_dir_hold(action, -1, false)
	)
	parent.add_child(btn)
	_key_visuals[action] = {"btn": btn, "normal": n_sb, "active": a_sb, "is_active": false}

func _set_dir_hold(action: String, pointer_id: int, pressed: bool) -> void:
	var holds: Dictionary = _touch_holds[action]
	var was_held := not holds.is_empty()
	if pressed:
		holds[pointer_id] = true
	else:
		holds.erase(pointer_id)
	var now_held := not holds.is_empty()
	if now_held and not was_held:
		Input.action_press(action)
	elif not now_held and was_held:
		Input.action_release(action)

func _clear_touch_holds() -> void:
	for action in _touch_holds.keys():
		_touch_holds[action].clear()
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)

func _process(delta: float) -> void:
	_time += delta
	# Gentle decorative motion (completely paused when reduced_motion is enabled!)
	if not GameState.reduced_motion:
		if _bell_parts.has("pivot"):
			var pivot: Node3D = _bell_parts["pivot"]
			if _bell_swing_timer > 0.0:
				_bell_swing_timer = maxf(0.0, _bell_swing_timer - delta)
				pivot.rotation.z = sin(_bell_swing_timer * 18.0) * 0.35
			else:
				pivot.rotation.z = 0.0
		if is_riding and is_instance_valid(locomotive_node):
			_steam_timer += delta
			if _steam_timer >= 0.16 and vfx:
				_steam_timer = 0.0
				var chimney := locomotive_node.global_position + Vector3(0.65, 2.35, 0.0)
				var steam_cols: Array[Color] = [Color(1.0, 1.0, 1.0, 0.88), Color(1.0, 0.88, 0.45, 0.85), Color(0.70, 0.94, 1.0, 0.85)]
				vfx.spawn_burst(chimney, steam_cols, 5, 1.8, 0.60, 0.08, 1.3)
	else:
		_bell_swing_timer = 0.0
		if _bell_parts.has("pivot"):
			_bell_parts["pivot"].rotation.z = 0.0

	for action in ["move_up", "move_down", "move_left", "move_right"]:
		var holds: Dictionary = _touch_holds.get(action, {})
		var active: bool = Input.is_action_pressed(action) or (not holds.is_empty())
		if _key_visuals.has(action):
			var entry: Dictionary = _key_visuals[action]
			if bool(entry["is_active"]) != active:
				entry["is_active"] = active
				var b: Button = entry["btn"]
				var sb: StyleBoxFlat = entry["active"] if active else entry["normal"]
				b.add_theme_stylebox_override("normal", sb)
				b.add_theme_stylebox_override("hover", sb)
				b.scale = Vector2(0.94, 0.94) if active else Vector2.ONE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if _parent_overlay and _parent_overlay.visible:
				_toggle_parent_menu()
			else:
				go_home()
		elif event.keycode == KEY_P:
			get_viewport().set_input_as_handled()
			_toggle_parent_menu()

func _on_caption_changed(text: String, speaker: String) -> void:
	if text.is_empty() or not GameState.captions_enabled:
		_caption_panel.visible = false
	else:
		_caption_panel.visible = true
		_caption_label.text = "%s: %s" % [speaker, text] if not speaker.is_empty() else text

func _build_parent_menu() -> void:
	_parent_overlay = ColorRect.new()
	_parent_overlay.name = "ParentOverlay"
	_parent_overlay.color = Color(0.05, 0.08, 0.14, 0.68)
	_parent_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parent_overlay.visible = false
	hud_layer.add_child(_parent_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -235
	panel.offset_bottom = 235
	var sb := _make_btn_style(Color(0.99, 0.96, 0.90), Color(0.92, 0.22, 0.26), 26, 5)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	_parent_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Cài đặt Bố Mẹ · Parent Controls"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 22)
	title.add_theme_color_override("font_color", Color(0.76, 0.14, 0.22))
	vbox.add_child(title)

	_add_slider_row(vbox, "Nhạc nền (Music)", GameState.music_volume, func(v): GameState.apply_settings({"music_volume": v}))
	_add_slider_row(vbox, "Giọng nói (Voice)", GameState.voice_volume, func(v): GameState.apply_settings({"voice_volume": v}))
	_add_slider_row(vbox, "Hiệu ứng (SFX)", GameState.sfx_volume, func(v): GameState.apply_settings({"sfx_volume": v}))
	_add_slider_row(vbox, "Thiên nhiên (Ambience)", GameState.ambience_volume, func(v): GameState.apply_settings({"ambience_volume": v}))

	var cb_rm := CheckBox.new()
	cb_rm.text = "Giảm chuyển động (Reduced Motion)"
	cb_rm.button_pressed = GameState.reduced_motion
	_apply_font(cb_rm, 15)
	cb_rm.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	cb_rm.toggled.connect(func(on): GameState.apply_settings({"reduced_motion": on}))
	vbox.add_child(cb_rm)

	var cb_cap := CheckBox.new()
	cb_cap.text = "Phụ đề tiếng Việt (Captions)"
	cb_cap.button_pressed = GameState.captions_enabled
	_apply_font(cb_cap, 15)
	cb_cap.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	cb_cap.toggled.connect(func(on):
		GameState.apply_settings({"captions_enabled": on})
		if not on:
			_caption_panel.visible = false
	)
	vbox.add_child(cb_cap)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	for btn_def in [
		{"t": "Tiếp tục", "c": Color(0.20, 0.68, 0.36), "cb": _toggle_parent_menu},
		{"t": "Chơi lại", "c": Color(0.24, 0.52, 0.88), "cb": func(): _toggle_parent_menu(); replay_trip()},
		{"t": "Về nhà", "c": Color(0.12, 0.56, 0.52), "cb": func(): _toggle_parent_menu(); go_home()},
	]:
		var b := Button.new()
		b.text = btn_def["t"]
		_apply_font(b, 16)
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = btn_def["c"]
		bsb.set_corner_radius_all(14)
		bsb.content_margin_left = 14
		bsb.content_margin_right = 14
		bsb.content_margin_top = 6
		bsb.content_margin_bottom = 6
		b.add_theme_stylebox_override("normal", bsb)
		b.pressed.connect(btn_def["cb"])
		row.add_child(b)

func _add_slider_row(parent: VBoxContainer, label_text: String, init_val: float, cb: Callable) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(205, 0)
	_apply_font(l, 15)
	l.add_theme_color_override("font_color", Color(0.22, 0.22, 0.26))
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = clampf(init_val, 0.0, 1.0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(cb)
	h.add_child(s)
	parent.add_child(h)

func _toggle_parent_menu() -> void:
	_parent_overlay.visible = not _parent_overlay.visible
	get_tree().paused = _parent_overlay.visible
