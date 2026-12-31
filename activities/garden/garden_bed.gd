extends Node3D

# Individual garden soil bed with realistic tilled earth, 3-stage watering growth
# (3 automatic pours with a 3-second soak cooldown), three large outlined 3D water
# droplets above each planted bed, clear golden harvest cue at 3/3, blooming corner
# flowers on ripening, and fresh-approach harvest hysteresis.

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

# Three large outlined water droplets above the planted bed (zero text/numerals!)
var _droplet_root: Node3D
var _droplets: Array[Dictionary] = [] # {root, fill_mat, glint, filled, pop_t}
var _harvest_cue_root: Node3D
var _harvest_star: Node3D
var _bloom_flowers: Array[Node3D] = []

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

	# Soft translucent cyan soaking ring shown during the 3-second water-soak cooldown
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

	_build_droplet_indicators()
	_build_harvest_cue()
	_build_bloom_flowers()

func _build_droplet_indicators() -> void:
	# Three large outlined teardrop water droplets hovering cleanly above the bed, tilted toward camera
	_droplet_root = Node3D.new()
	_droplet_root.name = "WaterDropletIndicators"
	_droplet_root.position = Vector3(0.0, 1.48, -0.18)
	_droplet_root.rotation_degrees.x = -34.0
	_droplet_root.visible = false
	add_child(_droplet_root)

	var outline_mat := StandardMaterial3D.new()
	outline_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline_mat.albedo_color = Color(0.08, 0.24, 0.38, 1.0)

	var glint_mat := StandardMaterial3D.new()
	glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.96)

	var base_sphere := SphereMesh.new()
	base_sphere.radius = 0.165
	base_sphere.height = 0.33
	var tip_cone := CylinderMesh.new()
	tip_cone.top_radius = 0.008
	tip_cone.bottom_radius = 0.155
	tip_cone.height = 0.30

	var out_sphere := SphereMesh.new()
	out_sphere.radius = 0.205
	out_sphere.height = 0.41
	var out_cone := CylinderMesh.new()
	out_cone.top_radius = 0.018
	out_cone.bottom_radius = 0.195
	out_cone.height = 0.36

	var glint_sphere := SphereMesh.new()
	glint_sphere.radius = 0.042
	glint_sphere.height = 0.084

	for i in range(REQUIRED_WATERINGS):
		var slot := Node3D.new()
		slot.name = "Droplet_%d" % i
		slot.position = Vector3((float(i) - 1.0) * 0.50, 0.0, 0.0)
		_droplet_root.add_child(slot)

		# Bold dark navy outline slightly behind so droplet reads crisply on any background
		var o_bot := MeshInstance3D.new()
		o_bot.mesh = out_sphere
		o_bot.material_override = outline_mat
		o_bot.position = Vector3(0.0, -0.02, -0.04)
		o_bot.scale = Vector3(1.0, 1.0, 0.45)
		o_bot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(o_bot)

		var o_top := MeshInstance3D.new()
		o_top.mesh = out_cone
		o_top.material_override = outline_mat
		o_top.position = Vector3(0.0, 0.17, -0.04)
		o_top.scale = Vector3(1.0, 1.0, 0.45)
		o_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(o_top)

		# Inner fill (toggled between translucent frosted outline-empty and vibrant glowing cyan!)
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.albedo_color = Color(0.86, 0.95, 1.0, 0.52)

		var f_bot := MeshInstance3D.new()
		f_bot.mesh = base_sphere
		f_bot.material_override = fmat
		f_bot.position = Vector3(0.0, -0.02, 0.02)
		f_bot.scale = Vector3(1.0, 1.0, 0.48)
		f_bot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(f_bot)

		var f_top := MeshInstance3D.new()
		f_top.mesh = tip_cone
		f_top.material_override = fmat
		f_top.position = Vector3(0.0, 0.16, 0.02)
		f_top.scale = Vector3(1.0, 1.0, 0.48)
		f_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(f_top)

		var glint := MeshInstance3D.new()
		glint.mesh = glint_sphere
		glint.material_override = glint_mat
		glint.position = Vector3(-0.055, 0.02, 0.095)
		glint.visible = false
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(glint)

		_droplets.append({
			"root": slot,
			"fill_mat": fmat,
			"glint": glint,
			"filled": false,
			"pop_t": 0.0,
		})

func _build_harvest_cue() -> void:
	# Gentle golden harvest cue replacing the 3 droplets once the crop is ripe!
	_harvest_cue_root = Node3D.new()
	_harvest_cue_root.name = "HarvestReadyCue"
	_harvest_cue_root.position = Vector3(0.0, 1.56, -0.10)
	_harvest_cue_root.visible = false
	add_child(_harvest_cue_root)

	var ring := MeshInstance3D.new()
	var tmesh := TorusMesh.new()
	tmesh.inner_radius = 0.24
	tmesh.outer_radius = 0.31
	ring.mesh = tmesh
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.86, 0.24, 0.92)
	ring.material_override = rmat
	ring.rotation_degrees.x = 56.0
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_harvest_cue_root.add_child(ring)

	_harvest_star = Node3D.new()
	_harvest_star.name = "HarvestStar"
	_harvest_cue_root.add_child(_harvest_star)

	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.95, 0.45, 1.0)
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.26, 0.08, 0.08)
	for rot_z in [0.0, 90.0, 45.0, -45.0]:
		var ray := MeshInstance3D.new()
		ray.mesh = bmesh
		ray.material_override = smat
		ray.rotation_degrees.z = rot_z
		ray.scale = Vector3(1.0, 1.0, 1.0) if (rot_z == 0.0 or rot_z == 90.0) else Vector3(0.72, 0.85, 0.85)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_harvest_star.add_child(ray)

func _build_bloom_flowers() -> void:
	# Tiny cheerful garden blossoms that pop up beside the bed when a crop ripens!
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.26, 0.66, 0.22)
	stem_mat.roughness = 0.85
	var center_mat := StandardMaterial3D.new()
	center_mat.albedo_color = Color(1.0, 0.84, 0.18)
	center_mat.roughness = 0.6

	var petal_colors := [Color(1.0, 0.45, 0.68), Color(1.0, 0.72, 0.22)]
	var positions := [Vector3(-1.18, 0.0, 0.62), Vector3(1.18, 0.0, 0.58)]

	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.025
	stem_mesh.bottom_radius = 0.032
	stem_mesh.height = 0.34
	var petal_mesh := SphereMesh.new()
	petal_mesh.radius = 0.075
	petal_mesh.height = 0.08

	for idx in range(positions.size()):
		var fl := Node3D.new()
		fl.name = "BloomFlower_%d" % idx
		fl.position = positions[idx]
		fl.visible = false
		fl.scale = Vector3.ONE * 0.01
		add_child(fl)

		var st := MeshInstance3D.new()
		st.mesh = stem_mesh
		st.material_override = stem_mat
		st.position = Vector3(0.0, 0.17, 0.0)
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.add_child(st)

		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = petal_colors[idx % petal_colors.size()]
		pmat.roughness = 0.65
		for p in range(5):
			var ang := TAU * float(p) / 5.0
			var pet := MeshInstance3D.new()
			pet.mesh = petal_mesh
			pet.material_override = pmat
			pet.position = Vector3(cos(ang) * 0.10, 0.36, sin(ang) * 0.10)
			pet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fl.add_child(pet)

		var ctr := MeshInstance3D.new()
		ctr.mesh = petal_mesh
		ctr.material_override = center_mat
		ctr.position = Vector3(0.0, 0.38, 0.0)
		ctr.scale = Vector3.ONE * 0.85
		ctr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.add_child(ctr)
		_bloom_flowers.append(fl)

func _sync_droplets_and_cues(pop_index: int = -1) -> void:
	if _droplet_root == null:
		return
	var show_drops := (growth_state == "dry")
	_droplet_root.visible = show_drops
	for i in range(_droplets.size()):
		var d: Dictionary = _droplets[i]
		var is_filled := (i < water_count)
		d["filled"] = is_filled
		var fmat: StandardMaterial3D = d["fill_mat"]
		var glint: MeshInstance3D = d["glint"]
		if is_filled:
			fmat.albedo_color = Color(0.12, 0.78, 1.0, 1.0)
			glint.visible = true
		else:
			fmat.albedo_color = Color(0.86, 0.95, 1.0, 0.48)
			glint.visible = false
		if i == pop_index:
			d["pop_t"] = 0.45
		elif pop_index < 0:
			d["pop_t"] = 0.0
			(d["root"] as Node3D).scale = Vector3.ONE

	if _harvest_cue_root:
		_harvest_cue_root.visible = (growth_state == "ripe")

	for fl in _bloom_flowers:
		fl.visible = (growth_state == "ripe")
		if growth_state != "ripe":
			fl.scale = Vector3.ONE * 0.01

func get_filled_droplet_count() -> int:
	var c := 0
	for d in _droplets:
		if bool(d["filled"]):
			c += 1
	return c

func get_pulsing_droplet_index() -> int:
	if growth_state == "dry" and water_count < REQUIRED_WATERINGS:
		return water_count
	return -1

func is_droplet_indicator_visible() -> bool:
	return _droplet_root != null and _droplet_root.visible

func is_harvest_cue_visible() -> bool:
	return _harvest_cue_root != null and _harvest_cue_root.visible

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
	_sync_droplets_and_cues(-1)
	if growth_state == "ripe":
		for fl in _bloom_flowers:
			fl.scale = Vector3.ONE
	if _soak_ring:
		_soak_ring.visible = false
	for dm in _dew_glints:
		dm.visible = (growth_state == "ripe")

func start_plant_dry(p_crop: String) -> void:
	apply_state_instant("dry", p_crop, 0)
	if _sprout_node:
		_sprout_node.scale = Vector3.ONE * 0.20

func can_water() -> bool:
	return growth_state == "dry" and water_count < REQUIRED_WATERINGS and water_cooldown <= 0.0 and not is_watering_visual

func apply_watering() -> bool:
	if not can_water():
		return false
	var filled_idx := water_count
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

	_sync_droplets_and_cues(filled_idx)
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

	# Animate droplets: pop filled droplet, pulse ONLY the next droplet (soaking or ready!)
	if _droplet_root and _droplet_root.visible:
		var next_idx := get_pulsing_droplet_index()
		for i in range(_droplets.size()):
			var d: Dictionary = _droplets[i]
			var node: Node3D = d["root"]
			var pop_t: float = float(d["pop_t"])
			if pop_t > 0.0:
				pop_t = maxf(0.0, pop_t - delta)
				d["pop_t"] = pop_t
				var s := 1.0 if calm else (1.0 + sin((pop_t / 0.45) * PI) * 0.35)
				node.scale = Vector3.ONE * s
			elif i == next_idx:
				if calm:
					node.scale = Vector3.ONE * 1.12
				elif water_cooldown > 0.0:
					# Gentle soaking breath on the next droplet during 3s cooldown
					node.scale = Vector3.ONE * (1.02 + 0.14 * (0.5 + 0.5 * sin(_time * 5.2)))
				else:
					# Lively inviting pulse when ready for the next pour!
					node.scale = Vector3.ONE * (1.06 + 0.20 * (0.5 + 0.5 * sin(_time * 7.5)))
			else:
				node.scale = Vector3.ONE

	# Animate golden harvest cue & corner blossoms when ripe
	if _harvest_cue_root and _harvest_cue_root.visible:
		_harvest_cue_root.position.y = 1.56 if calm else (1.56 + sin(_time * 3.8 + position.x) * 0.12)
		if _harvest_star and not calm:
			_harvest_star.rotation_degrees.z += delta * 68.0
		for fl in _bloom_flowers:
			if fl.visible:
				fl.scale = fl.scale.lerp(Vector3.ONE, clampf(delta * 7.0, 0.0, 1.0))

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
