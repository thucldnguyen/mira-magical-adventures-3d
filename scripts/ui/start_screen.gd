extends Control

const MAIN_SCENE_PATH := "res://scenes/Main.tscn"

var _bg: TextureRect
var _hero_font: Font
var _loading_overlay: PanelContainer
var _progress_bar: ProgressBar
var _status_label: Label
var _start_btn: Button
var _picnic_btn: Button
var _picnic: Control

var _load_started: bool = false
var _scene_ready: bool = false
var _prewarmed_main: Node3D = null
var _display_progress: float = 0.0
var _time: float = 0.0
var _prewarm_frames: int = 0
var _loading_phase: int = 0 # 0=threaded load, 1=instantiate & prewarm shaders, 2=ready!

func _ready() -> void:
	if "--smoke" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)
		return

	AudioManager.clear_dialogue_queue()
	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-ExtraBold.ttf"):
		_hero_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font

	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()

	ResourceLoader.load_threaded_request(MAIN_SCENE_PATH)
	_load_started = true

func _apply_font(ctrl: Control, sz: int) -> void:
	if _hero_font:
		ctrl.add_theme_font_override("font", _hero_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _build_ui() -> void:
	# 1. Clean, UI-free full-bleed artwork (Mira + three rabbits + Rainbow Valley, zero baked-in buttons!)
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex := load("res://assets/ui/start_screen_bg.png") as Texture2D
	if tex:
		_bg.texture = tex
	add_child(_bg)

	# 2. Responsive Superhero Comic Title Logo (upper-right, safe margin for 20:9 mobile & fullscreen pill!)
	var title_box := VBoxContainer.new()
	title_box.name = "HeroTitleBox"
	title_box.anchor_left = 0.48
	title_box.anchor_right = 0.98
	title_box.anchor_top = 0.08
	title_box.anchor_bottom = 0.44
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", -4)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)

	var line1 := HBoxContainer.new()
	line1.alignment = BoxContainer.ALIGNMENT_CENTER
	line1.add_theme_constant_override("separation", 8)
	line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(line1)

	var bolt_tex := load("res://assets/ui/bolt_icon.svg") as Texture2D
	if bolt_tex:
		var b_left := TextureRect.new()
		b_left.texture = bolt_tex
		b_left.custom_minimum_size = Vector2(44, 44)
		b_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line1.add_child(b_left)

	var lbl_mira := Label.new()
	lbl_mira.text = "MIRA"
	_apply_font(lbl_mira, 64)
	lbl_mira.add_theme_color_override("font_color", Color(1.0, 0.90, 0.24))
	lbl_mira.add_theme_color_override("font_outline_color", Color(0.46, 0.11, 0.05))
	lbl_mira.add_theme_constant_override("outline_size", 15)
	lbl_mira.add_theme_color_override("font_shadow_color", Color(0.18, 0.04, 0.10, 0.65))
	lbl_mira.add_theme_constant_override("shadow_offset_x", 0)
	lbl_mira.add_theme_constant_override("shadow_offset_y", 6)
	line1.add_child(lbl_mira)

	if bolt_tex:
		var b_right := TextureRect.new()
		b_right.texture = bolt_tex
		b_right.custom_minimum_size = Vector2(44, 44)
		b_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line1.add_child(b_right)

	var lbl_sub := Label.new()
	lbl_sub.text = "SIÊU ANH HÙNG!"
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(lbl_sub, 44)
	lbl_sub.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18))
	lbl_sub.add_theme_color_override("font_outline_color", Color(0.46, 0.11, 0.05))
	lbl_sub.add_theme_constant_override("outline_size", 13)
	lbl_sub.add_theme_color_override("font_shadow_color", Color(0.18, 0.04, 0.10, 0.65))
	lbl_sub.add_theme_constant_override("shadow_offset_x", 0)
	lbl_sub.add_theme_constant_override("shadow_offset_y", 5)
	title_box.add_child(lbl_sub)

	var ribbon_wrap := HBoxContainer.new()
	ribbon_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_child(ribbon_wrap)

	var ribbon := PanelContainer.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0.82, 0.22, 0.16, 0.96)
	rsb.border_color = Color(1.0, 0.86, 0.30, 1.0)
	rsb.set_border_width_all(3)
	rsb.set_corner_radius_all(20)
	rsb.content_margin_left = 18
	rsb.content_margin_right = 18
	rsb.content_margin_top = 5
	rsb.content_margin_bottom = 5
	rsb.shadow_color = Color(0.15, 0.04, 0.08, 0.50)
	rsb.shadow_size = 6
	rsb.shadow_offset = Vector2(0, 3)
	ribbon.add_theme_stylebox_override("panel", rsb)
	ribbon_wrap.add_child(ribbon)

	var lbl_rib := Label.new()
	lbl_rib.text = "THUNG LŨNG CẦU VỒNG · BA CHÚ THỎ ĐI LẠC"
	_apply_font(lbl_rib, 15)
	lbl_rib.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	ribbon.add_child(lbl_rib)

	# 3. Real styled superhero Start button floating cleanly over open meadow grass!
	_start_btn = Button.new()
	_start_btn.text = "CỨU THỎ"
	if bolt_tex:
		_start_btn.icon = bolt_tex
		_start_btn.expand_icon = true
	_start_btn.disabled = true
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_btn.anchor_left = 0.19
	_start_btn.anchor_right = 0.48
	_start_btn.anchor_top = 0.80
	_start_btn.anchor_bottom = 0.925
	_apply_font(_start_btn, 28)
	_start_btn.add_theme_color_override("font_color", Color(1.0, 0.99, 0.92))
	_start_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96))
	_start_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.68))
	_start_btn.add_theme_color_override("font_disabled_color", Color(0.85, 0.82, 0.78, 0.75))
	_start_btn.add_theme_color_override("font_outline_color", Color(0.42, 0.08, 0.04, 1.0))
	_start_btn.add_theme_constant_override("outline_size", 7)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.92, 0.24, 0.14, 1.0)
	btn_normal.border_color = Color(1.0, 0.84, 0.22, 1.0)
	btn_normal.set_border_width_all(5)
	btn_normal.set_corner_radius_all(38)
	btn_normal.shadow_color = Color(0.28, 0.04, 0.02, 0.68)
	btn_normal.shadow_size = 10
	btn_normal.shadow_offset = Vector2(0, 5)

	var btn_hover := StyleBoxFlat.new()
	btn_hover.bg_color = Color(1.0, 0.34, 0.16, 1.0)
	btn_hover.border_color = Color(1.0, 0.94, 0.45, 1.0)
	btn_hover.set_border_width_all(6)
	btn_hover.set_corner_radius_all(38)
	btn_hover.shadow_color = Color(1.0, 0.78, 0.18, 0.65)
	btn_hover.shadow_size = 14
	btn_hover.shadow_offset = Vector2(0, 4)

	var btn_pressed := StyleBoxFlat.new()
	btn_pressed.bg_color = Color(0.76, 0.16, 0.10, 1.0)
	btn_pressed.border_color = Color(1.0, 0.78, 0.18, 1.0)
	btn_pressed.set_border_width_all(5)
	btn_pressed.set_corner_radius_all(38)
	btn_pressed.shadow_color = Color(0.20, 0.03, 0.02, 0.55)
	btn_pressed.shadow_size = 4
	btn_pressed.shadow_offset = Vector2(0, 2)

	var btn_disabled := StyleBoxFlat.new()
	btn_disabled.bg_color = Color(0.30, 0.24, 0.34, 0.88)
	btn_disabled.border_color = Color(0.75, 0.68, 0.55, 0.65)
	btn_disabled.set_border_width_all(4)
	btn_disabled.set_corner_radius_all(38)

	_start_btn.add_theme_stylebox_override("normal", btn_normal)
	_start_btn.add_theme_stylebox_override("hover", btn_hover)
	_start_btn.add_theme_stylebox_override("pressed", btn_pressed)
	_start_btn.add_theme_stylebox_override("focus", btn_normal)
	_start_btn.add_theme_stylebox_override("disabled", btn_disabled)
	_start_btn.pressed.connect(_on_start_pressed)
	add_child(_start_btn)
	_picnic_btn = _start_btn.duplicate(0) as Button
	_picnic_btn.text = "DÃ NGOẠI"
	_picnic_btn.icon = preload("res://assets/ui/rabbit_golden_icon.svg")
	_picnic_btn.anchor_left = 0.52
	_picnic_btn.anchor_right = 0.81
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := _start_btn.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.bg_color = Color("146961") if state == "normal" else Color("108578")
		_picnic_btn.add_theme_stylebox_override(state, style)
	_picnic_btn.pressed.connect(_open_picnic)
	add_child(_picnic_btn)

	# 3. Clean Loading Progress Bar overlay (visible ONLY while loading, hides at 100%!)
	_loading_overlay = PanelContainer.new()
	_loading_overlay.anchor_left = 0.30
	_loading_overlay.anchor_right = 0.70
	_loading_overlay.anchor_top = 0.73
	_loading_overlay.anchor_bottom = 0.90
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.14, 0.10, 0.28, 0.90)
	lsb.border_color = Color(1.0, 0.86, 0.30, 0.96)
	lsb.set_border_width_all(4)
	lsb.set_corner_radius_all(24)
	lsb.set_content_margin_all(16)
	_loading_overlay.add_theme_stylebox_override("panel", lsb)
	add_child(_loading_overlay)

	var lvbox := VBoxContainer.new()
	lvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lvbox.add_theme_constant_override("separation", 10)
	_loading_overlay.add_child(lvbox)

	_status_label = Label.new()
	_status_label.text = "Đang mở Thung Lũng Cầu Vồng..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_status_label, 20)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	lvbox.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(360, 28)
	_progress_bar.show_percentage = true
	_apply_font(_progress_bar, 15)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.24, 0.16, 0.42, 0.95)
	bg_sb.border_color = Color(1.0, 0.88, 0.30, 0.9)
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(14)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(1.0, 0.78, 0.16, 1.0)
	fill_sb.set_corner_radius_all(12)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	lvbox.add_child(_progress_bar)

func _process(delta: float) -> void:
	_time += delta

	if _loading_phase == 0 and _load_started:
		var prog := []
		var status := ResourceLoader.load_threaded_get_status(MAIN_SCENE_PATH, prog)
		var target_pct := float(prog[0]) * 68.0 if not prog.is_empty() else 40.0
		_display_progress = lerpf(_display_progress, target_pct, clampf(delta * 8.0, 0.0, 1.0))
		_progress_bar.value = _display_progress
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_loading_phase = 1
			_status_label.text = "Đang chuẩn bị phép thuật..."
			var packed := ResourceLoader.load_threaded_get(MAIN_SCENE_PATH) as PackedScene
			if packed:
				_prewarmed_main = packed.instantiate() as Node3D
				_prewarmed_main.set("defer_intro_dialogue", true)
				_prewarmed_main.visible = true
				_prewarmed_main.process_mode = Node.PROCESS_MODE_PAUSABLE
				get_tree().root.add_child(_prewarmed_main)
				if _prewarmed_main.has_method("prewarm_effects"):
					_prewarmed_main.call("prewarm_effects")
			_prewarm_frames = 0
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_status_label.text = "Lỗi tải thế giới. Vui lòng thử lại."

	elif _loading_phase == 1:
		_prewarm_frames += 1
		_display_progress = lerpf(_display_progress, 70.0 + float(_prewarm_frames) * 6.0, clampf(delta * 10.0, 0.0, 1.0))
		_progress_bar.value = minf(99.0, _display_progress)
		if _prewarm_frames >= 6:
			if is_instance_valid(_prewarmed_main):
				_prewarmed_main.process_mode = Node.PROCESS_MODE_DISABLED
			_loading_phase = 2
			_scene_ready = true
			_progress_bar.value = 100.0
			_loading_overlay.visible = false
			_start_btn.disabled = false
			_picnic_btn.disabled = false
			_start_btn.grab_focus()
			AudioManager.play_sfx("flower_bloom", 0.75, 1.1)

	elif _loading_phase == 2:
		# Gentle golden pulse on the Start button border so it invites clicking!
		var sb := _start_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb:
			sb.border_color.a = 0.55 + 0.45 * sin(_time * 4.5)

func _unhandled_input(event: InputEvent) -> void:
	if not _scene_ready or is_instance_valid(_picnic):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_DOWN or event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_F]:
			if _picnic_btn.has_focus():
				_open_picnic()
				get_viewport().set_input_as_handled()
				return
			_on_start_pressed()
			get_viewport().set_input_as_handled()

func _on_start_pressed() -> void:
	if not _scene_ready or is_instance_valid(_picnic):
		return
	_scene_ready = false
	AudioManager.play_sfx("transform_sparkle", 0.9)
	if is_instance_valid(_prewarmed_main):
		_prewarmed_main.visible = true
		_prewarmed_main.process_mode = Node.PROCESS_MODE_PAUSABLE
		get_tree().current_scene = _prewarmed_main
		if _prewarmed_main.has_method("begin_adventure"):
			_prewarmed_main.call("begin_adventure")
		queue_free()
	else:
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _open_picnic() -> void:
	if not _scene_ready or is_instance_valid(_picnic):
		return
	_start_btn.hide()
	_picnic_btn.hide()
	_picnic = preload("res://scripts/ui/picnic.gd").new()
	_picnic.closed.connect(_close_picnic)
	add_child(_picnic)

func _close_picnic() -> void:
	AudioManager.clear_dialogue_queue()
	_picnic.queue_free()
	_start_btn.show()
	_picnic_btn.show()
	_picnic_btn.grab_focus()
