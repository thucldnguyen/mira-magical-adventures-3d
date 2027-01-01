class_name HUDController
extends CanvasLayer

var _rabbit_cards: Dictionary = {}
var _home_btn: Button
var _labrador: LabradorGuide
var _caption_panel: PanelContainer
var _caption_label: Label
var _home_arrow: PanelContainer
var _home_arrow_dir: TextureRect
var _parent_overlay: Control
var _celebration_banner: PanelContainer
var _mira: Node3D
var _home_pos := Vector3(0.0, 0.0, -4.4)
var _banner_timer: float = 0.0
var _ui_font: Font
var _tex_heart: Texture2D
var _tex_home: Texture2D
var _tex_arrows: Dictionary = {}
var _key_visuals: Dictionary = {} # action -> {btn, normal, active}
var _touch_holds: Dictionary = {} # action -> Dictionary of active touch_index / -1 for mouse
var _bolt_flash_timer: float = 0.0
var _fly_flash_timer: float = 0.0

func setup(p_mira: Node3D) -> void:
	_mira = p_mira

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font
	_tex_heart = load("res://assets/ui/heart_icon.svg") as Texture2D
	_tex_home = load("res://assets/ui/home_icon.svg") as Texture2D
	_tex_arrows = {
		"up": load("res://assets/ui/arrow_up.svg") as Texture2D,
		"down": load("res://assets/ui/arrow_down.svg") as Texture2D,
		"left": load("res://assets/ui/arrow_left.svg") as Texture2D,
		"right": load("res://assets/ui/arrow_right.svg") as Texture2D,
	}
	_build_home_and_labrador()
	_build_rabbit_portraits()
	_build_offscreen_home_badge()
	_build_caption_bar()
	_build_onscreen_controls()
	_build_celebration_banner()
	_build_parent_menu()

	GameState.rabbit_state_changed.connect(_on_rabbit_state_changed)
	GameState.reunion_triggered.connect(_on_reunion_triggered)
	AudioManager.caption_changed.connect(_on_caption_changed)
	_refresh_all_portraits()

func _exit_tree() -> void:
	if GameState.rabbit_state_changed.is_connected(_on_rabbit_state_changed):
		GameState.rabbit_state_changed.disconnect(_on_rabbit_state_changed)
	if GameState.reunion_triggered.is_connected(_on_reunion_triggered):
		GameState.reunion_triggered.disconnect(_on_reunion_triggered)
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)

func _build_home_and_labrador() -> void:
	# Always-reachable Home button in the top-left safe corner (identical spot across all activities!)
	_home_btn = Button.new()
	_home_btn.name = "HomeButton"
	_home_btn.icon = _tex_home
	_home_btn.expand_icon = true
	_home_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_btn.focus_mode = Control.FOCUS_NONE
	_home_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_home_btn.position = Vector2(18, 18)
	_home_btn.size = Vector2(78, 78)
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.11, 0.45, 0.42, 0.94)
	hsb.border_color = Color(1.0, 0.92, 0.54, 0.96)
	hsb.set_border_width_all(4)
	hsb.set_corner_radius_all(24)
	hsb.shadow_color = Color(0.06, 0.08, 0.16, 0.45)
	hsb.shadow_size = 7
	hsb.shadow_offset = Vector2(0, 4)
	hsb.set_content_margin_all(14)
	var hsb_h := hsb.duplicate() as StyleBoxFlat
	hsb_h.bg_color = Color(0.14, 0.58, 0.54, 0.98)
	_home_btn.add_theme_stylebox_override("normal", hsb)
	_home_btn.add_theme_stylebox_override("hover", hsb_h)
	_home_btn.add_theme_stylebox_override("pressed", hsb_h)
	_home_btn.pressed.connect(_go_home)
	add_child(_home_btn)
	GameState.UI.replay(self, func():
		_clear_touch_holds()
		GameState.replay_requested.emit()
	)

	# Labrador 2D portrait help button in the top-right safe corner (zero text, never chases Mira!)
	_labrador = LabradorGuide.new()
	_labrador.anchor_left = 1.0
	_labrador.anchor_right = 1.0
	_labrador.anchor_top = 0.0
	_labrador.anchor_bottom = 0.0
	_labrador.offset_left = -196
	_labrador.offset_right = -100
	_labrador.offset_top = 18
	_labrador.offset_bottom = 114
	_labrador.help_provider = _get_rescue_help_cue
	add_child(_labrador)

func _get_rescue_help_cue() -> String:
	# Always route Labrador's portrait ONLY to verified Labrador voice lines (never Mira/Mother Rabbit)!
	if GameState.reunion_completed:
		return "kind"
	if not GameState.get_following_rabbits().is_empty():
		return "kind"
	return "intro_mother"

func _go_home() -> void:
	_clear_touch_holds()
	if is_instance_valid(_labrador):
		_labrador.stop_speech()
	GameState.return_to_home(get_tree())

func _clear_touch_holds() -> void:
	for action in _touch_holds.keys():
		_touch_holds[action].clear()
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)

func _apply_font(ctrl: Control, sz: int) -> void:
	if _ui_font:
		ctrl.add_theme_font_override("font", _ui_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _build_rabbit_portraits() -> void:
	var hbox := HBoxContainer.new()
	hbox.position = Vector2(202, 18)
	hbox.add_theme_constant_override("separation", 10)
	add_child(hbox)

	var defs := [
		{"id": "white",  "icon": "res://assets/ui/rabbit_white_icon.svg"},
		{"id": "golden", "icon": "res://assets/ui/rabbit_golden_icon.svg"},
		{"id": "gray",   "icon": "res://assets/ui/rabbit_gray_icon.svg"},
	]
	for d in defs:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(76, 80)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.22, 0.32, 0.78)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.85)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(20)
		sb.set_content_margin_all(6)
		card.add_theme_stylebox_override("panel", sb)

		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		card.add_child(vbox)

		var icon := TextureRect.new()
		icon.texture = load(d["icon"]) as Texture2D
		icon.custom_minimum_size = Vector2(46, 46)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(icon)

		var status_row := HBoxContainer.new()
		status_row.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_child(status_row)

		var badge_icon := TextureRect.new()
		badge_icon.custom_minimum_size = Vector2(20, 20)
		badge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge_icon.visible = false
		status_row.add_child(badge_icon)

		hbox.add_child(card)
		_rabbit_cards[d["id"]] = {"card": card, "style": sb, "icon": icon, "badge_icon": badge_icon}

	# Compact icon-only Parent Controls gear tucked in top-right (zero child-facing text!)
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
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.28, 0.14, 0.48, 0.88)
	psb.border_color = Color(1.0, 0.86, 0.30, 0.95)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(29)
	psb.set_content_margin_all(12)
	pbtn.add_theme_stylebox_override("normal", psb)
	var psb_h := psb.duplicate() as StyleBoxFlat
	psb_h.bg_color = Color(0.42, 0.22, 0.66, 0.96)
	pbtn.add_theme_stylebox_override("hover", psb_h)
	pbtn.add_theme_stylebox_override("pressed", psb_h)
	pbtn.pressed.connect(_toggle_parent_menu)
	add_child(pbtn)

func _build_offscreen_home_badge() -> void:
	# Pictorial-only cottage direction badge (house icon + arrow icon, zero text!)
	_home_arrow = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.42, 0.26, 0.90)
	sb.border_color = Color(1.0, 0.92, 0.55, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(8)
	_home_arrow.add_theme_stylebox_override("panel", sb)
	_home_arrow.position = Vector2(18, 110)
	_home_arrow.visible = false

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_home_arrow.add_child(hbox)

	var hi := TextureRect.new()
	hi.texture = _tex_home
	hi.custom_minimum_size = Vector2(26, 26)
	hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(hi)

	_home_arrow_dir = TextureRect.new()
	_home_arrow_dir.texture = _tex_arrows.get("up")
	_home_arrow_dir.custom_minimum_size = Vector2(24, 24)
	_home_arrow_dir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_home_arrow_dir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(_home_arrow_dir)
	add_child(_home_arrow)

func _build_caption_bar() -> void:
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -290
	_caption_panel.offset_right = 290
	_caption_panel.offset_top = -78
	_caption_panel.offset_bottom = -18
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.12, 0.26, 0.86)
	sb.border_color = Color(1.0, 0.86, 0.34, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(12)
	_caption_panel.add_theme_stylebox_override("panel", sb)
	_caption_panel.visible = false

	_caption_label = Label.new()
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_caption_label, 20)
	_caption_panel.add_child(_caption_label)
	add_child(_caption_panel)

func _make_key_style(bg: Color, border: Color, radius: int = 16, bw: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.06, 0.04, 0.14, 0.45)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	sb.set_content_margin_all(6)
	return sb

func _build_onscreen_controls() -> void:
	# 1. Bottom-Left: Left-hand / Left-thumb Superhero Action Keys (BAY [Space] & SẤM SÉT [Z])
	var left_box := HBoxContainer.new()
	left_box.name = "LeftActionPad"
	left_box.anchor_left = 0.0
	left_box.anchor_right = 0.0
	left_box.anchor_top = 1.0
	left_box.anchor_bottom = 1.0
	left_box.offset_left = 20
	left_box.offset_right = 266
	left_box.offset_top = -132 if GameState.mobile_controls else -104
	left_box.offset_bottom = -20 if GameState.mobile_controls else -18
	left_box.add_theme_constant_override("separation", 12)
	add_child(left_box)

	_add_action_key(
		left_box, "toggle_flight", "", "res://assets/ui/fly_icon.svg",
		Color(0.16, 0.56, 0.90, 0.86), Color(0.75, 0.94, 1.0, 0.95),
		Color(1.0, 0.84, 0.22, 0.98), Color(1.0, 1.0, 1.0, 1.0),
		func():
			_fly_flash_timer = 0.24
			if is_instance_valid(_mira) and _mira.has_method("toggle_flight_manual"):
				_mira.call("toggle_flight_manual")
	)
	_add_action_key(
		left_box, "fire_lightning", "", "res://assets/ui/bolt_icon.svg",
		Color(0.88, 0.42, 0.12, 0.88), Color(1.0, 0.86, 0.30, 0.96),
		Color(1.0, 0.92, 0.34, 1.0), Color(1.0, 1.0, 1.0, 1.0),
		func():
			_bolt_flash_timer = 0.24
			if is_instance_valid(_mira) and _mira.has_method("fire_lightning_manual"):
				_mira.call("fire_lightning_manual")
	)

	# 2. Bottom-Right: Right-hand / Right-thumb Inverted-T Arrow Keys (↑ ← ↓ →)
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

	var spacer1 := Control.new()
	spacer1.custom_minimum_size = Vector2(62, 62)
	spacer1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dpad.add_child(spacer1)
	_add_dir_key(dpad, "move_up", "res://assets/ui/arrow_up.svg")
	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(62, 62)
	spacer2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dpad.add_child(spacer2)

	_add_dir_key(dpad, "move_left", "res://assets/ui/arrow_left.svg")
	_add_dir_key(dpad, "move_down", "res://assets/ui/arrow_down.svg")
	_add_dir_key(dpad, "move_right", "res://assets/ui/arrow_right.svg")
	GameState.setup_mobile_pad(dpad, _clear_touch_holds)

func _add_action_key(parent: Control, action: String, label_text: String, icon_path: String,
		bg: Color, border: Color, active_bg: Color, active_border: Color, on_tap: Callable) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = GameState.TOUCH_KEY if GameState.mobile_controls else Vector2(88, 82)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.text = label_text
	if ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n_sb := _make_key_style(bg, border, 22, 3)
	n_sb.set_content_margin_all(12)
	var a_sb := _make_key_style(active_bg, active_border, 22, 4)
	a_sb.set_content_margin_all(12)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", n_sb)
	btn.add_theme_stylebox_override("pressed", a_sb)
	btn.add_theme_stylebox_override("focus", n_sb)
	btn.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenTouch:
			if ev.pressed:
				on_tap.call()
				btn.accept_event()
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			if ev.pressed:
				on_tap.call()
				btn.accept_event()
	)
	parent.add_child(btn)
	_key_visuals[action] = {"btn": btn, "normal": n_sb, "active": a_sb, "is_active": false}

func _add_dir_key(parent: Control, action: String, icon_path: String) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62, 62)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n_sb := _make_key_style(Color(0.18, 0.16, 0.34, 0.80), Color(0.95, 0.92, 1.0, 0.88), 16, 3)
	var a_sb := _make_key_style(Color(1.0, 0.82, 0.20, 0.98), Color(1.0, 1.0, 1.0, 1.0), 16, 4)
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

func _update_key_highlights(delta: float) -> void:
	if _bolt_flash_timer > 0.0:
		_bolt_flash_timer = maxf(0.0, _bolt_flash_timer - delta)
	if _fly_flash_timer > 0.0:
		_fly_flash_timer = maxf(0.0, _fly_flash_timer - delta)
	for action in ["move_up", "move_down", "move_left", "move_right"]:
		var holds: Dictionary = _touch_holds.get(action, {})
		var active: bool = Input.is_action_pressed(action) or (not holds.is_empty())
		_set_key_visual(action, active)
	var is_airborne := is_instance_valid(_mira) and _mira.get("flight_state") != null and int(_mira.get("flight_state")) != 0
	var fly_active := Input.is_action_pressed("toggle_flight") or _fly_flash_timer > 0.0 or is_airborne
	_set_key_visual("toggle_flight", fly_active)
	var bolt_active := Input.is_action_pressed("fire_lightning") or _bolt_flash_timer > 0.0
	_set_key_visual("fire_lightning", bolt_active)

func _set_key_visual(action: String, active: bool) -> void:
	if not _key_visuals.has(action):
		return
	var entry: Dictionary = _key_visuals[action]
	if bool(entry["is_active"]) == active:
		return
	entry["is_active"] = active
	var btn: Button = entry["btn"]
	var sb: StyleBoxFlat = entry["active"] if active else entry["normal"]
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.scale = Vector2(0.94, 0.94) if active else Vector2.ONE

func _build_celebration_banner() -> void:
	_celebration_banner = PanelContainer.new()
	_celebration_banner.anchor_left = 0.5
	_celebration_banner.anchor_right = 0.5
	_celebration_banner.offset_left = -280
	_celebration_banner.offset_right = 280
	_celebration_banner.offset_top = 18
	_celebration_banner.offset_bottom = 86
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.78, 0.22, 0.96)
	sb.border_color = Color(0.92, 0.22, 0.26)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(24)
	_celebration_banner.add_theme_stylebox_override("panel", sb)
	_celebration_banner.visible = false

	var lbl := Label.new()
	lbl.text = "Hoan hô Mira! Cả ba bạn thỏ đã về nhà!"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(lbl, 22)
	lbl.add_theme_color_override("font_color", Color(0.28, 0.08, 0.10))
	_celebration_banner.add_child(lbl)
	add_child(_celebration_banner)

func _build_parent_menu() -> void:
	_parent_overlay = ColorRect.new()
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
	panel.offset_top = -245
	panel.offset_bottom = 245
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.90)
	sb.border_color = Color(0.92, 0.22, 0.26)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(26)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	_parent_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Cài đặt Bố Mẹ · Parent Menu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(title, 23)
	title.add_theme_color_override("font_color", Color(0.76, 0.14, 0.22))
	vbox.add_child(title)

	_add_slider_row(vbox, "Nhạc nền (Music)", GameState.music_volume, func(v): GameState.apply_settings({"music_volume": v}))
	_add_slider_row(vbox, "Giọng nói (Voice)", GameState.voice_volume, func(v): GameState.apply_settings({"voice_volume": v}))
	_add_slider_row(vbox, "Hiệu ứng (SFX)", GameState.sfx_volume, func(v): GameState.apply_settings({"sfx_volume": v}))
	_add_slider_row(vbox, "Thiên nhiên (Ambience)", GameState.ambience_volume, func(v): GameState.apply_settings({"ambience_volume": v}))
	_add_slider_row(vbox, "Hỗ trợ (Assist)", (GameState.assist_strength - 0.5), func(v): GameState.apply_settings({"assist_strength": 0.5 + v}))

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
	cb_cap.toggled.connect(func(on): GameState.apply_settings({"captions_enabled": on}))
	vbox.add_child(cb_cap)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	for btn_def in [
		{"t": "Tiếp tục", "c": Color(0.20, 0.68, 0.36), "cb": _toggle_parent_menu},
		{"t": "Chơi lại", "c": Color(0.24, 0.52, 0.88), "cb": func(): _toggle_parent_menu(); GameState.replay_requested.emit()},
		{"t": "Xóa lưu",  "c": Color(0.88, 0.48, 0.18), "cb": func(): _toggle_parent_menu(); GameState.game_reset_requested.emit()},
		{"t": "Thoát",    "c": Color(0.82, 0.22, 0.26), "cb": func(): get_tree().quit()},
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
	GameState.UI.settings(_parent_overlay, panel)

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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if _parent_overlay and _parent_overlay.visible:
				_toggle_parent_menu()
			else:
				_go_home()
			return
		elif event.keycode == KEY_P:
			get_viewport().set_input_as_handled()
			_toggle_parent_menu()
			return

func _toggle_parent_menu() -> void:
	_parent_overlay.visible = not _parent_overlay.visible
	get_tree().paused = _parent_overlay.visible

func _on_rabbit_state_changed(_rid: String, _st: int) -> void:
	_refresh_all_portraits()

func _refresh_all_portraits() -> void:
	for rid in GameState.RABBIT_IDS:
		if not _rabbit_cards.has(rid):
			continue
		var c: Dictionary = _rabbit_cards[rid]
		var st := GameState.get_rabbit_state(rid)
		var sb: StyleBoxFlat = c["style"]
		var badge_icon: TextureRect = c["badge_icon"]
		var icon: TextureRect = c["icon"]
		if st == GameState.RabbitState.HOME:
			sb.bg_color = Color(0.22, 0.72, 0.36, 0.92)
			sb.border_color = Color(1.0, 0.92, 0.34)
			badge_icon.texture = _tex_home
			badge_icon.visible = true
			icon.modulate = Color(1, 1, 1, 1)
		elif st == GameState.RabbitState.FOLLOWING or st == GameState.RabbitState.RETURNING_HOME:
			sb.bg_color = Color(0.92, 0.40, 0.62, 0.92)
			sb.border_color = Color(1.0, 0.90, 0.94)
			badge_icon.texture = _tex_heart
			badge_icon.visible = true
			icon.modulate = Color(1, 1, 1, 1)
		else:
			sb.bg_color = Color(0.16, 0.22, 0.32, 0.72)
			sb.border_color = Color(0.85, 0.88, 0.94, 0.6)
			badge_icon.visible = false
			icon.modulate = Color(0.72, 0.75, 0.80, 0.85)

func _on_caption_changed(text: String, speaker: String) -> void:
	if text.is_empty() or not GameState.captions_enabled:
		_caption_panel.visible = false
	else:
		_caption_panel.visible = true
		_caption_label.text = "%s: %s" % [speaker, text] if not speaker.is_empty() else text

func _on_reunion_triggered() -> void:
	if GameState.captions_enabled:
		_celebration_banner.visible = true
		_banner_timer = 7.0

func _process(delta: float) -> void:
	_update_key_highlights(delta)
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_celebration_banner.visible = false

	if is_instance_valid(_mira):
		var diff := Vector2(_home_pos.x - _mira.global_position.x, _home_pos.z - _mira.global_position.z)
		if diff.length() > 13.0:
			_home_arrow.visible = true
			var ang := atan2(diff.y, diff.x)
			var dir_key := "right"
			if ang > -PI * 0.75 and ang <= -PI * 0.25:
				dir_key = "up"
			elif ang > PI * 0.25 and ang <= PI * 0.75:
				dir_key = "down"
			elif absf(ang) > PI * 0.75:
				dir_key = "left"
			_home_arrow_dir.texture = _tex_arrows.get(dir_key)
		else:
			_home_arrow.visible = false
