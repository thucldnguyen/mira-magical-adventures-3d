class_name RainbowValley
extends Node3D

var vfx: VFXManager
var occlusion_fader: OcclusionFader
var mira: MiraController
var nav_region: NavigationRegion3D
var windmill_blades: Node3D
var mother_rabbit: Node3D
var chimney_pos := Vector3(1.6, 6.2, -8.5)
var home_center := Vector3(0.0, 0.0, -4.4)

var rabbits: Dictionary = {}
var creatures: Dictionary = {}
var _clouds: Array[Node3D] = []
var _smoke_timer: float = 0.0
var _wander_timer: float = 0.0
var _reunion_done_visual: bool = false
var _rng := RandomNumberGenerator.new()

const HOME_SLOTS := {
	"white": Vector3(-2.3, 0.0, -4.4),
	"golden": Vector3(0.0, 0.0, -2.9),
	"gray": Vector3(2.3, 0.0, -4.4),
}

const RABBIT_SPAWNS := {
	"white": Vector3(-26.0, 0.0, -10.5),
	"golden": Vector3(25.5, 0.0, 1.5),
	"gray": Vector3(-10.5, 0.0, 21.5),
}

const CREATURE_SPAWNS := {
	"forest_puff": Vector3(-22.2, 0.0, -9.8),
	"bubble_mischief": Vector3(22.0, 0.0, 1.5),
	"grumpy_cloud": Vector3(-11.8, 0.0, 18.0),
}

func build_world(p_mira: MiraController, p_vfx: VFXManager, p_fader: OcclusionFader) -> void:
	_rng.seed = 202604
	mira = p_mira
	vfx = p_vfx
	occlusion_fader = p_fader

	_build_lighting_and_sky()
	_build_ground_and_valley_perimeter()
	_build_crystal_river_and_bridge()
	_build_cottage_and_mother_rabbit()
	_build_landmarks_and_props()
	_build_multimesh_foliage()
	_build_navigation_mesh()
	_spawn_encounters_and_rabbits()
	if ResourceLoader.exists("res://scripts/world/guide.gd"):
		var guide: Node = (load("res://scripts/world/guide.gd") as GDScript).new()
		guide.name = "ButterflyGuide"
		add_child(guide)
	if ResourceLoader.exists("res://scripts/world/valley_magic.gd"):
		var vmagic: Node = (load("res://scripts/world/valley_magic.gd") as GDScript).new()
		add_child(vmagic)

	GameState.home_count_changed.connect(_on_home_count_changed)
	GameState.reunion_triggered.connect(_on_reunion_triggered)

	if GameState.reunion_completed:
		_trigger_reunion_visuals(true)

func _build_lighting_and_sky() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.50, 0.78, 0.96)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.80, 0.87, 0.94)
	e.ambient_light_energy = 0.36
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.86
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.10
	e.adjustment_contrast = 1.05
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.46
	sun.shadow_blur = 1.8
	sun.directional_shadow_max_distance = 80.0
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	add_child(sun)

func _build_ground_and_valley_perimeter() -> void:
	# Organic painterly procedural terrain with grass, clover, moss, sunlit hill, sandy banks & meandering paths!
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(124.0, 108.0)
	plane.subdivide_width = 32
	plane.subdivide_depth = 32
	mi.mesh = plane
	var tmat := ShaderMaterial.new()
	tmat.shader = load("res://shaders/terrain.gdshader")
	mi.material_override = tmat
	ground.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(124.0, 1.0, 108.0)
	col.shape = box
	col.position = Vector3(0, -0.5, 0)
	ground.add_child(col)
	add_child(ground)

	# Frame the valley horizon with KayKit CC0 rolling forested hills & mountains!
	var hill_models := [
		"res://assets/kaykit/decoration/nature/hills_A_trees.gltf",
		"res://assets/kaykit/decoration/nature/hills_B_trees.gltf",
		"res://assets/kaykit/decoration/nature/hills_C_trees.gltf",
		"res://assets/kaykit/decoration/nature/mountain_A_grass_trees.gltf",
		"res://assets/kaykit/decoration/nature/mountain_B_grass_trees.gltf",
	]
	for x in range(-44, 46, 8):
		_spawn_kaykit(hill_models[absi(x) % hill_models.size()], Vector3(x, 0, -38.5), 4.2, _rng.randf_range(0, TAU))
		_spawn_kaykit(hill_models[absi(x + 3) % hill_models.size()], Vector3(x, 0, 36.5), 3.6, _rng.randf_range(0, TAU))
	for z in range(-32, 34, 8):
		_spawn_kaykit(hill_models[absi(z) % hill_models.size()], Vector3(-44.0, 0, z), 4.0, _rng.randf_range(0, TAU))
		_spawn_kaykit(hill_models[absi(z + 2) % hill_models.size()], Vector3(44.0, 0, z), 4.0, _rng.randf_range(0, TAU))

	# Gentle drifting KayKit 3D clouds high overhead (outside gameplay occlusion)
	for cp in [Vector3(-28, 12.5, -24), Vector3(18, 13.0, -22), Vector3(-14, 12.0, 28), Vector3(26, 13.5, 16)]:
		var cl := _spawn_kaykit("res://assets/kaykit/decoration/nature/cloud_big.gltf", cp, 3.2, _rng.randf_range(0, TAU))
		if cl:
			_clouds.append(cl)

func _build_crystal_river_and_bridge() -> void:
	var river_x := 12.0
	var river_w := 5.8
	var river_len := 76.0

	var water_mi := MeshInstance3D.new()
	water_mi.name = "CrystalRiverWater"
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(river_w, river_len)
	wplane.subdivide_width = 8
	wplane.subdivide_depth = 36
	water_mi.mesh = wplane
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/water.gdshader")
	water_mi.material_override = wmat
	water_mi.position = Vector3(river_x, 0.06, 0.0)
	add_child(water_mi)

	var wz := InteractiveProps.WaterZone.new()
	wz.name = "CrystalRiverZone"
	wz.position = Vector3(river_x, 0, 0)
	wz.half_extents = Vector2(river_w * 0.5, river_len * 0.5)
	wz.add_to_group("water_zones")
	add_child(wz)

	# Grounded river barriers (split north & south of the Wide Bridge at z = 1.5!)
	_add_river_barrier(Vector3(river_x, 0.7, -19.0), Vector3(river_w - 0.6, 1.4, 36.0))
	_add_river_barrier(Vector3(river_x, 0.7, 21.0), Vector3(river_w - 0.6, 1.4, 34.0))

	# Wide Wooden Bridge at (12.0, 0, 1.5)
	var bscene := load("res://assets/models/bridge.glb") as PackedScene
	if bscene:
		var bnode := bscene.instantiate() as Node3D
		bnode.name = "WideBridge"
		bnode.position = Vector3(river_x, 0.04, 1.5)
		add_child(bnode)
	var bz := InteractiveProps.BridgeZone.new()
	bz.name = "WideBridgeZone"
	bz.position = Vector3(river_x, 0, 1.5)
	bz.half_extents = Vector2(4.4, 2.6)
	bz.add_to_group("bridges")
	add_child(bz)

	# KayKit Watermill + Waterfall at north end of Crystal River!
	_spawn_kaykit("res://assets/kaykit/buildings/blue/building_watermill_blue.gltf", Vector3(river_x - 4.2, 0, -24.5), 3.4, PI * 0.5)
	var wf := MeshInstance3D.new()
	var wfb := BoxMesh.new()
	wfb.size = Vector3(river_w + 1.2, 5.4, 2.2)
	wf.mesh = wfb
	wf.material_override = wmat
	wf.position = Vector3(river_x, 2.5, -33.0)
	add_child(wf)
	_spawn_kaykit("res://assets/kaykit/decoration/nature/rock_single_A.gltf", Vector3(river_x - 4.0, 0, -32.2), 3.6, 0.4)
	_spawn_kaykit("res://assets/kaykit/decoration/nature/rock_single_B.gltf", Vector3(river_x + 4.0, 0, -32.2), 3.8, 1.2)

	# Sculpted KayKit Lily Pads & River Reeds along Crystal River!
	for lz in [-15.0, -9.5, -4.5, 7.5, 13.5, 19.5]:
		var lily := "res://assets/kaykit/decoration/nature/waterlily_A.gltf" if int(absf(lz)) % 2 == 0 else "res://assets/kaykit/decoration/nature/waterlily_B.gltf"
		_spawn_kaykit(lily, Vector3(river_x + _rng.randf_range(-1.6, 1.6), 0.08, lz), 2.4, _rng.randf_range(0, TAU))
	for rz in [-18.0, -11.0, -5.0, 6.0, 11.5, 17.0, 22.5]:
		var reed := "res://assets/kaykit/decoration/nature/waterplant_A.gltf" if int(absf(rz)) % 2 == 0 else "res://assets/kaykit/decoration/nature/waterplant_B.gltf"
		_spawn_kaykit(reed, Vector3(river_x - 2.9, 0.0, rz), 2.4, _rng.randf_range(0, TAU))
		_spawn_kaykit("res://assets/kaykit/decoration/nature/waterplant_C.gltf", Vector3(river_x + 2.9, 0.0, rz + 1.8), 2.2, _rng.randf_range(0, TAU))

	for fz in [-6.5, 6.8, 15.5]:
		var fish := InteractiveProps.CritterReactor.new()
		fish.setup("fish", Vector3(river_x, 0.06, fz))
		add_child(fish)

func _add_river_barrier(pos: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = sz
	cs.shape = b
	sb.position = pos
	sb.add_child(cs)
	add_child(sb)

func _build_cottage_and_mother_rabbit() -> void:
	# KayKit Medieval Storybook Red-Roof Cottage!
	var cottage := _spawn_kaykit("res://assets/kaykit/buildings/red/building_home_B_red.gltf", Vector3(0.0, 0.0, -8.8), 4.6, 0.0)
	if cottage:
		cottage.name = "MotherRabbitCottage"
		if occlusion_fader:
			occlusion_fader.register_occluder(cottage, 4.4, 5.5)

	# Cozy KayKit Village Well beside the cottage garden!
	_spawn_kaykit("res://assets/kaykit/buildings/red/building_well_red.gltf", Vector3(6.6, 0.0, -7.2), 2.8, 0.3)

	# Rounded solid collider matching the cottage footprint
	var cbody := StaticBody3D.new()
	cbody.collision_layer = 1
	var ccol := CollisionShape3D.new()
	var ccyl := CylinderShape3D.new()
	ccyl.radius = 3.1
	ccyl.height = 4.2
	ccol.shape = ccyl
	ccol.position = Vector3(0.0, 2.1, -8.8)
	cbody.add_child(ccol)
	add_child(cbody)

	# Carrot beds beside cottage
	_spawn_prop_static("carrot_bed", Vector3(-5.0, 0, -7.2), 1.05, false)
	_spawn_prop_static("carrot_bed", Vector3(4.2, 0, -7.4), 1.05, false)

	# Cozy garden fence + auto-opening Garden Gate!
	for fx in [-5.4, -3.0, 3.0, 5.4]:
		_spawn_prop_static("fence", Vector3(fx, 0, -3.6), 1.0, true)
	var gate := InteractiveProps.GardenGate.new()
	gate.name = "CottageGardenGate"
	gate.position = Vector3(0.0, 0.0, -3.6)
	gate.setup()
	add_child(gate)

	# Three visible resting mats for the baby rabbits!
	var slot_cols := [Color(0.96, 0.54, 0.72), Color(0.98, 0.76, 0.28), Color(0.42, 0.80, 0.76)]
	var idx := 0
	for rid in GameState.RABBIT_IDS:
		var p: Vector3 = HOME_SLOTS[rid]
		var mat_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.85
		cyl.bottom_radius = 0.90
		cyl.height = 0.06
		mat_mesh.mesh = cyl
		var smat := StandardMaterial3D.new()
		smat.albedo_color = slot_cols[idx]
		smat.roughness = 0.85
		mat_mesh.material_override = smat
		mat_mesh.position = Vector3(p.x, 0.03, p.z)
		add_child(mat_mesh)
		idx += 1

	# Real 3D Cartoon Mother Rabbit with live KayKit Waving/Idle animation!
	var mr_scene := load("res://assets/models/mother_rabbit.glb") as PackedScene
	if mr_scene:
		mother_rabbit = mr_scene.instantiate() as Node3D
		mother_rabbit.name = "MotherRabbit"
		mother_rabbit.position = Vector3(0.0, 0.0, -4.55)
		mother_rabbit.scale = Vector3.ONE * 0.76
		add_child(mother_rabbit)
		var ap := _find_anim_player(mother_rabbit)
		if ap and ap.has_animation("Waving"):
			ap.get_animation("Waving").loop_mode = Animation.LOOP_LINEAR
			ap.play("Waving")

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null

func _build_landmarks_and_props() -> void:
	# --- FIRST 30 SECONDS DISCOVERY CLUSTER (within sight of Cottage!) ---
	for fp in [Vector3(-4.6, 0, 1.2), Vector3(-5.8, 0, 2.2), Vector3(-3.8, 0, 2.7)]:
		var mf := InteractiveProps.MagicFlower.new()
		mf.position = fp
		mf.setup(vfx)
		add_child(mf)

	# Central Meadow toys & classic Tree Problem test tree (KayKit sculpted tree!)
	_spawn_tree(Vector3(0.0, 0.0, 6.2), "kaykit_A", true, "CentralTestTree")
	_spawn_tree(Vector3(-4.8, 0.0, 8.2), "kaykit_B", true)
	_spawn_tree(Vector3(5.0, 0.0, 7.6), "tree_blossom", true)

	var ball := InteractiveProps.RollableToy.new()
	ball.name = "KickBall"
	ball.position = Vector3(3.4, 0, 2.4)
	ball.setup("ball")
	add_child(ball)

	var apple := InteractiveProps.RollableToy.new()
	apple.name = "FallenApple"
	apple.position = Vector3(-2.6, 0, 4.6)
	apple.setup("apple")
	add_child(apple)

	# --- REGION 1: WHISPERING MUSHROOM GROVE (West) ---
	for mp in [Vector3(-19.5, 0, -6.5), Vector3(-24.0, 0, -14.2), Vector3(-29.0, 0, -7.2), Vector3(-21.5, 0, -15.5), Vector3(-16.5, 0, -11.5)]:
		var mush := InteractiveProps.WobbleMushroom.new()
		mush.position = mp
		mush.setup(vfx, _rng.randf_range(0.95, 1.35))
		add_child(mush)
	_spawn_prop_static("hollow_log", Vector3(-27.5, 0, -13.0), 1.15, true)
	var ms1 := InteractiveProps.MagicStone.new()
	ms1.position = Vector3(-18.0, 0, -14.5)
	ms1.setup(vfx)
	add_child(ms1)
	for tp in [Vector3(-14.5, 0, -14.0), Vector3(-28.5, 0, -4.0), Vector3(-31.5, 0, -15.0), Vector3(-19.0, 0, -2.5)]:
		_spawn_tree(tp, "kaykit_A" if int(absf(tp.x)) % 2 == 0 else "kaykit_B", true)
	var ff := InteractiveProps.CritterReactor.new()
	ff.setup("firefly", Vector3(-23.0, 0, -7.0))
	add_child(ff)

	# --- REGION 2: CRYSTAL RIVERBANK (East) ---
	for tp in [Vector3(19.5, 0, -5.5), Vector3(28.5, 0, -4.5), Vector3(29.5, 0, 8.5), Vector3(19.0, 0, 9.5)]:
		_spawn_tree(tp, "tree_blossom" if tp.z < 0 else "kaykit_B", true)
	for fp in [Vector3(20.0, 0, -1.8), Vector3(27.5, 0, 5.8)]:
		var mf2 := InteractiveProps.MagicFlower.new()
		mf2.position = fp
		mf2.setup(vfx)
		add_child(mf2)
	var ms2 := InteractiveProps.MagicStone.new()
	ms2.position = Vector3(24.5, 0, -6.0)
	ms2.setup(vfx)
	add_child(ms2)
	var bird := InteractiveProps.CritterReactor.new()
	bird.setup("bird", Vector3(17.5, 0, 4.5))
	add_child(bird)

	# --- REGION 3: SUNFLOWER HILL (South) — KayKit Windmill + Grain + Sunflowers! ---
	var mill := _spawn_kaykit("res://assets/kaykit/buildings/blue/building_windmill_blue.gltf", Vector3(-19.5, 0, 21.5), 4.2, 0.3)
	if mill:
		mill.name = "SunflowerWindmill"
		if occlusion_fader:
			occlusion_fader.register_occluder(mill, 3.2, 6.0)
		var wcol_body := StaticBody3D.new()
		wcol_body.collision_layer = 1
		var wcs := CollisionShape3D.new()
		var wcyl := CylinderShape3D.new()
		wcyl.radius = 2.1
		wcyl.height = 5.0
		wcs.shape = wcyl
		wcs.position = Vector3(-19.5, 2.5, 21.5)
		wcol_body.add_child(wcs)
		add_child(wcol_body)
	# Animated spinning blades mounted cleanly onto the Windmill front!
	var wb := load("res://assets/models/windmill_blades.glb") as PackedScene
	if wb:
		windmill_blades = wb.instantiate() as Node3D
		windmill_blades.name = "WindmillBlades"
		windmill_blades.position = Vector3(-18.9, 4.6, 23.2)
		windmill_blades.rotation.y = 0.3
		add_child(windmill_blades)
	_spawn_kaykit("res://assets/kaykit/buildings/neutral/building_grain.gltf", Vector3(-23.5, 0, 22.8), 3.0, 0.2)

	for sp in [
		Vector3(-15.5, 0, 17.5), Vector3(-14.2, 0, 24.5), Vector3(-8.5, 0, 25.0),
		Vector3(-5.5, 0, 21.0), Vector3(-17.0, 0, 25.2), Vector3(-6.2, 0, 16.5),
		Vector3(-22.5, 0, 18.0), Vector3(-12.5, 0, 26.2)
	]:
		_spawn_prop_static("sunflower", sp, _rng.randf_range(0.95, 1.25), false)
	var ms3 := InteractiveProps.MagicStone.new()
	ms3.position = Vector3(-4.5, 0, 18.5)
	ms3.setup(vfx)
	add_child(ms3)
	var bfly := InteractiveProps.CritterReactor.new()
	bfly.setup("butterfly", Vector3(-8.5, 0, 18.5))
	add_child(bfly)
	var bfly2 := InteractiveProps.CritterReactor.new()
	bfly2.setup("butterfly", Vector3(-4.8, 0, 1.8))
	add_child(bfly2)

	# KayKit Sculpted Rocks & Lush Bushes!
	var rock_models := [
		"res://assets/kaykit/decoration/nature/rock_single_A.gltf",
		"res://assets/kaykit/decoration/nature/rock_single_B.gltf",
		"res://assets/kaykit/decoration/nature/rock_single_C.gltf",
		"res://assets/kaykit/decoration/nature/rock_single_D.gltf",
	]
	var ridx := 0
	for rp in [Vector3(-10.5, 0, 19.2), Vector3(7.2, 0, -9.8), Vector3(-12.5, 0, 6.5), Vector3(20.5, 0, 13.0)]:
		_spawn_kaykit(rock_models[ridx % rock_models.size()], rp, 2.2, _rng.randf_range(0, TAU), true, 0.78)
		ridx += 1
	for bp in [Vector3(-8.5, 0, -5.5), Vector3(6.8, 0, -2.5), Vector3(-15.0, 0, 12.0), Vector3(17.5, 0, -9.5), Vector3(-12.5, 0, 22.8)]:
		_spawn_prop_static("bush", bp, _rng.randf_range(0.95, 1.2), false)

func _spawn_kaykit(res_path: String, pos: Vector3, scl: float, rot_y: float = 0.0, solid: bool = false, col_radius: float = 0.8) -> Node3D:
	var s := load(res_path) as PackedScene
	if not s:
		return null
	var node := s.instantiate() as Node3D
	node.position = pos
	node.scale = Vector3.ONE * scl
	node.rotation.y = rot_y
	add_child(node)
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = pos
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = col_radius
		cyl.height = 1.4
		cs.shape = cyl
		cs.position = Vector3(0, 0.7, 0)
		sb.add_child(cs)
		add_child(sb)
	return node

func _spawn_tree(pos: Vector3, variant: String, register_occluder: bool, custom_name: String = "") -> void:
	var tree_body := InteractiveProps.BumpableTree.new()
	tree_body.name = custom_name if not custom_name.is_empty() else "Tree"
	tree_body.position = pos
	tree_body.collision_layer = 1
	tree_body.vfx = vfx
	var path := "res://assets/models/%s.glb" % variant
	var scl := _rng.randf_range(0.95, 1.15)
	if variant == "kaykit_A":
		path = "res://assets/kaykit/decoration/nature/tree_single_A.gltf"
		scl = _rng.randf_range(3.3, 3.9)
	elif variant == "kaykit_B":
		path = "res://assets/kaykit/decoration/nature/tree_single_B.gltf"
		scl = _rng.randf_range(3.3, 3.9)
	var s := load(path) as PackedScene
	if s:
		var vis := s.instantiate() as Node3D
		vis.scale = Vector3.ONE * scl
		vis.rotation.y = _rng.randf_range(0.0, TAU)
		tree_body.add_child(vis)
		tree_body.visual = vis
		tree_body.add_to_group("apple_trees")
		if register_occluder and occlusion_fader:
			occlusion_fader.register_occluder(tree_body, 2.3, 3.6)
	# Narrow trunk collider matching visible bark!
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.42
	cyl.height = 2.6
	col.shape = cyl
	col.position = Vector3(0, 1.3, 0)
	tree_body.add_child(col)
	add_child(tree_body)

func _spawn_prop_static(model_name: String, pos: Vector3, scl: float = 1.0, solid: bool = false) -> void:
	var s := load("res://assets/models/%s.glb" % model_name) as PackedScene
	if not s:
		return
	var node := s.instantiate() as Node3D
	node.position = pos
	node.scale = Vector3.ONE * scl
	add_child(node)
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = pos
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.72 * scl if model_name != "fence" else 1.05 * scl
		cyl.height = 1.2
		cs.shape = cyl
		cs.position = Vector3(0, 0.6, 0)
		sb.add_child(cs)
		add_child(sb)

func _build_multimesh_foliage() -> void:
	var grass_mm := MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	var blade := PrismMesh.new()
	blade.size = Vector3(0.24, 0.40, 0.18)
	grass_mm.mesh = blade
	grass_mm.instance_count = 760
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.18, 0.46, 0.18)
	gmat.roughness = 0.88
	var gmi := MultiMeshInstance3D.new()
	gmi.multimesh = grass_mm
	gmi.material_override = gmat
	for i in range(760):
		var px := _rng.randf_range(-37.0, 37.0)
		var pz := _rng.randf_range(-31.0, 31.0)
		if absf(px - 12.0) < 3.8:
			px -= 6.5
		var tf := Transform3D(Basis.from_euler(Vector3(0, _rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.25)), Vector3(px, 0.17, pz))
		grass_mm.set_instance_transform(i, tf)
	add_child(gmi)

	var fl_mm := MultiMesh.new()
	fl_mm.transform_format = MultiMesh.TRANSFORM_3D
	fl_mm.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 0.13
	sph.height = 0.16
	fl_mm.mesh = sph
	fl_mm.instance_count = 240
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.6
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fl_mm
	fmi.material_override = fmat
	var palette := [Color(0.95, 0.76, 0.16), Color(0.92, 0.42, 0.64), Color(0.96, 0.96, 0.92), Color(0.48, 0.68, 0.95)]
	for i in range(240):
		var px := _rng.randf_range(-36.0, 36.0)
		var pz := _rng.randf_range(-30.0, 30.0)
		if absf(px - 12.0) < 4.0:
			px += 6.5
		fl_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(px, 0.12, pz)))
		fl_mm.set_instance_color(i, palette[i % palette.size()])
	add_child(fmi)

func _build_navigation_mesh() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "ValleyNavRegion"
	var nav_mesh := NavigationMesh.new()
	var verts := PackedVector3Array([
		Vector3(-40, 0, -34), Vector3(8.6, 0, -34), Vector3(8.6, 0, -1.0), Vector3(8.6, 0, 4.0), Vector3(8.6, 0, 34), Vector3(-40, 0, 34),
		Vector3(15.4, 0, -34), Vector3(40, 0, -34), Vector3(40, 0, 34), Vector3(15.4, 0, 34), Vector3(15.4, 0, 4.0), Vector3(15.4, 0, -1.0),
	])
	nav_mesh.vertices = verts
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2, 5]))
	nav_mesh.add_polygon(PackedInt32Array([5, 2, 3, 4]))
	nav_mesh.add_polygon(PackedInt32Array([2, 11, 10, 3]))
	nav_mesh.add_polygon(PackedInt32Array([11, 6, 7, 8]))
	nav_mesh.add_polygon(PackedInt32Array([11, 8, 9, 10]))
	nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)

func _spawn_encounters_and_rabbits() -> void:
	var follow_offsets := {
		"white": Vector3(-1.6, 0.0, 1.5),
		"golden": Vector3(1.6, 0.0, 1.5),
		"gray": Vector3(0.0, 0.0, 2.6),
	}
	for rid in GameState.RABBIT_IDS:
		var rc := RabbitCompanion.new()
		rc.name = "Rabbit_" + rid
		add_child(rc)
		rc.setup(rid, RABBIT_SPAWNS[rid], HOME_SLOTS[rid], mira, vfx, follow_offsets[rid])
		rabbits[rid] = rc

	for cid in GameState.CREATURE_IDS:
		var tm := Troublemaker.new()
		tm.name = "Creature_" + cid
		add_child(tm)
		var bubble_target := RABBIT_SPAWNS["golden"] if cid == "bubble_mischief" else Vector3.ZERO
		tm.setup(cid, CREATURE_SPAWNS[cid], vfx, bubble_target)
		creatures[cid] = tm

func _process(delta: float) -> void:
	if windmill_blades:
		windmill_blades.rotation.z -= delta * (0.45 if GameState.reduced_motion else 1.1)

	for cl in _clouds:
		if is_instance_valid(cl):
			cl.position.x += delta * 0.45
			if cl.position.x > 46.0:
				cl.position.x = -46.0

	_smoke_timer -= delta
	if _smoke_timer <= 0.0:
		_smoke_timer = 1.1 if GameState.reduced_motion else 0.55
		if vfx:
			vfx.spawn_burst(chimney_pos, [Color(0.96, 0.96, 0.96, 0.65)], 1, 0.5, 2.0, 0.24, 1.4)

	if is_instance_valid(mira):
		var d_home := Vector2(mira.global_position.x - home_center.x, mira.global_position.z - home_center.z).length()
		if d_home < 6.5:
			_wander_timer = 0.0
			for rid in GameState.get_following_rabbits():
				if rabbits.has(rid):
					rabbits[rid].send_home()
		elif not GameState.get_following_rabbits().is_empty():
			_wander_timer += delta
			if _wander_timer > 18.0:
				_wander_timer = 0.0
				if vfx:
					var dir_h := (home_center - mira.global_position).normalized()
					vfx.spawn_footprints(mira.global_position, mira.global_position + dir_h * 5.5, 5)

func _on_home_count_changed(count: int, _rabbit_id: String) -> void:
	AudioManager.clear_dialogue_queue()
	AudioManager.play_sfx("cheer", 0.72 if count < 3 else 0.95)
	if count == 1:
		AudioManager.queue_dialogue("home_1", 4)
		AudioManager.queue_dialogue("mother_one", 3)
	elif count == 2:
		AudioManager.queue_dialogue("home_2", 4)
		AudioManager.queue_dialogue("mother_two", 3)
	elif count == 3:
		AudioManager.queue_dialogue("home_3", 5)
		AudioManager.queue_dialogue("mother_all", 4)

func _on_reunion_triggered() -> void:
	_trigger_reunion_visuals(false)

func _trigger_reunion_visuals(instant: bool) -> void:
	if _reunion_done_visual:
		return
	_reunion_done_visual = true
	if vfx:
		vfx.spawn_rainbow(home_center)
		if not instant:
			AudioManager.play_sfx("reunion_fanfare", 0.95)
			vfx.spawn_burst(home_center + Vector3(0, 1.5, 0), [
				Color(1.0, 0.88, 0.30), Color(0.98, 0.52, 0.78), Color(0.45, 0.90, 1.0), Color(0.55, 0.95, 0.55)
			], 34, 5.2, 1.4, 0.14, 5.0)
	for f in get_tree().get_nodes_in_group("assist_flowers"):
		if f.has_method("on_lightning_hit") and f.can_react_to_lightning():
			f.call("on_lightning_hit", mira)
	if not instant and is_instance_valid(mira) and mira.animator:
		mira.animator.trigger_celebrate(2.5)
