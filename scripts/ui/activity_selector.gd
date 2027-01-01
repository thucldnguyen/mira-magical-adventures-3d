extends CanvasLayer

# The only way to change game rules. Buttons activate on release, never by walking.
const ART = preload("res://assets/ui/activity_choices.png")
var activity
var train: bool
var choices: Array
var shade: ColorRect
var trigger: Button
var cards: Array[Button] = []
var cursor := 0
var hud: CanvasLayer

func setup(owner_activity: Node, is_train: bool) -> void:
	activity = owner_activity
	train = is_train
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	choices = ["color", "shape", "size"] if train else ["two", "three", "swap"]
	hud = activity.hud_layer if train else activity.hud
	for child in hud.get_children():
		if child is Button and child.position.x == 110:
			child.position.x = 206
	trigger = _button(hud, Vector2(110,18), Vector2(82,78), Color("6053b4"))
	trigger.name = "ActivityChoices"
	trigger.draw.connect(func():
		var palette := [Color("ffcc51"),Color("ff798d"),Color("5ee3cd"),Color("a1caff")]
		for i in 4:
			var tile := StyleBoxFlat.new()
			tile.bg_color = palette[i]
			tile.set_corner_radius_all(5)
			trigger.draw_style_box(tile,Rect2(19 + (i%2)*24,17 + floori(i/2.0)*24,20,20))
	)
	trigger.pressed.connect(open)
	shade = ColorRect.new()
	shade.color = Color(0.045,0.088,0.20,0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	shade.hide()
	shade.gui_input.connect(_outside)
	var home := _button(shade,Vector2(18,18),Vector2(78,78),Color("127a77"))
	home.icon = preload("res://assets/ui/home_icon.svg")
	home.pressed.connect(func():
		close()
		activity.go_home()
	)
	var back := _button(shade,Vector2(110,18),Vector2(82,78),Color("6053b4"))
	back.icon = preload("res://assets/ui/arrow_left.svg")
	back.pressed.connect(close)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",38)
	center.add_child(row)
	for i in 3:
		var b := _button(row,Vector2.ZERO,Vector2(312,312),Color("fffaf0"))
		var icon := AtlasTexture.new()
		icon.atlas = ART
		var cell := ART.get_size() / Vector2(3,2)
		icon.region = Rect2(Vector2(i,0 if train else 1)*cell,cell)
		icon.filter_clip = true
		b.icon = icon
		b.pressed.connect(choose.bind(i))
		cards.append(b)

func _button(parent: Node, pos: Vector2, extent: Vector2, color: Color) -> Button:
	var b := Button.new()
	b.position = pos
	b.custom_minimum_size = extent
	b.size = extent
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("fff4ce")
	style.set_border_width_all(4)
	style.set_corner_radius_all(24)
	style.set_content_margin_all(14)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0,5)
	style.shadow_color = Color(0,0,0,0.3)
	for state in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(state,style)
	parent.add_child(b)
	GameState.UI.button(b)
	return b

func _current() -> int:
	return choices.find(activity.current_rule if train else activity.variant)

func _release() -> void:
	if train:
		activity._clear_touch_holds()
	else:
		hud.clear_touch_holds()
	GameState.release_all_gameplay_inputs()

func open() -> void:
	if get_tree().paused:
		return
	_release()
	AudioManager.clear_dialogue_queue()
	cursor = maxi(0,_current())
	hud.hide()
	get_tree().paused = true
	shade.show()
	_highlight()

func _highlight() -> void:
	for i in 3:
		for state in ["normal","hover","pressed","hover_pressed"]:
			var style := cards[i].get_theme_stylebox(state) as StyleBoxFlat
			style.border_color = Color("ffbd29") if i == cursor else Color("fff8df")
			style.set_border_width_all(12 if i == cursor else 4)

func close() -> void:
	if not shade.visible:
		return
	_release()
	shade.hide()
	hud.show()
	get_tree().paused = false

func choose(index: int) -> void:
	if not shade.visible:
		return
	close()
	if index == _current():
		return
	activity.get_node("PlayFeedback").clear()
	if train:
		activity.select_rule(choices[index])
	else:
		activity.select_variant(choices[index])

func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		shade.accept_event()
		close()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if shade.visible:
		get_viewport().set_input_as_handled()
		match event.keycode:
			KEY_LEFT, KEY_RIGHT:
				cursor = posmod(cursor + (1 if event.keycode == KEY_RIGHT else -1),3)
				_highlight()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: choose(cursor)
			KEY_ESCAPE, KEY_M, KEY_TAB: close()
	elif event.keycode in [KEY_M,KEY_TAB] and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open()

func _exit_tree() -> void:
	if is_instance_valid(shade) and shade.visible:
		get_tree().paused = false
