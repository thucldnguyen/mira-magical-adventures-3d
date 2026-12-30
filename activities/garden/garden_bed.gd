extends Node3D

# Individual garden soil bed with stable ID, growth state ("empty" | "dry" | "ripe"),
# crop ("carrot" | "corn"), dry->moist soil darkening, sprout unfurling, ripe wiggle,
# and fresh-approach hysteresis so holding still after watering never auto-harvests.

const SOIL_BED_MODEL := "res://activities/garden/models/soil_bed.glb"
const SPROUT_MODEL := "res://activities/garden/models/sprout.glb"
const CARROT_MODEL := "res://assets/models/picnic_m23/carrot.glb"
const CORN_MODEL := "res://assets/models/picnic_m23/corn.glb"

const DRY_SOIL_COLOR := Color(0.64, 0.48, 0.32)
const WET_SOIL_COLOR := Color(0.27, 0.17, 0.09)

const ENTRY_RADIUS := 1.44
const EXIT_RADIUS := 2.04

var bed_id: String = "bed_center"
var growth_state: String = "empty" # "empty" | "dry" | "ripe"
var crop_id: String = ""           # "" | "carrot" | "corn"
var mira_in_zone: bool = false

# Visual growth transition timer (durable state is already saved as "ripe" before this finishes!)
var is_watering_visual: bool = false
var _water_t: float = 0.0
var _time: float = 0.0

var _soil_mat: StandardMaterial3D
var _sprout_node: Node3D
var _crop_root: Node3D
var _crop_mesh: Node3D
var _dew_glints: Array[MeshInstance3D] = []

func setup(p_bed_id: String, p_pos: Vector3) -> void:
	bed_id = p_bed_id
	name = "GardenBed_" + bed_id
	position = p_pos

	var bed_packed := load(SOIL_BED_MODEL) as PackedScene
	if bed_packed:
		var bed_vis := bed_packed.instantiate() as Node3D
		add_child(bed_vis)
		var mound := bed_vis.find_child("SoilMound", true, false) as MeshInstance3D
		if mound and mound.mesh and mound.mesh.get_surface_count() > 0:
			var orig := mound.get_active_material(0)
			if orig is StandardMaterial3D:
				_soil_mat = orig.duplicate() as StandardMaterial3D
				_soil_mat.albedo_color = DRY_SOIL_COLOR
				mound.set_surface_override_material(0, _soil_mat)

	var sprout_packed := load(SPROUT_MODEL) as PackedScene
	if sprout_packed:
		_sprout_node = sprout_packed.instantiate() as Node3D
		_sprout_node.position = Vector3(0.0, 0.18, 0.0)
		_sprout_node.visible = false
		add_child(_sprout_node)

	_crop_root = Node3D.new()
	_crop_root.name = "RipeCropRoot"
	_crop_root.position = Vector3(0.0, 0.22, 0.0)
	add_child(_crop_root)

	# Tiny subtle dewdrop glints on watered leaves
	var dew_mesh := SphereMesh.new()
	dew_mesh.radius = 0.045
	dew_mesh.height = 0.09
	var dew_mat := StandardMaterial3D.new()
	dew_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dew_mat.albedo_color = Color(0.84, 0.97, 1.0, 0.92)
	dew_mat.emission_enabled = true
	dew_mat.emission = Color(0.70, 0.95, 1.0)
	dew_mat.emission_energy_multiplier = 1.4
	for off in [Vector3(-0.22, 0.42, 0.14), Vector3(0.24, 0.38, -0.10), Vector3(0.04, 0.52, 0.18)]:
		var dm := MeshInstance3D.new()
		dm.mesh = dew_mesh
		dm.material_override = dew_mat
		dm.position = off
		dm.visible = false
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dm)
		_dew_glints.append(dm)

func apply_state_instant(p_state: String, p_crop: String) -> void:
	growth_state = p_state
	crop_id = p_crop if p_state != "empty" else ""
	is_watering_visual = false
	_water_t = 1.0 if p_state == "ripe" else 0.0
	_rebuild_crop_visual()

	if _soil_mat:
		_soil_mat.albedo_color = WET_SOIL_COLOR if growth_state == "ripe" else DRY_SOIL_COLOR

	if _sprout_node:
		if growth_state == "dry":
			_sprout_node.visible = true
			_sprout_node.scale = Vector3.ONE * 0.95
		elif growth_state == "ripe":
			_sprout_node.visible = true
			_sprout_node.scale = Vector3.ONE * 1.45
		else:
			_sprout_node.visible = false

	if _crop_mesh:
		_crop_mesh.visible = (growth_state == "ripe")
		_crop_root.scale = Vector3.ONE
		_crop_root.position = Vector3(0.0, 0.22, 0.0)

	for dm in _dew_glints:
		dm.visible = (growth_state == "ripe")

func start_plant_dry(p_crop: String) -> void:
	apply_state_instant("dry", p_crop)
	if _sprout_node:
		_sprout_node.scale = Vector3.ONE * 0.25

func start_watering_to_ripe() -> void:
	# Durable state is already marked "ripe" before visual finishes so reload always resumes ripe!
	growth_state = "ripe"
	is_watering_visual = true
	_water_t = 0.0
	_rebuild_crop_visual()
	if _crop_mesh:
		_crop_mesh.visible = true
		_crop_root.scale = Vector3.ONE * 0.05

func clear_after_harvest() -> void:
	apply_state_instant("empty", "")

func is_ready_to_harvest() -> bool:
	return growth_state == "ripe" and not is_watering_visual

func _rebuild_crop_visual() -> void:
	if is_instance_valid(_crop_mesh):
		_crop_mesh.queue_free()
		_crop_mesh = null
	if crop_id.is_empty():
		return
	var path := CARROT_MODEL if crop_id == "carrot" else CORN_MODEL
	var packed := load(path) as PackedScene
	if not packed:
		return
	_crop_mesh = packed.instantiate() as Node3D
	if crop_id == "carrot":
		# Upright bright orange carrot shoulder + green leafy crown peeking out of rich dark soil!
		_crop_mesh.scale = Vector3.ONE * 2.25
		_crop_mesh.rotation_degrees = Vector3(0.0, 18.0, 0.0)
		_crop_mesh.position = Vector3(0.0, 0.26, 0.0)
	else:
		# Bright golden corn cob upright with green husks!
		_crop_mesh.scale = Vector3.ONE * 2.85
		_crop_mesh.rotation_degrees = Vector3(0.0, -16.0, 0.0)
		_crop_mesh.position = Vector3(0.0, 0.22, 0.0)
	_crop_root.add_child(_crop_mesh)

func _process(delta: float) -> void:
	_time += delta
	var calm := GameState.reduced_motion

	if growth_state == "dry" and _sprout_node and _sprout_node.visible:
		_sprout_node.scale = _sprout_node.scale.lerp(Vector3.ONE * 0.95, clampf(delta * 8.0, 0.0, 1.0))

	if is_watering_visual:
		var dur := 0.85 if calm else 1.35
		_water_t = minf(1.0, _water_t + delta / dur)
		if _soil_mat:
			_soil_mat.albedo_color = DRY_SOIL_COLOR.lerp(WET_SOIL_COLOR, ease(_water_t, 0.5))
		if _sprout_node:
			_sprout_node.visible = true
			var s_scl := lerpf(0.95, 1.48, ease(_water_t, 0.45))
			_sprout_node.scale = Vector3.ONE * s_scl
		if _crop_mesh:
			var crop_u := clampf((_water_t - 0.35) / 0.65, 0.0, 1.0)
			var c_scl := ease(crop_u, 0.4)
			_crop_root.scale = Vector3.ONE * maxf(0.05, c_scl)
		if _water_t >= 1.0:
			is_watering_visual = false
			_crop_root.scale = Vector3.ONE
			for dm in _dew_glints:
				dm.visible = true

	elif growth_state == "ripe" and _crop_mesh:
		# Playful ripe wiggle inviting Mira to come pull!
		if calm:
			_crop_root.rotation_degrees = Vector3.ZERO
		else:
			_crop_root.rotation_degrees.z = sin(_time * 4.6 + position.x) * 6.5
		for i in range(_dew_glints.size()):
			var dm := _dew_glints[i]
			var pulse := 1.0 if calm else (0.65 + 0.55 * absf(sin(_time * 3.2 + float(i) * 1.4)))
			dm.scale = Vector3.ONE * pulse
