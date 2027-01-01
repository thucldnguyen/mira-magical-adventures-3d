extends CanvasLayer

# Word-free & numeral-free child HUD for Missing Toys.
# Mirrors Animal Picnic's layout: Home top-left, Watch Again & New Round beside Home,
# Labrador + Parent Gear top-right, Touch D-Pad bottom-right, optional Captions bottom-center.

signal home_pressed()
signal watch_again_pressed()
signal new_round_pressed()
signal parent_new_round_pressed()

var home_btn: Button
var watch_again_btn: Button
var new_round_btn: Button
var labrador: LabradorGuide
var _parent_overlay: Control
var _caption_panel: PanelContainer
var _caption_label: Label
var _ui_font: Font
var _key_visuals: Dictionary = {}
var _touch_holds: Dictionary = {}

func _ready() -> void:
	name = "ToysHUD"
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font
	_build_controls()
	AudioManager.caption_changed.connect(_on_caption_changed)

func _exit_tree() -> void:
	clear_touch_holds()
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)

func set_round_controls(show_watch_again: bool, show_new_round: bool) -> void:
	if is_instance_valid(watch_again_btn):
		watch_again_btn.visible = show_watch_again
	if is_instance_valid(new_round_btn):
		new_round_btn.visible = show_new_round

func clear_touch_holds() -> void:
	for action in _touch_holds.keys():
		_touch_holds[action].clear()
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)

func get_dir_button(action: String) -> Button:
	if _key_visuals.has(action):
		return _key_visuals[action]["btn"]
	return null

func is_parent_menu_open() -> bool:
	return is_instance_valid(_parent_overlay) and _parent_overlay.visible

func toggle_parent_menu() -> void:
	if not is_instance_valid(_parent_overlay):
		return
	_parent_overlay.visible = not _parent_overlay.visible
	get_tree().paused = _parent_overlay.visible

func _build_controls() -> void:
	# 1. Top-Left: Always-reachable Home button (same spot & style as Rescue and Picnic)
	home_btn = Button.new()
	home_btn.name = "HomeButton"
	home_btn.icon = load("res://assets/ui/home_icon.svg") as Texture2D
	home_btn.expand_icon = true
	home_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_btn.focus_mode = Control.FOCUS_NONE
	home_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	home_btn.position = Vector2(18, 18)
	home_btn.size = Vector2(78, 78)
	var hsb := _make_btn_style(Color(0.11, 0.45, 0.42, 0.94), Color(1.0, 0.92, 0.54, 0.96), 24, 4)
	hsb.set_content_margin_all(14)
	var hsb_h := hsb.duplicate() as StyleBoxFlat
	hsb_h.bg_color = Color(0.14, 0.58, 0.54, 0.98)
	home_btn.add_theme_stylebox_override("normal", hsb)
	home_btn.add_theme_stylebox_override("hover", hsb_h)
	home_btn.add_theme_stylebox_override("pressed", hsb_h)
	home_btn.pressed.connect(func(): home_pressed.emit())
	add_child(home_btn)

	# 2. Top-Left beside Home: Illustrated Watch-Again button (repeats exact same hide & swap)
	watch_again_btn = Button.new()
	watch_again_btn.name = "WatchAgainButton"
	watch_again_btn.icon = load("res://assets/ui/replay_icon.svg") as Texture2D
	watch_again_btn.expand_icon = true
	watch_again_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	watch_again_btn.focus_mode = Control.FOCUS_NONE
	watch_again_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	watch_again_btn.position = Vector2(110, 18)
	watch_again_btn.size = Vector2(78, 78)
	var wsb := _make_btn_style(Color(0.92, 0.52, 0.16, 0.95), Color(1.0, 0.94, 0.62, 0.98), 24, 4)
	wsb.set_content_margin_all(14)
	var wsb_h := wsb.duplicate() as StyleBoxFlat
	wsb_h.bg_color = Color(1.0, 0.62, 0.20, 0.98)
	watch_again_btn.add_theme_stylebox_override("normal", wsb)
	watch_again_btn.add_theme_stylebox_override("hover", wsb_h)
	watch_again_btn.add_theme_stylebox_override("pressed", wsb_h)
	watch_again_btn.pressed.connect(func(): watch_again_pressed.emit())
	add_child(watch_again_btn)

	# 3. Top-Left: Illustrated New-Round button (distinct from Watch Again & Labrador help!)
	new_round_btn = Button.new()
	new_round_btn.name = "NewRoundButton"
	var nr_icon := "res://activities/toys/assets/new_round_icon.svg"
	if ResourceLoader.exists(nr_icon):
		new_round_btn.icon = load(nr_icon) as Texture2D
	new_round_btn.expand_icon = true
	new_round_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	new_round_btn.focus_mode = Control.FOCUS_NONE
	new_round_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	new_round_btn.position = Vector2(110, 18)
	new_round_btn.size = Vector2(78, 78)
	var nsb := _make_btn_style(Color(0.18, 0.66, 0.34, 0.96), Color(1.0, 0.95, 0.60, 0.98), 24, 4)
	nsb.set_content_margin_all(14)
	var nsb_h := nsb.duplicate() as StyleBoxFlat
	nsb_h.bg_color = Color(0.24, 0.76, 0.42, 0.98)
	new_round_btn.add_theme_stylebox_override("normal", nsb)
	new_round_btn.add_theme_stylebox_override("hover", nsb_h)
	new_round_btn.add_theme_stylebox_override("pressed", nsb_h)
	new_round_btn.pressed.connect(func(): new_round_pressed.emit())
	new_round_btn.visible = false
	add_child(new_round_btn)

	# 4. Top-Right: Labrador 2D portrait help button + compact icon-only Parent Gear
	labrador = LabradorGuide.new()
	labrador.anchor_left = 1.0
	labrador.anchor_right = 1.0
	labrador.anchor_top = 0.0
	labrador.anchor_bottom = 0.0
	labrador.offset_left = -196
	labrador.offset_right = -100
	labrador.offset_top = 18
	labrador.offset_bottom = 114
	add_child(labrador)

	var pbtn := Button.new()
	pbtn.name = "ParentGearButton"
	pbtn.icon = load("res://assets/ui/gear_icon.svg") as Texture2D
	pbtn.expand_icon = true
	pbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pbtn.focus_mode = Control.FOCUS_NONE
	pbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pbtn.anchor_left = 1.0
	pbtn.anchor_right = 1.0
	pbtn.offset_left = -78
	pbtn.offset_right = -20
	pbtn.offset_top = 34
	pbtn.offset_bottom = 92
	var psb := _make_btn_style(Color(0.28, 0.14, 0.48, 0.88), Color(1.0, 0.86, 0.30, 0.95), 29, 3)
	psb.set_content_margin_all(12)
	var psb_h := psb.duplicate() as StyleBoxFlat
	psb_h.bg_color = Color(0.42, 0.22, 0.66, 0.96)
	pbtn.add_theme_stylebox_override("normal", psb)
	pbtn.add_theme_stylebox_override("hover", psb_h)
	pbtn.add_theme_stylebox_override("pressed", psb_h)
	pbtn.pressed.connect(toggle_parent_menu)
	add_child(pbtn)

	# 5. Bottom-Right: Touch & visual Arrow D-Pad (far from Home & Labrador)
	var dpad := GridContainer.new()
	dpad.name = "RightArrowPad"
	dpad.columns = 3
	dpad.anchor_left = 1.0
	dpad.anchor_right = 1.0
	dpad.anchor_top = 1.0
	dpad.anchor_bottom = 1.0
	dpad.offset_left = -224
	dpad.offset_right = -20
	dpad.offset_top = -152
	dpad.offset_bottom = -18
	dpad.add_theme_constant_override("h_separation", 8)
	dpad.add_theme_constant_override("v_separation", 8)
	add_child(dpad)

	var sp1 := Control.new()
	sp1.custom_minimum_size = Vector2(62, 62)
	sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dpad.add_child(sp1)
	_add_dir_key(dpad, "move_up", "res://assets/ui/arrow_up.svg")
	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(62, 62)
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dpad.add_child(sp2)
	_add_dir_key(dpad, "move_left", "res://assets/ui/arrow_left.svg")
	_add_dir_key(dpad, "move_down", "res://assets/ui/arrow_down.svg")
	_add_dir_key(dpad, "move_right", "res://assets/ui/arrow_right.svg")
	GameState.setup_mobile_pad(dpad, clear_touch_holds)

	# 6. Optional Captions Bar (hidden unless enabled in Parent Menu)
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -290
	_caption_panel.offset_right = 290
	_caption_panel.offset_top = -78
	_caption_panel.offset_bottom = -18
	var csb := _make_btn_style(Color(0.14, 0.12, 0.26, 0.86), Color(1.0, 0.86, 0.34, 0.85), 18, 2)
	csb.set_content_margin_all(12)
	_caption_panel.add_theme_stylebox_override("panel", csb)
	_caption_panel.visible = false
	_caption_label = Label.new()
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_caption_label, 20)
	_caption_panel.add_child(_caption_label)
	add_child(_caption_panel)

	_build_parent_menu()

func _make_btn_style(bg: Color, border: Color, radius: int, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.06, 0.04, 0.14, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.set_content_margin_all(6)
	return sb

func _apply_font(ctrl: Control, sz: int) -> void:
	if _ui_font:
		ctrl.add_theme_font_override("font", _ui_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _add_dir_key(parent: Control, action: String, icon_path: String) -> void:
	var btn := Button.new()
	btn.name = "Dir_" + action
	btn.custom_minimum_size = Vector2(62, 62)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n_sb := _make_btn_style(Color(0.18, 0.16, 0.34, 0.80), Color(0.95, 0.92, 1.0, 0.88), 16, 3)
	var a_sb := _make_btn_style(Color(1.0, 0.82, 0.20, 0.98), Color(1.0, 1.0, 1.0, 1.0), 16, 4)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", n_sb)
	btn.add_theme_stylebox_override("pressed", a_sb)
	btn.add_theme_stylebox_override("focus", n_sb)
	_touch_holds[action] = {}
	btn.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenTouch:
			_set_dir_hold(action, ev.index, ev.pressed)
			btn.accept_event()
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_set_dir_hold(action, -1, ev.pressed)
			btn.accept_event()
	)
	btn.mouse_exited.connect(func():
		if _touch_holds[action].has(-1):
			_set_dir_hold(action, -1, false)
	)
	parent.add_child(btn)
	_key_visuals[action] = {"btn": btn, "normal": n_sb, "active": a_sb, "is_active": false}

func _set_dir_hold(action: String, pointer_id: int, pressed: bool) -> void:
	var holds: Dictionary = _touch_holds[action]
	var was_held := not holds.is_empty()
	if pressed:
		holds[pointer_id] = true
	else:
		holds.erase(pointer_id)
	var now_held := not holds.is_empty()
	if now_held and not was_held:
		Input.action_press(action)
	elif not now_held and was_held:
		Input.action_release(action)

func _process(_delta: float) -> void:
	for action in ["move_up", "move_down", "move_left", "move_right"]:
		var holds: Dictionary = _touch_holds.get(action, {})
		var active: bool = Input.is_action_pressed(action) or (not holds.is_empty())
		if _key_visuals.has(action):
			var entry: Dictionary = _key_visuals[action]
			if bool(entry["is_active"]) != active:
				entry["is_active"] = active
				var b: Button = entry["btn"]
				var sb: StyleBoxFlat = entry["active"] if active else entry["normal"]
				b.add_theme_stylebox_override("normal", sb)
				b.add_theme_stylebox_override("hover", sb)
				b.scale = Vector2(0.94, 0.94) if active else Vector2.ONE

func _on_caption_changed(text: String, speaker: String) -> void:
	if text.is_empty() or not GameState.captions_enabled:
		_caption_panel.visible = false
	else:
		_caption_panel.visible = true
		_caption_label.text = "%s: %s" % [speaker, text] if not speaker.is_empty() else text

func _build_parent_menu() -> void:
	_parent_overlay = ColorRect.new()
	_parent_overlay.name = "ParentOverlay"
	_parent_overlay.color = Color(0.05, 0.08, 0.14, 0.68)
	_parent_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parent_overlay.visible = false
	add_child(_parent_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -260
	panel.offset_right = 260
	panel.offset_top = -235
	panel.offset_bottom = 235
	var sb := _make_btn_style(Color(0.99, 0.96, 0.90), Color(0.92, 0.22, 0.26), 26, 5)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	_parent_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Cài đặt Bố Mẹ · Parent Controls"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 22)
	title.add_theme_color_override("font_color", Color(0.76, 0.14, 0.22))
	vbox.add_child(title)

	_add_slider_row(vbox, "Nhạc nền (Music)", GameState.music_volume, func(v): GameState.apply_settings({"music_volume": v}))
	_add_slider_row(vbox, "Giọng nói (Voice)", GameState.voice_volume, func(v): GameState.apply_settings({"voice_volume": v}))
	_add_slider_row(vbox, "Hiệu ứng (SFX)", GameState.sfx_volume, func(v): GameState.apply_settings({"sfx_volume": v}))
	_add_slider_row(vbox, "Thiên nhiên (Ambience)", GameState.ambience_volume, func(v): GameState.apply_settings({"ambience_volume": v}))

	var cb_rm := CheckBox.new()
	cb_rm.text = "Giảm chuyển động (Reduced Motion)"
	cb_rm.button_pressed = GameState.reduced_motion
	_apply_font(cb_rm, 15)
	cb_rm.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	cb_rm.toggled.connect(func(on): GameState.apply_settings({"reduced_motion": on}))
	vbox.add_child(cb_rm)

	var cb_cap := CheckBox.new()
	cb_cap.text = "Phụ đề tiếng Việt (Captions)"
	cb_cap.button_pressed = GameState.captions_enabled
	_apply_font(cb_cap, 15)
	cb_cap.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	cb_cap.toggled.connect(func(on):
		GameState.apply_settings({"captions_enabled": on})
		if not on:
			_caption_panel.visible = false
	)
	vbox.add_child(cb_cap)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	for btn_def in [
		{"t": "Tiếp tục", "c": Color(0.20, 0.68, 0.36), "cb": toggle_parent_menu},
		{"t": "Vòng mới", "c": Color(0.24, 0.52, 0.88), "cb": func(): toggle_parent_menu(); parent_new_round_pressed.emit()},
		{"t": "Về nhà", "c": Color(0.12, 0.56, 0.52), "cb": func(): toggle_parent_menu(); home_pressed.emit()},
	]:
		var b := Button.new()
		b.text = btn_def["t"]
		_apply_font(b, 16)
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = btn_def["c"]
		bsb.set_corner_radius_all(14)
		bsb.content_margin_left = 14
		bsb.content_margin_right = 14
		bsb.content_margin_top = 6
		bsb.content_margin_bottom = 6
		b.add_theme_stylebox_override("normal", bsb)
		b.pressed.connect(btn_def["cb"])
		row.add_child(b)

func _add_slider_row(parent: VBoxContainer, label_text: String, init_val: float, cb: Callable) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(205, 0)
	_apply_font(l, 15)
	l.add_theme_color_override("font_color", Color(0.22, 0.22, 0.26))
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = clampf(init_val, 0.0, 1.0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(cb)
	h.add_child(s)
	parent.add_child(h)
