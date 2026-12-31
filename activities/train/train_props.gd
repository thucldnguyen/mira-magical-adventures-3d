extends RefCounted

# Visual props and high-contrast pattern/emblem textures for Rainbow Train.
# - Color mode: blue waves vs golden dots (colorblind-safe secondary patterns).
# - Shape mode: identical teal-cream color & size, distinguished ONLY by Circle vs Triangle.
# - Size mode: identical warm coral-red color & plain shape, distinguished ONLY by Small vs Large.

# Calm, cohesive storybook palette (colorblind-safe & high contrast without screaming neon!)
const COLOR_BLUE_BG := Color(0.18, 0.44, 0.66)
const COLOR_BLUE_STRIPE := Color(0.92, 0.90, 0.84)
const COLOR_GOLD_BG := Color(0.82, 0.60, 0.24)
const COLOR_GOLD_DOT := Color(0.68, 0.26, 0.24)

const SHAPE_BASE_COLOR := Color(0.20, 0.48, 0.48)
const SHAPE_EMBLEM_COLOR := Color(0.92, 0.88, 0.78)
const SHAPE_BORDER_COLOR := Color(0.14, 0.24, 0.30)

const SIZE_BASE_COLOR := Color(0.68, 0.34, 0.28)
const SIZE_TRIM_COLOR := Color(0.84, 0.76, 0.60)

static var _tex_cache: Dictionary = {}

static func get_platform_texture() -> ImageTexture:
	if _tex_cache.has("platform_wood"):
		return _tex_cache["platform_wood"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var base := Color(0.56, 0.43, 0.30)
	var plank_alt := Color(0.52, 0.39, 0.27)
	var seam := Color(0.36, 0.26, 0.17)
	for y in range(size):
		var plank_row := int(y / 32)
		var row_col := base if (plank_row % 2 == 0) else plank_alt
		var is_h_seam := (y % 32) < 2
		for x in range(size):
			var v_offset := 64 if (plank_row % 2 == 1) else 0
			var is_v_seam := ((x + v_offset) % 128) < 2
			if is_h_seam or is_v_seam:
				img.set_pixel(x, y, seam)
			else:
				var grain := sin(float(x) * 0.18 + float(plank_row) * 1.7) * 0.018
				img.set_pixel(x, y, Color(
					clampf(row_col.r + grain, 0.0, 1.0),
					clampf(row_col.g + grain * 0.8, 0.0, 1.0),
					clampf(row_col.b + grain * 0.6, 0.0, 1.0)
				))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["platform_wood"] = tex
	return tex

static func get_pattern_texture(pattern_id: String) -> ImageTexture:
	if _tex_cache.has(pattern_id):
		return _tex_cache[pattern_id]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	match pattern_id:
		"blue_waves":
			img.fill(COLOR_BLUE_BG)
			for y in range(size):
				for x in range(size):
					var wave := sin(float(x) / float(size) * TAU * 2.0) * 8.5
					var band := fposmod(float(y) + wave, 32.0)
					if band < 10.5:
						img.set_pixel(x, y, COLOR_BLUE_STRIPE)
		"gold_dots":
			img.fill(COLOR_GOLD_BG)
			var centers := [
				Vector2(24, 24), Vector2(88, 24),
				Vector2(56, 56), Vector2(120, 56),
				Vector2(24, 88), Vector2(88, 88),
				Vector2(56, 120), Vector2(120, 120),
			]
			for y in range(size):
				for x in range(size):
					var p := Vector2(x, y)
					for c in centers:
						if p.distance_to(c) <= 13.5:
							img.set_pixel(x, y, COLOR_GOLD_DOT)
							break
						elif p.distance_to(c) <= 16.5:
							img.set_pixel(x, y, Color(1.0, 0.97, 0.86))
							break
		"circle":
			img.fill(SHAPE_BASE_COLOR)
			var center := Vector2(64, 64)
			for y in range(size):
				for x in range(size):
					var d := Vector2(x, y).distance_to(center)
					if d <= 42.0 and d >= 28.0:
						img.set_pixel(x, y, SHAPE_EMBLEM_COLOR)
					elif d < 28.0:
						img.set_pixel(x, y, Color(0.99, 0.90, 0.34))
					elif d <= 47.0:
						img.set_pixel(x, y, SHAPE_BORDER_COLOR)
		"triangle":
			img.fill(SHAPE_BASE_COLOR)
			var a := Vector2(64, 18)
			var b := Vector2(16, 108)
			var c := Vector2(112, 108)
			var ai := Vector2(64, 34)
			var bi := Vector2(30, 98)
			var ci := Vector2(98, 98)
			for y in range(size):
				for x in range(size):
					var p := Vector2(x, y)
					if _point_in_tri(p, ai, bi, ci):
						img.set_pixel(x, y, Color(0.99, 0.90, 0.34))
					elif _point_in_tri(p, a, b, c):
						img.set_pixel(x, y, SHAPE_EMBLEM_COLOR)
		_:
			img.fill(SIZE_BASE_COLOR)
			for y in range(size):
				for x in range(size):
					if x < 10 or x >= size - 10 or y < 10 or y >= size - 10:
						img.set_pixel(x, y, SIZE_TRIM_COLOR)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[pattern_id] = tex
	return tex

static func _point_in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	var has_neg := (d1 < 0.0) or (d2 < 0.0) or (d3 < 0.0)
	var has_pos := (d1 > 0.0) or (d2 > 0.0) or (d3 > 0.0)
	return not (has_neg and has_pos)

static func make_pattern_material(pattern_id: String, roughness: float = 0.45) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_pattern_texture(pattern_id)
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
	# Rounded storybook travel valise with warm leather straps, arched handle, brass clasps,
	# and an unmistakable sculpted 3D Circle or Triangle medallion!
	var root := Node3D.new()
	root.name = "Suitcase_" + shape_id
	var body_mat := make_solid_material(SHAPE_BASE_COLOR, 0.68)
	var leather_mat := make_solid_material(Color(0.46, 0.28, 0.16), 0.72)
	var brass_mat := make_solid_material(Color(0.86, 0.70, 0.28), 0.42, 0.25)
	var emblem_mat := make_solid_material(Color(0.94, 0.86, 0.48), 0.50)

	if shape_id == "circle":
		# Classic round vintage hatbox suitcase with leather rim & strap
		var body := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.33
		cyl.bottom_radius = 0.33
		cyl.height = 0.22
		cyl.radial_segments = 24
		body.mesh = cyl
		body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		body.material_override = body_mat
		body.position = Vector3(0.0, 0.33, 0.0)
		root.add_child(body)

		var rim := MeshInstance3D.new()
		var rtor := TorusMesh.new()
		rtor.inner_radius = 0.29
		rtor.outer_radius = 0.34
		rim.mesh = rtor
		rim.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		rim.material_override = leather_mat
		rim.position = Vector3(0.0, 0.33, 0.09)
		root.add_child(rim)

		var badge := MeshInstance3D.new()
		var b_cyl := CylinderMesh.new()
		b_cyl.top_radius = 0.19
		b_cyl.bottom_radius = 0.19
		b_cyl.height = 0.25
		b_cyl.radial_segments = 24
		badge.mesh = b_cyl
		badge.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		badge.material_override = emblem_mat
		badge.position = Vector3(0.0, 0.33, 0.0)
		root.add_child(badge)
	else:
		# Classic wooden-trimmed triangular prism travel case with leather trim & brass clasp
		var body := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.left_to_right = 0.5
		prism.size = Vector3(0.66, 0.58, 0.22)
		body.mesh = prism
		body.material_override = body_mat
		body.position = Vector3(0.0, 0.30, 0.0)
		root.add_child(body)

		var badge := MeshInstance3D.new()
		var b_prism := PrismMesh.new()
		b_prism.left_to_right = 0.5
		b_prism.size = Vector3(0.42, 0.38, 0.25)
		badge.mesh = b_prism
		badge.material_override = emblem_mat
		badge.position = Vector3(0.0, 0.28, 0.0)
		root.add_child(badge)

	# Arched leather handle & brass clasps on top
	var handle := MeshInstance3D.new()
	var htor := TorusMesh.new()
	htor.inner_radius = 0.08
	htor.outer_radius = 0.12
	handle.mesh = htor
	handle.scale = Vector3(1.25, 0.85, 0.65)
	handle.material_override = leather_mat
	handle.position = Vector3(0.0, 0.64, 0.0)
	root.add_child(handle)

	for sx in [-0.11, 0.11]:
		var clasp := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.05, 0.06, 0.08)
		clasp.mesh = cb
		clasp.material_override = brass_mat
		clasp.position = Vector3(sx, 0.62, 0.0)
		root.add_child(clasp)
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
	# Smooth, seamless storybook 7-band curved Rainbow Arch (no jagged block stair-stepping!)
	# with soft matte pastel-warm hues and fluffy cloud clusters at both bases.
	var root := Node3D.new()
	root.name = "RainbowTunnel"
	var colors := [
		Color(0.86, 0.34, 0.36),
		Color(0.90, 0.56, 0.28),
		Color(0.92, 0.80, 0.32),
		Color(0.38, 0.74, 0.44),
		Color(0.32, 0.64, 0.86),
		Color(0.46, 0.44, 0.80),
		Color(0.68, 0.44, 0.80),
	]
	var arch_holder := Node3D.new()
	arch_holder.rotation.y = 0.28
	root.add_child(arch_holder)

	var tube_seg := CylinderMesh.new()
	tube_seg.top_radius = 0.115
	tube_seg.bottom_radius = 0.115
	tube_seg.radial_segments = 12

	for idx in range(colors.size()):
		var radius := 3.55 - float(idx) * 0.20
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colors[idx]
		mat.emission_enabled = true
		mat.emission = colors[idx]
		mat.emission_energy_multiplier = 0.14
		mat.roughness = 0.72
		mat.metallic_specular = 0.05

		var segments := 40
		var seg_len := (PI * radius / float(segments)) * 1.22
		var b_cyl := tube_seg.duplicate() as CylinderMesh
		b_cyl.height = seg_len
		for s in range(segments):
			var amid := (float(s) + 0.5) / float(segments) * PI
			var seg := MeshInstance3D.new()
			seg.mesh = b_cyl
			seg.material_override = mat
			seg.position = Vector3(0.0, sin(amid) * radius, cos(amid) * radius)
			seg.rotation.x = amid
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arch_holder.add_child(seg)

	# Soft fluffy cloud clusters anchoring both sides of the rainbow arch
	var cloud_mat := make_solid_material(Color(0.82, 0.86, 0.90), 0.92)
	cloud_mat.metallic_specular = 0.04
	for cz in [-2.75, 2.75]:
		for off_r in [
			[Vector3(0.0, 0.45, cz), 0.72],
			[Vector3(0.45, 0.34, cz + 0.38), 0.56],
			[Vector3(-0.42, 0.32, cz - 0.36), 0.54],
			[Vector3(0.22, 0.68, cz - 0.12), 0.48],
		]:
			var puff := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = float(off_r[1])
			sp.height = float(off_r[1]) * 1.75
			puff.mesh = sp
			puff.material_override = cloud_mat
			puff.position = off_r[0]
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arch_holder.add_child(puff)
	return root
