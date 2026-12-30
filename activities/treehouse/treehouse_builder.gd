extends Node3D

# Modular 3D Treehouse builder & visual manager using CC0 Kenney Fantasy Town Kit +
# Kenney Platformer Kit + existing Quaternius tree & Golden Rabbit resident.
# - Stable timber support frame so any of the 24 placement orders looks plausible.
# - 4 separable parts: platform, ladder, window, roof (with silhouette ghosts & ground guides).
# - 3 reusable decorations: planter, bunting, lantern (swappable at porch spot).
# - Lived-in finish: warm glowing window light + Golden Rabbit playing supplied clips only.

const ASSET_DIR := "res://activities/treehouse/assets/"

const TREEHOUSE_POS := Vector3(3.15, 0.0, -1.65)
const DECK_Y := 1.75
const UNIT := 2.10

const SUPPLY_POS := {
	"platform": Vector3(-5.15, 0.0, -1.95),
	"ladder": Vector3(-2.55, 0.0, -1.95),
	"window": Vector3(-5.15, 0.0, 0.55),
	"roof": Vector3(-2.55, 0.0, 0.55),
}

const APPROACH_POS := {
	"platform": Vector3(0.75, 0.0, -1.55),
	"ladder": Vector3(2.15, 0.0, 0.65),
	"window": Vector3(4.30, 0.0, 0.65),
	"roof": Vector3(5.55, 0.0, -1.55),
}

const DECOR_STAND_POS := {
	"planter": Vector3(-5.15, 0.0, 3.65),
	"bunting": Vector3(-3.05, 0.0, 3.65),
	"lantern": Vector3(-0.95, 0.0, 3.65),
}

const PORCH_DECOR_POS := Vector3(3.15, 0.0, 2.55)
const RESIDENT_POS := Vector3(6.15, 0.0, 0.85)

var _frame_root: Node3D
var _socket_ghosts: Dictionary = {} # part_id -> Node3D
var _socket_placed: Dictionary = {} # part_id -> Node3D
var _socket_pads: Dictionary = {} # part_id -> MeshInstance3D
var _socket_guides: Dictionary = {} # part_id -> Node3D
var _socket_target_xf: Dictionary = {} # part_id -> Transform3D (global)
var _supply_nodes: Dictionary = {} # part_id -> Node3D
var _supply_pads: Dictionary = {} # part_id -> MeshInstance3D
var _decor_stand_nodes: Dictionary = {} # decor_id -> Node3D
var _decor_porch_nodes: Dictionary = {} # decor_id -> Node3D
var _porch_pad: MeshInstance3D

var _window_glow_mesh: MeshInstance3D
var _window_light: OmniLight3D
var _resident_root: Node3D
var _resident_anim: AnimationPlayer
var _resident_clips: Dictionary = {}
var _resident_serial: int = 0

var _ghost_mat: StandardMaterial3D
var _ghost_pulse_mat: StandardMaterial3D
var _pad_mat_empty: StandardMaterial3D
var _pad_mat_done: StandardMaterial3D
var _pad_mat_decor: StandardMaterial3D
var _pad_rim_mat: StandardMaterial3D
var _pad_emblem_mat: StandardMaterial3D
var _pad_emblem_done_mat: StandardMaterial3D
var _porch_rim_mat: StandardMaterial3D
var _guide_mat: StandardMaterial3D
var _socket_emblems: Dictionary = {} # part_id -> Node3D
var _porch_pulse_ring: MeshInstance3D

var _snap_tweens: Array[Dictionary] = []
var _wiggle_timers: Dictionary = {} # part_id -> float
var _help_pulse_timer: float = 0.0
var _help_pulse_mode: String = "" # "supply" | "sockets" | "decor"
var _time: float = 0.0

func _ready() -> void:
	_init_materials()
	_build_support_tree_and_frame()
	_build_sockets_and_guides()
	_build_supply_yard()
	_build_decorations()
	_build_lived_in_finish()

func _init_materials() -> void:
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(0.84, 0.94, 1.0, 0.28)
	_ghost_mat.emission_enabled = true
	_ghost_mat.emission = Color(0.62, 0.86, 1.0)
	_ghost_mat.emission_energy_multiplier = 0.24
	_ghost_mat.roughness = 0.45

	_ghost_pulse_mat = _ghost_mat.duplicate() as StandardMaterial3D
	_ghost_pulse_mat.albedo_color = Color(1.0, 0.95, 0.62, 0.52)
	_ghost_pulse_mat.emission = Color(1.0, 0.88, 0.36)
	_ghost_pulse_mat.emission_energy_multiplier = 0.95

	_pad_mat_empty = StandardMaterial3D.new()
	_pad_mat_empty.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad_mat_empty.albedo_color = Color(0.99, 0.95, 0.82)

	_pad_mat_done = StandardMaterial3D.new()
	_pad_mat_done.albedo_color = Color(0.56, 0.78, 0.48, 0.42)
	_pad_mat_done.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_pad_rim_mat = StandardMaterial3D.new()
	_pad_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad_rim_mat.albedo_color = Color(0.32, 0.19, 0.10)

	_pad_emblem_mat = StandardMaterial3D.new()
	_pad_emblem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad_emblem_mat.albedo_color = Color(0.24, 0.13, 0.06)

	_pad_emblem_done_mat = StandardMaterial3D.new()
	_pad_emblem_done_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad_emblem_done_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pad_emblem_done_mat.albedo_color = Color(0.24, 0.44, 0.22, 0.45)

	_pad_mat_decor = StandardMaterial3D.new()
	_pad_mat_decor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad_mat_decor.albedo_color = Color(0.99, 0.86, 0.91)

	_porch_rim_mat = StandardMaterial3D.new()
	_porch_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_porch_rim_mat.albedo_color = Color(0.76, 0.30, 0.46)

	_guide_mat = StandardMaterial3D.new()
	_guide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_guide_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_guide_mat.albedo_color = Color(0.98, 0.88, 0.46, 0.82)

func _load_glb(filename: String) -> Node3D:
	var path := ASSET_DIR + filename
	if not ResourceLoader.exists(path):
		return Node3D.new()
	var packed := load(path) as PackedScene
	if packed == null:
		return Node3D.new()
	return packed.instantiate() as Node3D

func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_material_recursive(c, mat)

func _build_support_tree_and_frame() -> void:
	_frame_root = Node3D.new()
	_frame_root.name = "TreehouseFrame"
	_frame_root.position = TREEHOUSE_POS
	add_child(_frame_root)

	# Reused lush Quaternius tree cradling the treehouse from behind/right (never blocks camera!)
	if ResourceLoader.exists("res://assets/quaternius/CommonTree_3.gltf"):
		var tree_packed := load("res://assets/quaternius/CommonTree_3.gltf") as PackedScene
		if tree_packed:
			var tree := tree_packed.instantiate() as Node3D
			tree.name = "HostTree"
			tree.position = Vector3(2.35, 0.0, -2.15)
			tree.scale = Vector3.ONE * 1.28
			tree.rotation.y = 0.45
			_frame_root.add_child(tree)

	# Stable timber stilt frame (4 lower stilts + 4 upper corner posts + back/side cabin walls)
	# so ANY placement order of platform, ladder, window, and roof looks structurally solid!
	var half := UNIT * 0.48
	for sx in [-half, half]:
		for sz in [-half, half]:
			var stilt := _load_glb("pillarWood.glb")
			stilt.position = Vector3(sx, 0.0, sz)
			stilt.scale = Vector3(1.45, DECK_Y, 1.45)
			_frame_root.add_child(stilt)

			var upper := _load_glb("pillarWood.glb")
			upper.position = Vector3(sx, DECK_Y, sz)
			upper.scale = Vector3(1.25, UNIT, 1.25)
			_frame_root.add_child(upper)

	# Horizontal deck support beams (thin outer frame so placing the platform planks clearly fills the floor!)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.48, 0.31, 0.18)
	beam_mat.roughness = 0.78
	for bz in [-half, half]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(UNIT + 0.18, 0.14, 0.16)
		beam.mesh = bm
		beam.material_override = beam_mat
		beam.position = Vector3(0.0, DECK_Y - 0.06, bz)
		_frame_root.add_child(beam)
	for bx in [-half, half]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.16, 0.14, UNIT + 0.18)
		beam.mesh = bm
		beam.material_override = beam_mat
		beam.position = Vector3(bx, DECK_Y - 0.06, 0.0)
		_frame_root.add_child(beam)

	# Back wall (-Z), Right wall (+X), Left doorway wall (-X) — leaves Front wall (+Z) open for the Window!
	# Note: Kenney Fantasy Town wallWood.glb sits at local x = -0.45 facing X.
	var back_wall := _load_glb("wallWood.glb")
	back_wall.position = Vector3(0.0, DECK_Y, 0.0)
	back_wall.rotation_degrees.y = -90.0
	back_wall.scale = Vector3.ONE * UNIT
	_frame_root.add_child(back_wall)

	var left_wall := _load_glb("wallWoodDoor.glb")
	left_wall.position = Vector3(0.0, DECK_Y, 0.0)
	left_wall.rotation_degrees.y = 0.0
	left_wall.scale = Vector3.ONE * UNIT
	_frame_root.add_child(left_wall)

	var right_wall := _load_glb("wallWood.glb")
	right_wall.position = Vector3(0.0, DECK_Y, 0.0)
	right_wall.rotation_degrees.y = 180.0
	right_wall.scale = Vector3.ONE * UNIT
	_frame_root.add_child(right_wall)

	# Ground-level solid collision box around the stilts so Mira walks around the base smoothly
	var col_body := StaticBody3D.new()
	col_body.name = "TreehouseBaseCollider"
	col_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(UNIT + 0.15, 2.8, UNIT + 0.15)
	cs.shape = box
	cs.position = Vector3(0.0, 1.4, 0.0)
	col_body.add_child(cs)
	_frame_root.add_child(col_body)

func create_part_visual(part_id: String, for_carry: bool = false) -> Node3D:
	var wrapper := Node3D.new()
	wrapper.name = "PartVisual_" + part_id
	match part_id:
		"platform":
			var p := _load_glb("planks.glb")
			# Give platform a warm honey-oak deck + slight thickness so it reads unmistakably!
			p.scale = Vector3(UNIT, 2.4, UNIT) if not for_carry else Vector3(0.56, 1.6, 0.56)
			wrapper.add_child(p)
		"ladder":
			var inner := Node3D.new()
			var lad := _load_glb("ladderLong.glb")
			# Center ladderLong.glb pivot (measured AABB pos=(0.05, 0.0, -0.69), size=(0.08, 2.0, 0.38))
			lad.position = Vector3(-0.09, 0.0, 0.50)
			inner.add_child(lad)
			# Rotate so rungs face +Z (toward the camera) and tilt gently toward the deck!
			inner.rotation_degrees.y = 90.0
			if for_carry:
				inner.scale = Vector3.ONE * 0.36
				inner.rotation_degrees = Vector3(0.0, 90.0, 18.0)
			else:
				inner.scale = Vector3(1.55, 1.04, 1.75)
			wrapper.add_child(inner)
		"window":
			var inner := Node3D.new()
			var win := _load_glb("wallWoodWindowRound.glb")
			# Center the wall panel at local origin (native panel sits at x = -0.45)
			win.position = Vector3(0.45, 0.0, 0.0)
			inner.add_child(win)
			# Face +Z toward camera
			inner.rotation_degrees.y = 90.0
			if for_carry:
				inner.scale = Vector3.ONE * 0.46
				inner.position = Vector3(0.0, -0.18, 0.0)
			else:
				inner.scale = Vector3.ONE * UNIT
			wrapper.add_child(inner)
		"roof":
			var r := _load_glb("roofHighGableDetail.glb")
			r.rotation_degrees.y = 90.0
			if for_carry:
				r.scale = Vector3.ONE * 0.44
				r.position = Vector3(0.0, 0.08, 0.0)
			else:
				r.scale = Vector3(UNIT * 1.08, UNIT * 0.96, UNIT * 1.08)
			wrapper.add_child(r)
	return wrapper

func _part_installed_local_transform(part_id: String) -> Transform3D:
	var xf := Transform3D.IDENTITY
	match part_id:
		"platform":
			xf.origin = Vector3(0.0, DECK_Y + 0.01, 0.0)
		"ladder":
			# Leans cleanly from ground in front-left up to the deck front edge
			xf.origin = Vector3(-0.62, 0.0, UNIT * 0.56 + 0.36)
			xf.basis = Basis.from_euler(Vector3(-0.24, 0.0, 0.0))
		"window":
			# Front wall (+Z face) of the cabin
			xf.origin = Vector3(0.0, DECK_Y, UNIT * 0.46)
		"roof":
			# Crowns the top of the cabin
			xf.origin = Vector3(0.0, DECK_Y + UNIT - 0.04, 0.0)
	return xf

func _build_sockets_and_guides() -> void:
	for part_id in ["platform", "ladder", "window", "roof"]:
		var local_xf := _part_installed_local_transform(part_id)

		# 1. Glowing translucent silhouette in the exact target pose
		var ghost := create_part_visual(part_id, false)
		ghost.name = "Ghost_" + part_id
		ghost.transform = local_xf
		_apply_material_recursive(ghost, _ghost_mat)
		_frame_root.add_child(ghost)
		_socket_ghosts[part_id] = ghost

		# 2. Installed solid part (hidden until placed)
		var placed := create_part_visual(part_id, false)
		placed.name = "Placed_" + part_id
		placed.transform = local_xf
		placed.visible = false
		_frame_root.add_child(placed)
		_socket_placed[part_id] = placed
		_socket_target_xf[part_id] = Transform3D(local_xf.basis, TREEHOUSE_POS + local_xf.origin)

		# 3. Reachable ground-level approach pad with distinct high-contrast part silhouette
		var pad := _create_rimmed_pad(APPROACH_POS[part_id], 0.68, _pad_mat_empty, _pad_rim_mat)
		pad.name = "ApproachPad_" + part_id
		add_child(pad)
		_socket_pads[part_id] = pad

		var emblem := _create_part_pad_silhouette(part_id)
		emblem.name = "PadSilhouette_" + part_id
		emblem.position = Vector3(APPROACH_POS[part_id].x, 0.068, APPROACH_POS[part_id].z)
		add_child(emblem)
		_socket_emblems[part_id] = emblem

		# 4. Minimal non-cluttering visual tether for elevated sockets (ladder meets ground directly)
		var guide := _create_socket_guide(part_id, APPROACH_POS[part_id], TREEHOUSE_POS + local_xf.origin)
		add_child(guide)
		_socket_guides[part_id] = guide

func _create_ground_pad(pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.06
	cyl.height = 0.055
	cyl.radial_segments = 24
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = Vector3(pos.x, 0.028, pos.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _create_rimmed_pad(pos: Vector3, radius: float, face_mat: Material, rim_mat: Material) -> MeshInstance3D:
	var face := _create_ground_pad(pos, radius, face_mat)
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = radius + 0.075
	rcyl.bottom_radius = radius + 0.095
	rcyl.height = 0.042
	rcyl.radial_segments = 28
	rim.mesh = rcyl
	rim.material_override = rim_mat
	rim.position = Vector3(0.0, -0.008, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(rim)
	return face

func _add_emblem_box(parent: Node3D, sz: Vector3, pos: Vector3, rot_y: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _pad_emblem_mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _create_part_pad_silhouette(part_id: String) -> Node3D:
	# Bold, flat, high-contrast dark-espresso part silhouettes readable on 844x390 phone screens!
	var root := Node3D.new()
	var h := 0.024
	match part_id:
		"platform":
			# Wide wooden plank deck (3 horizontal boards with clear gaps)
			for z_off in [-0.24, 0.0, 0.24]:
				_add_emblem_box(root, Vector3(0.86, h, 0.16), Vector3(0.0, 0.0, z_off))
			# Two vertical cross-battens tying the planks into a recognizable deck
			_add_emblem_box(root, Vector3(0.10, h * 0.9, 0.68), Vector3(-0.28, -0.002, 0.0))
			_add_emblem_box(root, Vector3(0.10, h * 0.9, 0.68), Vector3(0.28, -0.002, 0.0))
		"ladder":
			# Tall twin rails + 4 crisp horizontal rungs
			_add_emblem_box(root, Vector3(0.10, h, 0.86), Vector3(-0.21, 0.0, 0.0))
			_add_emblem_box(root, Vector3(0.10, h, 0.86), Vector3(0.21, 0.0, 0.0))
			for z_off in [-0.30, -0.10, 0.10, 0.30]:
				_add_emblem_box(root, Vector3(0.42, h, 0.085), Vector3(0.0, 0.0, z_off))
		"window":
			# Cabin window frame with crisp 4-pane mullion cross
			_add_emblem_box(root, Vector3(0.76, h, 0.11), Vector3(0.0, 0.0, -0.32))
			_add_emblem_box(root, Vector3(0.76, h, 0.11), Vector3(0.0, 0.0, 0.32))
			_add_emblem_box(root, Vector3(0.11, h, 0.72), Vector3(-0.32, 0.0, 0.0))
			_add_emblem_box(root, Vector3(0.11, h, 0.72), Vector3(0.32, 0.0, 0.0))
			# Center mullion cross
			_add_emblem_box(root, Vector3(0.08, h, 0.62), Vector3(0.0, 0.0, 0.0))
			_add_emblem_box(root, Vector3(0.62, h, 0.08), Vector3(0.0, 0.0, 0.0))
		"roof":
			# Bold pitched triangular gable roof silhouette (PrismMesh laid flat pointing -Z / up-screen!)
			var mi := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.left_to_right = 0.5
			prism.size = Vector3(0.92, 0.62, h)
			mi.mesh = prism
			mi.material_override = _pad_emblem_mat
			mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			mi.position = Vector3(0.0, 0.0, 0.02)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	return root

func _create_socket_guide(part_id: String, pad_pos: Vector3, socket_pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Guide_" + part_id
	if part_id == "ladder":
		# Ladder silhouette reaches directly to ground beside its pad — no extra guide clutter needed!
		return root

	var target_pt := socket_pos
	match part_id:
		"platform":
			target_pt = TREEHOUSE_POS + Vector3(-UNIT * 0.52, DECK_Y, 0.0)
		"window":
			target_pt = TREEHOUSE_POS + Vector3(0.75, DECK_Y + 0.85, UNIT * 0.48)
		"roof":
			target_pt = TREEHOUSE_POS + Vector3(UNIT * 0.56, DECK_Y + UNIT + 0.12, 0.0)

	# Subtle 4-bead dotted arc rising cleanly from the pad edge to the elevated socket (zero thick overlapping rods!)
	var start_pt := Vector3(pad_pos.x, 0.28, pad_pos.z)
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.075
	bead_mesh.height = 0.15
	bead_mesh.radial_segments = 10
	bead_mesh.rings = 6
	for step_i in range(1, 5):
		var u := float(step_i) / 4.0
		var bp := start_pt.lerp(target_pt, u)
		var bead := MeshInstance3D.new()
		bead.mesh = bead_mesh
		bead.material_override = _guide_mat
		bead.position = bp
		bead.scale = Vector3.ONE * (1.25 if step_i == 4 else 0.88)
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bead)
	return root

func _build_supply_yard() -> void:
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.84, 0.72, 0.52, 0.75)
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for part_id in SUPPLY_POS.keys():
		var pos: Vector3 = SUPPLY_POS[part_id]
		var pad := _create_ground_pad(pos, 0.68, pad_mat)
		pad.name = "SupplyPad_" + part_id
		add_child(pad)
		_supply_pads[part_id] = pad

		var item := Node3D.new()
		item.name = "Supply_" + part_id
		item.position = pos
		var vis := create_part_visual(part_id, false)
		# Scaled cleanly on the grass so each silhouette is unmistakably recognizable at a glance!
		match part_id:
			"platform":
				vis.scale = Vector3.ONE * 0.58
				vis.position = Vector3(0.0, 0.08, 0.0)
			"ladder":
				vis.scale = Vector3.ONE * 0.52
				vis.rotation_degrees = Vector3(-55.0, 12.0, 0.0)
				vis.position = Vector3(0.0, 0.14, 0.32)
			"window":
				vis.scale = Vector3.ONE * 0.52
				vis.position = Vector3(0.0, 0.08, 0.0)
			"roof":
				vis.scale = Vector3.ONE * 0.48
				vis.position = Vector3(0.0, 0.12, 0.0)
		item.add_child(vis)
		add_child(item)
		_supply_nodes[part_id] = item

func create_decor_visual(decor_id: String, for_carry: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "DecorVisual_" + decor_id
	var s := 0.52 if for_carry else 1.0
	match decor_id:
		"planter":
			var crate := _load_glb("crate.glb")
			crate.position = Vector3(-0.50, 0.0, 0.50)
			var cwrap := Node3D.new()
			cwrap.add_child(crate)
			cwrap.scale = Vector3(1.15, 0.72, 1.15) * s
			root.add_child(cwrap)

			var flw := _load_glb("flowers.glb")
			flw.position = Vector3(-0.54, 0.0, 0.50)
			var fwrap := Node3D.new()
			fwrap.add_child(flw)
			fwrap.position = Vector3(0.0, 0.34 * s, 0.0)
			fwrap.scale = Vector3.ONE * 1.25 * s
			root.add_child(fwrap)
		"bunting":
			var pole := _load_glb("pillarWood.glb")
			pole.scale = Vector3(0.55, 1.25, 0.55) * s
			root.add_child(pole)
			var b1 := _load_glb("bannerRed.glb")
			b1.position = Vector3(0.32 * s, 0.25 * s, 0.0)
			b1.rotation_degrees.y = 90.0
			b1.scale = Vector3.ONE * 0.95 * s
			root.add_child(b1)
			var b2 := _load_glb("bannerGreen.glb")
			b2.position = Vector3(-0.32 * s, 0.25 * s, 0.0)
			b2.rotation_degrees.y = 90.0
			b2.scale = Vector3.ONE * 0.95 * s
			root.add_child(b2)
		"lantern":
			var lan := _load_glb("lantern.glb")
			lan.scale = Vector3.ONE * 0.88 * s
			root.add_child(lan)
			# Warm golden lantern glow sphere
			var bulb := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.14 * s
			sph.height = 0.28 * s
			bulb.mesh = sph
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(1.0, 0.92, 0.45)
			bmat.emission_enabled = true
			bmat.emission = Color(1.0, 0.84, 0.32)
			bmat.emission_energy_multiplier = 2.0
			bulb.material_override = bmat
			bulb.position = Vector3(0.0, 1.05 * s, 0.0)
			root.add_child(bulb)
	return root

func _build_decorations() -> void:
	# Porch decoration target pad (warm rose rim + subtle center diamond so it reads distinctly as decor!)
	_porch_pad = _create_rimmed_pad(PORCH_DECOR_POS, 0.64, _pad_mat_decor, _porch_rim_mat)
	_porch_pad.name = "PorchDecorPad"
	add_child(_porch_pad)

	_porch_pulse_ring = MeshInstance3D.new()
	_porch_pulse_ring.name = "PorchHelpRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.76
	torus.outer_radius = 0.90
	torus.rings = 24
	torus.ring_segments = 8
	_porch_pulse_ring.mesh = torus
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.76, 0.34)
	_porch_pulse_ring.material_override = rmat
	_porch_pulse_ring.position = Vector3(PORCH_DECOR_POS.x, 0.06, PORCH_DECOR_POS.z)
	_porch_pulse_ring.visible = false
	_porch_pulse_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_porch_pulse_ring)

	for decor_id in DECOR_STAND_POS.keys():
		var pos: Vector3 = DECOR_STAND_POS[decor_id]
		var stand_pad := _create_rimmed_pad(pos, 0.54, _pad_mat_decor, _porch_rim_mat)
		stand_pad.name = "DecorStandPad_" + decor_id
		add_child(stand_pad)

		# Reusable choice stand on the grass
		var stand := create_decor_visual(decor_id, false)
		stand.position = pos + Vector3(0.0, 0.05, 0.0)
		add_child(stand)
		_decor_stand_nodes[decor_id] = stand

		# Installed porch decoration (hidden until chosen)
		var porch := create_decor_visual(decor_id, false)
		porch.position = PORCH_DECOR_POS + Vector3(0.0, 0.05, 0.0)
		porch.scale = Vector3.ONE * 1.15
		porch.visible = false
		add_child(porch)
		_decor_porch_nodes[decor_id] = porch

func _build_lived_in_finish() -> void:
	# Warm glowing window interior pane + soft OmniLight3D (turns on when treehouse is complete!)
	_window_glow_mesh = MeshInstance3D.new()
	_window_glow_mesh.name = "WarmWindowGlow"
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.1, 1.1)
	_window_glow_mesh.mesh = quad
	_window_glow_mesh.rotation_degrees.x = 90.0
	_window_glow_mesh.position = Vector3(0.0, DECK_Y + 1.05, UNIT * 0.34)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.90, 0.52)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.84, 0.36)
	wmat.emission_energy_multiplier = 2.2
	_window_glow_mesh.material_override = wmat
	_window_glow_mesh.visible = false
	_frame_root.add_child(_window_glow_mesh)

	_window_light = OmniLight3D.new()
	_window_light.name = "WarmWindowLight"
	_window_light.light_color = Color(1.0, 0.88, 0.52)
	_window_light.light_energy = 1.6
	_window_light.omni_range = 6.5
	_window_light.position = Vector3(0.0, DECK_Y + 1.05, UNIT * 0.72)
	_window_light.visible = false
	_frame_root.add_child(_window_light)

	# Friendly Golden Rabbit resident (approved existing rigged asset; plays supplied clips ONLY!)
	if ResourceLoader.exists("res://assets/models/rabbit_golden.glb"):
		var packed := load("res://assets/models/rabbit_golden.glb") as PackedScene
		if packed:
			_resident_root = packed.instantiate() as Node3D
			_resident_root.name = "TreehouseResidentRabbit"
			_resident_root.position = RESIDENT_POS
			_resident_root.rotation.y = -0.68
			_resident_root.scale = Vector3.ONE * 0.92
			_resident_root.visible = false
			add_child(_resident_root)
			var players := _resident_root.find_children("*", "AnimationPlayer", true, false)
			if not players.is_empty():
				_resident_anim = players[0] as AnimationPlayer
				for clip in _resident_anim.get_animation_list():
					_resident_clips[clip.get_slice("|", clip.count("|"))] = clip
				if _resident_clips.has("Idle_A"):
					var idle_anim := _resident_anim.get_animation(_resident_clips["Idle_A"])
					if idle_anim:
						idle_anim.loop_mode = Animation.LOOP_LINEAR

func sync_from_state(placed_parts: Array[String], active_decor: String, carried_id: String, carried_kind: String) -> void:
	for part_id: String in ["platform", "ladder", "window", "roof"]:
		var is_placed: bool = placed_parts.has(part_id)
		var is_carried: bool = (carried_kind == "part" and carried_id == part_id)
		if _socket_ghosts.has(part_id):
			(_socket_ghosts[part_id] as Node3D).visible = not is_placed
		if _socket_placed.has(part_id):
			(_socket_placed[part_id] as Node3D).visible = is_placed
		if _socket_guides.has(part_id):
			(_socket_guides[part_id] as Node3D).visible = not is_placed
		if _socket_pads.has(part_id):
			(_socket_pads[part_id] as MeshInstance3D).material_override = _pad_mat_done if is_placed else _pad_mat_empty
		if _socket_emblems.has(part_id):
			var emb: Node3D = _socket_emblems[part_id]
			_apply_material_recursive(emb, _pad_emblem_done_mat if is_placed else _pad_emblem_mat)
		if _supply_nodes.has(part_id):
			(_supply_nodes[part_id] as Node3D).visible = (not is_placed) and (not is_carried)
		if _supply_pads.has(part_id):
			(_supply_pads[part_id] as MeshInstance3D).visible = not is_placed

	for decor_id: String in DECOR_STAND_POS.keys():
		var is_active: bool = (active_decor == decor_id)
		var is_carried: bool = (carried_kind == "decor" and carried_id == decor_id)
		if _decor_porch_nodes.has(decor_id):
			(_decor_porch_nodes[decor_id] as Node3D).visible = is_active
		if _decor_stand_nodes.has(decor_id):
			(_decor_stand_nodes[decor_id] as Node3D).visible = (not is_active) and (not is_carried)

	var complete := placed_parts.size() >= 4
	if _window_glow_mesh:
		_window_glow_mesh.visible = complete
	if _window_light:
		_window_light.visible = complete
	if _resident_root:
		var was_vis := _resident_root.visible
		_resident_root.visible = complete
		if complete and not was_vis:
			play_resident_reaction("Cheer")

func play_resident_reaction(clip_short: String = "Cheer") -> void:
	if not is_instance_valid(_resident_anim):
		return
	var target: String = str(_resident_clips.get(clip_short, _resident_clips.get("Waving", "")))
	if target.is_empty():
		return
	_resident_anim.play(target, 0.14)
	_resident_serial += 1
	var my_serial := _resident_serial
	var dur := _resident_anim.get_animation(target).length
	var timer := get_tree().create_timer(maxf(0.8, dur))
	timer.timeout.connect(func():
		if my_serial == _resident_serial and is_instance_valid(_resident_anim):
			var idle_name := str(_resident_clips.get("Idle_A", ""))
			if not idle_name.is_empty():
				_resident_anim.play(idle_name, 0.18)
	)

func start_part_snap(part_id: String, start_global_pos: Vector3, reduced_motion: bool, on_complete: Callable) -> void:
	var placed: Node3D = _socket_placed.get(part_id, null)
	if placed == null:
		if on_complete.is_valid():
			on_complete.call()
		return
	var ghost: Node3D = _socket_ghosts.get(part_id, null)
	if ghost:
		ghost.visible = false
	var guide: Node3D = _socket_guides.get(part_id, null)
	if guide:
		guide.visible = false
	if _socket_pads.has(part_id):
		(_socket_pads[part_id] as MeshInstance3D).material_override = _pad_mat_done

	var target_local := _part_installed_local_transform(part_id)
	placed.visible = true

	if reduced_motion:
		placed.transform = target_local
		placed.scale = Vector3.ONE
		if on_complete.is_valid():
			on_complete.call()
		return

	var start_local := start_global_pos - TREEHOUSE_POS
	placed.position = start_local
	placed.scale = Vector3.ONE * 0.38
	_snap_tweens.append({
		"node": placed,
		"start_pos": start_local,
		"end_pos": target_local.origin,
		"end_basis": target_local.basis,
		"t": 0.0,
		"callback": on_complete,
	})

func cancel_all_effects() -> void:
	for entry in _snap_tweens:
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			n.position = entry["end_pos"]
			n.basis = entry["end_basis"]
			n.scale = Vector3.ONE
	_snap_tweens.clear()
	_wiggle_timers.clear()
	_help_pulse_timer = 0.0
	_help_pulse_mode = ""
	if is_instance_valid(_porch_pulse_ring):
		_porch_pulse_ring.visible = false
		_porch_pulse_ring.scale = Vector3.ONE
	_resident_serial += 1

func trigger_socket_mismatch_wiggle(socket_id: String) -> void:
	_wiggle_timers[socket_id] = 0.45

func trigger_help_pulse(mode: String) -> void:
	_help_pulse_mode = mode
	_help_pulse_timer = 1.4
	if is_instance_valid(_porch_pulse_ring):
		_porch_pulse_ring.visible = (mode == "decor" or mode == "porch_decor")

func get_socket_world_pos(part_id: String) -> Vector3:
	if _socket_target_xf.has(part_id):
		return (_socket_target_xf[part_id] as Transform3D).origin
	return TREEHOUSE_POS + Vector3(0.0, DECK_Y, 0.0)

func _process(delta: float) -> void:
	_time += delta

	# Gentle idle bob on available supply items (respects reduced motion)
	for part_id in _supply_nodes.keys():
		var node: Node3D = _supply_nodes[part_id]
		if not is_instance_valid(node) or not node.visible:
			continue
		var base_pos: Vector3 = SUPPLY_POS[part_id]
		var bob := 0.0 if GameState.reduced_motion else (0.04 + sin(_time * 2.6 + base_pos.x) * 0.04)
		var boost := 1.0
		if _help_pulse_timer > 0.0 and _help_pulse_mode == "supply" and not GameState.reduced_motion:
			boost = 1.0 + sin(_help_pulse_timer * TAU * 2.0) * 0.09
		node.position = Vector3(base_pos.x, bob, base_pos.z)
		node.scale = Vector3.ONE * boost

	# Help pulse on ALL empty sockets equally (never revealing the single correct socket!)
	if _help_pulse_timer > 0.0:
		_help_pulse_timer = maxf(0.0, _help_pulse_timer - delta)
		if _help_pulse_mode == "sockets":
			var use_pulse := _help_pulse_timer > 0.0 and int(_help_pulse_timer * 6.0) % 2 == 0
			for part_id in _socket_ghosts.keys():
				var g: Node3D = _socket_ghosts[part_id]
				if is_instance_valid(g) and g.visible:
					_apply_material_recursive(g, _ghost_pulse_mat if use_pulse else _ghost_mat)
		elif _help_pulse_mode == "decor":
			for decor_id in _decor_stand_nodes.keys():
				var dn: Node3D = _decor_stand_nodes[decor_id]
				if is_instance_valid(dn) and dn.visible and not GameState.reduced_motion:
					var s := 1.0 + sin(_help_pulse_timer * TAU * 2.0) * 0.12 if _help_pulse_timer > 0.0 else 1.0
					dn.scale = Vector3.ONE * s
			if is_instance_valid(_porch_pulse_ring):
				_porch_pulse_ring.visible = _help_pulse_timer > 0.0
		elif _help_pulse_mode == "porch_decor":
			if is_instance_valid(_porch_pulse_ring):
				_porch_pulse_ring.visible = _help_pulse_timer > 0.0
				if not GameState.reduced_motion:
					var rs := 1.0 + sin(_help_pulse_timer * TAU * 2.0) * 0.10
					_porch_pulse_ring.scale = Vector3(rs, 1.0, rs)
		if _help_pulse_timer <= 0.0:
			for part_id in _socket_ghosts.keys():
				var g: Node3D = _socket_ghosts[part_id]
				if is_instance_valid(g):
					_apply_material_recursive(g, _ghost_mat)
			for decor_id in _decor_stand_nodes.keys():
				var dn: Node3D = _decor_stand_nodes[decor_id]
				if is_instance_valid(dn):
					dn.scale = Vector3.ONE
			if is_instance_valid(_porch_pulse_ring):
				_porch_pulse_ring.visible = false
				_porch_pulse_ring.scale = Vector3.ONE

	# Gentle mismatch wiggle on socket silhouette
	for sid in _wiggle_timers.keys().duplicate():
		var rem: float = float(_wiggle_timers[sid]) - delta
		var g: Node3D = _socket_ghosts.get(sid, null)
		if rem <= 0.0:
			_wiggle_timers.erase(sid)
			if is_instance_valid(g):
				g.transform = _part_installed_local_transform(sid)
		else:
			_wiggle_timers[sid] = rem
			if is_instance_valid(g) and not GameState.reduced_motion:
				var base_xf := _part_installed_local_transform(sid)
				g.position = base_xf.origin + Vector3(sin(rem * TAU * 5.0) * 0.09, 0.0, 0.0)

	# Smooth snap animations from carried scale/position into installed pose
	var i := 0
	while i < _snap_tweens.size():
		var entry: Dictionary = _snap_tweens[i]
		var n: Node3D = entry["node"]
		if not is_instance_valid(n):
			_snap_tweens.remove_at(i)
			continue
		entry["t"] = minf(1.0, float(entry["t"]) + delta * 2.4)
		var u := ease(float(entry["t"]), 0.42)
		var p: Vector3 = (entry["start_pos"] as Vector3).lerp(entry["end_pos"] as Vector3, u)
		p.y += sin(float(entry["t"]) * PI) * 0.65
		n.position = p
		n.basis = entry["end_basis"]
		n.scale = Vector3.ONE * lerpf(0.38, 1.0, u)
		if float(entry["t"]) >= 1.0:
			n.position = entry["end_pos"]
			n.scale = Vector3.ONE
			var cb: Callable = entry["callback"]
			_snap_tweens.remove_at(i)
			if cb.is_valid():
				cb.call()
		else:
			i += 1
