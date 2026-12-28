class_name Troublemaker
extends Node3D

signal transformed(creature_id: String)

@export var creature_id: String = "forest_puff"
@export var patrol_radius: float = 2.4
@export var patrol_speed: float = 1.4

var home_pos: Vector3 = Vector3.ZERO
var is_friendly: bool = false
var model_node: Node3D
var bubble_cage: MeshInstance3D = null
var _time: float = 0.0
var _squash_timer: float = 0.0
var _vfx: VFXManager

func setup(p_id: String, p_pos: Vector3, p_vfx: VFXManager, p_bubble_target: Vector3 = Vector3.ZERO) -> void:
	creature_id = p_id
	home_pos = p_pos
	global_position = p_pos
	_vfx = p_vfx
	add_to_group("troublemakers")
	add_to_group("lightning_reactors")

	var model_path := "res://assets/models/%s.glb" % creature_id
	var scene := load(model_path) as PackedScene
	if scene:
		model_node = scene.instantiate() as Node3D
		model_node.scale = Vector3.ONE * 1.25
		add_child(model_node)

	# Bubble Mischief surrounds the Golden Rabbit with a translucent floating bubble!
	if creature_id == "bubble_mischief" and p_bubble_target != Vector3.ZERO:
		bubble_cage = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 1.15
		sph.height = 2.3
		bubble_cage.mesh = sph
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.55, 0.90, 1.0, 0.34)
		mat.emission_enabled = true
		mat.emission = Color(0.45, 0.85, 1.0)
		mat.emission_energy_multiplier = 0.5
		mat.roughness = 0.08
		bubble_cage.material_override = mat
		bubble_cage.top_level = true
		add_child(bubble_cage)
		bubble_cage.global_position = p_bubble_target + Vector3(0, 0.9, 0)

	if GameState.is_creature_cleared(creature_id):
		apply_friendly_visuals(true)

func is_active_troublemaker() -> bool:
	return not is_friendly

func can_react_to_lightning() -> bool:
	return true

func _process(delta: float) -> void:
	_time += delta
	# Gentle circular patrol
	var ang := _time * patrol_speed
	var rad := patrol_radius * (0.55 if is_friendly else 1.0)
	var bob := absf(sin(_time * (4.2 if is_friendly else 3.0))) * (0.45 if creature_id == "forest_puff" else 0.25)
	var hover_base := 0.0 if creature_id == "forest_puff" else (0.55 if creature_id == "bubble_mischief" else 1.05)
	var desired := home_pos + Vector3(cos(ang) * rad, hover_base + bob, sin(ang) * rad)
	var vel := desired - global_position
	global_position = desired
	if Vector2(vel.x, vel.z).length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(vel.x, vel.z), clampf(delta * 6.0, 0.0, 1.0))

	if _squash_timer > 0.0:
		_squash_timer = maxf(0.0, _squash_timer - delta)
		var s := 1.0 + sin(_squash_timer * 24.0) * 0.25
		if model_node:
			model_node.scale = Vector3(1.25 * s, 1.25 / s, 1.25 * s)
	elif model_node:
		model_node.scale = model_node.scale.lerp(Vector3.ONE * 1.25, clampf(delta * 8.0, 0.0, 1.0))

	if bubble_cage and is_instance_valid(bubble_cage):
		bubble_cage.scale = Vector3.ONE * (1.0 + sin(_time * 3.5) * 0.04)

func on_lightning_hit(mira: Node3D) -> void:
	_squash_timer = 0.45
	if not is_friendly:
		var newly_cleared := GameState.mark_creature_cleared(creature_id)
		apply_friendly_visuals(false)
		if newly_cleared:
			AudioManager.play_sfx("transform_sparkle", 1.0)
			if _vfx:
				_vfx.spawn_burst(global_position + Vector3(0, 1.0, 0), [
					Color(1.0, 0.90, 0.30), Color(0.98, 0.55, 0.85), Color(0.45, 0.95, 0.65), Color(0.45, 0.88, 1.0)
				], 26, 4.8, 0.95, 0.12, 4.0)
			if mira and mira.has_node("MiraAnimator"):
				mira.get_node("MiraAnimator").trigger_celebrate(1.1)
			transformed.emit(creature_id)
	else:
		# Already friendly -> playful happy bounce & sparkles (no duplicate transformation!)
		AudioManager.play_sfx("flower_bloom", 0.75, randf_range(1.05, 1.2))
		if _vfx:
			_vfx.spawn_burst(global_position + Vector3(0, 1.0, 0), [Color(1.0, 0.92, 0.40), Color(0.98, 0.65, 0.88)], 12, 2.8, 0.65, 0.09, 2.8)

func apply_friendly_visuals(instant: bool) -> void:
	is_friendly = true
	if bubble_cage and is_instance_valid(bubble_cage):
		if not instant and _vfx:
			_vfx.spawn_burst(bubble_cage.global_position, [Color(0.55, 0.92, 1.0), Color(0.92, 0.78, 1.0), Color(1, 1, 1)], 20, 4.0, 0.8, 0.10, 3.0)
		bubble_cage.queue_free()
		bubble_cage = null

	# Warm friendly recolor + hide grumpy eyebrows!
	if model_node:
		_recolor_friendly(model_node)

func _recolor_friendly(node: Node) -> void:
	if node is MeshInstance3D:
		var nm := node.name.to_lower()
		if nm.contains("brow"):
			node.visible = false
		elif creature_id == "grumpy_cloud" and nm.contains("cloud"):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1.0, 0.95, 0.76)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.88, 0.42)
			mat.emission_energy_multiplier = 0.45
			node.material_override = mat
		elif creature_id == "forest_puff" and nm.contains("puff"):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.58, 0.88, 0.48)
			node.material_override = mat
		elif creature_id == "bubble_mischief" and nm.contains("bubble"):
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0.95, 0.74, 1.0, 0.82)
			mat.emission_enabled = true
			mat.emission = Color(0.92, 0.65, 1.0)
			mat.emission_energy_multiplier = 0.55
			node.material_override = mat
	for c in node.get_children():
		_recolor_friendly(c)
