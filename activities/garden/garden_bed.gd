extends Node3D

# Individual garden soil bed with realistic tilled earth, 3-stage watering growth
# (3 waterings with a 3-second soak cooldown between waterings), progressive soil
# darkening, sprout->lush->ripe growth, and fresh-approach harvest hysteresis.

const SOIL_BED_MODEL := "res://activities/garden/models/soil_bed.glb"
const SPROUT_MODEL := "res://activities/garden/models/sprout.glb"
const CARROT_MODEL := "res://assets/models/picnic_m23/carrot.glb"
const CORN_MODEL := "res://assets/models/picnic_m23/corn.glb"

# Multiplies baked tilled-earth texture so organic furrows & grain darken progressively!
const DRY_SOIL_TINT := Color(1.00, 0.96, 0.90)
const WET_SOIL_TINT := Color(0.46, 0.37, 0.29)

const REQUIRED_WATERINGS := 3
const WATER_COOLDOWN_SEC := 3.0

const ENTRY_RADIUS := 1.44
const EXIT_RADIUS := 2.04

var bed_id: String = "bed_center"
var growth_state: String = "empty" # "empty" | "dry" | "ripe"
var crop_id: String = ""           # "" | "carrot" | "corn"
var water_count: int = 0           # 0..3 (reaches "ripe" at 3)
var water_cooldown: float = 0.0    # 3.0s soak cooldown after watering #1 and #2
var mira_in_zone: bool = false

# Visual growth transition timer (durable state is already persisted before this finishes!)
var is_watering_visual: bool = false
var _water_t: float = 0.0
var _water_from_level: float = 0.0
var _water_to_level: float = 0.0
var _time: float = 0.0

var _soil_mat: StandardMaterial3D
var _sprout_node: Node3D
var _crop_root: Node3D
var _crop_mesh: Node3D
var _soak_ring: MeshInstance3D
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
				_soil_mat.albedo_color = DRY_SOIL_TINT
				_soil_mat.roughness = 0.96
				mound.set_surface_override_material(0, _soil_mat)

	var sprout_packed := load(SPROUT_MODEL) as PackedScene
	if sprout_packed:
		_sprout_node = sprout_packed.instantiate() as Node3D
		_sprout_node.position = Vector3(0.0, 0.24, 0.0)
		_sprout_node.visible = false
		add_child(_sprout_node)

	_crop_root = Node3D.new()
	_crop_root.name = "RipeCropRoot"
	_crop_root.position = Vector3(0.0, 0.26, 0.0)
	add_child(_crop_root)

	# Soft translucent cyan soaking ring shown during the 3-second water-soak cooldown (zero text/numerals!)
	_soak_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.08
	_soak_ring.mesh = torus
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.42, 0.86, 1.0, 0.55)
	_soak_ring.material_override = smat
	_soak_ring.position = Vector3(0.0, 0.08, 0.0)
	_soak_ring.scale = Vector3(1.12, 0.3, 0.82)
	_soak_ring.visible = false
	_soak_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_soak_ring)

	# Subtle dewdrop glints on ripe watered leaves
	var dew_mesh := SphereMesh.new()
	dew_mesh.radius = 0.045
	dew_mesh.height = 0.09
	var dew_mat := StandardMaterial3D.new()
	dew_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dew_mat.albedo_color = Color(0.84, 0.97, 1.0, 0.92)
	dew_mat.emission_enabled = true
	dew_mat.emission = Color(0.70, 0.95, 1.0)
	dew_mat.emission_energy_multiplier = 1.4
	for off in [Vector3(-0.24, 0.48, 0.14), Vector3(0.26, 0.44, -0.10), Vector3(0.04, 0.58, 0.18)]:
		var dm := MeshInstance3D.new()
		dm.mesh = dew_mesh
		dm.material_override = dew_mat
		dm.position = off
		dm.visible = false
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dm)
		_dew_glints.append(dm)

func apply_state_instant(p_state: String, p_crop: String, p_water_count: int = -1) -> void:
	growth_state = p_state
	crop_id = p_crop if p_state != "empty" else ""
	if p_state == "empty":
		water_count = 0
	elif p_state == "ripe":
		water_count = REQUIRED_WATERINGS
	elif p_water_count >= 0:
		water_count = clampi(p_water_count, 0, REQUIRED_WATERINGS - 1)
	else:
		water_count = 0
	water_cooldown = 0.0
	is_watering_visual = false
	_water_t = 1.0
	_rebuild_crop_visual()
	_apply_visual_level(float(water_count) / float(REQUIRED_WATERINGS))
	if _soak_ring:
		_soak_ring.visible = false
	for dm in _dew_glints:
		dm.visible = (growth_state == "ripe")

func start_plant_dry(p_crop: String) -> void:
	apply_state_instant("dry", p_crop, 0)
	if _sprout_node:
		_sprout_node.scale = Vector3.ONE * 0.25

func can_water() -> bool:
	return growth_state == "dry" and water_count < REQUIRED_WATERINGS and water_cooldown <= 0.0 and not is_watering_visual

func apply_watering() -> bool:
	if not can_water():
		return false
	_water_from_level = float(water_count) / float(REQUIRED_WATERINGS)
	water_count = mini(REQUIRED_WATERINGS, water_count + 1)
	_water_to_level = float(water_count) / float(REQUIRED_WATERINGS)
	is_watering_visual = true
	_water_t = 0.0

	if water_count >= REQUIRED_WATERINGS:
		# Durable state marked "ripe" immediately so reload resumes ripe!
		growth_state = "ripe"
		water_cooldown = 0.0
		_rebuild_crop_visual()
		if _crop_mesh:
			_crop_mesh.visible = true
	else:
		# Start 3-second soak cooldown before the next watering can be applied!
		water_cooldown = WATER_COOLDOWN_SEC
		if water_count == 2:
			_rebuild_crop_visual()
			if _crop_mesh:
				_crop_mesh.visible = true
	return true

func clear_after_harvest() -> void:
	apply_state_instant("empty", "", 0)

func is_ready_to_harvest() -> bool:
	return growth_state == "ripe" and not is_watering_visual

func _apply_visual_level(lvl: float) -> void:
	if _soil_mat:
		_soil_mat.albedo_color = DRY_SOIL_TINT.lerp(WET_SOIL_TINT, clampf(lvl, 0.0, 1.0))
	if _sprout_node:
		if growth_state == "empty":
			_sprout_node.visible = false
		else:
			_sprout_node.visible = true
			_sprout_node.scale = Vector3.ONE * lerpf(0.85, 1.75, clampf(lvl, 0.0, 1.0))
	if _crop_mesh:
		if growth_state == "ripe":
			_crop_mesh.visible = true
			_crop_root.scale = Vector3.ONE * lerpf(0.42, 1.0, clampf((lvl - 0.66) / 0.34, 0.0, 1.0))
		elif water_count >= 2:
			# Visible budding crop peeking out after watering #2!
			_crop_mesh.visible = true
			_crop_root.scale = Vector3.ONE * lerpf(0.10, 0.42, clampf((lvl - 0.33) / 0.34, 0.0, 1.0))
		else:
			_crop_mesh.visible = false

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
		_crop_mesh.scale = Vector3.ONE * 2.35
		_crop_mesh.rotation_degrees = Vector3(0.0, 18.0, 0.0)
		_crop_mesh.position = Vector3(0.0, 0.28, 0.0)
	else:
		_crop_mesh.scale = Vector3.ONE * 2.95
		_crop_mesh.rotation_degrees = Vector3(0.0, -16.0, 0.0)
		_crop_mesh.position = Vector3(0.0, 0.24, 0.0)
	_crop_root.add_child(_crop_mesh)

func _process(delta: float) -> void:
	_time += delta
	var calm := GameState.reduced_motion

	if water_cooldown > 0.0:
		water_cooldown = maxf(0.0, water_cooldown - delta)
		if _soak_ring:
			_soak_ring.visible = true
			var u := water_cooldown / WATER_COOLDOWN_SEC
			var pulse := 1.0 if calm else (0.94 + 0.08 * sin(_time * 6.0))
			_soak_ring.scale = Vector3(1.12 * pulse, 0.3, 0.82 * pulse)
			var sm := _soak_ring.material_override as StandardMaterial3D
			if sm:
				sm.albedo_color.a = 0.22 + 0.42 * u
	elif _soak_ring and _soak_ring.visible:
		_soak_ring.visible = false

	if growth_state == "dry" and water_count == 0 and _sprout_node and _sprout_node.visible:
		_sprout_node.scale = _sprout_node.scale.lerp(Vector3.ONE * 0.85, clampf(delta * 8.0, 0.0, 1.0))

	if is_watering_visual:
		var dur := 0.70 if calm else 1.10
		_water_t = minf(1.0, _water_t + delta / dur)
		var lvl := lerpf(_water_from_level, _water_to_level, ease(_water_t, 0.45))
		_apply_visual_level(lvl)
		if _water_t >= 1.0:
			is_watering_visual = false
			_apply_visual_level(_water_to_level)
			if growth_state == "ripe":
				_crop_root.scale = Vector3.ONE
				for dm in _dew_glints:
					dm.visible = true

	elif growth_state == "ripe" and _crop_mesh:
		if calm:
			_crop_root.rotation_degrees = Vector3.ZERO
		else:
			_crop_root.rotation_degrees.z = sin(_time * 4.6 + position.x) * 6.5
		for i in range(_dew_glints.size()):
			var dm := _dew_glints[i]
			var pulse := 1.0 if calm else (0.65 + 0.55 * absf(sin(_time * 3.2 + float(i) * 1.4)))
			dm.scale = Vector3.ONE * pulse
