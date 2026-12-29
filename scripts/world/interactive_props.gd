class_name InteractiveProps
extends Node

# Collection of lightweight, reusable interactive components for Rainbow Valley's 16+ reactions!

class WaterZone extends Node3D:
	var half_extents := Vector2(3.2, 34.0)
	func contains_xz(x: float, z: float) -> bool:
		return absf(x - global_position.x) <= half_extents.x and absf(z - global_position.z) <= half_extents.y

class BridgeZone extends Node3D:
	var half_extents := Vector2(4.4, 2.5)
	func contains_xz(x: float, z: float) -> bool:
		return absf(x - global_position.x) <= half_extents.x and absf(z - global_position.z) <= half_extents.y

class BumpableTree extends StaticBody3D:
	var visual: Node3D
	var vfx: VFXManager
	var _shake: float = 0.0
	var _cooldown: float = 0.0
	func on_player_bump(hit_pos: Vector3) -> void:
		if _cooldown > 0.0:
			return
		_cooldown = 0.85
		_shake = 0.45
		AudioManager.play_sfx("impact_wood_medium_000", 0.72, randf_range(0.92, 1.08))
		if vfx:
			vfx.spawn_leaf_burst(global_position)
			vfx.spawn_burst(hit_pos + Vector3(0, 0.6, 0), [Color(1.0, 0.92, 0.45), Color(0.55, 0.92, 0.45)], 7, 2.0, 0.45, 0.06, 1.8)
		GameState.register_reaction("tree_bump_shake_leaves")
	func _process(delta: float) -> void:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _shake > 0.0 and visual:
			_shake = maxf(0.0, _shake - delta)
			visual.rotation.z = sin(_shake * 38.0) * 0.09 * (_shake / 0.45)
		elif visual:
			visual.rotation.z = lerpf(visual.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

class MagicFlower extends Node3D:
	var closed_mesh: Node3D
	var open_mesh: Node3D
	var vfx: VFXManager
	var is_open: bool = false
	var _reset_timer: float = 0.0
	func setup(p_vfx: VFXManager) -> void:
		vfx = p_vfx
		add_to_group("lightning_reactors")
		add_to_group("assist_flowers")
		var s_closed := load("res://assets/models/magic_flower_closed.glb") as PackedScene
		var s_open := load("res://assets/models/magic_flower_open.glb") as PackedScene
		if s_closed:
			closed_mesh = s_closed.instantiate() as Node3D
			closed_mesh.scale = Vector3.ONE * 1.35
			add_child(closed_mesh)
		if s_open:
			open_mesh = s_open.instantiate() as Node3D
			open_mesh.scale = Vector3.ONE * 1.35
			open_mesh.visible = false
			add_child(open_mesh)
	func can_react_to_lightning() -> bool:
		return not is_open
	func can_assist_bloom() -> bool:
		return not is_open
	func on_lightning_hit(_mira: Node3D) -> void:
		if is_open:
			return
		is_open = true
		_reset_timer = 14.0 # Repeatable magic!
		if closed_mesh:
			closed_mesh.visible = false
		if open_mesh:
			open_mesh.visible = true
			open_mesh.scale = Vector3.ONE * 0.4
		AudioManager.play_sfx("flower_bloom", 0.9, randf_range(0.96, 1.08))
		if vfx:
			vfx.spawn_burst(global_position + Vector3(0, 0.8, 0), [Color(1.0, 0.65, 0.92), Color(1.0, 0.92, 0.35), Color(0.55, 0.92, 1.0)], 14, 3.0, 0.8, 0.09, 3.2)
		GameState.register_reaction("lightning_opens_flower")
		GameState.register_reaction("butterflies_from_flower")
	func _process(delta: float) -> void:
		if is_open:
			if open_mesh:
				open_mesh.scale = open_mesh.scale.lerp(Vector3.ONE * 1.35, clampf(delta * 8.0, 0.0, 1.0))
			_reset_timer -= delta
			if _reset_timer <= 0.0:
				is_open = false
				if closed_mesh:
					closed_mesh.visible = true
				if open_mesh:
					open_mesh.visible = false

class MagicStone extends Node3D:
	var vfx: VFXManager
	var is_lit: bool = false
	var _lit_timer: float = 0.0
	var _glow_halo: MeshInstance3D
	func setup(p_vfx: VFXManager) -> void:
		vfx = p_vfx
		add_to_group("lightning_reactors")
		var s := load("res://assets/models/magic_stone.glb") as PackedScene
		if s:
			var m := s.instantiate() as Node3D
			m.scale = Vector3.ONE * 1.25
			add_child(m)
		# Lightweight unshaded glow halo instead of OmniLight3D (eliminates WebGL/mobile omni-light shader stutters!)
		_glow_halo = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 1.35
		sph.height = 2.7
		sph.radial_segments = 12
		sph.rings = 6
		_glow_halo.mesh = sph
		_glow_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.albedo_color = Color(0.35, 0.90, 1.0, 0.28)
		_glow_halo.material_override = gmat
		_glow_halo.position = Vector3(0, 1.15, 0)
		_glow_halo.visible = false
		add_child(_glow_halo)
	func can_react_to_lightning() -> bool:
		return true
	func on_lightning_hit(_mira: Node3D) -> void:
		is_lit = true
		_lit_timer = 12.0
		if _glow_halo:
			_glow_halo.visible = true
		AudioManager.play_sfx("stone_chime", 0.9, randf_range(0.95, 1.12))
		if vfx:
			vfx.spawn_ring(global_position, Color(0.38, 0.90, 1.0, 0.9), 0.4, 2.6, 0.55)
		GameState.register_reaction("lightning_lights_stone")
	func _process(delta: float) -> void:
		if is_lit:
			_lit_timer -= delta
			if _lit_timer <= 0.0:
				is_lit = false
				if _glow_halo:
					_glow_halo.visible = false

class WobbleMushroom extends Node3D:
	var vfx: VFXManager
	var _wobble: float = 0.0
	var _cooldown: float = 0.0
	func setup(p_vfx: VFXManager, p_scale: float = 1.15) -> void:
		vfx = p_vfx
		add_to_group("lightning_reactors")
		var s := load("res://assets/models/mushroom_giant.glb") as PackedScene
		if s:
			var m := s.instantiate() as Node3D
			m.scale = Vector3.ONE * p_scale
			add_child(m)
	func can_react_to_lightning() -> bool:
		return _cooldown <= 0.0
	func trigger_wobble() -> void:
		if _cooldown > 0.0:
			return
		_cooldown = 0.9
		_wobble = 0.65
		AudioManager.play_sfx("mushroom_chime", 0.8, randf_range(0.9, 1.2))
		if vfx:
			vfx.spawn_burst(global_position + Vector3(0, 1.4, 0), [Color(1.0, 0.94, 0.55), Color(0.98, 0.55, 0.65)], 8, 2.0, 0.6, 0.07, 2.2)
		GameState.register_reaction("mushroom_wobble_chime")
	func on_lightning_hit(_mira: Node3D) -> void:
		trigger_wobble()
		if not GameState.reduced_motion:
			var jump := create_tween()
			jump.tween_property(self, "position:y", 0.36, 0.2)
			jump.tween_property(self, "position:y", 0.0, 0.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	func _process(delta: float) -> void:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _wobble > 0.0:
			_wobble = maxf(0.0, _wobble - delta)
			rotation.z = sin(_wobble * 28.0) * 0.22 * (_wobble / 0.65)
		else:
			rotation.z = lerpf(rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			var players := get_tree().get_nodes_in_group("player")
			if not players.is_empty():
				var p: Node3D = players[0]
				if Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 1.55 and p.global_position.y < 1.0:
					trigger_wobble()

const RollableToy = preload("res://scripts/world/toy.gd")

class GardenGate extends Node3D:
	var doors: Array[Node3D] = []
	var _is_open := false
	func setup() -> void:
		var scene := preload("res://assets/models/fence.glb")
		for side in [-1,1]:
			var leaf := scene.instantiate() as Node3D
			leaf.scale.x = 1.66
			leaf.position = Vector3(side*1.97,0,0.24)
			add_child(leaf)
			doors.append(leaf)
		if GameState.get_home_count()>0:
			_is_open = true
			_slide(1.0)

	func _slide(weight: float) -> void:
		for i in doors.size():
			var x := 6.0 if _is_open else 1.97
			doors[i].position.x = lerpf(doors[i].position.x,x if i else -x,weight)
			doors[i].visible = absf(doors[i].position.x)<5.95

	func _process(delta: float) -> void:
		var players := get_tree().get_nodes_in_group("player")
		var near := false
		if not players.is_empty():
			var p: Node3D = players[0]
			near = Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 4.2
		near = near or GameState.get_home_count() > 0
		for id in GameState.RABBIT_IDS:
			near = near or GameState.get_rabbit_state(id) == GameState.RabbitState.RETURNING_HOME
		if near and not _is_open:
			_is_open = true
			AudioManager.play_sfx("impact_wood_light_000", 0.55, 1.2)
			GameState.register_reaction("cottage_gate_opens")
		elif not near:
			_is_open = false
		_slide(clampf(delta*9,0,1))

class CritterReactor extends Node3D:
	# Handles Butterflies, Birds, Fish, and Fireflies!
	var kind: String = "butterfly"
	var home_pos: Vector3 = Vector3.ZERO
	var _time: float = 0.0
	var _scatter_timer: float = 0.0
	var _scatter_dir := Vector3.RIGHT
	var _meshes: Array[MeshInstance3D] = []
	func setup(p_kind: String, p_pos: Vector3) -> void:
		kind = p_kind
		home_pos = p_pos
		position = p_pos
		var col := Color(1.0, 0.82, 0.30)
		var count := 3
		if kind == "bird":
			col = Color(0.32, 0.72, 0.98)
			count = 2
		elif kind == "fish":
			col = Color(0.98, 0.54, 0.24)
			count = 3
		elif kind == "firefly":
			col = Color(0.98, 0.96, 0.42)
			count = 5
		# A flock shares its geometry and tint. These tiny props occupy a few pixels.
		var sph := SphereMesh.new()
		sph.radial_segments = 10
		sph.rings = 5
		sph.radius = 0.14 if kind != "firefly" else 0.07
		sph.height = sph.radius * (1.2 if kind == "fish" else 1.8)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		if kind == "firefly":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 2.5
		sph.material = mat
		for i in range(count):
			var mi := MeshInstance3D.new()
			mi.mesh = sph
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_meshes.append(mi)
	func _process(delta: float) -> void:
		_time += delta
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and _scatter_timer <= 0.0:
			var p: Node3D = players[0]
			var diff := Vector3(global_position.x - p.global_position.x, 0.0, global_position.z - p.global_position.z)
			if diff.length() < 3.6:
				_scatter_timer = 2.6
				_scatter_dir = diff.normalized() if diff.length_squared() > 0.01 else Vector3.RIGHT
				if kind == "bird":
					AudioManager.play_sfx("bird_chirp", 0.55, randf_range(0.95, 1.15))
					GameState.register_reaction("birds_take_off")
				elif kind == "fish":
					AudioManager.play_sfx("water_splash", 0.45, 1.25)
					GameState.register_reaction("fish_dart_away")
				elif kind == "firefly":
					GameState.register_reaction("fireflies_scatter")
				else:
					GameState.register_reaction("butterflies_scatter")
		if _scatter_timer > 0.0:
			_scatter_timer = maxf(0.0, _scatter_timer - delta)
			var lift := 2.4 if kind in ["bird", "butterfly", "firefly"] else 0.0
			var target := home_pos + _scatter_dir * 4.2 + Vector3(0, lift, 0)
			global_position = global_position.lerp(target, clampf(delta * 3.8, 0.0, 1.0))
		else:
			global_position = global_position.lerp(home_pos, clampf(delta * 1.8, 0.0, 1.0))
		for i in range(_meshes.size()):
			var a := _time * (2.6 + float(i) * 0.5) + float(i) * 2.1
			var r := 0.55 + float(i) * 0.18
			var y_off := 0.15 if kind == "fish" else (0.9 + sin(a * 2.0) * 0.35)
			_meshes[i].position = Vector3(cos(a) * r, y_off, sin(a) * r)
