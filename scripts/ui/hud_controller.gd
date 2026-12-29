class_name HUDController
extends CanvasLayer

var _rabbit_cards: Dictionary = {}
var _caption_panel: PanelContainer
var _caption_label: Label
var _home_arrow: PanelContainer
var _home_arrow_label: Label
var _parent_overlay: Control
var _celebration_banner: PanelContainer
var _mira: Node3D
var _home_pos := Vector3(0.0, 0.0, -4.4)
var _banner_timer: float = 0.0
var _ui_font: Font
var _tex_heart: Texture2D
var _tex_home: Texture2D

func setup(p_mira: Node3D) -> void:
	_mira = p_mira

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font
	_tex_heart = load("res://assets/ui/heart_icon.svg") as Texture2D
	_tex_home = load("res://assets/ui/home_icon.svg") as Texture2D
	_build_rabbit_portraits()
	_build_offscreen_home_badge()
	_build_caption_bar()
	_build_celebration_banner()
	_build_parent_menu()

	GameState.rabbit_state_changed.connect(_on_rabbit_state_changed)
	GameState.reunion_triggered.connect(_on_reunion_triggered)
	AudioManager.caption_changed.connect(_on_caption_changed)
	_refresh_all_portraits()

func _apply_font(ctrl: Control, sz: int) -> void:
	if _ui_font:
		ctrl.add_theme_font_override("font", _ui_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _build_rabbit_portraits() -> void:
	var hbox := HBoxContainer.new()
	hbox.position = Vector2(20, 18)
	hbox.add_theme_constant_override("separation", 12)
	add_child(hbox)

	var defs := [
		{"id": "white",  "icon": "res://assets/ui/rabbit_white_icon.svg"},
		{"id": "golden", "icon": "res://assets/ui/rabbit_golden_icon.svg"},
		{"id": "gray",   "icon": "res://assets/ui/rabbit_gray_icon.svg"},
	]
	for d in defs:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(82, 86)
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
		icon.custom_minimum_size = Vector2(52, 52)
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

		var badge_lbl := Label.new()
		badge_lbl.text = "?"
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_apply_font(badge_lbl, 16)
		status_row.add_child(badge_lbl)

		hbox.add_child(card)
		_rabbit_cards[d["id"]] = {"card": card, "style": sb, "icon": icon, "badge_icon": badge_icon, "badge_lbl": badge_lbl}

	# Playful Parent Controls button in top-right (zero emoji — uses SVG gear icon!)
	var pbtn := Button.new()
	pbtn.text = "Bố Mẹ"
	pbtn.icon = load("res://assets/ui/gear_icon.svg") as Texture2D
	pbtn.expand_icon = true
	pbtn.focus_mode = Control.FOCUS_NONE
	pbtn.anchor_left = 1.0
	pbtn.anchor_right = 1.0
	pbtn.offset_left = -132
	pbtn.offset_right = -18
	pbtn.offset_top = 18
	pbtn.offset_bottom = 58
	_apply_font(pbtn, 17)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.28, 0.14, 0.48, 0.88)
	psb.border_color = Color(1.0, 0.86, 0.30, 0.95)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(18)
	psb.content_margin_left = 10
	psb.content_margin_right = 12
	pbtn.add_theme_stylebox_override("normal", psb)
	var psb_h := psb.duplicate() as StyleBoxFlat
	psb_h.bg_color = Color(0.42, 0.22, 0.66, 0.96)
	pbtn.add_theme_stylebox_override("hover", psb_h)
	pbtn.pressed.connect(_toggle_parent_menu)
	add_child(pbtn)

func _build_offscreen_home_badge() -> void:
	_home_arrow = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.42, 0.26, 0.90)
	sb.border_color = Color(1.0, 0.92, 0.55, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(8)
	_home_arrow.add_theme_stylebox_override("panel", sb)
	_home_arrow.position = Vector2(20, 114)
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

	_home_arrow_label = Label.new()
	_home_arrow_label.text = "Nhà"
	_apply_font(_home_arrow_label, 18)
	hbox.add_child(_home_arrow_label)
	add_child(_home_arrow)

func _build_caption_bar() -> void:
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -380
	_caption_panel.offset_right = 380
	_caption_panel.offset_top = -80
	_caption_panel.offset_bottom = -20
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
	if event is InputEventKey and event.echo:
		return
	if event.is_action_pressed("parent_menu"):
		_toggle_parent_menu()
		get_viewport().set_input_as_handled()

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
		var badge_lbl: Label = c["badge_lbl"]
		var icon: TextureRect = c["icon"]
		if st == GameState.RabbitState.HOME:
			sb.bg_color = Color(0.22, 0.72, 0.36, 0.92)
			sb.border_color = Color(1.0, 0.92, 0.34)
			badge_icon.texture = _tex_home
			badge_icon.visible = true
			badge_lbl.visible = false
			icon.modulate = Color(1, 1, 1, 1)
		elif st == GameState.RabbitState.FOLLOWING or st == GameState.RabbitState.RETURNING_HOME:
			sb.bg_color = Color(0.92, 0.40, 0.62, 0.92)
			sb.border_color = Color(1.0, 0.90, 0.94)
			badge_icon.texture = _tex_heart
			badge_icon.visible = true
			badge_lbl.visible = false
			icon.modulate = Color(1, 1, 1, 1)
		else:
			sb.bg_color = Color(0.16, 0.22, 0.32, 0.72)
			sb.border_color = Color(0.85, 0.88, 0.94, 0.6)
			badge_icon.visible = false
			badge_lbl.visible = true
			badge_lbl.text = "?"
			icon.modulate = Color(0.72, 0.75, 0.80, 0.85)

func _on_caption_changed(text: String, speaker: String) -> void:
	if text.is_empty() or not GameState.captions_enabled:
		_caption_panel.visible = false
	else:
		_caption_panel.visible = true
		_caption_label.text = "%s: %s" % [speaker, text] if not speaker.is_empty() else text

func _on_reunion_triggered() -> void:
	_celebration_banner.visible = true
	_banner_timer = 7.0

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_celebration_banner.visible = false

	if is_instance_valid(_mira):
		var diff := Vector2(_home_pos.x - _mira.global_position.x, _home_pos.z - _mira.global_position.z)
		if diff.length() > 13.0:
			_home_arrow.visible = true
			var ang := atan2(diff.y, diff.x)
			var dir_txt := "Nhà >"
			if ang > -PI * 0.75 and ang <= -PI * 0.25:
				dir_txt = "Nhà ^"
			elif ang > PI * 0.25 and ang <= PI * 0.75:
				dir_txt = "Nhà v"
			elif absf(ang) > PI * 0.75:
				dir_txt = "< Nhà"
			_home_arrow_label.text = dir_txt
		else:
			_home_arrow.visible = false
