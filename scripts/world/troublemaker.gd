class_name Troublemaker
extends Node3D

signal transformed(creature_id: String)

@export var creature_id: String = "forest_puff"
# Retain the original keys so completed encounters survive a model update.
const MODELS := {"forest_puff":"Spider","bubble_mischief":"Frog","grumpy_cloud":"Bee"}
const SCALES := {"forest_puff":0.37,"bubble_mischief":0.56,"grumpy_cloud":0.74}
var player: AnimationPlayer
var trick: Node3D
var den: Vector3
var _mira: Node3D
var _clip := ""
var _time := 0.0
var _vfx: VFXManager
var home_pos: Vector3 = Vector3.ZERO
var is_friendly: bool = false
var model_node: Node3D
var bubble_cage: MeshInstance3D = null
var max_hp: int = 3
var hp: int = 3
var _hp_bar_root: Node3D = null
var _hp_pips: Array[MeshInstance3D] = []
var _hit_flash_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _chase_pos: Vector3 = Vector3.ZERO

func setup(p_id: String, p_pos: Vector3, p_vfx: VFXManager, rabbit_pos: Vector3) -> void:
	creature_id = p_id
	home_pos = p_pos
	global_position = p_pos
	_vfx = p_vfx
	add_to_group("troublemakers")
	add_to_group("lightning_reactors")

	den = rabbit_pos
	_mira = get_tree().get_first_node_in_group("player")
	var scene := load("res://assets/critters/%s.glb" % MODELS[p_id]) as PackedScene
	model_node = scene.instantiate()
	model_node.scale = Vector3.ONE * SCALES[p_id]
	add_child(model_node)
	player = model_node.find_child("AnimationPlayer",true,false)
	trick = Node3D.new()
	add_child(trick)
	trick.top_level = true
	trick.global_position = den
	if p_id == "forest_puff":
		_spin_web()
	elif p_id == "grumpy_cloud":
		var flower := preload("res://assets/models/sunflower.glb").instantiate() as Node3D
		flower.scale = Vector3.ONE*0.48
		trick.add_child(flower)
	# Bubble Mischief surrounds the Golden Rabbit with a translucent floating bubble!
	if creature_id == "bubble_mischief" and rabbit_pos != Vector3.ZERO:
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
		bubble_cage.global_position = rabbit_pos + Vector3(0, 0.9, 0)
		for i in 4:
			var bubble := MeshInstance3D.new()
			bubble.mesh = sph
			bubble.material_override = mat
			trick.add_child(bubble)

	if GameState.is_creature_cleared(creature_id):
		hp = 0
		apply_friendly_visuals(true)
	else:
		hp = max_hp
		_chase_pos = home_pos
		_build_hp_bar()

func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "HPBar"
	_hp_bar_root.position = Vector3(0, 2.15, 0)
	add_child(_hp_bar_root)

	# Dark rounded backing bar
	var back := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.56, 0.28, 0.10)
	back.mesh = bmesh
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(0.12, 0.10, 0.16, 0.92)
	back.material_override = bmat
	_hp_bar_root.add_child(back)

	# 3 bright glowing HP segments (3 hits to defeat!)
	_hp_pips.clear()
	for i in range(max_hp):
		var pip := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.42, 0.18, 0.14)
		pip.mesh = pmesh
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pip.position = Vector3((float(i) - 1.0) * 0.48, 0.0, 0.03)
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.96, 0.24, 0.24)
		pmat.emission_enabled = true
		pmat.emission = Color(1.0, 0.28, 0.20)
		pmat.emission_energy_multiplier = 1.4
		pip.material_override = pmat
		_hp_bar_root.add_child(pip)
		_hp_pips.append(pip)

func _refresh_hp_bar() -> void:
	if not is_instance_valid(_hp_bar_root):
		return
	if is_friendly or hp <= 0:
		_hp_bar_root.visible = false
		return
	_hp_bar_root.visible = true
	for i in range(_hp_pips.size()):
		_hp_pips[i].visible = i < hp

func is_active_troublemaker() -> bool:
	return not is_friendly

func can_react_to_lightning() -> bool:
	return true

func _play(suffix: String, rate: float = 1.0) -> void:
	if _clip == suffix:
		return
	for key in player.get_animation_list():
		if key.get_slice("|",1)==suffix:
			player.get_animation(key).loop_mode = Animation.LOOP_LINEAR
			player.play(key,0.1,rate)
			_clip = suffix
			return
	push_error("Missing animal clip "+suffix)

func _spin_web() -> void:
	var silk := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ccf6ff")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	silk.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for spoke in 9:
		var a := Vector3.UP.rotated(Vector3.BACK,TAU*spoke/9)
		var b := Vector3.UP.rotated(Vector3.BACK,TAU*(spoke+1)/9)
		for r in [0.0,0.38,0.72,1.0]:
			var start: Vector3 = a*r
			var end: Vector3 = b*r if r else a*1.24
			var edge := (end-start).normalized().cross(Vector3.BACK)*0.012
			for v in [start-edge,start+edge,end+edge,start-edge,end+edge,end-edge]:
				silk.surface_add_vertex(v)
	silk.surface_end()
	var web := MeshInstance3D.new()
	web.mesh = silk
	web.position = Vector3(1.95,1.22,0.6)
	web.rotation.x = -0.36
	trick.add_child(web)

func _process(delta: float) -> void:
	var calm := GameState.reduced_motion
	_time += delta * (0.55 if calm else 1.0)
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if model_node:
			var base_sc: float = float(SCALES[creature_id])
			var sc: float = base_sc * (1.0 + sin(_hit_flash_timer * 32.0) * 0.22)
			model_node.scale = Vector3(sc, base_sc * 0.85, sc)
	elif model_node:
		model_node.scale = model_node.scale.lerp(Vector3.ONE * float(SCALES[creature_id]), clampf(delta * 10.0, 0.0, 1.0))

	player.speed_scale = 0.55 if calm else 1.0
	var t := _time
	var focus := _mira.global_position if is_instance_valid(_mira) else den
	var dist_to_mira := Vector2(focus.x - global_position.x, focus.z - global_position.z).length()
	var mira_dist_from_home := Vector2(focus.x - home_pos.x, focus.z - home_pos.z).length()
	var mira_is_low := focus.y < 1.35
	var offset := Vector3.ZERO
	var facing := focus - global_position

	# Active mini-battle AI! Spider is the aggressive chaser; Frog & Bee also engage!
	var engaging := not is_friendly and is_instance_valid(_mira) and mira_dist_from_home < 10.5 and dist_to_mira < 9.5
	if engaging:
		var chase_spd := 3.5 if creature_id == "forest_puff" else (2.9 if creature_id == "grumpy_cloud" else 2.4)
		var to_mira := Vector3(focus.x - global_position.x, 0.0, focus.z - global_position.z)
		var dir := to_mira.normalized() if to_mira.length_squared() > 0.01 else Vector3.FORWARD
		if _attack_cooldown <= 0.0:
			global_position.x += dir.x * chase_spd * delta
			global_position.z += dir.z * chase_spd * delta
		# Keep leashed near encounter arena
		var from_home := Vector3(global_position.x - home_pos.x, 0.0, global_position.z - home_pos.z)
		if from_home.length() > 9.0:
			var clamped := home_pos + from_home.normalized() * 9.0
			global_position.x = clamped.x
			global_position.z = clamped.z
		if creature_id == "forest_puff":
			_play("Spider_Jump" if dist_to_mira < 2.6 and not calm else "Spider_Walk", 1.55)
		elif creature_id == "bubble_mischief":
			_play("Jump", 1.25)
			global_position.y = absf(sin(t * 5.0)) * 0.55
		else:
			_play("Flying", 1.35)
			global_position.y = 0.65 + sin(t * 5.0) * 0.30

		# Bite / bump Mira if she gets too close without zapping! (Red ouch flash, NEVER dies!)
		if dist_to_mira < 1.55 and mira_is_low and _attack_cooldown <= 0.0:
			_attack_cooldown = 1.45
			if _mira.has_method("on_creature_ouch"):
				_mira.call("on_creature_ouch", global_position)
			# Small playful recoil back after biting
			global_position.x -= dir.x * 0.9
			global_position.z -= dir.z * 0.9
		if facing.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), 1.0 - exp(-delta * 10.0))
		if is_instance_valid(_hp_bar_root):
			_hp_bar_root.global_rotation = Vector3(-0.95, 0.0, 0.0)
		return

	facing = focus - home_pos
	match creature_id:
		"forest_puff":
			# Scuttle between the web and the trail, then lift the silk.
			var phase := fmod(t,4.4)
			if is_friendly:
				_play("Spider_Idle")
			elif phase < 3.4:
				var angle := phase*TAU/3.4
				offset = Vector3(-sin(angle)*1.28,0,0.65*sin(angle*2))
				facing = Vector3(-cos(angle),0,cos(angle*2))
				_play("Spider_Walk",1.25)
			else:
				_play("Spider_Jump" if phase<4.1 and not calm else "Spider_Idle")
		"bubble_mischief":
			var phase := fmod(t,4.0)
			if is_friendly:
				_play("Wave")
			else:
				if phase < 0.3:
					_play("Jump")
				elif phase < 0.69:
					_play("Jump_Idle")
				elif phase < 1.0:
					_play("Jump_Land")
				else:
					_play("No")
				var u := smoothstep(0.0,1.0,phase)
				var sign_x := 1.0 if fmod(t,8.0)<4 else -1.0
				offset = Vector3(sign_x*(2*u-1)*0.72,sin(u*PI)*(0.22 if calm else 0.75),0)
				if bubble_cage:
					bubble_cage.scale = Vector3.ONE*(1.0+sin(t*3.5)*0.04)
				for i in 4:
					var bubble := trick.get_child(i) as Node3D
					var f := fmod(t*0.45+i*0.25,1.0)
					bubble.global_position = (home_pos+offset+Vector3.UP).lerp(den+Vector3.UP,f)+Vector3.UP*sin(f*PI)*0.63
					bubble.scale = Vector3.ONE*maxf(0.001,sin(f*PI)*0.17)
		"grumpy_cloud":
			_play("Flying")
			var radius := 0.35 if is_friendly else 1.3
			offset = Vector3(sin(t*1.8)*radius,0.45+0.28*sin(t*3.6),sin(t*3.6)*radius*0.54)
			if not is_friendly:
				trick.global_position = home_pos+offset+Vector3(0,-0.24,0.28)
				trick.rotation.z = 0.28*sin(t*3)
	global_position = global_position.lerp(home_pos+offset,1-exp(-delta*20))
	if facing.length_squared()>0.01:
		rotation.y = lerp_angle(rotation.y,atan2(facing.x,facing.z),1-exp(-delta*9))
	if is_instance_valid(_hp_bar_root):
		_hp_bar_root.global_rotation = Vector3(-0.95, 0.0, 0.0)

func on_lightning_hit(mira: Node3D) -> void:
	if not is_friendly:
		hp -= 1
		_hit_flash_timer = 0.35
		_refresh_hp_bar()
		# Knock creature back playfully on each lightning hit!
		if is_instance_valid(mira):
			var away := Vector3(global_position.x - mira.global_position.x, 0.0, global_position.z - mira.global_position.z)
			if away.length_squared() > 0.01:
				global_position += away.normalized() * 1.4
		if hp > 0:
			AudioManager.play_sfx("impact_soft_heavy_001", 0.95, 1.1 + float(max_hp - hp) * 0.12)
			if _vfx:
				_vfx.spawn_burst(global_position + Vector3(0, 0.9, 0), [Color(0.45, 0.92, 1.0), Color(1.0, 0.85, 0.25)], 14, 3.6, 0.5, 0.09, 2.4)
			return
		# 3rd hit defeats & disables the troublemaker!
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
		# Repeat magic stays playful without touching progression.
		AudioManager.play_sfx("flower_bloom", 0.75, randf_range(1.05, 1.2))
		if _vfx:
			_vfx.spawn_burst(global_position + Vector3(0, 1.0, 0), [Color(1.0, 0.92, 0.40), Color(0.98, 0.65, 0.88)], 12, 2.8, 0.65, 0.09, 2.8)

func apply_friendly_visuals(instant: bool) -> void:
	is_friendly = true
	hp = 0
	_refresh_hp_bar()
	if bubble_cage and is_instance_valid(bubble_cage):
		if not instant and _vfx:
			_vfx.spawn_burst(bubble_cage.global_position, [Color(0.55, 0.92, 1.0), Color(0.92, 0.78, 1.0), Color(1, 1, 1)], 20, 4.0, 0.8, 0.10, 3.0)
		bubble_cage.queue_free()
		bubble_cage = null

	# A new color makes the change readable even when Mira returns later.
	var palette := {"Material":Color("8e67c1"), "Material.001":Color("80e8ff"),
		"Frog_Main":Color("75c858"), "Wings":Color("8aeeec")}
	for part in model_node.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var original: Material = part.mesh.surface_get_material(i)
			if original is StandardMaterial3D and palette.has(original.resource_name):
				var friendly := original.duplicate() as StandardMaterial3D
				friendly.albedo_color = palette[original.resource_name]
				part.set_surface_override_material(i,friendly)
	# Release the web and bubbles. The bee returns its stolen flower.
	if creature_id == "grumpy_cloud":
		trick.global_position = den+Vector3(1.6,0,0)
		trick.rotation = Vector3.ZERO
	else:
		trick.hide()
