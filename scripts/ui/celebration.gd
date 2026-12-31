extends Node2D

const COLORS := [Color("ff5578"),Color("ff9d41"),Color("ffe353"),Color("53e7a0"),Color("35ccfc"),Color("7a87ff"),Color("dc83fc")]
var draw_rainbow := true
var events: Array[Dictionary] = []
var sound_wait := 0.0

func _ready() -> void:
	set_process(false)

func clear() -> void:
	events.clear()
	queue_redraw()
	set_process(false)
	sound_wait = 0.0

func start(point: Vector2, finale: bool) -> void:
	if events.size() >= 4:
		events.pop_front()
	var size := get_viewport_rect().size
	events.append({"anchor":point/size,"elapsed":0.0,"big":finale})
	if sound_wait <= 0.0 or finale:
		AudioManager.play_sfx("transform_sparkle" if finale else "bird_chirp",0.39 if finale else 0.22,1.14)
		sound_wait = 0.42
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	sound_wait = maxf(0.0,sound_wait-delta)
	for i in range(events.size()-1,-1,-1):
		var e := events[i]
		var before := float(e.elapsed)
		e.elapsed += delta
		if e.big and before < 0.58 and e.elapsed >= 0.58:
			AudioManager.play_sfx("mushroom_chime",0.38,1.12)
		if e.elapsed > (3.4 if e.big else 1.35):
			events.remove_at(i)
	queue_redraw()
	if events.is_empty():
		set_process(false)

func _draw() -> void:
	var size := get_viewport_rect().size
	for e in events:
		var t := float(e.elapsed)
		var at: Vector2 = e.anchor * size
		var still := GameState.reduced_motion
		var alpha := smoothstep(0,0.12,t) * (1.0-smoothstep(0.84,1.35,t))
		if alpha > 0:
			_blossom(at,0.43 if still else t/1.35,alpha,12,110.0)
		if e.big:
			_festival(size,t,still)

# Batch each firework into one triangle list. The two fans are the
# four-point star and its white centre. Reuse topology across frames.
var _fans := {}
var _shape := PackedVector2Array()

func _prepare_stars(count: int) -> void:
	if _shape.is_empty():
		for core in [false, true]:
			_shape.append(Vector2.ZERO)
			for j in 8:
				var radius := 0.24 if core else (1.0 if j%2 == 0 else 0.32)
				_shape.append(Vector2.from_angle(j*PI/4) * radius)
	if not _fans.has(count):
		var indices := PackedInt32Array()
		for fan in count*2:
			var base := fan*9
			for j in 8:
				indices.append(base)
				indices.append(base+1+j)
				indices.append(base+1+(j+1)%8)
		_fans[count] = indices

func _blossom(at: Vector2, u: float, alpha: float, count: int, reach: float) -> void:
	_prepare_stars(count)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.resize(count*18)
	colors.resize(count*18)
	var r := 6.0+6.0*(1-u)
	var white := Color(Color.WHITE,alpha)
	var d := reach * (1.0-pow(1.0-u,3))
	for i in count:
		var ray := Vector2.from_angle(TAU*i/count+0.15)
		var c := Color(COLORS[i%7],alpha)
		var p := at + ray*d*(0.78 if i%2 else 1.0) + Vector2.DOWN*reach*u*u*0.52
		draw_line(p-ray*20*(1-u),p,c,4.0,true)
		for j in 18:
			points[i*18+j] = p + _shape[j]*r
			colors[i*18+j] = c if j < 9 else white
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_fans[count],points,colors)

func _festival(size: Vector2,t: float,still: bool) -> void:
	var a := smoothstep(0,0.32,t)*(1.0-smoothstep(2.48,3.36,t))
	var mid := Vector2(size.x*0.5,size.y*0.56)
	var span := 1.0 if still else smoothstep(0,0.70,t)
	if draw_rainbow:
		for i in 7:
			draw_arc(mid,size.y*0.52-i*9.0,PI*1.14,PI*(1.14+0.72*span),64,Color(COLORS[i],a*0.88),9.5,true)
	for i in 6:
		var side := 1 if i%2==0 else -1
		var x := (0.5+side*(0.29+0.053*(i/2)))*size.x
		var u := 0.68 if still else clampf((t-0.14*i)/2.64,0,1)
		var center := Vector2(x+sin(u*8+i)*16,size.y*(1.13-1.31*u))
		_balloon(center,Color(COLORS[(i*3)%7],a))
	if still:
		return
	for i in 5:
		var u := (t-0.3-i*0.39)/1.05
		if u>0 and u<1:
			_blossom(Vector2(size.x*[0.23,0.75,0.46,0.31,0.68][i],size.y*(0.16+0.09*(i%3))),u,1.0-smoothstep(0.55,1,u),22,132)
	for i in 60:
		var u := fmod(t*0.42 + i*0.173,1.0)
		var p := Vector2(fmod(i*0.618,1.0)*size.x+18*sin(12*u+i),u*size.y)
		var v := Vector2.from_angle(i+t*5)*6
		draw_line(p-v,p+v,Color(COLORS[i%7],a),5,true)

func _balloon(p: Vector2,c: Color) -> void:
	draw_polyline(PackedVector2Array([p,p+Vector2(3,50),p+Vector2(-5,72),p+Vector2(1,93)]),Color(Color.WHITE,c.a*0.88),2,true)
	draw_set_transform(p,0,Vector2(0.84,1))
	draw_circle(Vector2.ZERO,36,c.darkened(0.17),true,-1,true)
	draw_circle(Vector2(-2,-4),32,c,true,-1,true)
	draw_arc(Vector2.ZERO,24,3.62,4.43,12,Color(Color.WHITE,c.a*0.85),6,true)
	draw_colored_polygon(PackedVector2Array([Vector2(0,33),Vector2(-6,42),Vector2(6,42)]),c)
	draw_set_transform(Vector2.ZERO)
