extends Node3D

# Game 3 · Mira's Little Garden (near Sunflower Hill).
# Open 3D farm clearing with 3 staggered soil beds above, carrot/corn seed crates
# flanking a clear lower-center spawn lane, watering can lower-right away from touch
# arrows, abundant harvest basket, 3-droplet watering progress, and joy signal.

signal joy(world_pos: Vector3, finale: bool)

const GardenSave := preload("res://activities/garden/garden_save.gd")
const GardenBed := preload("res://activities/garden/garden_bed.gd")
const GardenProps := preload("res://activities/garden/garden_props.gd")

const PLAY_MIN := Vector2(-8.8, -6.0)
const PLAY_MAX := Vector2(8.8, 6.4)

const MIRA_SPAWN := Vector3(0.0, 0.0, 3.65)
const SEED_STAND_POS := Vector3(0.0, 0.0, 3.65)
const CARROT_SEED_POS := Vector3(-2.65, 0.0, 3.65)
const CORN_SEED_POS := Vector3(2.65, 0.0, 3.65)
const CAN_STAND_POS := Vector3(6.25, 0.0, 2.35)
const BASKET_POS := Vector3(6.85, 0.0, -0.75)

const BED_LAYOUT := [
	{"id": "bed_left",   "pos": Vector3(-3.35, 0.0, -2.25)},
	{"id": "bed_center", "pos": Vector3( 0.00, 0.0, -3.05)},
	{"id": "bed_right",  "pos": Vector3( 3.35, 0.0, -2.25)},
]

const SEED_ENTRY_RADIUS := 1.02
const SEED_EXIT_RADIUS := 1.42
const STATION_ENTRY_RADIUS := 1.12
const STATION_EXIT_RADIUS := 1.65

var save_path_override: String = "" # Injected by automated tests; empty uses user://mira_garden_v1.json
var _save := GardenSave.new()
var _state: Dictionary = GardenSave.make_default_state()

var vfx: VFXManager
var mira: MiraController
var camera: Camera3D
var beds: Dictionary = {} # bed_id -> GardenBed
var watering_can: GardenProps.WateringCanProp
var harvest_basket: GardenProps.HarvestBasketProp

# Carried item: "" | "seed_carrot" | "seed_corn" | "watering_can"
var carried_item: String = ""
var _held_seed_node: Node3D
var _held_seed_crop: String = ""

# Station approach hysteresis (must leave before repeating or parking)
var _in_carrot_station: bool = false
var _in_corn_station: bool = false
var _in_can_station: bool = false

# Living world scenery
var _windmill_blades: Node3D
var _butterflies: Array[Dictionary] = []
var _carrot_stand_node: Node3D
var _corn_stand_node: Node3D
var _time: float = 0.0
var _stand_pulse_timer: float = 0.0
var _can_pulse_timer: float = 0.0

# Grand 10-produce celebration (rainbow arch + rising balloons + fireworks!)
var _celebration_root: Node3D
var _celebration_t: float = 0.0
var _celebration_active: bool = false
var _celebration_balloons: Array[Dictionary] = []
var _celebration_firework_times: Array[float] = []
var _celebration_count: int = 0

# HUD (100% word-free & numeral-free in child mode; no destructive replay in child HUD!)
var hud_layer: CanvasLayer
var home_btn: Button
var labrador: LabradorGuide
var _parent_overlay: Control
var _reset_confirm_box: VBoxContainer
var _parent_reset_btn: Button
var _parent_confirm_reset_btn: Button
var _parent_cancel_reset_btn: Button
var _caption_panel: PanelContainer
var _caption_label: Label
var _ui_font: Font
var _key_visuals: Dictionary = {}
var _touch_holds: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	GameState.active_activity = "garden"
	GameState.release_all_gameplay_inputs()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	AudioManager.apply_volumes()

	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font

	_save.save_path_override = save_path_override
	_state = _save.load_state()

	_build_lighting_and_sunflower_hill()
	_build_mira()
	_build_camera()
	_build_garden_stations_and_beds()
	_build_hud()
	_restore_from_state()
	labrador.offer_once(_get_garden_help_cue())

func _exit_tree() -> void:
	_clear_touch_holds()
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)
	if get_viewport() and get_viewport().size_changed.is_connected(_fit_camera):
		get_viewport().size_changed.disconnect(_fit_camera)

func _build_lighting_and_sunflower_hill() -> void:
	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.54, 0.82, 0.99)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.90, 0.92)
	e.ambient_light_energy = 0.40
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.82
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.06
	e.adjustment_contrast = 1.00
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.80
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.38
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 38.0
	sun.rotation_degrees = Vector3(-46.0, -26.0, 0.0)
	add_child(sun)

	# Calm, matte Sunflower Hill meadow ground (zero Web specular/sand glare)
	var ground := StaticBody3D.new()
	ground.name = "GardenGround"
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

	# Sunflower Hill landmarks in the open background (NEVER caging Mira with a fence!)
	_spawn_scenery("res://assets/kaykit/buildings/blue/building_windmill_blue.gltf", Vector3(-4.4, 0.0, -7.8), 3.9, 0.25)
	var wb := load("res://assets/models/windmill_blades.glb") as PackedScene
	if wb:
		_windmill_blades = wb.instantiate() as Node3D
		_windmill_blades.name = "WindmillBlades"
		_windmill_blades.position = Vector3(-3.95, 4.25, -6.25)
		_windmill_blades.rotation.y = 0.25
		_windmill_blades.scale = Vector3.ONE * 0.94
		add_child(_windmill_blades)
	_spawn_scenery("res://assets/kaykit/buildings/neutral/building_grain.gltf", Vector3(-9.6, 0.0, -7.6), 2.8, 0.35)

	# Sunflowers dotting the sunny hillside edges
	for sp in [
		Vector3(-2.4, 0.0, -6.8), Vector3(-0.4, 0.0, -7.5), Vector3(1.8, 0.0, -7.2),
		Vector3(4.2, 0.0, -6.8), Vector3(6.6, 0.0, -6.4), Vector3(-9.4, 0.0, -4.6),
		Vector3(9.4, 0.0, -3.4), Vector3(-9.6, 0.0, 1.2), Vector3(9.5, 0.0, 1.6),
	]:
		_spawn_scenery("res://assets/models/sunflower.glb", sp, 1.05, sp.x * 0.25)

	# Open perimeter trees, bushes, scattered rocks & distant hills (zero barrier around play!)
	_spawn_scenery("res://assets/quaternius/CommonTree_3.gltf", Vector3(9.8, 0.0, -6.6), 1.7, -0.3)
	_spawn_scenery("res://assets/quaternius/CherryBlossom_5.gltf", Vector3(-11.8, 0.0, -1.4), 1.55, 0.6)
	_spawn_scenery("res://assets/quaternius/CommonTree_5.gltf", Vector3(10.6, 0.0, -0.8), 1.5, 1.2)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(-9.0, 0.0, -5.8), 1.35, 0.4)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(8.6, 0.0, -5.4), 1.35, 1.9)
	for rp in [Vector3(-9.4, 0.0, 4.4), Vector3(8.8, 0.0, 4.8), Vector3(3.2, 0.0, -8.8), Vector3(-4.2, 0.0, -8.6)]:
		var rock := _spawn_scenery("res://assets/quaternius/Rock_Big_1.gltf", rp, 0.34 if rp.z > 0 else 0.48, rp.x)
		_disable_shadows(rock)
	for fp in [Vector3(-8.2, 0.0, 2.8), Vector3(8.2, 0.0, 0.2), Vector3(-1.8, 0.0, -6.0), Vector3(5.6, 0.0, -5.6)]:
		_spawn_scenery("res://assets/quaternius/Flower_3_Group.gltf", fp, 1.35, fp.x)
	for hx in [-18.0, -6.0, 6.0, 18.0]:
		var hill := _spawn_scenery("res://assets/kaykit/decoration/nature/hills_A_trees.gltf", Vector3(hx, 0.0, -20.5), 4.2, hx * 0.1)
		_disable_shadows(hill)

	# Drifting colorful meadow butterflies establishing a living place
	_spawn_butterfly(Vector3(-2.8, 1.45, -3.2), Color(1.0, 0.84, 0.22), 0.0)
	_spawn_butterfly(Vector3(3.4, 1.60, -2.6), Color(0.98, 0.56, 0.82), 2.1)

func _spawn_butterfly(center: Vector3, col: Color, phase: float) -> void:
	var root := Node3D.new()
	root.position = center
	add_child(root)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.35
	var wmesh := BoxMesh.new()
	wmesh.size = Vector3(0.22, 0.02, 0.16)
	var wl := MeshInstance3D.new()
	wl.mesh = wmesh
	wl.material_override = mat
	wl.position = Vector3(-0.11, 0, 0)
	wl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wl)
	var wr := MeshInstance3D.new()
	wr.mesh = wmesh
	wr.material_override = mat
	wr.position = Vector3(0.11, 0, 0)
	wr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wr)
	_butterflies.append({"node": root, "wl": wl, "wr": wr, "center": center, "home": center, "visit_t": 0.0, "phase": phase})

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
	mira.allow_powers = false # Set BEFORE adding Mira per parallel contract!
	mira.walk_speed = 5.8
	mira.world_min = PLAY_MIN
	mira.world_max = PLAY_MAX
	mira.position = MIRA_SPAWN
	mira.rotation.y = PI
	add_child(mira)
	mira.setup_world_refs(vfx)
	if mira.animator:
		mira.animator.set_hammer_visible(false)

func _build_camera() -> void:
	# Same fixed orthogonal elevated camera fitting as Picnic — shows every option with no solving arrows!
	camera = Camera3D.new()
	camera.name = "GardenFixedCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_fit_camera()
	get_viewport().size_changed.connect(_fit_camera)
	camera.near = 0.3
	camera.far = 110.0
	add_child(camera)
	camera.global_position = Vector3(0.0, 12.2, 14.8)
	camera.look_at(Vector3(0.0, 0.65, 0.55), Vector3.UP)
	camera.current = true

func _fit_camera() -> void:
	if not is_instance_valid(camera):
		return
	var viewport := get_viewport().get_visible_rect().size
	if viewport.x <= 1.0 or viewport.y <= 1.0:
		camera.size = 13.0
		return
	camera.size = maxf(13.0, 22.8 * viewport.y / viewport.x)

const STATIONS := [CARROT_SEED_POS, CORN_SEED_POS, CAN_STAND_POS]
var _station_groups: Array[Node3D] = []

func _station(index: int) -> Vector3:
	return STATIONS[_state["stations"][index]]

func _arrange_stations() -> void:
	_state["stations"] = GameState.slots(_state.get("stations"), 3)
	for i in 3:
		_station_groups[i].position = _station(i) - STATIONS[i]
	watering_can.stand_pos = _station(2) + Vector3.UP * 0.06
	watering_can.park_on_stand(true)

func _build_garden_stations_and_beds() -> void:
	for i in 3:
		var group := Node3D.new()
		add_child(group)
		_station_groups.append(group)
	# 0. Dedicated earthy mulch garden patch under the 3 soil beds & individual soft pads under Carrot/Corn crates
	_spawn_ground_patch(Vector3(0.0, 0.014, -2.55), Vector2(9.4, 3.65), Color(0.32, 0.25, 0.16))
	_spawn_ground_patch(CARROT_SEED_POS + Vector3(0.0, 0.014, 0.0), Vector2(2.05, 1.95), Color(0.38, 0.31, 0.21), _station_groups[0])
	_spawn_ground_patch(CORN_SEED_POS + Vector3(0.0, 0.014, 0.0), Vector2(2.05, 1.95), Color(0.38, 0.31, 0.21), _station_groups[1])

	# 1. Three staggered raised tilled soil beds with generous loop behind them
	for entry in BED_LAYOUT:
		var bed := GardenBed.new()
		bed.setup(entry["id"], entry["pos"])
		add_child(bed)
		beds[entry["id"]] = bed

	# 2. Two large, generously separated wooden Seed Crates (Carrot north, Corn south)
	var stand_packed := load("res://activities/garden/models/seed_stand.glb") as PackedScene
	if stand_packed:
		_carrot_stand_node = stand_packed.instantiate() as Node3D
		_carrot_stand_node.name = "CarrotSeedCrate"
		_carrot_stand_node.position = CARROT_SEED_POS
		_station_groups[0].add_child(_carrot_stand_node)
		var car_sample := _spawn_scenery("res://assets/models/picnic_m23/carrot.glb", CARROT_SEED_POS + Vector3(-0.08, 0.82, -0.02), 3.15, 0.0)
		if car_sample:
			car_sample.reparent(_station_groups[0])
			car_sample.rotation_degrees = Vector3(10.0, 18.0, -52.0)
		var pouch_0 := _spawn_scenery("res://activities/garden/models/seed_pouch.glb", CARROT_SEED_POS + Vector3(0.32, 0.62, 0.24), 0.92, 0.35)
		if pouch_0:
			pouch_0.reparent(_station_groups[0])

		_corn_stand_node = stand_packed.instantiate() as Node3D
		_corn_stand_node.name = "CornSeedCrate"
		_corn_stand_node.position = CORN_SEED_POS
		_station_groups[1].add_child(_corn_stand_node)
		var corn_sample := _spawn_scenery("res://assets/models/picnic_m23/corn.glb", CORN_SEED_POS + Vector3(-0.04, 0.84, 0.02), 3.70, 0.0)
		if corn_sample:
			corn_sample.reparent(_station_groups[1])
			corn_sample.rotation_degrees = Vector3(12.0, -18.0, 44.0)
		var pouch_1 := _spawn_scenery("res://activities/garden/models/seed_pouch.glb", CORN_SEED_POS + Vector3(0.32, 0.62, -0.24), 0.92, -0.35)
		if pouch_1:
			pouch_1.reparent(_station_groups[1])

	# 3. Matte warm garden stepping-stone pad (zero Web glare!) + Bright Watering Can
	var pad_rim := MeshInstance3D.new()
	var rim_cyl := CylinderMesh.new()
	rim_cyl.top_radius = 0.72
	rim_cyl.bottom_radius = 0.76
	rim_cyl.height = 0.05
	pad_rim.mesh = rim_cyl
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.34, 0.29, 0.23)
	rmat.roughness = 0.96
	rmat.metallic = 0.0
	rmat.metallic_specular = 0.04
	pad_rim.material_override = rmat
	pad_rim.position = Vector3(CAN_STAND_POS.x, 0.025, CAN_STAND_POS.z)
	pad_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_station_groups[2].add_child(pad_rim)

	var pad := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.62
	pcyl.bottom_radius = 0.65
	pcyl.height = 0.065
	pad.mesh = pcyl
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.46, 0.40, 0.32)
	pmat.roughness = 0.96
	pmat.metallic = 0.0
	pmat.metallic_specular = 0.05
	pad.material_override = pmat
	pad.position = Vector3(CAN_STAND_POS.x, 0.032, CAN_STAND_POS.z)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_station_groups[2].add_child(pad)

	watering_can = GardenProps.WateringCanProp.new()
	watering_can.setup(CAN_STAND_POS + Vector3(0.0, 0.06, 0.0))
	add_child(watering_can)
	_arrange_stations()

	# 4. Woven Harvest Basket showing real harvested crops (zero numeric labels!)
	harvest_basket = GardenProps.HarvestBasketProp.new()
	harvest_basket.setup(BASKET_POS)
	add_child(harvest_basket)

	# 5. Visible carried seed visual (follows Mira's carry anchor below her face!)
	_held_seed_node = Node3D.new()
	_held_seed_node.name = "HeldSeedVisual"
	_held_seed_node.visible = false
	add_child(_held_seed_node)

func _spawn_ground_patch(pos: Vector3, sz: Vector2, col: Color, group: Node3D = self) -> void:
	var patch := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.05
	cyl.height = 0.025
	cyl.radial_segments = 32
	patch.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.metallic_specular = 0.04
	patch.material_override = mat
	patch.position = pos
	patch.scale = Vector3(sz.x * 0.54, 1.0, sz.y * 0.54)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(patch)

func _restore_from_state() -> void:
	var bed_map: Dictionary = _state.get("beds", {})
	for bid in beds.keys():
		var b: GardenBed = beds[bid]
		var entry: Dictionary = bed_map.get(bid, {"state": "empty", "crop": "", "water_count": 0})
		b.apply_state_instant(str(entry.get("state", "empty")), str(entry.get("crop", "")), int(entry.get("water_count", -1)))
	harvest_basket.sync_contents(_state.get("basket_crops", []))

func _persist_current_state() -> void:
	var bed_map := {}
	for bid in beds.keys():
		var b: GardenBed = beds[bid]
		bed_map[bid] = {"state": b.growth_state, "crop": b.crop_id, "water_count": b.water_count}
	_state["beds"] = bed_map
	_save.save_state(_state)

func _set_carried_item(new_item: String) -> void:
	if carried_item == new_item:
		return
	# If dropping/swapping out the watering can, park it smoothly on its stand!
	if carried_item == "watering_can" and new_item != "watering_can":
		watering_can.park_on_stand(false)
	carried_item = new_item

	if carried_item == "watering_can":
		_held_seed_node.visible = false
		var anchor: Node3D = mira.animator.get_carry_anchor() if mira.animator else mira
		watering_can.pick_up(anchor, mira)
	elif carried_item == "seed_carrot" or carried_item == "seed_corn":
		var crop := "carrot" if carried_item == "seed_carrot" else "corn"
		_rebuild_held_seed_visual(crop)
		_held_seed_node.visible = true
	else:
		_held_seed_node.visible = false

func _rebuild_held_seed_visual(crop: String) -> void:
	if _held_seed_crop == crop and _held_seed_node.get_child_count() > 0:
		return
	_held_seed_crop = crop
	for c in _held_seed_node.get_children():
		c.queue_free()
	var pouch := _spawn_scenery("res://activities/garden/models/seed_pouch.glb", Vector3.ZERO, 0.85, 0.0)
	if pouch:
		pouch.reparent(_held_seed_node, false)
		pouch.position = Vector3(-0.14, -0.08, 0.0)
	var crop_path := "res://assets/models/picnic_m23/%s.glb" % crop
	var sample := _spawn_scenery(crop_path, Vector3.ZERO, 1.55 if crop == "carrot" else 1.85, 0.0)
	if sample:
		sample.reparent(_held_seed_node, false)
		sample.position = Vector3(0.08, 0.02, 0.0)
		sample.rotation_degrees = Vector3(0.0, 0.0, -52.0 if crop == "carrot" else 38.0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(mira):
		return

	# Round outer play corners slightly away from corner HUD buttons while keeping full back loop open!
	var edge := smoothstep(5.2, 8.4, absf(mira.position.x))
	mira.world_min.y = PLAY_MIN.y + 1.8 * edge
	mira.world_max.y = PLAY_MAX.y - 2.6 * edge

	if Vector2(mira.velocity.x, mira.velocity.z).length() > 0.35 and is_instance_valid(labrador):
		labrador.notify_player_action()

	_check_seed_stations()
	_check_can_station()
	_check_soil_beds()
	_update_held_seed_position(delta)

func _check_seed_stations() -> void:
	var dc := _dist_xz(mira.global_position, _station(0))
	var dn := _dist_xz(mira.global_position, _station(1))
	if _in_carrot_station and dc > SEED_EXIT_RADIUS:
		_in_carrot_station = false
	if _in_corn_station and dn > SEED_EXIT_RADIUS:
		_in_corn_station = false

	# Nearest-seed selection so walking between Carrot and Corn swaps cleanly every time!
	if dc <= SEED_ENTRY_RADIUS and dc <= dn and not _in_carrot_station:
		_in_carrot_station = true
		_in_corn_station = false
		if carried_item == "seed_carrot":
			_set_carried_item("")
			AudioManager.play_sfx("land_soft", 0.48, 1.2)
		else:
			_set_carried_item("seed_carrot")
			AudioManager.play_sfx("rabbit_hop", 0.56, 1.25)
			if vfx:
				vfx.spawn_burst(_station(0) + Vector3(0, 0.85, 0), [Color(1.0, 0.72, 0.24), Color(0.55, 0.92, 0.42)], 8, 1.8, 0.40, 0.055, 1.6)
		return

	if dn <= SEED_ENTRY_RADIUS and dn < dc and not _in_corn_station:
		_in_corn_station = true
		_in_carrot_station = false
		if carried_item == "seed_corn":
			_set_carried_item("")
			AudioManager.play_sfx("land_soft", 0.48, 1.2)
		else:
			_set_carried_item("seed_corn")
			AudioManager.play_sfx("rabbit_hop", 0.56, 1.32)
			if vfx:
				vfx.spawn_burst(_station(1) + Vector3(0, 0.85, 0), [Color(1.0, 0.90, 0.28), Color(0.55, 0.92, 0.42)], 8, 1.8, 0.40, 0.055, 1.6)

func _check_can_station() -> void:
	var d := _dist_xz(mira.global_position, _station(2))
	if _in_can_station:
		if d > STATION_EXIT_RADIUS:
			_in_can_station = false
		return
	if d <= STATION_ENTRY_RADIUS:
		_in_can_station = true
		if carried_item == "watering_can":
			# Returning watering can to its stand is always possible!
			_set_carried_item("")
			AudioManager.play_sfx("land_soft", 0.52, 1.1)
		else:
			_set_carried_item("watering_can")
			AudioManager.play_sfx("water_splash", 0.45, 1.25)
			if vfx:
				vfx.spawn_ring(_station(2) + Vector3(0, 0.06, 0), Color(0.45, 0.88, 1.0, 0.8), 0.3, 1.15, 0.45)

func _check_soil_beds() -> void:
	# Nearest-bed selection with per-bed entry/exit hysteresis (fresh approach required for harvest!)
	var nearest_bed: GardenBed = null
	var nearest_d := GardenBed.ENTRY_RADIUS
	for b in beds.values():
		var bed: GardenBed = b
		var d := _dist_xz(mira.global_position, bed.global_position)
		# Allow next watering after 3-second soak cooldown while bed is still dry!
		if bed.mira_in_zone and bed.growth_state == "dry" and bed.can_water():
			bed.mira_in_zone = false
		if bed.mira_in_zone:
			if d > GardenBed.EXIT_RADIUS:
				bed.mira_in_zone = false
			continue
		if d <= nearest_d:
			nearest_d = d
			nearest_bed = bed

	if nearest_bed == null:
		return

	# 1. Empty soil + seed -> plant dry sprout & free hands!
	if nearest_bed.growth_state == "empty":
		if carried_item == "seed_carrot" or carried_item == "seed_corn":
			var crop := "carrot" if carried_item == "seed_carrot" else "corn"
			nearest_bed.mira_in_zone = true
			nearest_bed.start_plant_dry(crop)
			AudioManager.cancel_line("garden.seed")
			_set_carried_item("")
			_persist_current_state()
			AudioManager.play_sfx("footstep_snow_000", 0.58, 0.94)
			AudioManager.play_sfx("flower_bloom", 0.54, 1.18)
			AudioManager.play_sfx("bird_chirp", 0.42, 1.12)
			_dispatch_butterfly_to(nearest_bed.global_position + Vector3(0.0, 1.25, 0.0))
			if vfx:
				vfx.spawn_burst(nearest_bed.global_position + Vector3(0, 0.28, 0), [Color(0.62, 0.46, 0.30), Color(0.48, 0.88, 0.34), Color(1.0, 0.90, 0.42)], 12, 2.2, 0.52, 0.065, 1.9)
				vfx.spawn_ring(nearest_bed.global_position + Vector3(0, 0.16, 0), Color(0.55, 0.94, 0.45, 0.85), 0.25, 1.35, 0.50)
			joy.emit(nearest_bed.global_position + Vector3(0, 0.45, 0), false)
		# Water on empty ground -> calm no-op!
		return

	# 2. Dry sprout + watering can -> 3 automatic pours (with 3-second soak cooldown) -> ripe!
	if nearest_bed.growth_state == "dry":
		if carried_item == "watering_can" and nearest_bed.can_water():
			nearest_bed.mira_in_zone = true
			nearest_bed.apply_watering()
			AudioManager.cancel_line("garden.water")
			# Persist durable water_count/ripe state IMMEDIATELY before visual finishes!
			_persist_current_state()
			watering_can.start_pour(nearest_bed.global_position)
			var stage_pitch := 1.0 + 0.14 * float(nearest_bed.water_count - 1)
			AudioManager.play_sfx("water_splash", 0.72, 1.02 + 0.08 * float(nearest_bed.water_count))
			AudioManager.play_sfx("mushroom_chime", 0.56, stage_pitch)
			if nearest_bed.growth_state == "ripe":
				AudioManager.play_sfx("transform_sparkle", 0.65, 1.12)
				AudioManager.play_sfx("flower_bloom", 0.62, 1.24)
				_dispatch_butterfly_to(nearest_bed.global_position + Vector3(0.0, 1.35, 0.0))
				if vfx:
					vfx.spawn_burst(nearest_bed.global_position + Vector3(0, 0.45, 0), [Color(1.0, 0.88, 0.24), Color(0.45, 0.95, 0.50), Color(0.42, 0.88, 1.0)], 16, 2.8, 0.68, 0.075, 2.2)
					vfx.spawn_ring(nearest_bed.global_position + Vector3(0, 0.20, 0), Color(1.0, 0.88, 0.28, 0.92), 0.30, 1.65, 0.58)
			else:
				AudioManager.play_sfx("flower_bloom", 0.46, 1.08 + 0.08 * float(nearest_bed.water_count))
				if vfx:
					vfx.spawn_burst(nearest_bed.global_position + Vector3(0, 0.38, 0), [Color(0.42, 0.88, 1.0), Color(0.58, 0.96, 0.48)], 10, 2.0, 0.52, 0.06, 1.6)
			joy.emit(nearest_bed.global_position + Vector3(0, 0.60, 0), false)
		# Seed on occupied soil or watering during 3s cooldown -> calm no-op!
		return

	# 3. Ripe crop + fresh approach (even while carrying watering can -> park can for Mira!)
	if nearest_bed.is_ready_to_harvest():
		nearest_bed.mira_in_zone = true
		var harvested_crop := nearest_bed.crop_id
		if carried_item != "":
			# Park the watering can (or clear seed) automatically so Mira can pull!
			_set_carried_item("")
		# Persist durable outcome BEFORE pop/tumble effect so Home mid-pop keeps crop in basket & bed empty!
		nearest_bed.clear_after_harvest()
		AudioManager.cancel_line("garden.harvest")
		var basket_list: Array = _state.get("basket_crops", [])
		basket_list.append(harvested_crop)
		_state["basket_crops"] = basket_list
		_persist_current_state()
		labrador.offer_once("garden.picked")

		# Playful tug/celebration using approved Mira clip (shorter calm response in reduced motion)
		if mira.animator:
			mira.animator.trigger_celebrate(0.45 if GameState.reduced_motion else 0.95)
		AudioManager.play_sfx("rabbit_hop", 0.72, 1.18)
		AudioManager.play_sfx("mushroom_chime", 0.65, 1.20)
		AudioManager.play_sfx("stone_chime", 0.50, 1.16)
		if vfx:
			vfx.spawn_burst(nearest_bed.global_position + Vector3(0, 0.38, 0), [
				Color(1.0, 0.84, 0.24), Color(0.55, 0.94, 0.45), Color(1.0, 0.55, 0.20)
			], 16, 2.9, 0.66, 0.075, 2.4)
		harvest_basket.fly_crop_into_basket(harvested_crop, nearest_bed.global_position + Vector3(0, 0.42, 0), func():
			if is_instance_valid(harvest_basket):
				harvest_basket.sync_contents(_state.get("basket_crops", []))
		)
		# Big milestone finale at every 10 harvested produce (10, 20, 30...): rainbows, balloons & fireworks!
		var is_finale := has_local_finale()
		# First harvest gets a full party too. Every tenth gets its own 3D festival.
		joy.emit(nearest_bed.global_position + Vector3(0, 0.55, 0), is_finale or basket_list.size() == 1)
		if is_finale:
			AudioManager.play_sfx("reunion_fanfare", 0.72, 1.0)
			_trigger_grand_celebration()

func _update_held_seed_position(delta: float) -> void:
	if not _held_seed_node.visible or not is_instance_valid(mira):
		return
	var anchor: Node3D = mira.animator.get_carry_anchor() if mira.animator else mira
	var off := Vector3(-0.18, -0.06, 0.0)
	if mira.global_basis.z.z < -0.25:
		off = Vector3(-0.34, 0.08, 0.0)
	_held_seed_node.global_position = _held_seed_node.global_position.lerp(anchor.global_position + off, clampf(delta * 20.0, 0.0, 1.0))
	_held_seed_node.global_rotation = Vector3.ZERO

func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func replay_garden() -> void:
	# Strictly NON-DESTRUCTIVE: gently returns Mira to spawn & parks carried item.
	# NEVER erases planted beds, ripe crops, harvest basket, or garden save!
	if is_instance_valid(labrador):
		labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	watering_can.cancel_effects()
	watering_can.park_on_stand(true)
	carried_item = ""
	_held_seed_node.visible = false
	_in_carrot_station = false
	_in_corn_station = false
	_in_can_station = false
	for b in beds.values():
		(b as GardenBed).mira_in_zone = false
	if is_instance_valid(mira):
		mira.global_position = MIRA_SPAWN
		mira.velocity = Vector3.ZERO
	labrador.restart_guidance(_get_garden_help_cue())
	AudioManager.play_sfx("flower_bloom", 0.55, 1.12)

func reset_garden_confirmed(keep_harvest: bool = false) -> void:
	# Quick replay starts fresh beds. Only the confirmed parent action empties the basket.
	var harvest: Array = _state.get("basket_crops", []).duplicate() if keep_harvest else []
	if is_instance_valid(labrador):
		labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	watering_can.cancel_effects()
	watering_can.park_on_stand(true)
	harvest_basket.cancel_flying()
	_clear_grand_celebration()
	carried_item = ""
	_held_seed_node.visible = false
	_in_carrot_station = false
	_in_corn_station = false
	_in_can_station = false
	_clear_touch_holds()
	var next_stations := GameState.fresh_slots(_state.get("stations"), 3)
	_state = GardenSave.make_default_state()
	_state["stations"] = next_stations
	_state["basket_crops"] = harvest
	_arrange_stations()
	$PlayFeedback.clear()
	_save.save_state(_state)
	labrador.restart_guidance("garden.seed")
	for b in beds.values():
		var bed: GardenBed = b
		bed.mira_in_zone = false
		bed.apply_state_instant("empty", "")
	harvest_basket.sync_contents(harvest)
	if is_instance_valid(mira):
		mira.global_position = MIRA_SPAWN
		mira.velocity = Vector3.ZERO
	AudioManager.play_sfx("flower_bloom", 0.62, 1.15)

func go_home() -> void:
	# Always reachable, even mid-pour or mid-pop!
	_clear_touch_holds()
	if is_instance_valid(labrador):
		labrador.stop_speech()
	if is_instance_valid(watering_can):
		watering_can.cancel_effects()
	if is_instance_valid(harvest_basket):
		harvest_basket.cancel_flying()
	_clear_grand_celebration()
	GameState.return_to_home(get_tree())

func has_local_finale() -> bool:
	var count: int = _state.get("basket_crops", []).size()
	return count > 0 and count % 10 == 0

func _trigger_grand_celebration() -> void:
	# Grand 10-produce celebration: giant 3D rainbow arch + 14 rising balloons + multi-wave sky fireworks!
	_clear_grand_celebration()
	_celebration_count += 1
	_celebration_active = true
	_celebration_t = 0.0
	_celebration_balloons.clear()
	_celebration_firework_times = [0.15, 0.85, 1.55, 2.35, 3.20, 4.10]

	_celebration_root = Node3D.new()
	_celebration_root.name = "GrandCelebration"
	add_child(_celebration_root)

	# 1. Giant 7-band glowing 3D Rainbow Arch spanning high across Sunflower Hill!
	var rainbow_colors := [
		Color(1.00, 0.26, 0.28),
		Color(1.00, 0.56, 0.16),
		Color(1.00, 0.88, 0.20),
		Color(0.32, 0.86, 0.36),
		Color(0.24, 0.74, 1.00),
		Color(0.42, 0.42, 0.96),
		Color(0.84, 0.36, 0.94),
	]
	var arch_root := Node3D.new()
	arch_root.name = "RainbowArch"
	arch_root.position = Vector3(0.0, 0.2, -5.2)
	_celebration_root.add_child(arch_root)
	var seg_mesh := SphereMesh.new()
	seg_mesh.radius = 0.26
	seg_mesh.height = 0.52
	for band_i in range(rainbow_colors.size()):
		var r := 7.6 - float(band_i) * 0.34
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = rainbow_colors[band_i]
		bmat.emission_enabled = true
		bmat.emission = rainbow_colors[band_i]
		bmat.emission_energy_multiplier = 0.95
		bmat.roughness = 0.45
		for s in range(25):
			var ang := PI * (float(s) / 24.0)
			var pt := MeshInstance3D.new()
			pt.mesh = seg_mesh
			pt.material_override = bmat
			pt.position = Vector3(cos(ang) * r, sin(ang) * (r * 0.78), 0.0)
			pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arch_root.add_child(pt)

	# 2. 14 colorful floating 3D balloons with hanging strings rising joyfully!
	var b_sphere := SphereMesh.new()
	b_sphere.radius = 0.36
	b_sphere.height = 0.86
	var s_cyl := CylinderMesh.new()
	s_cyl.top_radius = 0.015
	s_cyl.bottom_radius = 0.015
	s_cyl.height = 0.95
	var str_mat := StandardMaterial3D.new()
	str_mat.albedo_color = Color(0.95, 0.94, 0.88)
	str_mat.roughness = 0.9
	for i in range(14):
		var b_node := Node3D.new()
		var col: Color = rainbow_colors[i % rainbow_colors.size()]
		var bm := StandardMaterial3D.new()
		bm.albedo_color = col
		bm.emission_enabled = true
		bm.emission = col
		bm.emission_energy_multiplier = 0.30
		bm.roughness = 0.32
		var body := MeshInstance3D.new()
		body.mesh = b_sphere
		body.material_override = bm
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_node.add_child(body)
		var line := MeshInstance3D.new()
		line.mesh = s_cyl
		line.material_override = str_mat
		line.position = Vector3(0.0, -0.82, 0.0)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_node.add_child(line)
		var start_x := -6.6 + float(i) * 1.02
		var start_z := -3.4 + (float(i % 3) * 1.8)
		var start_y := 0.9 + (float(i % 4) * 0.45)
		b_node.position = Vector3(start_x, start_y, start_z)
		_celebration_root.add_child(b_node)
		_celebration_balloons.append({
			"node": b_node,
			"base_x": start_x,
			"base_z": start_z,
			"speed": 1.15 + float(i % 4) * 0.25,
			"phase": float(i) * 0.7,
		})

	AudioManager.play_sfx("cheer", 0.72, 1.05)
	AudioManager.play_sfx("mushroom_chime", 0.75, 1.25)

func _update_grand_celebration(delta: float) -> void:
	if not _celebration_active or not is_instance_valid(_celebration_root):
		return
	_celebration_t += delta
	var calm := GameState.reduced_motion
	for b in _celebration_balloons:
		var node: Node3D = b["node"]
		if not is_instance_valid(node):
			continue
		if not calm:
			node.position.y += float(b["speed"]) * delta
			node.position.x = float(b["base_x"]) + sin(_celebration_t * 2.4 + float(b["phase"])) * 0.35

	# Multi-wave sky fireworks bursts!
	if not calm and vfx:
		while not _celebration_firework_times.is_empty() and _celebration_t >= _celebration_firework_times[0]:
			_celebration_firework_times.pop_front()
			var idx := 6 - _celebration_firework_times.size()
			var fx_pos := Vector3(-4.8 + float(idx) * 1.9, 3.6 + float(idx % 2) * 1.2, -3.2 + float(idx % 3) * 0.8)
			var cols: Array[Color] = [Color(1.0, 0.30, 0.35), Color(1.0, 0.88, 0.22), Color(0.28, 0.86, 1.0), Color(0.95, 0.42, 0.95), Color(0.45, 0.96, 0.48)]
			vfx.spawn_burst(fx_pos, cols, 24, 4.6, 0.95, 0.11, 2.2)
			vfx.spawn_ring(fx_pos, cols[idx % cols.size()], 0.35, 2.4, 0.65)
			AudioManager.play_sfx("flower_bloom", 0.58, 1.05 + float(idx % 3) * 0.14)

	if _celebration_t >= 7.5:
		_clear_grand_celebration()

func _dispatch_butterfly_to(target_pos: Vector3) -> void:
	if _butterflies.is_empty():
		return
	var best_idx := 0
	var best_d := 9999.0
	for i in range(_butterflies.size()):
		var d := (_butterflies[i]["node"] as Node3D).position.distance_to(target_pos)
		if d < best_d:
			best_d = d
			best_idx = i
	_butterflies[best_idx]["center"] = target_pos
	_butterflies[best_idx]["visit_t"] = 4.2

func _clear_grand_celebration() -> void:
	_celebration_active = false
	_celebration_balloons.clear()
	_celebration_firework_times.clear()
	if is_instance_valid(_celebration_root):
		_celebration_root.queue_free()
		_celebration_root = null

func _get_garden_help_cue() -> String:
	# Crop-neutral harvest help covering both Carrot and Corn identically!
	var has_ripe := false
	var has_dry := false
	for b in beds.values():
		var bed: GardenBed = b
		if bed.growth_state == "ripe":
			has_ripe = true
		elif bed.growth_state == "dry":
			has_dry = true

	if has_ripe:
		return "garden.harvest"
	if has_dry:
		return "garden.water"
	return "garden.seed"

func _on_labrador_help_requested(cue_id: String, _has_audio: bool) -> void:
	# Demonstrate the relevant tool once without giving away a specific bed!
	if cue_id == "garden.seed":
		_stand_pulse_timer = 0.65
		if vfx:
			vfx.spawn_ring(_station(0) + Vector3(0, 0.06, 0), Color(1.0, 0.72, 0.24, 0.85), 0.35, 1.25, 0.65)
			vfx.spawn_ring(_station(1) + Vector3(0, 0.06, 0), Color(1.0, 0.90, 0.28, 0.85), 0.35, 1.25, 0.65)
	elif cue_id == "garden.water":
		_can_pulse_timer = 0.65
		if vfx:
			vfx.spawn_ring(_station(2) + Vector3(0, 0.06, 0), Color(0.45, 0.90, 1.0, 0.88), 0.35, 1.45, 0.65)
	elif cue_id == "garden.harvest":
		_pulse_basket_demo()

func _pulse_basket_demo() -> void:
	if is_instance_valid(harvest_basket):
		harvest_basket.pulse_wiggle()
	if vfx:
		vfx.spawn_ring(BASKET_POS + Vector3(0, 0.06, 0), Color(1.0, 0.88, 0.34, 0.85), 0.40, 1.55, 0.60)

# ---------------------------------------------------------------------------
# WORD-FREE CHILD HUD (Home, Replay, Labrador, Parent Gear, Touch D-Pad)
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "GardenHUD"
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

	GameState.UI.replay(hud_layer, reset_garden_confirmed.bind(true))

	# 2. Top-Right: Labrador 2D portrait help button + compact icon-only Parent Gear
	labrador = LabradorGuide.new()
	labrador.anchor_left = 1.0
	labrador.anchor_right = 1.0
	labrador.anchor_top = 0.0
	labrador.anchor_bottom = 0.0
	labrador.offset_left = -196
	labrador.offset_right = -100
	labrador.offset_top = 18
	labrador.offset_bottom = 114
	labrador.help_provider = _get_garden_help_cue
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
	var calm := GameState.reduced_motion

	if is_instance_valid(_windmill_blades):
		_windmill_blades.rotation.z -= delta * (0.35 if calm else 0.95)

	for bf in _butterflies:
		var node: Node3D = bf["node"]
		var ph: float = float(bf["phase"])
		if float(bf.get("visit_t", 0.0)) > 0.0:
			bf["visit_t"] = maxf(0.0, float(bf["visit_t"]) - delta)
			if float(bf["visit_t"]) <= 0.0:
				bf["center"] = bf["home"]
		var c: Vector3 = bf["center"]
		if calm:
			node.position = node.position.lerp(c, clampf(delta * 4.0, 0.0, 1.0))
		else:
			var target_pos := c + Vector3(cos(_time * 0.95 + ph) * 1.05, sin(_time * 2.4 + ph) * 0.22, sin(_time * 0.75 + ph) * 0.80)
			node.position = node.position.lerp(target_pos, clampf(delta * 3.2, 0.0, 1.0))
			var flap := sin(_time * 15.0 + ph) * 0.78
			(bf["wl"] as MeshInstance3D).rotation.z = flap
			(bf["wr"] as MeshInstance3D).rotation.z = -flap

	if _stand_pulse_timer > 0.0:
		_stand_pulse_timer = maxf(0.0, _stand_pulse_timer - delta)
		var s := 1.0 if (calm or _stand_pulse_timer <= 0.0) else (1.0 + sin((_stand_pulse_timer / 0.65) * PI) * 0.06)
		if is_instance_valid(_carrot_stand_node):
			_carrot_stand_node.scale = Vector3.ONE * s
		if is_instance_valid(_corn_stand_node):
			_corn_stand_node.scale = Vector3.ONE * s

	if _can_pulse_timer > 0.0 and is_instance_valid(watering_can):
		_can_pulse_timer = maxf(0.0, _can_pulse_timer - delta)

	_update_grand_celebration(delta)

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
	panel.offset_left = -270
	panel.offset_right = 270
	panel.offset_top = -255
	panel.offset_bottom = 255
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

	var btn_continue := _make_parent_action_btn("Tiếp tục", Color(0.20, 0.68, 0.36), _toggle_parent_menu)
	row.add_child(btn_continue)

	_parent_reset_btn = _make_parent_action_btn("Đặt lại vườn", Color(0.84, 0.42, 0.16), func():
		if is_instance_valid(_reset_confirm_box):
			_reset_confirm_box.visible = true
	)
	_parent_reset_btn.name = "ParentResetButton"
	row.add_child(_parent_reset_btn)

	var btn_home := _make_parent_action_btn("Về nhà", Color(0.12, 0.56, 0.52), func():
		_toggle_parent_menu()
		go_home()
	)
	row.add_child(btn_home)

	# Adult two-step confirmation bar (hidden until adult taps "Đặt lại vườn")
	_reset_confirm_box = VBoxContainer.new()
	_reset_confirm_box.name = "ResetConfirmBox"
	_reset_confirm_box.visible = false
	_reset_confirm_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_reset_confirm_box)

	var warn_lbl := Label.new()
	warn_lbl.text = "Xóa toàn bộ vườn & giỏ thu hoạch? (Reset garden?)"
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(warn_lbl, 14)
	warn_lbl.add_theme_color_override("font_color", Color(0.76, 0.14, 0.18))
	_reset_confirm_box.add_child(warn_lbl)

	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 12)
	_reset_confirm_box.add_child(crow)

	_parent_cancel_reset_btn = _make_parent_action_btn("Hủy", Color(0.45, 0.48, 0.54), func():
		_reset_confirm_box.visible = false
	)
	_parent_cancel_reset_btn.name = "CancelResetButton"
	crow.add_child(_parent_cancel_reset_btn)

	_parent_confirm_reset_btn = _make_parent_action_btn("Xác nhận xóa", Color(0.82, 0.18, 0.22), func():
		_reset_confirm_box.visible = false
		_toggle_parent_menu()
		reset_garden_confirmed()
	)
	_parent_confirm_reset_btn.name = "ConfirmResetButton"
	crow.add_child(_parent_confirm_reset_btn)
	GameState.UI.settings(_parent_overlay, panel)

func _make_parent_action_btn(label: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	_apply_font(b, 16)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = col
	bsb.set_corner_radius_all(14)
	bsb.content_margin_left = 14
	bsb.content_margin_right = 14
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	b.add_theme_stylebox_override("normal", bsb)
	b.pressed.connect(cb)
	return b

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
	if not _parent_overlay.visible and is_instance_valid(_reset_confirm_box):
		_reset_confirm_box.visible = false
	get_tree().paused = _parent_overlay.visible
