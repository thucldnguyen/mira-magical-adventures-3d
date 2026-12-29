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

func setup(p_mira: Node3D) -> void:
	_mira = p_mira

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/Baloo2-ExtraBold.ttf"):
		_ui_font = load("res://assets/fonts/Baloo2-ExtraBold.ttf") as Font
	_build_rabbit_portraits()
	_build_offscreen_home_badge()
	_build_caption_bar()
	_build_celebration_banner()
	_build_parent_menu()
	var warning := Label.new()
	warning.position = Vector2(20, 145)
	warning.text = "Chơi thử • Không lưu" if SaveManager.replay else ""
	warning.add_theme_color_override("font_outline_color", Color.BLACK)
	warning.add_theme_constant_override("outline_size", 5)
	add_child(warning)
	SaveManager.save_failed.connect(func(): warning.text = "Không thể cập nhật bản lưu")

	GameState.rabbit_state_changed.connect(_on_rabbit_state_changed)
	GameState.reunion_triggered.connect(_on_reunion_triggered)
	AudioManager.caption_changed.connect(_on_caption_changed)
	_refresh_all_portraits()

func _build_rabbit_portraits() -> void:
	var hbox := HBoxContainer.new()
	hbox.position = Vector2(20, 18)
	hbox.add_theme_constant_override("separation", 12)
	add_child(hbox)

	var defs := [
		{"id": "white",  "label": "Trắng", "col": Color(0.98, 0.96, 0.98)},
		{"id": "golden", "label": "Vàng",  "col": Color(0.98, 0.80, 0.44)},
		{"id": "gray",   "label": "Xám",   "col": Color(0.74, 0.78, 0.84)},
	]
	for d in defs:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(76, 76)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.22, 0.28, 0.72)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.85)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(20)
		card.add_theme_stylebox_override("panel", sb)

		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vbox)

		var icon := Label.new()
		icon.text = "🐰"
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.add_theme_font_size_override("font_size", 30)
		icon.modulate = d["col"]
		vbox.add_child(icon)

		var badge := Label.new()
		badge.text = "?"
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 16)
		vbox.add_child(badge)

		hbox.add_child(card)
		_rabbit_cards[d["id"]] = {"card": card, "style": sb, "icon": icon, "badge": badge, "base_col": d["col"]}

	# Subtle parent button in top-right (kept out of arrow-key play!)
	var pbtn := Button.new()
	pbtn.text = "⚙ Bố Mẹ"
	pbtn.focus_mode = Control.FOCUS_NONE
	pbtn.anchor_left = 1.0
	pbtn.anchor_right = 1.0
	pbtn.offset_left = -128
	pbtn.offset_right = -18
	pbtn.offset_top = 18
	pbtn.offset_bottom = 58
	if _ui_font:
		pbtn.add_theme_font_override("font", _ui_font)
	pbtn.add_theme_font_size_override("font_size", 18)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.28, 0.14, 0.48, 0.88)
	psb.border_color = Color(1.0, 0.86, 0.30, 0.95)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(18)
	pbtn.add_theme_stylebox_override("normal", psb)
	var psb_h := psb.duplicate() as StyleBoxFlat
	psb_h.bg_color = Color(0.42, 0.22, 0.66, 0.96)
	pbtn.add_theme_stylebox_override("hover", psb_h)
	pbtn.pressed.connect(_toggle_parent_menu)
	add_child(pbtn)

func _build_offscreen_home_badge() -> void:
	_home_arrow = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.56, 0.36, 0.86)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(8)
	_home_arrow.add_theme_stylebox_override("panel", sb)
	_home_arrow.position = Vector2(20, 108)
	_home_arrow.visible = false
	_home_arrow_label = Label.new()
	_home_arrow_label.text = "🏠 ↗"
	_home_arrow_label.add_theme_font_size_override("font_size", 20)
	_home_arrow.add_child(_home_arrow_label)
	add_child(_home_arrow)

func _build_caption_bar() -> void:
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -360
	_caption_panel.offset_right = 360
	_caption_panel.offset_top = -78
	_caption_panel.offset_bottom = -20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.16, 0.22, 0.82)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(12)
	_caption_panel.add_theme_stylebox_override("panel", sb)
	_caption_panel.visible = false

	_caption_label = Label.new()
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _ui_font:
		_caption_label.add_theme_font_override("font", _ui_font)
	_caption_label.add_theme_font_size_override("font_size", 21)
	_caption_panel.add_child(_caption_label)
	add_child(_caption_panel)

func _build_celebration_banner() -> void:
	_celebration_banner = PanelContainer.new()
	_celebration_banner.anchor_left = 0.5
	_celebration_banner.anchor_right = 0.5
	_celebration_banner.offset_left = -260
	_celebration_banner.offset_right = 260
	_celebration_banner.offset_top = 18
	_celebration_banner.offset_bottom = 86
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.78, 0.24, 0.92)
	sb.border_color = Color(1.0, 0.98, 0.88)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	_celebration_banner.add_theme_stylebox_override("panel", sb)
	_celebration_banner.visible = false

	var lbl := Label.new()
	lbl.text = "🌈 Hoan hô Mira! Cả ba bạn thỏ đã về nhà! 🐰🐰🐰"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.22, 0.14, 0.08))
	lbl.add_theme_font_size_override("font_size", 20)
	_celebration_banner.add_child(lbl)
	add_child(_celebration_banner)

func _build_parent_menu() -> void:
	_parent_overlay = ColorRect.new()
	_parent_overlay.color = Color(0.05, 0.08, 0.12, 0.65)
	_parent_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parent_overlay.visible = false
	add_child(_parent_overlay)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -255
	panel.offset_right = 255
	panel.offset_top = -245
	panel.offset_bottom = 245
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.90)
	sb.border_color = Color(0.94, 0.24, 0.28)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(26)
	sb.set_content_margin_all(22)
	sb.shadow_color = Color(0.12, 0.06, 0.24, 0.45)
	sb.shadow_size = 16
	panel.add_theme_stylebox_override("panel", sb)
	_parent_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "⚡ Cài đặt Bố Mẹ · Parent Menu 🌈"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _ui_font:
		title.add_theme_font_override("font", _ui_font)
	title.add_theme_color_override("font_color", Color(0.76, 0.14, 0.22))
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)

	_add_slider_row(vbox, "Nhạc nền (Music)", GameState.music_volume, func(v): GameState.apply_settings({"music_volume": v}))
	_add_slider_row(vbox, "Giọng nói (Voice)", GameState.voice_volume, func(v): GameState.apply_settings({"voice_volume": v}))
	_add_slider_row(vbox, "Hiệu ứng (SFX)", GameState.sfx_volume, func(v): GameState.apply_settings({"sfx_volume": v}))
	_add_slider_row(vbox, "Thiên nhiên (Ambience)", GameState.ambience_volume, func(v): GameState.apply_settings({"ambience_volume": v}))
	_add_slider_row(vbox, "Hỗ trợ (Assist)", (GameState.assist_strength - 0.5), func(v): GameState.apply_settings({"assist_strength": 0.5 + v}))

	var cb_rm := CheckBox.new()
	cb_rm.text = "Giảm chuyển động (Reduced Motion)"
	cb_rm.button_pressed = GameState.reduced_motion
	cb_rm.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	cb_rm.toggled.connect(func(on): GameState.apply_settings({"reduced_motion": on}))
	vbox.add_child(cb_rm)

	var cb_cap := CheckBox.new()
	cb_cap.text = "Phụ đề tiếng Việt (Captions)"
	cb_cap.button_pressed = GameState.captions_enabled
	cb_cap.add_theme_color_override("font_color", Color(0.18, 0.18, 0.22))
	cb_cap.toggled.connect(func(on): GameState.apply_settings({"captions_enabled": on}))
	vbox.add_child(cb_cap)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	var btn_resume := Button.new()
	btn_resume.text = "Tiếp tục"
	btn_resume.pressed.connect(_toggle_parent_menu)
	row.add_child(btn_resume)

	var btn_replay := Button.new()
	btn_replay.text = "Về bản lưu" if SaveManager.replay else "Chơi thử (không lưu)"
	btn_replay.pressed.connect(func():
		_toggle_parent_menu()
		GameState.replay_requested.emit()
	)
	row.add_child(btn_replay)

	var btn_reset := Button.new()
	btn_reset.text = "Xóa lưu"
	var confirm := ConfirmationDialog.new()
	confirm.title = "Xóa tiến trình?"
	confirm.dialog_text = "Xóa cả bản lưu và bản dự phòng để bắt đầu lại?"
	confirm.ok_button_text = "Xóa lưu"
	confirm.cancel_button_text = "Hủy"
	add_child(confirm)
	btn_reset.pressed.connect(func(): confirm.popup_centered())
	confirm.confirmed.connect(func():
		_toggle_parent_menu()
		GameState.game_reset_requested.emit()
	)
	row.add_child(btn_reset)

	var btn_quit := Button.new()
	btn_quit.text = "Thoát"
	btn_quit.pressed.connect(func(): get_tree().quit())
	row.add_child(btn_quit)

func _add_slider_row(parent: VBoxContainer, label_text: String, init_val: float, cb: Callable) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(190, 0)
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
		var badge: Label = c["badge"]
		var icon: Label = c["icon"]
		if st == GameState.RabbitState.HOME:
			sb.bg_color = Color(0.24, 0.72, 0.36, 0.90)
			sb.border_color = Color(1.0, 0.92, 0.38)
			badge.text = "🏠✓"
			icon.modulate = c["base_col"]
		elif st == GameState.RabbitState.FOLLOWING or st == GameState.RabbitState.RETURNING_HOME:
			sb.bg_color = Color(0.92, 0.44, 0.64, 0.88)
			sb.border_color = Color(1.0, 0.88, 0.92)
			badge.text = "❤️"
			icon.modulate = c["base_col"]
		else:
			sb.bg_color = Color(0.16, 0.22, 0.28, 0.68)
			sb.border_color = Color(0.85, 0.88, 0.92, 0.55)
			badge.text = "?"
			icon.modulate = Color(0.65, 0.68, 0.72, 0.8)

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

	# Subtle offscreen cottage indicator when Mira is far from home
	if is_instance_valid(_mira):
		var diff := Vector2(_home_pos.x - _mira.global_position.x, _home_pos.z - _mira.global_position.z)
		if diff.length() > 13.0:
			_home_arrow.visible = true
			var ang := atan2(diff.y, diff.x)
			var arrow := "→"
			if ang > -PI*0.75 and ang <= -PI*0.25:
				arrow = "↑"
			elif ang > PI*0.25 and ang <= PI*0.75:
				arrow = "↓"
			elif absf(ang) > PI*0.75:
				arrow = "←"
			_home_arrow_label.text = "🏠 " + arrow
		else:
			_home_arrow.visible = false
