extends MeshInstance3D

const LIFE := 0.48
var points: Array[Vector3] = []
var ages: Array[float] = []
var ribbon := ImmediateMesh.new()

func _ready() -> void:
	mesh = ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	set_process(false)

func sample(pos: Vector3) -> void:
	if not points.is_empty() and (ages.back() > 0.16 or points.back().distance_to(pos) > 2):
		ages.clear()
		points.clear()
	points.append(pos)
	ages.append(0.0)
	set_process(true)

func _process(delta: float) -> void:
	for i in ages.size():
		ages[i] += delta
	while not ages.is_empty() and (ages[0] >= LIFE or GameState.reduced_motion):
		points.pop_front()
		ages.pop_front()
	ribbon.clear_surfaces()
	if points.size() < 2:
		set_process(not points.is_empty())
		return
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_basis.z if camera else Vector3.UP
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()):
		var n := (points[i]-points[i-1]).cross(view).normalized()
		for band in 3:
			var color: Color = [Color("25afff"),Color.WHITE,Color("ffbd29")][band]
			for corner in [0,1,2,2,1,3]:
				var idx: int = i-1+corner%2
				var strength := 1.0-ages[idx]/LIFE
				color.a = strength*0.95
				ribbon.surface_set_color(color)
				ribbon.surface_add_vertex(points[idx]+n*(band+(corner>>1)-1.5)*0.095*strength)
	ribbon.surface_end()
