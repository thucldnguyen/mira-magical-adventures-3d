extends Node3D

const COLORS := [Color("ff4666"),Color("ff9239"),Color("ffdf45"),Color("5de58e"),Color("45d6ff"),Color("5476f6"),Color("bd74ff")]
var age := 0.0
var spells: Node3D
var arch := ImmediateMesh.new()
var ornaments := ImmediateMesh.new()
var launch := 0

func start(center: Vector3, effects: Node3D, instant: bool) -> void:
	spells = effects
	global_position = center + Vector3(0,0.25,-1.4)
	for mesh in [arch,ornaments]:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		instance.material_override = material
		add_child(instance)
	if instant or GameState.reduced_motion:
		_finish()

func _finish() -> void:
	_draw_arch(1.0)
	ornaments.clear_surfaces()
	set_process(false)

func _point(t: float, band: float) -> Vector3:
	return Vector3(-cos(PI*t)*(6.05-band*0.16),sin(PI*t)*(3.18-band*0.145),0)

func _draw_arch(progress: float) -> void:
	arch.clear_surfaces()
	arch.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 7:
		for i in 60:
			var a := progress*i/60
			var b := progress*(i+1)/60
			var p := _point(a,j)
			var q := _point(b,j)
			var r := _point(b,j+1)
			var s := _point(a,j+1)
			for v in [p,q,r,p,r,s]:
				arch.surface_set_color(COLORS[j].lightened(0.23 if v == p or v == q else 0.0))
				arch.surface_add_vertex(v)
	arch.surface_end()

func _heart(center: Vector3, radius: float) -> void:
	var prev := Vector3.ZERO
	for step in 33:
		var a := step*TAU/32
		var p := Vector3(16*pow(sin(a),3),13*cos(a)-5*cos(2*a)-2*cos(3*a)-cos(4*a),0) * radius/16
		if step:
			ornaments.surface_set_color(Color("ff94bc") if a > 5 else Color("ff3578"))
			for v in [center,center+prev,center+p]:
				ornaments.surface_add_vertex(v)
		prev = p

func _star(center: Vector3, radius: float, color: Color) -> void:
	ornaments.surface_set_color(color)
	for i in 4:
		var arm := Vector3.UP.rotated(Vector3.BACK,i*PI/2)*radius
		var side := Vector3(-arm.y,arm.x,0)
		for p in [center,center+arm,center+(arm+side)*0.24,center,center+(arm+side)*0.24,center+side]:
			ornaments.surface_add_vertex(p)

func _process(delta: float) -> void:
	age += delta
	if GameState.reduced_motion or age >= 6.4:
		_finish()
		return
	if age-delta < 1.15:
		_draw_arch(smoothstep(0,1.15,age))
	if launch < 4 and age > 0.12+launch*0.92:
		var x := -6.25 if launch%2 == 0 else 6.25
		spells.play(spells.FIREWORKS,global_position+Vector3(x,0.2,0.5),0.2,2.3,1.5,COLORS[launch])
		launch += 1
	ornaments.clear_surfaces()
	ornaments.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var t := (age-0.18*i)/2.95
		if t > 0 and t < 1:
			var side := -1 if i%2 == 0 else 1
			_heart(Vector3(side*(1.0+i%5*0.47+sin(6*t+i)*0.38),0.75+t*2.8,1.45),sin(t*PI)*(0.17+0.04*(i%3)))
	for i in 4:
		var t := (age-0.72-i*0.92)/1.45
		if t > 0 and t < 1:
			var center := Vector3(-6.25 if i%2 == 0 else 6.25,2.05+i%2*0.3,0.8)
			for ray in 22:
				var dir := Vector3.RIGHT.rotated(Vector3.BACK,ray*TAU/22)
				var offset := dir*(1.0-pow(1-t,3))*(1.2+ray%2*0.65)-Vector3.UP*t*t
				for k in 3:
					_star(center+offset*(0.62+k*0.12),0.055*sin(t*PI),Color("fff3a9"))
				_star(center+offset,0.2*sin(PI*sqrt(t)),COLORS[(ray+i)%7])
	for i in 22:
		var t := (i+0.5)/22.0
		var size := (0.1+0.065*sin(i+age*5))*minf(1,6.4-age)
		_star(_point(t,i%7+0.5)+Vector3.BACK*0.06,size if t < smoothstep(0,1.15,age) else 0.0,Color.WHITE)
	ornaments.surface_end()
