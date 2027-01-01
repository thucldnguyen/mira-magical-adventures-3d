extends RefCounted

# Shared geometry for all six HUDs and the parent settings sheet.
static func replay(hud: Node, action: Callable) -> Button:
	var b := Button.new()
	b.name = "ReplayButton"
	b.icon = preload("res://assets/ui/replay_icon.svg")
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.position = Vector2(110,18)
	b.size = Vector2(78,78)
	b.focus_mode = Control.FOCUS_NONE
	var face := box(Color("3162ae"),24)
	face.set_content_margin_all(12)
	face.set_border_width_all(4)
	face.border_color = Color("fff1bd")
	b.add_theme_stylebox_override("normal",face)
	b.pressed.connect(action)
	hud.add_child(b)
	button(b)
	return b

static func box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style

static func press(b: Button, down: bool) -> void:
	var prior: Tween = b.get_meta("press_motion") if b.has_meta("press_motion") else null
	if prior and prior.is_valid():
		prior.kill()
	if GameState.reduced_motion:
		b.scale = Vector2.ONE
		return
	b.pivot_offset = b.size * 0.5
	var tween := b.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	b.set_meta("press_motion", tween)
	tween.tween_property(b,"scale",Vector2.ONE * (0.95 if down else 1.0),0.08 if down else 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func button(b: Button) -> void:
	if b.has_meta("rounded_control"):
		return
	b.set_meta("rounded_control",true)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var face := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	if not face:
		return
	face.shadow_color = Color("15264b36")
	face.shadow_size = 5
	face.shadow_offset = Vector2(0,3)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style := face.duplicate() as StyleBoxFlat
		if state == "hover":
			style.bg_color = face.bg_color.lightened(0.09)
		elif state == "pressed" or state == "hover_pressed":
			style.bg_color = face.bg_color.darkened(0.18)
			style.shadow_size = 1
			style.shadow_offset = Vector2.ZERO
		elif state == "disabled":
			style.bg_color = Color("80889a")
		b.add_theme_stylebox_override(state,style)
	var ring := box(Color.TRANSPARENT,face.corner_radius_top_left)
	ring.set_border_width_all(3)
	ring.border_color = Color("ffcf61")
	b.add_theme_stylebox_override("focus",ring)
	b.button_down.connect(press.bind(b,true))
	b.button_up.connect(press.bind(b,false))

static func knob(color: Color) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0,0.58,0.64,0.81,0.88,1])
	g.colors = PackedColorArray([Color.WHITE,Color.WHITE,color,color,Color("27365840"),Color.TRANSPARENT])
	var t := GradientTexture2D.new()
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5,0.5)
	t.fill_to = Vector2(1,0.5)
	t.gradient = g
	return t

static func open_sheet(panel: Control) -> void:
	if not panel.is_visible_in_tree() or GameState.reduced_motion:
		return
	panel.pivot_offset = panel.size * 0.5
	var tween := panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(panel,"scale",Vector2.ONE,0.16).from(Vector2(0.96,0.96)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func draw_switch(b: CheckBox) -> void:
	var y := b.size.y * 0.5
	var on := b.button_pressed
	var track := Color("137875") if on else Color("738197")
	b.draw_style_box(box(track,12), Rect2(5,y-12,46,24))
	b.draw_circle(Vector2(39 if on else 17,y),9,Color.WHITE,true,-1,true)

static func settings(overlay: ColorRect, panel: PanelContainer) -> void:
	for child in overlay.get_parent().get_children():
		if child is Button and child.size.x < 150:
			button(child)
	overlay.color = Color("13203bb5")
	var sheet := box(Color("fffaf0"),30)
	sheet.set_border_width_all(4)
	sheet.border_color = Color("ffe1a2")
	sheet.set_content_margin_all(26)
	sheet.shadow_color = Color("11193266")
	sheet.shadow_size = 18
	sheet.shadow_offset = Vector2(0,9)
	panel.add_theme_stylebox_override("panel",sheet)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.visibility_changed.connect(open_sheet.bind(panel))
	if GameState.mobile_controls:
		panel.offset_left = -329
		panel.offset_right = 329
		panel.offset_top = -285
		panel.offset_bottom = 285
	var body := panel.get_child(0) as VBoxContainer
	body.add_theme_constant_override("separation",12)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	for label in panel.find_children("*","Label",true,false):
		label.add_theme_color_override("font_color",Color("25335b"))
		if GameState.mobile_controls:
			label.add_theme_font_size_override("font_size",26 if label == body.get_child(0) else 19)
			if label.get_parent() is HBoxContainer:
				label.custom_minimum_size.x = 255
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var thumb := knob(Color("137875"))
	var hot := knob(Color("325fb4"))
	for slider in panel.find_children("*","HSlider",true,false):
		slider.custom_minimum_size.y = 44 if GameState.mobile_controls else 36
		slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slider.add_theme_icon_override("grabber",thumb)
		slider.add_theme_icon_override("grabber_highlight",hot)
		for state in ["slider","grabber_area","grabber_area_highlight"]:
			var track := box(Color("dbe2ea") if state == "slider" else Color("158681"),6)
			track.content_margin_top = 5
			track.content_margin_bottom = 5
			slider.add_theme_stylebox_override(state,track)
	var spacer := ImageTexture.create_from_image(Image.create(46,24,false,Image.FORMAT_RGBA8))
	for b in panel.find_children("*","Button",true,false):
		if GameState.mobile_controls:
			b.add_theme_font_size_override("font_size",19)
		if b is CheckBox:
			for state in ["checked","unchecked"]:
				b.add_theme_icon_override(state,spacer)
			b.draw.connect(draw_switch.bind(b))
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			for state in ["normal","hover","pressed","hover_pressed","focus"]:
				var fill := box(Color.TRANSPARENT if state == "normal" else Color("e1f2ec"),10)
				fill.set_content_margin_all(5)
				b.add_theme_stylebox_override(state,fill)
				b.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color", Color("243458"))
			b.add_theme_constant_override("h_separation",10)
			continue
		var face := box(Color("305da2"),15)
		if b.text.begins_with("Tiếp") or b.text.begins_with("Quay"):
			face.bg_color = Color("10746a")
		elif b.text.begins_with("Xóa") or b.text.begins_with("Xác") or b.text.begins_with("Đặt"):
			face.bg_color = Color("ac453c")
		elif b.text.begins_with("Thoát") or b.text.begins_with("Hủy"):
			face.bg_color = Color("515c78")
		face.set_content_margin_all(10)
		face.content_margin_left = 16
		face.content_margin_right = 16
		b.add_theme_stylebox_override("normal",face)
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			b.add_theme_color_override(state,Color.WHITE)
		button(b)
