extends RefCounted

# Visual props and high-contrast pattern/emblem textures for Rainbow Train.
# - Color mode: blue waves vs golden dots (colorblind-safe secondary patterns).
# - Shape mode: identical teal-cream color & size, distinguished ONLY by Circle vs Triangle.
# - Size mode: identical pine green color & plain shape, distinguished ONLY by Small vs Large.

# Calm, cohesive storybook palette (colorblind-safe & high contrast without screaming neon!)
const COLOR_BLUE_BG := Color(0.18, 0.44, 0.66)
const COLOR_BLUE_STRIPE := Color(0.92, 0.90, 0.84)
const COLOR_GOLD_BG := Color(0.82, 0.60, 0.24)
const COLOR_GOLD_DOT := Color("85512d")

const SHAPE_BASE_COLOR := Color(0.20, 0.48, 0.48)
const SHAPE_EMBLEM_COLOR := Color(0.92, 0.88, 0.78)
const SHAPE_BORDER_COLOR := Color(0.14, 0.24, 0.30)

const SIZE_BASE_COLOR := Color("366665")
const SIZE_TRIM_COLOR := Color(0.84, 0.76, 0.60)

# Baked from the original Train patterns. Use separate masked portholes
# so rule switches need neither procedural pixel loops nor GPU readbacks.
const PATTERNS := {
	"blue_waves": preload("res://activities/train/assets/patterns/blue_waves.png"),
	"circle": preload("res://activities/train/assets/patterns/circle.png"),
	"door_blue_waves": preload("res://activities/train/assets/patterns/door_blue_waves.png"),
	"door_circle": preload("res://activities/train/assets/patterns/door_circle.png"),
	"door_gold_dots": preload("res://activities/train/assets/patterns/door_gold_dots.png"),
	"door_triangle": preload("res://activities/train/assets/patterns/door_triangle.png"),
	"gold_dots": preload("res://activities/train/assets/patterns/gold_dots.png"),
	"platform": preload("res://activities/train/assets/patterns/platform.png"),
	"triangle": preload("res://activities/train/assets/patterns/triangle.png"),
}

static func get_platform_texture() -> Texture2D:
	return PATTERNS.platform

static func get_door_texture(pattern_id: String) -> Texture2D:
	return PATTERNS["door_" + pattern_id]

static func make_pattern_material(pattern_id: String, roughness: float = 0.45) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = PATTERNS[pattern_id]
	mat.roughness = roughness
	return mat

static func make_solid_material(col: Color, roughness: float = 0.5, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	return mat

static func build_patterned_hat(pattern_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "PatternHat_" + pattern_id
	var mat := make_pattern_material(pattern_id, 0.42)
	var band_col := COLOR_BLUE_STRIPE if pattern_id == "blue_waves" else COLOR_GOLD_DOT
	var band_mat := make_solid_material(band_col, 0.35)

	# Wide cheerful brim
	var brim := MeshInstance3D.new()
	var brim_mesh := CylinderMesh.new()
	brim_mesh.top_radius = 0.52
	brim_mesh.bottom_radius = 0.56
	brim_mesh.height = 0.08
	brim.mesh = brim_mesh
	brim.material_override = mat
	brim.position = Vector3(0.0, 0.04, 0.0)
	root.add_child(brim)

	# Tall crown so the pattern is clearly legible from the elevated camera
	var crown := MeshInstance3D.new()
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.34
	crown_mesh.bottom_radius = 0.38
	crown_mesh.height = 0.34
	crown.mesh = crown_mesh
	crown.material_override = mat
	crown.position = Vector3(0.0, 0.24, 0.0)
	root.add_child(crown)

	# Ribbon band
	var band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.39
	band_mesh.bottom_radius = 0.395
	band_mesh.height = 0.07
	band.mesh = band_mesh
	band.material_override = band_mat
	band.position = Vector3(0.0, 0.12, 0.0)
	root.add_child(band)
	return root

static func build_shaped_suitcase(shape_id: String) -> Node3D:
	# J-Toastie's wheeled suitcase, with the same luggage label as its carriage.
	var root := Node3D.new()
	var bag := preload("res://activities/train/assets/suitcase.glb").instantiate() as Node3D
	bag.rotation.y = PI * 0.5
	bag.scale = Vector3(0.85, 0.98, 1.48)
	root.add_child(bag)
	var label := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(0.82, 0.82)
	label.mesh = face
	label.position = Vector3(0, 0.59, 0.24)
	label.material_override = make_pattern_material(shape_id)
	root.add_child(label)
	return root

static func build_station_bench() -> Node3D:
	var root := Node3D.new()
	root.name = "StationBench"
	var wood_mat := make_solid_material(Color(0.66, 0.42, 0.22), 0.68)
	var iron_mat := make_solid_material(Color(0.22, 0.26, 0.32), 0.45, 0.35)

	var seat := MeshInstance3D.new()
	var s_box := BoxMesh.new()
	s_box.size = Vector3(2.4, 0.14, 0.68)
	seat.mesh = s_box
	seat.material_override = wood_mat
	seat.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(seat)

	var back := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(2.4, 0.42, 0.12)
	back.mesh = b_box
	back.material_override = wood_mat
	back.position = Vector3(0.0, 0.80, 0.28)
	root.add_child(back)

	for lx in [-0.98, 0.98]:
		var leg := MeshInstance3D.new()
		var l_box := BoxMesh.new()
		l_box.size = Vector3(0.14, 0.48, 0.62)
		leg.mesh = l_box
		leg.material_override = iron_mat
		leg.position = Vector3(lx, 0.24, 0.0)
		root.add_child(leg)

	# Friendly drop-off mat in front of the bench
	var mat_node := MeshInstance3D.new()
	var mat_mesh := CylinderMesh.new()
	mat_mesh.top_radius = 1.05
	mat_mesh.bottom_radius = 1.08
	mat_mesh.height = 0.03
	mat_node.mesh = mat_mesh
	mat_node.material_override = make_solid_material(Color(0.74, 0.58, 0.34), 0.85)
	mat_node.position = Vector3(0.0, 0.02, -0.58)
	mat_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mat_node)
	return root

static func build_mode_pedestal(rule_id: String) -> Dictionary:
	# Illustrated word-free station mode object — enlarged & high-contrast for phone legibility:
	# - color: paired patterned hats
	# - shape: shaped suitcases (circle + triangle)
	# - size: small and large matching silhouettes
	var root := Node3D.new()
	root.name = "ModePedestal_" + rule_id

	# Rich dark-walnut pedestal base so it pops cleanly against the warm honey-wood platform on WebGL!
	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.72
	post_mesh.bottom_radius = 0.82
	post_mesh.height = 0.36
	post.mesh = post_mesh
	post.material_override = make_solid_material(Color(0.36, 0.23, 0.14), 0.74)
	post.position = Vector3(0.0, 0.18, 0.0)
	root.add_child(post)

	# Contrasting slate-blue velvet top pad so bright hats, suitcases & coral doors pop unmistakably!
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.68
	cap_mesh.bottom_radius = 0.70
	cap_mesh.height = 0.06
	cap.mesh = cap_mesh
	cap.material_override = make_solid_material(Color(0.22, 0.30, 0.42), 0.65)
	cap.position = Vector3(0.0, 0.37, 0.0)
	root.add_child(cap)

	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.84
	ring_mesh.outer_radius = 1.04
	ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.96, 0.74, 0.12)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.95, 0.70, 0.10)
	ring_mat.emission_energy_multiplier = 0.55
	ring.material_override = ring_mat
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	var display := Node3D.new()
	display.name = "Display"
	display.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(display)

	match rule_id:
		"color":
			var h1 := build_patterned_hat("blue_waves")
			h1.scale = Vector3.ONE * 0.88
			h1.position = Vector3(-0.46, 0.04, 0.0)
			h1.rotation_degrees = Vector3(16.0, 18.0, 8.0)
			display.add_child(h1)

			var h2 := build_patterned_hat("gold_dots")
			h2.scale = Vector3.ONE * 0.88
			h2.position = Vector3(0.46, 0.04, 0.0)
			h2.rotation_degrees = Vector3(16.0, -18.0, -8.0)
			display.add_child(h2)
		"shape":
			var s1 := build_shaped_suitcase("circle")
			s1.scale = Vector3.ONE * 1.08
			s1.position = Vector3(-0.44, 0.0, 0.0)
			display.add_child(s1)

			var s2 := build_shaped_suitcase("triangle")
			s2.scale = Vector3.ONE * 1.08
			s2.position = Vector3(0.44, 0.0, 0.0)
			display.add_child(s2)
		"size":
			var mat := make_solid_material(SIZE_BASE_COLOR, 0.42)
			var trim := make_solid_material(SIZE_TRIM_COLOR, 0.45)

			var small_door := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.36, 0.46, 0.16)
			small_door.mesh = sm
			small_door.material_override = mat
			small_door.position = Vector3(-0.40, 0.23, 0.0)
			display.add_child(small_door)

			var big_door := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.62, 0.94, 0.18)
			big_door.mesh = bm
			big_door.material_override = mat
			big_door.position = Vector3(0.32, 0.47, 0.0)
			display.add_child(big_door)

			for d_info in [[Vector3(-0.40, 0.23, 0.09), 0.045], [Vector3(0.32, 0.47, 0.10), 0.072]]:
				var knob := MeshInstance3D.new()
				var ks := SphereMesh.new()
				ks.radius = d_info[1]
				ks.height = d_info[1] * 2.0
				knob.mesh = ks
				knob.material_override = trim
				knob.position = d_info[0]
				display.add_child(knob)

	return {"root": root, "ring": ring, "display": display}

static func build_train_bell() -> Dictionary:
	var root := Node3D.new()
	root.name = "TrainBell"
	var post_mat := make_solid_material(Color(0.30, 0.22, 0.18), 0.55)
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(1.0, 0.82, 0.20)
	brass_mat.metallic = 0.55
	brass_mat.roughness = 0.28
	brass_mat.emission_enabled = true
	brass_mat.emission = Color(1.0, 0.78, 0.15)
	brass_mat.emission_energy_multiplier = 0.0

	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.10
	pm.bottom_radius = 0.16
	pm.height = 1.45
	post.mesh = pm
	post.material_override = post_mat
	post.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(post)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.52, 0.10, 0.10)
	arm.mesh = am
	arm.material_override = post_mat
	arm.position = Vector3(0.20, 1.38, 0.0)
	root.add_child(arm)

	var bell_pivot := Node3D.new()
	bell_pivot.position = Vector3(0.36, 1.34, 0.0)
	root.add_child(bell_pivot)

	var bell := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.14
	bm.bottom_radius = 0.30
	bm.height = 0.38
	bell.mesh = bm
	bell.material_override = brass_mat
	bell.position = Vector3(0.0, -0.22, 0.0)
	bell_pivot.add_child(bell)

	var glow_ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.58
	rm.outer_radius = 0.76
	glow_ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.90, 0.30)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.85, 0.22)
	rmat.emission_energy_multiplier = 1.6
	glow_ring.material_override = rmat
	glow_ring.position = Vector3(0.0, 0.05, 0.0)
	glow_ring.visible = false
	glow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow_ring)

	return {"root": root, "pivot": bell_pivot, "brass_mat": brass_mat, "glow_ring": glow_ring}

static func build_rainbow_tunnel() -> Node3D:
	var arch := preload("res://activities/train/assets/rainbow.glb").instantiate() as Node3D
	arch.rotation.x = 0.95
	arch.scale = Vector3.ONE * 94.0
	return arch
