extends Node3D

const AURA := "res://assets/rescue/ef_holy01.efkefc"
var _age := 0.0
var _pieces: Array[Node3D] = []
var _aura: Node3D
var _calm := false
var used_plugin := false

func start(center: Vector3, use_plugin: bool) -> void:
	global_position = center
	_calm = GameState.reduced_motion
	if use_plugin and not _calm and DisplayServer.get_name() != "headless" and ClassDB.class_exists("EffekseerEmitter3D") and ResourceLoader.exists(AURA):
		var effect := load(AURA)
		if effect:
			_aura = ClassDB.instantiate("EffekseerEmitter3D")
			_aura.set("autoplay",false)
			_aura.set("effect",effect)
			_aura.scale = Vector3.ONE * 0.33
			_aura.position.y = -0.7
			add_child(_aura)
			_aura.call("play")
			used_plugin = _aura.call("is_playing")
	# Gold four-point glints and two pairs of folding wings.
	var star := _shape([Vector2(0,1),Vector2(0.23,0.23),Vector2(0.76,0),Vector2(0.23,-0.23),Vector2(0,-1),Vector2(-0.23,-0.23),Vector2(-0.76,0),Vector2(-0.23,0.23)], Color("ffbe26"))
	var wing := _shape([Vector2(0,0),Vector2(0.55,0.97),Vector2(1.05,1),Vector2(1.13,0.5),Vector2(0.62,0.02),Vector2(0.85,-0.49),Vector2(0.49,-0.82),Vector2(0.1,-0.53)],Color("f759a0"))
	for i in range(4 if _calm else 12):
		var piece := Node3D.new()
		add_child(piece)
		_pieces.append(piece)
		piece.rotation.x = -0.6
		for side in ([1,-1] if i%3 == 0 else [1]):
			var face := MeshInstance3D.new()
			face.mesh = wing if i%3 == 0 else star
			face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			face.scale.x = side
			piece.add_child(face)
	_process(0)

func _shape(points: Array, tint: Color) -> Mesh:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = tint
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for i in points.size():
		mesh.surface_add_vertex(Vector3.ZERO)
		for p in [points[i],points[(i+1)%points.size()]]:
			mesh.surface_add_vertex(Vector3(p.x,p.y,0))
	mesh.surface_end()
	return mesh

func _process(delta: float) -> void:
	_age += delta
	if GameState.reduced_motion and not _calm:
		queue_free()
		return
	var t := minf(1,_age / (0.9 if _calm else 1.8))
	for i in _pieces.size():
		var piece := _pieces[i]
		var angle := TAU*i/_pieces.size() + (0.0 if _calm else t*0.85)
		var radius := 0.96 if _calm else 0.45 + 1.6*(1.0-pow(1.0-t,3))
		piece.position = Vector3(cos(angle)*radius,0.32 if _calm else t*(1.5+i%3*0.38),sin(angle)*radius)
		var size := 0.21 if i%3 == 0 else 0.17
		piece.scale = Vector3.ONE * maxf(0.001,size*smoothstep(0,0.15,t)*(1.0-smoothstep(0.65,1.0,t)))
		if i%3 == 0 and not _calm:
			for face in piece.get_children():
				face.rotation.y = face.scale.x * (0.45 + sin(_age*17+i)*0.43)
	if t >= 1:
		queue_free()
