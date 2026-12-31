extends Node3D

# Rainbow Train Carriage — uses Kenney Train Kit GLB (CC0 1.0) with a clear front door,
# rule-specific matching cue (color+pattern, shape emblem, or relative door size),
# hinged door opening animation, and a bright front window seat for a waving rabbit!

const Props := preload("res://activities/train/train_props.gd")

const MODEL_A := "res://activities/train/assets/train-locomotive-passenger-a.glb"
const MODEL_B := "res://activities/train/assets/train-locomotive-passenger-b.glb"
const CARRIAGE_SCALE := 1.45

var slot_index: int = 0
var rule_id: String = "color"
var target_trait: String = ""
var occupied: bool = false
var seated_passenger: Node3D = null

var _model_node: Node3D
var _door_pivot: Node3D
var _door_panel: MeshInstance3D
var _frame_node: Node3D
var _mat_node: MeshInstance3D
var _window_seat: Node3D
var _window_frame: Node3D
var _mismatch_timer: float = 0.0
var _door_open_amount: float = 0.0
var _door_target_open: float = 0.0
var _glow_lamp_mat: StandardMaterial3D

func setup(p_slot: int, p_rule: String, p_trait: String) -> void:
	slot_index = p_slot
	rule_id = p_rule
	target_trait = p_trait
	name = "Carriage_%d_%s" % [p_slot, p_trait]

	# Use Kenney Train Kit passenger carriage rotated along X so its broad side faces Mira (+Z)
	var model_path := MODEL_A if p_slot == 0 else MODEL_B
	var packed := load(model_path) as PackedScene
	if packed:
		_model_node = packed.instantiate() as Node3D
		_model_node.scale = Vector3.ONE * CARRIAGE_SCALE
		_model_node.rotation.y = PI * 0.5
		add_child(_model_node)

	_build_window_bay()
	_build_door_and_cue()
	apply_rule_visual(p_rule, p_trait)

func _build_window_bay() -> void:
	# Bright front-facing observation window on the right side of the carriage face (+Z)
	# so a seated rabbit is unmistakably visible waving behind the window!
	_window_frame = Node3D.new()
	_window_frame.name = "WindowBay"
	_window_frame.position = Vector3(0.74, 1.38, 0.96)
	add_child(_window_frame)

	# Warm lit interior backdrop behind the seated rabbit (stays crisp & unclipped on WebGL!)
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.22, 1.04, 0.10)
	back.mesh = bm
	_glow_lamp_mat = StandardMaterial3D.new()
	_glow_lamp_mat.albedo_color = Color("28445a")
	_glow_lamp_mat.emission_enabled = true
	_glow_lamp_mat.emission = Color("f1ad5e")
	_glow_lamp_mat.emission_energy_multiplier = 0.035
	back.material_override = _glow_lamp_mat
	back.position = Vector3(0.0, 0.0, -0.10)
	_window_frame.add_child(back)

	# Window sill & golden-wood trim border (leaves center completely open for the waving rabbit!)
	var frame_mat := Props.make_solid_material(Color(0.68, 0.50, 0.22), 0.48)
	for bar in [
		[Vector3(0.0, 0.52, 0.06), Vector3(1.32, 0.10, 0.16)],
		[Vector3(0.0, -0.52, 0.06), Vector3(1.36, 0.12, 0.22)],
		[Vector3(-0.62, 0.0, 0.06), Vector3(0.10, 1.04, 0.16)],
		[Vector3(0.62, 0.0, 0.06), Vector3(0.10, 1.04, 0.16)],
	]:
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = bar[1]
		m.mesh = bx
		m.material_override = frame_mat
		m.position = bar[0]
		_window_frame.add_child(m)

	# Seat anchor inside the window bay so the rabbit's head, torso & waving paws frame cleanly!
	_window_seat = Node3D.new()
	_window_seat.name = "WindowSeat"
	_window_seat.position = Vector3(0.0, -0.46, 0.06)
	_window_frame.add_child(_window_seat)

func _build_door_and_cue() -> void:
	_frame_node = Node3D.new()
	_frame_node.name = "DoorAssembly"
	_frame_node.position = Vector3(-0.68, 0.12, 0.90)
	add_child(_frame_node)

	_door_pivot = Node3D.new()
	_door_pivot.name = "DoorPivot"
	_frame_node.add_child(_door_pivot)

	_door_panel = MeshInstance3D.new()
	_door_panel.name = "DoorPanel"
	_door_pivot.add_child(_door_panel)

	# Ground boarding mat right in front of the door on the platform
	_mat_node = MeshInstance3D.new()
	_mat_node.name = "BoardingMat"
	var mm := BoxMesh.new()
	mm.size = Vector3(1.32, 0.12, 0.48)
	_mat_node.mesh = mm
	_mat_node.position = Vector3(-0.68, 0.06, 1.16)
	_mat_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mat_node)

func apply_rule_visual(p_rule: String, p_trait: String) -> void:
	rule_id = p_rule
	target_trait = p_trait
	occupied = false
	seated_passenger = null
	_door_target_open = 0.0
	_door_open_amount = 0.0
	_door_pivot.rotation.y = 0.0
	_mismatch_timer = 0.0

	# Clear previous door frame trim & emblem children
	for c in _frame_node.get_children():
		if c != _door_pivot:
			c.queue_free()
	for c in _door_panel.get_children():
		c.queue_free()
	for c in _mat_node.get_children():
		c.queue_free()

	var door_w := 1.26
	var door_h := 1.82
	var mat_scale := Vector3.ONE
	var door_mat: StandardMaterial3D
	var face_mat: StandardMaterial3D = null

	if rule_id == "color":
		door_mat = Props.make_pattern_material(target_trait, 0.38)
		face_mat = door_mat
	elif rule_id == "shape":
		door_mat = Props.make_solid_material(Props.SHAPE_BASE_COLOR, 0.42)
		face_mat = Props.make_pattern_material(target_trait, 0.35)
	else:
		# Size mode: identical color and plain door shape; ONLY relative door size differs!
		door_mat = Props.make_solid_material(Props.SIZE_BASE_COLOR, 0.42)
		if target_trait == "small":
			door_w = 0.72
			door_h = 1.00
			mat_scale = Vector3(0.68, 1.0, 0.72)
		else:
			door_w = 1.36
			door_h = 1.92
			mat_scale = Vector3(1.24, 1.0, 1.18)

	# Hinged wooden carriage door panel with brass knob and tasteful framed inset emblem!
	_door_pivot.position = Vector3(-door_w * 0.5, 0.0, 0.02)
	# Reuse Kenney's actual wooden door leaf. Center it about the hinge assembly.
	var wall := preload("res://activities/treehouse/assets/wallWoodDoor.glb").instantiate()
	var leaf := wall.find_child("door", true, false) as MeshInstance3D
	_door_panel.mesh = leaf.mesh
	wall.free()
	var size := _door_panel.mesh.get_aabb().size
	var basis := Basis(Vector3.UP, PI / 2).scaled(Vector3(door_w / size.z, door_h / size.y, 0.1 / size.x))
	_door_panel.transform = Transform3D(basis, Vector3(door_w / 2, door_h / 2, 0) - basis * _door_panel.mesh.get_aabb().get_center())
	_door_panel.material_override = door_mat if rule_id == "size" else Props.make_solid_material(Color("315256"))
	var details := Node3D.new()
	_door_panel.add_child(details)
	details.transform = _door_panel.transform.affine_inverse().translated_local(Vector3(door_w / 2, door_h / 2, 0))

	# One brass porthole per door. Keep the step below it quiet.
	var port := MeshInstance3D.new()
	var ring := TorusMesh.new()
	var radius := minf(door_w * 0.44, door_h * 0.31)
	ring.outer_radius = radius
	ring.inner_radius = radius * 0.80
	port.mesh = ring
	port.rotation.x = PI / 2
	port.position = Vector3(0, door_h * 0.105, 0.095)
	port.material_override = Props.make_solid_material(Color("dbb271"), 0.5)
	details.add_child(port)
	var glass := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius * 0.89
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	glass.mesh = disc
	glass.rotation.x = PI / 2
	glass.position = port.position
	if rule_id != "size":
		var q := QuadMesh.new()
		q.size = Vector2.ONE * radius * 1.84
		glass.mesh = q
		glass.rotation.x = 0
		var label := Props.get_pattern_texture(target_trait).get_image()
		for y in label.get_height():
			for x in label.get_width():
				if Vector2(x, y).distance_to(Vector2(64,64)) > 62:
					label.set_pixel(x, y, Color.TRANSPARENT)
		face_mat.albedo_texture = ImageTexture.create_from_image(label)
		face_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	else:
		face_mat = Props.make_solid_material(Color("acd5da"))
	glass.material_override = face_mat
	details.add_child(glass)

	# Matte brass carriage door knob
	var knob := MeshInstance3D.new()
	var ks := SphereMesh.new()
	ks.radius = 0.065
	ks.height = 0.13
	knob.mesh = ks
	knob.material_override = Props.make_solid_material(Color(0.86, 0.70, 0.28), 0.42, 0.25)
	knob.position = Vector3(door_w * 0.32, -door_h * 0.23, 0.08)
	details.add_child(knob)

	# Warm dark-oak arched carriage door frame surround
	var trim_mat := Props.make_solid_material(Color(0.38, 0.26, 0.16), 0.78)
	var top_bar := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(door_w + 0.20, 0.13, 0.16)
	top_bar.mesh = tb
	top_bar.material_override = trim_mat
	top_bar.position = Vector3(0.0, door_h + 0.06, 0.02)
	_frame_node.add_child(top_bar)

	for sx in [-1.0, 1.0]:
		var side_bar := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.11, door_h + 0.06, 0.16)
		side_bar.mesh = sb
		side_bar.material_override = trim_mat
		side_bar.position = Vector3(sx * (door_w * 0.5 + 0.055), door_h * 0.5, 0.02)
		_frame_node.add_child(side_bar)

	# Subtle bordered welcome mat on the oak platform
	_mat_node.scale = mat_scale
	_mat_node.material_override = Props.make_solid_material(Color("b58955"))
	_mat_node.visible = true

	# Tint window lamp softly warm
	if _glow_lamp_mat:
		_glow_lamp_mat.emission_energy_multiplier = 0.035

func get_door_world_pos() -> Vector3:
	return to_global(Vector3(-0.68, 0.0, 1.56))

func get_window_seat_node() -> Node3D:
	return _window_seat

func set_illuminated(active: bool) -> void:
	if _glow_lamp_mat:
		_glow_lamp_mat.emission_energy_multiplier = 0.52 if active else (0.28 if occupied else 0.035)

func set_mat_visible(vis: bool) -> void:
	if _mat_node:
		_mat_node.visible = vis

func play_soft_mismatch() -> void:
	# Gentle, blame-free door response — no buzzer, no red X, no answer hint!
	_mismatch_timer = 0.42

func seat_passenger(passenger: Node3D) -> bool:
	if occupied:
		return false
	occupied = true
	seated_passenger = passenger
	_door_target_open = 1.0
	if _glow_lamp_mat:
		_glow_lamp_mat.emission_energy_multiplier = 0.28
	if passenger.has_method("board_into_window"):
		passenger.board_into_window(_window_seat)
	# Close door gently after boarding so the train is tidy and ready for departure
	var tw := create_tween()
	tw.tween_interval(0.95)
	tw.tween_callback(func():
		_door_target_open = 0.0
	)
	return true

func _process(delta: float) -> void:
	# Smooth door hinge animation (instant snap in reduced motion)
	if GameState.reduced_motion:
		_door_open_amount = _door_target_open
	else:
		_door_open_amount = lerpf(_door_open_amount, _door_target_open, clampf(delta * 8.0, 0.0, 1.0))
	if _door_pivot:
		_door_pivot.rotation.y = -_door_open_amount * 1.18

	# Soft mismatch wiggle (suppressed in reduced motion)
	if _mismatch_timer > 0.0:
		_mismatch_timer = maxf(0.0, _mismatch_timer - delta)
		if _frame_node:
			if GameState.reduced_motion or _mismatch_timer <= 0.0:
				_frame_node.position.x = -0.68
			else:
				_frame_node.position.x = -0.68 + sin(_mismatch_timer * 28.0) * 0.055
