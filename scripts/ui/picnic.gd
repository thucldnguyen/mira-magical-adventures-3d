extends Control

signal closed

enum Act { MATCH, SHARE, RECIPE, PARTY }
const FONT = preload("res://assets/fonts/BeVietnamPro-ExtraBold.ttf")
const BUNNIES = [
	preload("res://assets/ui/rabbit_white_icon.svg"),
	preload("res://assets/ui/rabbit_golden_icon.svg"),
	preload("res://assets/ui/rabbit_gray_icon.svg")
]
const HEART = preload("res://assets/ui/heart_icon.svg")
const HOME = preload("res://assets/ui/home_icon.svg")
const INK = Color("482c46")
const CREAM = Color("fff9e5")
const NAMES = ["Thỏ Trắng", "Thỏ Vàng", "Thỏ Xám"]
const FOODS = ["táo", "cà rốt", "nho"]

var act := Act.MATCH
var step := 0
var wishes := [0, 1, 2]
var choices := [0, 1, 2]
var served := [false, false, false]
var cards: Array[Button] = []
var home: Button
var replay: Button
var keyboard := false
var idle := 0.0
var hint := false
var waiting := false
var happy := -1
var clock := 0.0

func _ready() -> void:
	size = Vector2(1280,720)
	get_parent().resized.connect(_fit)
	_fit()
	home = _button(Rect2(40,28,110,94), closed.emit)
	for i in 3:
		cards.append(_button(Rect2(0,408,280,236), choose.bind(i)))
	replay = _button(Rect2(480,565,320,102), restart)
	restart()

func _fit() -> void:
	position = (get_parent().size - size) / 2

func _button(box: Rect2, action: Callable) -> Button:
	var b := Button.new()
	b.position = box.position
	b.size = box.size
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["focus","hover","pressed","normal"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.focus_entered.connect(queue_redraw)
	b.focus_exited.connect(queue_redraw)
	add_child(b)
	return b

func restart() -> void:
	AudioManager.clear_dialogue_queue()
	act = Act.MATCH
	step = 0
	served.fill(false)
	wishes.shuffle()
	_layout()

func _layout() -> void:
	idle = 0.0
	hint = false
	happy = -1
	waiting = false
	choices = [0,1,2]
	if act == Act.MATCH and step == 0:
		choices = [wishes[0],wishes[1]]
	if act != Act.SHARE:
		choices.shuffle()
	replay.visible = act == Act.PARTY
	for i in 3:
		cards[i].visible = not replay.visible and i < choices.size()
		cards[i].position.x = 500 + (i - (choices.size()-1)*0.5)*340
	if replay.visible:
		replay.grab_focus()
	else:
		cards[0].grab_focus()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		keyboard = false
		queue_redraw()
	if event is InputEventKey and event.pressed and not event.echo:
		keyboard = true
		queue_redraw()
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
		elif event.keycode in [KEY_DOWN, KEY_SPACE]:
			var selected := get_viewport().gui_get_focus_owner()
			if selected == home or selected == replay or selected in cards:
				get_viewport().set_input_as_handled()
				selected.pressed.emit()

func _correct(i: int) -> bool:
	if act == Act.SHARE:
		return not served[i]
	return choices[i] == wishes[step]

func choose(i: int) -> void:
	if waiting or act == Act.PARTY or i >= choices.size():
		return
	if not _correct(i):
		hint = true
		queue_redraw()
		return
	waiting = true
	hint = false
	happy = i
	clock = 0.0
	if act == Act.SHARE:
		served[i] = true
	AudioManager.play_sfx("mushroom_chime",0.65,0.9 + step*0.18)
	queue_redraw()
	await get_tree().create_timer(0.75).timeout
	step += 1
	if step == (2 if act == Act.RECIPE else 3):
		act += 1
		step = 0
		if act == Act.RECIPE:
			AudioManager.queue_dialogue("picnic_count")
		elif act == Act.PARTY:
			AudioManager.queue_dialogue("picnic_thanks")
			AudioManager.play_sfx("flower_bloom",0.5)
	_layout()

func _process(delta: float) -> void:
	if act != Act.PARTY and not waiting and not hint:
		idle += delta
		if idle >= 6.0:
			hint = true
			queue_redraw()
	if not GameState.reduced_motion and (waiting or act == Act.PARTY):
		clock += delta
		queue_redraw()

func _panel(box: Rect2, color: Color, edge: Color, radius := 36) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(6)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color("47244436")
	style.shadow_size = 6
	style.shadow_offset = Vector2(0,6)
	draw_style_box(style,box)

func _text(s: String, y: float, pts := 36, color := INK) -> void:
	draw_string(FONT,Vector2(0,y),s,HORIZONTAL_ALIGNMENT_CENTER,1280,pts,color)

func _icon(tex: Texture2D, center: Vector2, width: float) -> void:
	draw_texture_rect(tex,Rect2(center-Vector2.ONE*width/2,Vector2.ONE*width),false)

func _fruit(id: int, p: Vector2, zoom: float) -> void:
	draw_set_transform(p,0,Vector2.ONE*zoom)
	var leaf := Color("4f993b")
	match id:
		0:
			draw_line(Vector2(0,-24),Vector2(7,-66),INK,10,true)
			draw_circle(Vector2(-15,-55),15,leaf)
			for x in [-19,19]:
				draw_circle(Vector2(x,6),43,Color("c92e47"))
			for x in [-18,18]:
				draw_circle(Vector2(x,1),39,Color("fa4854"))
			draw_circle(Vector2(-32,-12),10,Color("ffa79a"))
		1:
			for x in [-1,0,1]:
				draw_line(Vector2(21,-17),Vector2(46+x*22,-50+x*18),leaf,16,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-60,62),Vector2(-11,-36),Vector2(34,13)]),Color("f87d20"))
			draw_circle(Vector2(11,-11),33,Color("f87d20"))
			draw_line(Vector2(-13,-10),Vector2(-1,-1),Color("ffd264"),8,true)
			draw_line(Vector2(-26,14),Vector2(-14,23),Color("ffd264"),7,true)
		2:
			draw_line(Vector2(0,-20),Vector2(12,-67),leaf,10,true)
			draw_circle(Vector2(-12,-53),17,leaf)
			for row in 3:
				for j in 3-row:
					var c := Vector2((j-1+row*0.5)*38,row*34-25)
					draw_circle(c,23,Color("673394"))
					draw_circle(c-Vector2(0,3),19,Color("9956ce"))
					draw_circle(c-Vector2(6,9),5,Color("dab5ef"))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	# Extend the sky and gingham cloth through the margins on wide phones.
	var margin: Vector2 = get_parent().size
	draw_rect(Rect2(-margin,margin*3),Color("ace6f3"))
	for x in range(-1800,3200,320):
		draw_circle(Vector2(x,540),296,Color("8bc978"))
	draw_rect(Rect2(-margin.x,370,margin.x*3,margin.y*2),Color("ffdfbe"))
	for x in range(-2000,3400,84):
		draw_rect(Rect2(x,370,42,1600),Color("ed505235"))
	for y in range(370,2000,84):
		draw_rect(Rect2(-margin.x,y,margin.x*3,42),Color("ed505235"))
	_panel(home.get_rect(),Color("176764"),Color.GOLD if home.has_focus() else CREAM)
	_icon(HOME,home.get_rect().get_center(),62)
	var lift := 0.0 if GameState.reduced_motion else absf(sin(clock*5))*14
	match act:
		Act.MATCH:
			_text("Ba bạn thỏ mời Mira đi dã ngoại!",78,43)
			_text("%s muốn ăn %s." % [NAMES[step],FOODS[wishes[step]]],138)
			_icon(BUNNIES[step],Vector2(510,266-lift if waiting else 266),200)
			_panel(Rect2(640,170,210,176),CREAM,Color.WHITE,68)
			_fruit(wishes[step],Vector2(745,262),1.0)
		Act.SHARE:
			_text("Mỗi bạn một phần nhé!",87,46)
			var count := served.count(true)
			_text(["Bạn nào chưa có phần?","Một bạn","Hai bạn","Đủ ba bạn rồi!"][count],154)
			for i in 3:
				var p := Vector2(466+i*174,265)
				draw_circle(p,74,CREAM)
				if served[i]:
					_icon(HEART,p,92)
				else:
					_fruit(wishes[i],p,0.8)
		Act.RECIPE:
			_text("Cùng làm bánh tặng Mẹ Thỏ!",86,44)
			_text("Xếp theo hình nhé!",142,32)
			for i in 2:
				var p := Vector2(530+i*220,263)
				var done := i < step or (waiting and i == step)
				_panel(Rect2(p-Vector2(94,86),Vector2(188,172)),Color("bcf6ce") if done else CREAM,Color("ffaf13") if step == i else Color.WHITE)
				_fruit(wishes[i],p,0.95)
				if done:
					_icon(HEART,p+Vector2(68,-58),62)
		Act.PARTY:
			_text("Cảm ơn Mira!",94,52)
			_text("Cả nhà cùng ăn bánh nào!",158)
			for i in 3:
				_icon(BUNNIES[i],Vector2(450+190*i,274-lift),162)
			_icon(BUNNIES[0],Vector2(256,245-lift),222)
			_icon(HEART,Vector2(1020,260-lift),140)
			_panel(Rect2(416,378,448,146),Color("fa919e"),CREAM,58)
			_panel(Rect2(416,362,448,100),CREAM,Color.WHITE,50)
			for i in 2:
				_fruit(wishes[i],Vector2(543+i*194,380),0.85)
			_panel(replay.get_rect(),Color("146961"),Color.GOLD if replay.has_focus() else CREAM)
			_text("Chơi lại",630,38,Color.WHITE)
			return
	for i in choices.size():
		var box := cards[i].get_rect()
		var p := box.get_center()
		var good: bool = happy == i or (act == Act.SHARE and served[i])
		var edge := Color("ffd034") if hint and _correct(i) else Color.WHITE
		if keyboard and cards[i].has_focus():
			edge = Color("287a82")
		_panel(box,Color("bcf6ce") if good else CREAM,edge)
		if happy == i:
			p.y -= lift
		if act == Act.SHARE:
			_icon(BUNNIES[i],p-Vector2(0,25),156)
			draw_circle(p+Vector2(0,68),45,Color("f7d99f"))
			if served[i]:
				_fruit(wishes[i],p+Vector2(0,68),0.55)
		else:
			_fruit(choices[i],p,1.32)
		if good or (hint and _correct(i)):
			_icon(HEART,p+Vector2(98,-74),68)
