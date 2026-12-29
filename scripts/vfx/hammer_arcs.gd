extends Node3D
var source: Node3D
var duration := 0.0
var age := 0.0
var layers: Array[ImmediateMesh] = []
static var _shared_mats: Array[StandardMaterial3D] = []

func _ensure_mats() -> void:
	if not _shared_mats.is_empty():
		return
	for color in [Color("1278ed"), Color("76efff"), Color.WHITE]:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared_mats.append(mat)

func start(marker: Node3D, seconds: float) -> void:
	_ensure_mats()
	source = marker
	duration = seconds
	for i in range(3):
		var strip := MeshInstance3D.new()
		strip.material_override = _shared_mats[i]
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.mesh = ImmediateMesh.new()
		layers.append(strip.mesh)
		add_child(strip)
	_process(0)

func _process(delta: float) -> void:
	age += delta
	if age >= duration or not is_instance_valid(source) or GameState.reduced_motion:
		queue_free()
		return
	# Work in hammer axes but keep world-space thickness through hand scaling.
	global_transform = source.global_transform.orthonormalized()
	var t := age / duration
	var camera := get_viewport().get_camera_3d()
	var view := global_basis.inverse() * (camera.global_basis.z if camera else Vector3.BACK)
	for layer in layers:
		layer.clear_surfaces()
		layer.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for arc in 3:
		var prev := Vector3.ZERO
		for i in 14:
			var u := i/13.0
			var theta := TAU*(arc/3.0+u*0.48+t*0.65)
			var r := sin(PI*u)*(0.33+0.13*t+0.09*sin(i*17+arc+floor(t*6)))
			var point := Vector3(cos(theta)*r,lerpf(-0.76+0.42*t,0.1,u)+0.07*sin(i*5+theta),sin(theta)*r)
			if i > 0:
				var n := (point-prev).cross(view).normalized()
				for j in 3:
					var edge: Vector3 = n * [0.043,0.026,0.012][j]
					var lift := view * j * 0.006
					for p in [prev-edge,prev+edge,point+edge,point+edge,point-edge,prev-edge]:
						layers[j].surface_add_vertex(p+lift)
			prev = point
	for layer in layers:
		layer.surface_end()
