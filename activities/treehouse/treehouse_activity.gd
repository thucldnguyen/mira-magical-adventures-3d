extends Node3D

# Activity 6: Mira's Treehouse
# - Fixed elevated 3D camera, screen-aligned 4-direction walking (keyboard + touch D-pad).
# - 4 wooden treehouse parts (platform, ladder, window, roof) in any order.
# - Carry one scaled copy at a time with Mira's face always visible; put down at own supply spot.
# - Mismatch leaves piece with Mira; fit persists BEFORE snap + gentle golden hammer flourish.
# - Reusable decorations (planter, bunting, lantern) kept together at the house.
# - Lived-in finish: warm window glow + Golden Rabbit resident (supplied clips only).
# - Always-reachable Home (top-left + Esc) and quiet Labrador guide (top-right + H).

signal joy(world_pos: Vector3, finale: bool)

const TreehouseState := preload("res://activities/treehouse/treehouse_state.gd")
const TreehouseBuilder := preload("res://activities/treehouse/treehouse_builder.gd")

const PLAY_MIN := Vector2(-8.6, -5.2)
const PLAY_MAX := Vector2(8.6, 5.8)
const MIRA_SPAWN := Vector3(-1.25, 0.0, 2.25)

const PICKUP_ENTRY_RADIUS := 0.96
const PICKUP_EXIT_RADIUS := 1.38
const SOCKET_ENTRY_RADIUS := 0.96
const SOCKET_EXIT_RADIUS := 1.38
const PORCH_ENTRY_RADIUS := 1.02
const PORCH_EXIT_RADIUS := 1.44
const DOORSTEP_ENTRY_RADIUS := 0.92
const DOORSTEP_EXIT_RADIUS := 1.32

@export var save_path_override: String = ""

var state: RefCounted # TreehouseState
var builder: Node3D # TreehouseBuilder
var vfx: VFXManager
var mira: MiraController
var camera: Camera3D

var carried_kind: String = "" # "" | "part" | "decor"
var carried_id: String = ""
var _carried_node: Node3D = null

# Hysteresis flags: require leaving a spot before repeating pickup/putdown/offer!
var _inside_supply: Dictionary = {} # part_id -> bool
var _inside_decor_stand: Dictionary = {} # decor_id -> bool
var _inside_socket: Dictionary = {} # part_id -> bool
var _inside_porch: bool = false
var _inside_doorstep: bool = false

var _hammer_flourish_timer: float = 0.0
var _active_snap_count: int = 0

# Word-free, numeral-free child HUD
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

# Telemetry for automated tests
var mismatch_count: int = 0
var fit_count: int = 0
var delivery_count: int = 0
var putdown_count: int = 0
var doorstep_visit_count: int = 0
var last_help_cue: String = ""
var last_help_visual_mode: String = ""

func configure_save_path(path: String) -> void:
	save_path_override = path

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	GameState.active_activity = "treehouse"
	GameState.release_all_gameplay_inputs()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	AudioManager.apply_volumes()

	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font

	state = TreehouseState.new(save_path_override)
	state.load_state()

	_build_lighting_and_clearing()
	_build_treehouse()
	_build_mira()
	_build_camera()
	_build_hud()
	_sync_visuals()
	if not state.is_finished():
		labrador.offer_once(_get_treehouse_help_cue())

func _exit_tree() -> void:
	_clear_touch_holds()
	if is_instance_valid(builder):
		builder.cancel_all_effects()
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)

func _build_lighting_and_clearing() -> void:
	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.54, 0.82, 0.98)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.84, 0.89, 0.93)
	e.ambient_light_energy = 0.34
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.74
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.04
	e.adjustment_contrast = 0.98
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.38
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 38.0
	sun.rotation_degrees = Vector3(-46.0, -30.0, 0.0)
	add_child(sun)

	# Calm, matte woodland meadow ground (no specular glare or white right-side sand!)
	var ground := StaticBody3D.new()
	ground.name = "TreehouseGround"
	ground.collision_layer = 1
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(72.0, 64.0)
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
	box.size = Vector3(72.0, 1.0, 64.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(col)
	add_child(ground)

	# Open woodland perimeter pushed well outside walking bounds to maximize play space!
	_spawn_scenery("res://assets/quaternius/CommonTree_5.gltf", Vector3(-11.0, 0.0, -4.8), 1.65, 0.6)
	_spawn_scenery("res://assets/quaternius/CherryBlossom_5.gltf", Vector3(-2.6, 0.0, -8.8), 1.75, -0.5)
	_spawn_scenery("res://assets/quaternius/Pine_4.gltf", Vector3(11.2, 0.0, -5.8), 1.65, 0.3)
	_spawn_scenery("res://assets/quaternius/CommonTree_3.gltf", Vector3(11.4, 0.0, 2.2), 1.5, 1.2)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(-10.2, 0.0, -1.2), 1.35, 0.2)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(10.2, 0.0, -2.0), 1.35, 1.4)
	_spawn_scenery("res://assets/quaternius/Mushroom_RedCap.gltf", Vector3(-8.8, 0.0, -5.0), 1.4, 0.4)
	_spawn_scenery("res://assets/quaternius/Mushroom_RedCap.gltf", Vector3(0.2, 0.0, -6.2), 1.2, -0.3)
	for fp in [Vector3(-9.6, 0.0, 2.8), Vector3(-7.6, 0.0, -6.2), Vector3(9.8, 0.0, 2.8), Vector3(-0.8, 0.0, -6.4)]:
		_spawn_scenery("res://assets/quaternius/Flower_3_Group.gltf", fp, 1.35, fp.x)
	for stone in [Vector3(-10.4, 0.0, 5.0), Vector3(-4.4, 0.0, -7.8), Vector3(2.0, 0.0, -8.2), Vector3(10.4, 0.0, 5.2)]:
		var rock := _spawn_scenery("res://assets/quaternius/Rock_Big_1.gltf", stone, 0.34 if stone.z > 0 else 0.50, stone.x)
		_disable_shadows(rock)
	for hx in [-18.0, -6.0, 6.0, 18.0]:
		var hill := _spawn_scenery("res://assets/kaykit/decoration/nature/hills_A_trees.gltf", Vector3(hx, 0.0, -20.0), 4.2, hx * 0.1)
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

func _build_treehouse() -> void:
	builder = TreehouseBuilder.new()
	builder.name = "TreehouseBuilder"
	add_child(builder)
	builder.arrange_supplies(state.supply_slots)

func _build_mira() -> void:
	mira = MiraController.new()
	mira.name = "Mira"
	mira.allow_powers = false
	mira.walk_speed = 5.8
	mira.world_min = PLAY_MIN
	mira.world_max = PLAY_MAX
	mira.position = MIRA_SPAWN
	mira.rotation.y = 0.2
	add_child(mira)
	mira.setup_world_refs(vfx)
	if mira.animator:
		mira.animator.set_hammer_visible(false)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "TreehouseFixedCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_fit_camera()
	get_viewport().size_changed.connect(_fit_camera)
	camera.near = 0.3
	camera.far = 110.0
	add_child(camera)
	camera.global_position = Vector3(0.0, 12.2, 15.0)
	camera.look_at(Vector3(0.15, 1.40, -0.55), Vector3.UP)
	camera.current = true

func _fit_camera() -> void:
	var viewport := get_viewport().get_visible_rect().size
	if viewport.x <= 0.0:
		return
	camera.size = maxf(12.8, 22.6 * viewport.y / viewport.x)

func _sync_visuals() -> void:
	if is_instance_valid(builder):
		builder.sync_from_state(state.placed_parts, state.decorations, carried_id, carried_kind)
	if is_instance_valid(replay_btn):
		replay_btn.visible = state.is_complete()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(mira):
		return

	if _hammer_flourish_timer > 0.0:
		_hammer_flourish_timer = maxf(0.0, _hammer_flourish_timer - delta)
		if _hammer_flourish_timer <= 0.0 and mira.animator:
			mira.animator.set_hammer_state("idle")
			mira.animator.set_hammer_visible(false)

	if Vector2(mira.velocity.x, mira.velocity.z).length() > 0.35 and is_instance_valid(labrador):
		labrador.notify_player_action()

	_update_carried_visual(delta)
	_check_supply_spots()
	_check_decor_stands()
	_check_sockets()
	_check_porch_decor()
	_check_doorstep_visit()

func _update_carried_visual(delta: float) -> void:
	if not is_instance_valid(_carried_node):
		return
	var anchor: Node3D = mira.animator.get_carry_anchor() if mira.animator else mira
	var target_pos := anchor.global_position + Vector3(-0.22, -0.10, 0.0)
	var fwd := mira.global_basis.z
	if fwd.z < -0.25:
		# Keep carried piece visible beside Mira even when walking toward -Z (away from camera)!
		target_pos.x -= 0.24
		target_pos.y += 0.08
	_carried_node.global_position = _carried_node.global_position.lerp(target_pos, clampf(delta * 20.0, 0.0, 1.0))
	_carried_node.global_rotation = Vector3.ZERO

func _pick_up_item(kind: String, id: String, start_pos: Vector3) -> void:
	_clear_carried_visual()
	carried_kind = kind
	carried_id = id
	if kind == "part":
		_carried_node = builder.create_part_visual(id, true)
	else:
		_carried_node = builder.create_decor_visual(id, true)
	add_child(_carried_node)
	_carried_node.global_position = start_pos + Vector3(0.0, 0.4, 0.0)
	_sync_visuals()
	AudioManager.play_sfx("rabbit_hop", 0.58, 1.2)
	if vfx:
		vfx.spawn_burst(start_pos + Vector3(0.0, 0.35, 0.0), [Color(1.0, 0.92, 0.48), Color(1.0, 1.0, 0.92)], 8, 2.0, 0.40, 0.06, 1.8)

func _put_down_carried() -> void:
	if carried_id.is_empty():
		return
	var drop_pos := mira.global_position
	_clear_carried_visual()
	carried_kind = ""
	carried_id = ""
	putdown_count += 1
	_sync_visuals()
	AudioManager.play_sfx("land_soft", 0.55, 1.15)
	if vfx:
		vfx.spawn_ring(Vector3(drop_pos.x, 0.05, drop_pos.z), Color(1.0, 0.92, 0.56, 0.75), 0.25, 0.75, 0.35)

func _clear_carried_visual() -> void:
	if is_instance_valid(_carried_node):
		_carried_node.queue_free()
	_carried_node = null

func _check_supply_spots() -> void:
	for part_id in TreehouseBuilder.SUPPLY_POS.keys():
		var pos: Vector3 = builder.supply_positions[part_id]
		var d := _dist_xz(mira.global_position, pos)
		var was_inside := bool(_inside_supply.get(part_id, false))
		if was_inside:
			if d > PICKUP_EXIT_RADIUS:
				_inside_supply[part_id] = false
			continue
		if d > PICKUP_ENTRY_RADIUS:
			continue
		if state.is_part_placed(part_id):
			continue
		if carried_kind.is_empty():
			_inside_supply[part_id] = true
			_pick_up_item("part", part_id, pos)
			return
		elif carried_kind == "part" and carried_id == part_id:
			# Walking back to its own supply spot puts it down (only after leaving first!)
			_inside_supply[part_id] = true
			_put_down_carried()
			return

func _check_decor_stands() -> void:
	if not state.is_complete() or _active_snap_count > 0:
		return
	for decor_id in TreehouseBuilder.DECOR_STAND_POS.keys():
		var pos: Vector3 = TreehouseBuilder.DECOR_STAND_POS[decor_id]
		var d := _dist_xz(mira.global_position, pos)
		var was_inside := bool(_inside_decor_stand.get(decor_id, false))
		if was_inside:
			if d > PICKUP_EXIT_RADIUS:
				_inside_decor_stand[decor_id] = false
			continue
		if d > PICKUP_ENTRY_RADIUS:
			continue
		if state.decorations.has(decor_id):
			continue
		if carried_kind.is_empty():
			_inside_decor_stand[decor_id] = true
			_pick_up_item("decor", decor_id, pos)
			return
		elif carried_kind == "decor" and carried_id == decor_id:
			_inside_decor_stand[decor_id] = true
			_put_down_carried()
			return

func _check_sockets() -> void:
	for socket_id in TreehouseBuilder.APPROACH_POS.keys():
		var pos: Vector3 = TreehouseBuilder.APPROACH_POS[socket_id]
		var d := _dist_xz(mira.global_position, pos)
		var was_inside := bool(_inside_socket.get(socket_id, false))
		if was_inside:
			if d > SOCKET_EXIT_RADIUS:
				_inside_socket[socket_id] = false
			continue
		if d > SOCKET_ENTRY_RADIUS:
			continue
		if carried_kind != "part" or carried_id.is_empty():
			continue
		if state.is_part_placed(socket_id):
			continue
		_inside_socket[socket_id] = true
		if carried_id != socket_id:
			# Gentle nonverbal mismatch: piece stays with Mira!
			mismatch_count += 1
			builder.trigger_socket_mismatch_wiggle(socket_id)
			AudioManager.play_sfx("impact_wood_light_000", 0.48, 0.92)
			if vfx:
				vfx.spawn_ring(Vector3(pos.x, 0.06, pos.z), Color(1.0, 0.88, 0.52, 0.72), 0.28, 0.78, 0.36)
			return
		_commit_part_fit(socket_id)
		return

func _commit_part_fit(part_id: String) -> void:
	var start_pos := _carried_node.global_position if is_instance_valid(_carried_node) else (mira.global_position + Vector3(0.0, 0.8, 0.0))
	# 1. Retire pickup and persist placement BEFORE the snap/hammer effect begins!
	if not state.try_place_part(carried_id, part_id, true):
		return
	_clear_carried_visual()
	carried_kind = ""
	carried_id = ""
	fit_count += 1
	AudioManager.cancel_line("treehouse.fit")
	if state.is_complete() and not state.is_finished():
		AudioManager.cancel_line("treehouse.placed")
		labrador.offer_once("treehouse.decorate")
	else:
		labrador.offer_once("treehouse.placed")

	# 2. Gentle golden hammer flourish (no lightning, no camera shake!)
	if mira.animator:
		mira.animator.set_hammer_visible(true)
		mira.animator.set_hammer_state("swing")
		_hammer_flourish_timer = 0.24 if GameState.reduced_motion else 0.56

	var socket_pos: Vector3 = builder.get_socket_world_pos(part_id)
	_play_fit_construction_fx(part_id, socket_pos)

	# 3. Snap from carried scale to installed pose (immediate in reduced motion!)
	_active_snap_count += 1
	var just_completed: bool = state.is_finished()
	var finale_pos := TreehouseBuilder.TREEHOUSE_POS + Vector3(0.0, 3.6, 0.5)
	joy.emit(finale_pos if just_completed else socket_pos, just_completed)

	builder.start_part_snap(part_id, start_pos, GameState.reduced_motion, func():
		_active_snap_count = maxi(0, _active_snap_count - 1)
		_sync_visuals()
		if just_completed:
			_play_completion_finale(finale_pos)
	)
	if GameState.reduced_motion:
		_sync_visuals()

func _play_fit_construction_fx(part_id: String, socket_pos: Vector3) -> void:
	# Distinct layered existing SFX per part + hammer golden glint + socket VFX!
	match part_id:
		"platform":
			AudioManager.play_sfx("impact_wood_medium_000", 0.68, 0.92)
			AudioManager.play_sfx("impact_wood_light_001", 0.52, 1.25)
			AudioManager.play_sfx("stone_chime", 0.42, 1.15)
		"ladder":
			AudioManager.play_sfx("impact_wood_light_000", 0.62, 1.05)
			AudioManager.play_sfx("impact_wood_medium_000", 0.55, 1.22)
			AudioManager.play_sfx("rabbit_hop", 0.46, 1.15)
		"window":
			AudioManager.play_sfx("impact_wood_light_001", 0.62, 1.10)
			AudioManager.play_sfx("transform_sparkle", 0.48, 1.18)
			AudioManager.play_sfx("mushroom_chime", 0.44, 1.12)
		"roof":
			AudioManager.play_sfx("impact_wood_medium_000", 0.70, 0.88)
			AudioManager.play_sfx("flower_bloom", 0.52, 1.08)
			AudioManager.play_sfx("transform_sparkle", 0.48, 1.05)
		_:
			AudioManager.play_sfx("impact_wood_medium_000", 0.65, 1.10)

	if vfx:
		var burst_cnt := 8 if GameState.reduced_motion else 20
		vfx.spawn_burst(socket_pos, [Color(1.0, 0.90, 0.36), Color(1.0, 0.98, 0.84), Color(1.0, 0.76, 0.32)], burst_cnt, 3.4, 0.72, 0.08, 2.5)
		vfx.spawn_ring(Vector3(socket_pos.x, maxf(0.12, socket_pos.y), socket_pos.z), Color(1.0, 0.90, 0.42, 0.85), 0.35, 1.45, 0.52)
		if mira.animator and is_instance_valid(mira.animator.hammer_emit_point):
			vfx.spawn_burst(mira.animator.hammer_emit_point.global_position, [Color(1.0, 0.94, 0.44), Color.WHITE], 6 if GameState.reduced_motion else 12, 2.0, 0.45, 0.06, 1.8)

func _play_completion_finale(finale_pos: Vector3) -> void:
	AudioManager.play_sfx("reunion_fanfare", 0.58, 1.02)
	AudioManager.play_sfx("cheer", 0.54, 1.04)
	AudioManager.play_sfx("bird_chirp", 0.46, 1.16)
	if is_instance_valid(mira) and mira.animator:
		mira.animator.trigger_celebrate(1.5)
	if vfx:
		var cnt := 10 if GameState.reduced_motion else 24
		vfx.spawn_burst(finale_pos, [Color.GOLD, Color.WHITE, Color(1.0, 0.72, 0.82), Color(0.55, 0.90, 1.0)], cnt, 4.2, 0.95, 0.09, 3.0)
		vfx.spawn_ring(Vector3(TreehouseBuilder.TREEHOUSE_POS.x, 0.10, TreehouseBuilder.TREEHOUSE_POS.z + 0.6), Color(1.0, 0.88, 0.38, 0.88), 0.6, 3.4, 0.85)
		vfx.spawn_burst(TreehouseBuilder.RESIDENT_POS + Vector3(0.0, 0.9, 0.0), [Color.GOLD, Color(1.0, 0.82, 0.90), Color.WHITE], 8 if GameState.reduced_motion else 14, 2.8, 0.72, 0.07, 2.2)

func _check_porch_decor() -> void:
	var d := _dist_xz(mira.global_position, TreehouseBuilder.PORCH_DECOR_POS)
	if _inside_porch:
		if d > PORCH_EXIT_RADIUS:
			_inside_porch = false
		return
	if d > PORCH_ENTRY_RADIUS:
		return
	if carried_kind != "decor" or carried_id.is_empty():
		return
	_inside_porch = true
	var chosen := carried_id
	if not state.set_decoration(chosen, true):
		return
	_clear_carried_visual()
	carried_kind = ""
	carried_id = ""
	delivery_count += 1
	AudioManager.cancel_line("treehouse.decorate")
	_sync_visuals()
	var decor_pos := TreehouseBuilder.PORCH_DECOR_POS + Vector3(0.0, 0.7, 0.0)
	match chosen:
		"planter":
			AudioManager.play_sfx("flower_bloom", 0.64, 1.12)
			AudioManager.play_sfx("bird_chirp", 0.44, 1.18)
		"bunting":
			AudioManager.play_sfx("transform_sparkle", 0.54, 1.15)
			AudioManager.play_sfx("cheer", 0.36, 1.12)
		"lantern":
			AudioManager.play_sfx("stone_chime", 0.56, 1.18)
			AudioManager.play_sfx("mushroom_chime", 0.46, 1.08)
		_:
			AudioManager.play_sfx("flower_bloom", 0.62, 1.12)
	if state.is_finished():
		# Require a fresh approach before the welcome mat can start a guest visit.
		_inside_doorstep = true
		builder.play_party_clips(true)
		var center := TreehouseBuilder.TREEHOUSE_POS + Vector3(0, 3.4, 0.4)
		_play_completion_finale(center)
		joy.emit(center, true)
	else:
		joy.emit(decor_pos, false)
		builder.trigger_help_pulse("decor")

func _check_doorstep_visit() -> void:
	if not state.is_finished():
		_inside_doorstep = false
		return
	var d := _dist_xz(mira.global_position, TreehouseBuilder.DOORSTEP_VISIT_POS)
	if _inside_doorstep:
		if d > DOORSTEP_EXIT_RADIUS:
			_inside_doorstep = false
		return
	if d > DOORSTEP_ENTRY_RADIUS:
		return
	if not carried_id.is_empty():
		return
	_inside_doorstep = true
	doorstep_visit_count += 1
	builder.trigger_doorstep_visit()
	AudioManager.play_sfx("rabbit_hop", 0.56, 1.14)
	AudioManager.play_sfx("stone_chime", 0.48, 1.22)
	AudioManager.play_sfx("bird_chirp", 0.42, 1.12)
	if mira.animator:
		mira.animator.trigger_celebrate(0.95)
	var guest_pos := TreehouseBuilder.RESIDENT_POS + Vector3(0.0, 1.0, 0.0)
	var window_pos: Vector3 = builder.get_socket_world_pos("window") + Vector3(0.0, 0.8, 0.25)
	if vfx:
		var cnt := 6 if GameState.reduced_motion else 14
		vfx.spawn_burst(guest_pos, [Color.GOLD, Color(1.0, 0.82, 0.90), Color(0.62, 0.92, 1.0)], cnt, 2.6, 0.65, 0.07, 2.0)
		vfx.spawn_burst(window_pos, [Color(1.0, 0.94, 0.56), Color.WHITE], 5 if GameState.reduced_motion else 10, 2.0, 0.55, 0.06, 1.6)
		vfx.spawn_ring(Vector3(TreehouseBuilder.DOORSTEP_VISIT_POS.x, 0.07, TreehouseBuilder.DOORSTEP_VISIT_POS.z), Color(1.0, 0.86, 0.40, 0.82), 0.30, 1.20, 0.46)
	joy.emit(guest_pos, false)

func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func replay_treehouse() -> void:
	if _parent_overlay.visible:
		_toggle_parent_menu()
	_active_snap_count = 0
	_hammer_flourish_timer = 0.0
	if mira.animator:
		mira.animator.set_hammer_state("idle")
		mira.animator.set_hammer_visible(false)
	delivery_count = 0
	fit_count = 0
	doorstep_visit_count = 0
	putdown_count = 0
	mismatch_count = 0
	get_node("PlayFeedback").clear()
	GameState.release_all_gameplay_inputs()
	_clear_touch_holds()
	_clear_carried_visual()
	carried_kind = ""
	carried_id = ""
	_inside_supply.clear()
	_inside_decor_stand.clear()
	_inside_socket.clear()
	_inside_porch = false
	_inside_doorstep = false
	if is_instance_valid(builder):
		builder.cancel_all_effects()
	if is_instance_valid(labrador):
		labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	var layout := GameState.fresh_slots(state.supply_slots, 4)
	state.reset_in_memory()
	state.supply_slots = layout
	builder.arrange_supplies(layout)
	state.save()
	labrador.restart_guidance("treehouse.fit")
	if is_instance_valid(mira):
		mira.global_position = MIRA_SPAWN
		mira.velocity = Vector3.ZERO
	_sync_visuals()
	AudioManager.play_sfx("flower_bloom", 0.62, 1.15)

func go_home() -> void:
	_clear_touch_holds()
	_hammer_flourish_timer = 0.0
	if is_instance_valid(mira) and mira.animator:
		mira.animator.set_hammer_state("idle")
		mira.animator.set_hammer_visible(false)
	if is_instance_valid(builder):
		builder.cancel_all_effects()
	if is_instance_valid(labrador):
		labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	GameState.return_to_home(get_tree())

func _get_treehouse_help_cue() -> String:
	if state.is_finished():
		return "home.exit"
	if state.is_complete():
		return "treehouse.decorate"
	return "treehouse.fit"

func _on_labrador_help_requested(cue_id: String, _has_audio: bool) -> void:
	last_help_cue = cue_id
	# Demonstrate gently in-scene without ever revealing the answer socket!
	if cue_id == "treehouse.fit":
		if carried_kind == "part":
			last_help_visual_mode = "sockets"
			builder.trigger_help_pulse("sockets")
		else:
			last_help_visual_mode = "supply"
			builder.trigger_help_pulse("supply")
	elif cue_id == "treehouse.decorate":
		if carried_kind == "decor":
			last_help_visual_mode = "porch_decor"
			builder.trigger_help_pulse("porch_decor")
		else:
			last_help_visual_mode = "decor"
			builder.trigger_help_pulse("decor")

# ---------------------------------------------------------------------------
# WORD-FREE CHILD HUD (Home, Labrador, Parent Gear, Touch Arrow D-Pad)
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "TreehouseHUD"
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

	# 1b. Build again from any completed structure, including older one-decoration saves.
	replay_btn = Button.new()
	replay_btn.name = "TreehouseReplayButton"
	replay_btn.icon = load("res://assets/ui/replay_icon.svg") as Texture2D
	replay_btn.expand_icon = true
	replay_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	replay_btn.focus_mode = Control.FOCUS_NONE
	replay_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	replay_btn.position = Vector2(110, 18)
	replay_btn.size = Vector2(78, 78)
	var rsb := _make_btn_style(Color(0.90, 0.52, 0.16, 0.95), Color(1.0, 0.94, 0.62, 0.98), 24, 4)
	rsb.set_content_margin_all(14)
	var rsb_h := rsb.duplicate() as StyleBoxFlat
	rsb_h.bg_color = Color(1.0, 0.62, 0.22, 0.98)
	replay_btn.add_theme_stylebox_override("normal", rsb)
	replay_btn.add_theme_stylebox_override("hover", rsb_h)
	replay_btn.add_theme_stylebox_override("pressed", rsb_h)
	replay_btn.pressed.connect(replay_treehouse)
	replay_btn.visible = false
	hud_layer.add_child(replay_btn)

	# 2. Top-Right: Quiet Labrador 2D portrait help button + Parent Gear
	labrador = LabradorGuide.new()
	labrador.anchor_left = 1.0
	labrador.anchor_right = 1.0
	labrador.anchor_top = 0.0
	labrador.anchor_bottom = 0.0
	labrador.offset_left = -196
	labrador.offset_right = -100
	labrador.offset_top = 18
	labrador.offset_bottom = 114
	labrador.help_provider = _get_treehouse_help_cue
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

	# 3. Bottom-Right: Touch & visual Arrow D-Pad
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

	# 4. Optional Captions Bar (hidden unless enabled in Parent Menu)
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
	btn.name = "DirBtn_" + action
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

func _process(_delta: float) -> void:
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
	panel.offset_top = -225
	panel.offset_bottom = 225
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

	# Parents can start over even before all four parts have been fitted.
	var restart := Button.new()
	restart.name = "RestartTreehouse"
	restart.text = "Xây lại từ đầu"
	restart.icon = replay_btn.icon
	restart.expand_icon = true
	restart.custom_minimum_size.y = 52
	restart.focus_mode = Control.FOCUS_NONE
	_apply_font(restart, 18)
	restart.add_theme_stylebox_override("normal", _make_btn_style(Color("ad5315"), Color("ffd684"), 14, 2))
	restart.pressed.connect(replay_treehouse)
	vbox.add_child(restart)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)

	for btn_def in [
		{"t": "Tiếp tục", "c": Color(0.20, 0.68, 0.36), "cb": _toggle_parent_menu},
		{"t": "Về Trang chủ", "c": Color(0.16, 0.48, 0.68), "cb": go_home},
	]:
		var b := Button.new()
		b.text = btn_def["t"]
		b.custom_minimum_size = Vector2(160, 44)
		_apply_font(b, 16)
		b.add_theme_color_override("font_color", Color.WHITE)
		var bsb := _make_btn_style(btn_def["c"], Color(1.0, 0.94, 0.72), 14, 2)
		b.add_theme_stylebox_override("normal", bsb)
		b.add_theme_stylebox_override("hover", bsb)
		b.add_theme_stylebox_override("pressed", bsb)
		b.pressed.connect(btn_def["cb"])
		row.add_child(b)

func _add_slider_row(parent: Control, label_text: String, initial: float, on_change: Callable) -> void:
	var h := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(210, 0)
	_apply_font(lbl, 15)
	lbl.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	h.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = initial
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(on_change)
	h.add_child(sl)
	parent.add_child(h)

func _toggle_parent_menu() -> void:
	_parent_overlay.visible = not _parent_overlay.visible
	get_tree().paused = _parent_overlay.visible
	if _parent_overlay.visible:
		_clear_touch_holds()
