class_name PicnicActivity
extends Node3D

signal joy(world_pos: Vector3, finale: bool)

# Immersive 3D Animal Picnic in Rainbow Valley.
# - Fixed, slightly elevated 3D camera (no steering, no cuts).
# - Screen-aligned 4-direction movement (Up=-Z, Down=+Z, Left=-X, Right=+X).
# - Auto-pickup of one food on approach (hands hold 1 item clearly below Mira's face).
# - Return basket puts carried item back in reach if Mira changes her mind.
# - Elephant accepts Apple (counted once, trunk lifts & sprays rainbow water arc, non-blocking!)
#   and warmly refuses Banana (nonverbal sniff + gentle head shake, Mira retains banana, quiet!).
# - Always-reachable Home (top-left + Esc) & Labrador 2D guide (top-right + H), zero child text!

const PLAY_MIN := Vector2(-8.6, -6.2)
const PLAY_MAX := Vector2(8.6, 6.8)

const BLANKET_POS := Vector3(0.0, 0.0, 2.85)
const MIRA_SPAWN := Vector3(0.0, 0.0, 4.95)
const APPLE_SPOT := Vector3(0.00, 0.0, 2.95)
const BANANA_SPOT := Vector3(2.05, 0.0, 2.95)
const BASKET_POS := Vector3(-6.85, 0.0, 4.35)
const ELEPHANT_POS := Vector3(0.0, 0.0, -3.10)

const FOOD_IDS := ["watermelon", "corn", "apple", "banana", "carrot"]
const FOOD_SPOTS := [Vector3(-4.05,0,2.55), Vector3(-2.05,0,2.55), APPLE_SPOT, BANANA_SPOT, Vector3(4.05,0,2.55)]

const PICKUP_RADIUS := 0.80
const BASKET_ENTRY_RADIUS := 1.25
const BASKET_EXIT_RADIUS := 1.75

const BASKET_MODEL := "res://assets/models/picnic_m23/basket.glb"
const BASKET_SCALE := 0.36
const BASKET_YAW_DEG := -14.0

var vfx: VFXManager
var mira: MiraController
var camera: Camera3D
const Guest = preload("res://scripts/activities/picnic_guest.gd")
var menu := {"elephant":"apple", "chicken":"corn", "bunny":"carrot", "pig":"watermelon", "monkey":"banana"}
var guests := {}
var _last_offer := ""
var elephant: PicnicElephant
var foods: Dictionary = {} # food_id -> PicnicFood
var carried_food: PicnicFood = null

var _basket_node: Node3D
var _basket_wiggle_timer: float = 0.0
var _mira_in_basket: bool = false
var _refused_food_id: String = ""
var _post_drop_cooldown: float = 0.0

# HUD controls (100% word-free & numeral-free in child mode)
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
	GameState.active_activity = "picnic"
	GameState.release_all_gameplay_inputs()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	AudioManager.apply_volumes()

	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font

	_build_lighting_and_clearing()
	_build_mira()
	_build_camera()
	_build_picnic_props_and_elephant()
	_build_hud()
	_restore_saved_state()

	# Play once per new picnic. Keep the board stable across Home visits.
	if not bool(GameState.picnic_state.get("welcomed", false)) and not GameState.is_picnic_friend_fed("elephant"):
		GameState.picnic_state["welcomed"] = true
		labrador.speak_welcome_once("picnic.open")
		SaveManager.save_game()

func _exit_tree() -> void:
	# Release local tints while the mesh instances still own valid surfaces.
	for instance in find_children("*","MeshInstance3D",true,false):
		for surface in instance.get_surface_override_material_count():
			if instance.get_surface_override_material(surface):
				instance.set_surface_override_material(surface,null)
	_clear_touch_holds()
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)

func _build_lighting_and_clearing() -> void:
	vfx = VFXManager.new()
	vfx.name = "VFXManager"
	add_child(vfx)

	# Calm, rich storybook lighting tuned to avoid WebGL Compatibility overexposure
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.50, 0.78, 0.96)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.84, 0.89, 0.93)
	e.ambient_light_energy = 0.34
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.72
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.05
	e.adjustment_contrast = 0.98
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.38
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 36.0
	sun.rotation_degrees = Vector3(-46.0, -28.0, 0.0)
	add_child(sun)

	# Calm, matte meadow ground (no specular glare or blinding right-side sand on WebGL!)
	var ground := StaticBody3D.new()
	ground.name = "PicnicGround"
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

	# Background Rainbow Valley framing (clearly OUTSIDE the walking clearing so zero occlusion!)
	_spawn_scenery("res://assets/kaykit/buildings/red/building_home_B_red.gltf", Vector3(-6.4, 0.0, -10.4), 4.0, 0.28)
	_spawn_scenery("res://assets/kaykit/buildings/red/building_well_red.gltf", Vector3(-1.8, 0.0, -8.9), 2.3, 0.4)
	# Scattered outcrops frame a walkable meadow shared with the animals.
	for stone in [Vector3(-9.9,0,-4.9), Vector3(-3.7,0,-8.6), Vector3(3.3,0,-8.6),
			Vector3(5.1,0,-7.2), Vector3(9.9,0,3.0), Vector3(-9.65,0,5.4),
			Vector3(-8.0,0,7.4), Vector3(5.7,0,7.8)]:
		var rock := _spawn_scenery("res://assets/quaternius/Rock_Big_1.gltf", stone, 0.29 if stone.z > 0 else 0.51, stone.x)
		_disable_shadows(rock)
	_spawn_scenery("res://assets/quaternius/CommonTree_3.gltf", Vector3(-9.8, 0.0, -3.5), 1.7, 0.5)
	_spawn_scenery("res://assets/quaternius/CherryBlossom_5.gltf", Vector3(10.6, 0.0, -6.9), 1.8, -0.4)
	_spawn_scenery("res://assets/quaternius/CommonTree_5.gltf", Vector3(10.9, 0.0, -0.4), 1.6, 1.1)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(-9.3, 0.0, -2.0), 1.35, 0.3)
	_spawn_scenery("res://assets/quaternius/Bush_Common_Flowers.gltf", Vector3(9.4, 0.0, -2.6), 1.35, 1.8)
	for fp in [Vector3(-9.1, 0.0, 3.5), Vector3(-6.8, 0.0, -6.6), Vector3(9.1, 0.0, 1.2), Vector3(0.4, 0.0, -6.6)]:
		_spawn_scenery("res://assets/quaternius/Flower_3_Group.gltf", fp, 1.4, fp.x)

	# Distant valley hills framing the horizon cleanly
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

func _build_mira() -> void:
	mira = MiraController.new()
	mira.name = "Mira"
	mira.allow_powers = false # Pure direct walking & automatic picnic pickup/delivery!
	mira.walk_speed = 5.8
	mira.world_min = PLAY_MIN
	mira.world_max = PLAY_MAX
	mira.position = MIRA_SPAWN
	mira.rotation.y = PI # Facing gently toward the blanket & elephant!
	add_child(mira)
	mira.setup_world_refs(vfx)
	if mira.animator:
		mira.animator.set_hammer_visible(false)

func _build_camera() -> void:
	# Fixed, slightly elevated 3D camera — zero camera steering, zero camera cuts!
	# Up key moves -Z (visibly toward top of screen), Down +Z, Left -X, Right +X.
	camera = Camera3D.new()
	camera.name = "PicnicFixedCamera"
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
	var viewport := get_viewport().get_visible_rect().size
	camera.size = maxf(13.0, 22.6 * viewport.y / viewport.x)

func _build_picnic_props_and_elephant() -> void:
	# Cozy quilted red-and-warm-cream gingham picnic blanket down in the lower clearing
	var b_scene := load("res://assets/models/picnic_blanket.glb") as PackedScene
	if b_scene:
		var blanket := b_scene.instantiate() as Node3D
		blanket.name = "PicnicBlanket"
		blanket.position = BLANKET_POS
		blanket.scale = Vector3(1.85, 1.0, 1.23)
		for part in blanket.find_children("*Cloth*", "MeshInstance3D", true, false):
			var cloth := ShaderMaterial.new()
			cloth.shader = preload("res://shaders/picnic_cloth.gdshader")
			cloth.set_shader_parameter("fabric",preload("res://assets/textures/gingham_check_diff_1k.jpg"))
			part.material_override = cloth
		add_child(blanket)

	# Handled woven return basket (Poly by Google CC BY 3.0 — high handle reads clearly!)
	var bk_scene := load(BASKET_MODEL) as PackedScene
	if bk_scene:
		_basket_node = bk_scene.instantiate() as Node3D
		_basket_node.name = "ReturnBasket"
		_basket_node.position = BASKET_POS
		_basket_node.scale = Vector3.ONE * BASKET_SCALE
		_basket_node.rotation_degrees.y = BASKET_YAW_DEG
		add_child(_basket_node)

	# Articulated Storybook Elephant on the sunny grass beside the blanket
	elephant = PicnicElephant.new()
	elephant.position = ELEPHANT_POS
	elephant.rotation.y = -0.10 # Facing gently toward the blanket & Mira
	add_child(elephant)
	_soften_bright_materials(elephant, 0.84)

	guests["elephant"] = elephant
	for info in [
		["pig","models/picnic_pig",-5.85,1.15,0.34,"Idle_Eating"],
		["bunny","models/rabbit_white",-2.95,0.96,0.16,"Cheer"],
		["monkey","models/picnic_monkey",2.95,1.12,-0.16,"Cheer"],
		["chicken","critters/Chicken",5.85,0.78,-0.30,"Dance"],
	]:
		var guest := Guest.new()
		guest.name = info[0]
		add_child(guest)
		guest.position = Vector3(info[2],0,ELEPHANT_POS.z)
		guest.setup(info[1],info[3],info[4],info[5])
		_soften_bright_materials(guest.plate, 0.78)
		guests[info[0]] = guest

	# Reuse the existing side-to-side response without authoring new keys.
	guests.bunny.share_refusal(guests.monkey)

	# Leave space to walk around and behind each guest.
	for id in guests:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.82 if id == "elephant" else 0.50
		collider.shape = shape
		body.add_child(collider)
		body.position = guests[id].position + Vector3.UP
		add_child(body)
	_set_fruit()
	var order := GameState.slots(GameState.picnic_state.get("slots"), FOOD_IDS.size())
	for i in FOOD_IDS.size():
		var food := PicnicFood.new()
		food.setup(FOOD_IDS[i], FOOD_SPOTS[order[i]])
		add_child(food)
		foods[food.food_id] = food
		food.visible = menu.values().has(food.food_id)

func _soften_bright_materials(node: Node, max_albedo: float = 0.80) -> void:
	if node == null:
		return
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null:
			continue
		for s in range(mesh_inst.mesh.get_surface_count()):
			var mat := mesh_inst.get_active_material(s)
			if mat is StandardMaterial3D:
				var dup := mat.duplicate() as StandardMaterial3D
				var c := dup.albedo_color
				if maxf(c.r, maxf(c.g, c.b)) > max_albedo:
					dup.albedo_color = Color(minf(c.r, max_albedo), minf(c.g, max_albedo), minf(c.b, max_albedo), c.a)
				dup.roughness = maxf(dup.roughness, 0.88)
				dup.metallic_specular = minf(dup.metallic_specular, 0.06)
				mesh_inst.set_surface_override_material(s, dup)

func _set_fruit() -> void:
	menu.pig = "watermelon"
	menu.monkey = "banana"

func _plate(id: String) -> Vector3:
	return elephant.get_plate_world_pos() if id == "elephant" else guests[id].plate_position()

func _restore_saved_state() -> void:
	for id in guests:
		var done := GameState.is_picnic_friend_fed(id)
		if id == "elephant":
			elephant.set_fed_restored(done)
		else:
			guests[id].reset_guest()
		if done:
			foods[menu[id]].place_delivered_instant(_plate(id))
	_refresh_replay_visibility()

func _all_fed() -> bool:
	for id in guests:
		if not GameState.is_picnic_friend_fed(id):
			return false
	return true

func _refresh_replay_visibility() -> void:
	replay_btn.visible = _all_fed()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(mira):
		return
	# Round the meadow corners away from the controls. Leave the whole
	# row behind the animals open, even for straight arrow-key walks.
	var edge := smoothstep(5.0, 8.55, absf(mira.position.x))
	mira.world_min.y = PLAY_MIN.y + 2.65 * edge
	mira.world_max.y = PLAY_MAX.y - 3.25 * edge
	if _post_drop_cooldown > 0.0:
		_post_drop_cooldown = maxf(0.0, _post_drop_cooldown - delta)

	# If Mira moves, stop any introductory welcome cue cleanly!
	if Vector2(mira.velocity.x, mira.velocity.z).length() > 0.35 and is_instance_valid(labrador):
		labrador.notify_player_action()

	_check_food_pickup()
	_check_return_basket()
	_check_guest_offer()

func _check_food_pickup() -> void:
	if mira.position.z <= 1.50 or carried_food != null or _post_drop_cooldown > 0.0:
		return # Ignore other pickups while Mira's hands are full or right after putting down!
	var best: PicnicFood = null
	var best_d := PICKUP_RADIUS
	for food in foods.values():
		var f: PicnicFood = food
		if not f.visible or not f.can_be_picked_up():
			continue
		var d := _dist_xz(mira.global_position, f.global_position)
		if d < best_d:
			best_d = d
			best = f
	if best != null:
		carried_food = best
		_refused_food_id = ""
		_mira_in_basket = true # Prevent accidental instant drop if near basket
		var anchor: Node3D = mira.animator.get_carry_anchor() if mira.animator else mira
		best.pick_up(anchor, mira)
		if is_instance_valid(labrador):
			labrador.notify_player_action()
		AudioManager.cancel_line("picnic.pick")
		AudioManager.play_sfx("rabbit_hop", 0.62, 1.25)
		if vfx:
			vfx.spawn_burst(best.global_position + Vector3(0, 0.3, 0), [Color(1.0, 0.92, 0.45), Color(1.0, 1.0, 0.9)], 8, 2.0, 0.42, 0.06, 1.8)

func _check_return_basket() -> void:
	var d := _dist_xz(mira.global_position, BASKET_POS)
	if _mira_in_basket:
		if d > BASKET_EXIT_RADIUS:
			_mira_in_basket = false
		return
	if carried_food == null:
		return
	if d <= BASKET_ENTRY_RADIUS:
		_mira_in_basket = true
		var dropped := carried_food
		carried_food = null
		_refused_food_id = ""
		_post_drop_cooldown = 0.45
		dropped.dip_into_basket_and_return(BASKET_POS, func():
			_pulse_basket_visual(false)
			AudioManager.play_sfx("land_soft", 0.55, 1.2)
		)
		AudioManager.cancel_line("picnic.carry")
		AudioManager.cancel_line("picnic.return")

func _check_guest_offer() -> void:
	if carried_food == null or mira.position.z > -0.35 or mira.position.z < ELEPHANT_POS.z:
		_last_offer = ""
		return
	# A separate approach lane for each plate. Never trigger the neighbouring guest.
	for id in guests:
		var guest: Node3D = guests[id]
		if absf(mira.position.x - guest.position.x) > 1.28 or mira.position.z > -0.50:
			continue
		if _last_offer == id or GameState.is_picnic_friend_fed(id):
			return
		_last_offer = id
		var item := carried_food
		if item.food_id != menu[id]:
			_refused_food_id = item.food_id
			if guest == elephant:
				elephant.play_gentle_refusal(item.food_id,mira.global_position)
			else:
				guests[id].respond(false)
				vfx.spawn_ring(_plate(id),Color("ffe593"),0.3,0.72,0.4)
			return
		if GameState.record_picnic_delivery(id) == 0:
			return
		carried_food = null
		_refused_food_id = ""
		AudioManager.cancel_line("picnic.carry")
		AudioManager.cancel_line("picnic.return")
		item.fly_to_plate(_plate(id),_reward.bind(id))
		if mira.animator:
			mira.animator.trigger_celebrate(1.2)
		return

func _reward(id: String) -> void:
	if id == "elephant":
		elephant.play_happy_spray()
	else:
		guests[id].respond(true)
		AudioManager.play_sfx("flower_bloom",0.65)
	var pos := _plate(id) + Vector3.UP * 0.4
	joy.emit(pos, _all_fed())
	if vfx:
		vfx.spawn_burst(pos,[Color.GOLD,Color.WHITE,Color.PINK],18,3.6,0.75,0.08,3.0)
	if _all_fed():
		AudioManager.play_sfx("cheer",0.52)
		for friend in guests:
			if friend != id and friend != "elephant":
				guests[friend].respond(true)
	_refresh_replay_visibility()

func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func replay_picnic() -> void:
	$PlayFeedback.clear()
	# Reset ONLY Animal Picnic, never Rabbit Rescue!
	if is_instance_valid(labrador):
		labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	GameState.picnic_state.mode = "blanket"
	_clear_touch_holds()
	GameState.reset_picnic_progress(true, true)
	for i in FOOD_IDS.size():
		foods[FOOD_IDS[i]].home_pos = FOOD_SPOTS[GameState.picnic_state.slots[i]]
	labrador.speak_welcome_once("picnic.open")
	_set_fruit()
	carried_food = null
	_refused_food_id = ""
	_mira_in_basket = false
	_last_offer = ""
	elephant.reset_state()
	for id in guests:
		if id != "elephant":
			guests[id].reset_guest()
	for f in foods.values():
		f.visible = menu.values().has(f.food_id)
		(f as PicnicFood).return_to_ground(0.25)
	if is_instance_valid(mira):
		mira.global_position = MIRA_SPAWN
		mira.velocity = Vector3.ZERO
		mira.boundary.clear_contact()
	_refresh_replay_visibility()
	AudioManager.play_sfx("flower_bloom", 0.65, 1.15)

func go_home() -> void:
	# Always reachable, even mid-spray, mid-carry, or mid-speech!
	# Put undelivered item cleanly back on blanket (carried_food is not saved as delivered).
	_clear_touch_holds()
	if is_instance_valid(labrador):
		labrador.stop_speech()
	GameState.return_to_home(get_tree())

func _get_picnic_help_cue() -> String:
	if _all_fed():
		return "home.exit"
	if carried_food != null:
		if _refused_food_id == carried_food.food_id:
			return "picnic.return"
		return "picnic.carry"
	return "picnic.pick"

# ---------------------------------------------------------------------------
# WORD-FREE CHILD HUD (Home, Replay, Labrador, Parent Gear, Touch D-Pad)
# ---------------------------------------------------------------------------
func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "PicnicHUD"
	hud_layer.layer = 10
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_layer)

	# 1. Top-Left: Always-reachable Home button (identical position & style to Rescue!)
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

	# 2. Top-Left beside Home: Pictorial Replay button (shown after all four deliveries, resets picnic only)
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
	replay_btn.pressed.connect(replay_picnic)
	replay_btn.visible = false
	hud_layer.add_child(replay_btn)

	# 3. Top-Right: Labrador 2D portrait help button + compact icon-only Adult Parent Controls!
	labrador = LabradorGuide.new()
	labrador.anchor_left = 1.0
	labrador.anchor_right = 1.0
	labrador.anchor_top = 0.0
	labrador.anchor_bottom = 0.0
	labrador.offset_left = -196
	labrador.offset_right = -100
	labrador.offset_top = 18
	labrador.offset_bottom = 114
	labrador.help_provider = _get_picnic_help_cue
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

	# 4. Bottom-Right: Touch & visual Arrow D-Pad (far from Home & Labrador!)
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

func _on_labrador_help_requested(cue_id: String, _has_audio: bool) -> void:
	# When Mira deliberately asks Labrador for help after a refusal, respond once on the basket
	# without ever revealing which food is right!
	if cue_id == "picnic.return":
		_pulse_basket_visual(true)

func _pulse_basket_visual(show_glow: bool) -> void:
	_basket_wiggle_timer = 0.65
	if vfx:
		var col := Color(1.0, 0.88, 0.36, 0.90) if show_glow else Color(1.0, 0.92, 0.56, 0.78)
		vfx.spawn_ring(Vector3(BASKET_POS.x, 0.06, BASKET_POS.z), col, 0.45, 1.65, 0.65)

func _process(delta: float) -> void:
	if _basket_wiggle_timer > 0.0 and is_instance_valid(_basket_node):
		_basket_wiggle_timer = maxf(0.0, _basket_wiggle_timer - delta)
		if GameState.reduced_motion:
			_basket_node.scale = Vector3.ONE * BASKET_SCALE
			_basket_node.rotation_degrees.z = 0.0
		elif _basket_wiggle_timer > 0.0:
			var t := _basket_wiggle_timer / 0.65
			var s := BASKET_SCALE * (1.0 + sin(t * PI) * 0.10)
			_basket_node.scale = Vector3.ONE * s
			_basket_node.rotation_degrees.z = sin(t * TAU * 2.0) * 6.0
		else:
			_basket_node.scale = Vector3.ONE * BASKET_SCALE
			_basket_node.rotation_degrees.z = 0.0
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
		{"t": "Chơi lại", "c": Color(0.24, 0.52, 0.88), "cb": func(): _toggle_parent_menu(); replay_picnic()},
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
