extends Control

const MAIN_SCENE_PATH := "res://scenes/Main.tscn"

var _bg: TextureRect
var _hero_font: Font
var _title_wrap: Control
var _progress_bar: ProgressBar
var _status_label: Label
var _start_btn: Button
var _controls_bar: PanelContainer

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
	if ResourceLoader.exists("res://assets/fonts/Baloo2-ExtraBold.ttf"):
		_hero_font = load("res://assets/fonts/Baloo2-ExtraBold.ttf") as Font

	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()

	ResourceLoader.load_threaded_request(MAIN_SCENE_PATH)
	_load_started = true

func _apply_font(ctrl: Control, sz: int) -> void:
	if _hero_font:
		ctrl.add_theme_font_override("font", _hero_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _build_ui() -> void:
	# 1. Full-bleed storybook artwork (Mira Superhero + Rainbow Valley + 3 Rabbits)
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex := load("res://assets/ui/start_screen_bg.png") as Texture2D
	if tex:
		_bg.texture = tex
	add_child(_bg)

	# 2. Playful Marvel/Avengers-inspired tilted Superhero Title Crest (upper-right sky!)
	_title_wrap = Control.new()
	_title_wrap.anchor_left = 0.48
	_title_wrap.anchor_right = 0.98
	_title_wrap.anchor_top = 0.03
	_title_wrap.anchor_bottom = 0.34
	_title_wrap.rotation_degrees = -2.2
	add_child(_title_wrap)

	var crest := VBoxContainer.new()
	crest.set_anchors_preset(Control.PRESET_FULL_RECT)
	crest.alignment = BoxContainer.ALIGNMENT_CENTER
	crest.add_theme_constant_override("separation", -6)
	_title_wrap.add_child(crest)

	# Giant chunky comic superhero "MIRA!" header
	var hero_name := Label.new()
	hero_name.text = "⚡ MIRA SIÊU ANH HÙNG! ⚡"
	hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(hero_name, 46)
	hero_name.add_theme_color_override("font_color", Color(1.0, 0.90, 0.18))
	hero_name.add_theme_color_override("font_outline_color", Color(0.68, 0.08, 0.14))
	hero_name.add_theme_constant_override("outline_size", 14)
	hero_name.add_theme_color_override("font_shadow_color", Color(0.14, 0.05, 0.22, 0.85))
	hero_name.add_theme_constant_override("shadow_offset_x", 5)
	hero_name.add_theme_constant_override("shadow_offset_y", 6)
	crest.add_child(hero_name)

	# Bright comic ribbon badge for Episode 1 subtitle
	var sub_pill := PanelContainer.new()
	sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.88, 0.16, 0.22, 0.96)
	ssb.border_color = Color(1.0, 0.88, 0.28, 1.0)
	ssb.set_border_width_all(4)
	ssb.set_corner_radius_all(22)
	ssb.content_margin_left = 22
	ssb.content_margin_right = 22
	ssb.content_margin_top = 4
	ssb.content_margin_bottom = 6
	ssb.shadow_color = Color(0.08, 0.04, 0.16, 0.55)
	ssb.shadow_size = 8
	sub_pill.add_theme_stylebox_override("panel", ssb)
	crest.add_child(sub_pill)

	var subtitle := Label.new()
	subtitle.text = "🌈 THUNG LŨNG CẦU VỒNG · BA CHÚ THỎ ĐI LẠC 🐰"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(subtitle, 20)
	subtitle.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	subtitle.add_theme_color_override("font_outline_color", Color(0.32, 0.06, 0.10))
	subtitle.add_theme_constant_override("outline_size", 4)
	sub_pill.add_child(subtitle)

	# 3. Bottom-center Loading Progress Bar + Chunky Playful Superhero Start Button
	var center_box := VBoxContainer.new()
	center_box.anchor_left = 0.24
	center_box.anchor_right = 0.76
	center_box.anchor_top = 0.69
	center_box.anchor_bottom = 0.91
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 10)
	add_child(center_box)

	_status_label = Label.new()
	_status_label.text = "✨ Đang mở Thung Lũng Cầu Vồng..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_status_label, 22)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.86))
	_status_label.add_theme_color_override("font_outline_color", Color(0.18, 0.08, 0.28))
	_status_label.add_theme_constant_override("outline_size", 6)
	center_box.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(460, 30)
	_progress_bar.show_percentage = true
	_apply_font(_progress_bar, 16)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.18, 0.10, 0.32, 0.88)
	bg_sb.border_color = Color(1.0, 0.88, 0.30, 0.98)
	bg_sb.set_border_width_all(3)
	bg_sb.set_corner_radius_all(15)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(1.0, 0.78, 0.16, 1.0)
	fill_sb.set_corner_radius_all(12)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	center_box.add_child(_progress_bar)

	_start_btn = Button.new()
	_start_btn.text = "⚡  BẮT ĐẦU CHƠI!  ▶"
	_start_btn.disabled = true
	_start_btn.custom_minimum_size = Vector2(340, 70)
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_apply_font(_start_btn, 30)
	_start_btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88))
	_start_btn.add_theme_color_override("font_outline_color", Color(0.55, 0.06, 0.10))
	_start_btn.add_theme_constant_override("outline_size", 6)
	_start_btn.add_theme_color_override("font_disabled_color", Color(0.90, 0.90, 0.95, 0.65))

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.94, 0.18, 0.24, 1.0)
	btn_normal.border_color = Color(1.0, 0.90, 0.24, 1.0)
	btn_normal.set_border_width_all(5)
	btn_normal.set_corner_radius_all(35)
	btn_normal.shadow_color = Color(0.24, 0.04, 0.36, 0.65)
	btn_normal.shadow_size = 12
	btn_normal.shadow_offset = Vector2(0, 5)

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(1.0, 0.28, 0.30, 1.0)

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.36, 0.34, 0.48, 0.78)
	btn_disabled.border_color = Color(0.80, 0.80, 0.88, 0.55)

	_start_btn.add_theme_stylebox_override("normal", btn_normal)
	_start_btn.add_theme_stylebox_override("hover", btn_hover)
	_start_btn.add_theme_stylebox_override("pressed", btn_hover)
	_start_btn.add_theme_stylebox_override("disabled", btn_disabled)
	_start_btn.pressed.connect(_on_start_pressed)
	center_box.add_child(_start_btn)

	# 4. Cheerful comic controls pill at bottom
	_controls_bar = PanelContainer.new()
	_controls_bar.anchor_left = 0.12
	_controls_bar.anchor_right = 0.88
	_controls_bar.anchor_top = 0.925
	_controls_bar.anchor_bottom = 0.985
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.24, 0.12, 0.42, 0.84)
	csb.border_color = Color(1.0, 0.86, 0.30, 0.85)
	csb.set_border_width_all(2)
	csb.set_corner_radius_all(18)
	_controls_bar.add_theme_stylebox_override("panel", csb)
	add_child(_controls_bar)

	var clbl := Label.new()
	clbl.text = "⬅⬆⬇➡ Đi & Chạy (Tay phải)   •   Space: 🦸‍♀️ Bay lên (Tay trái)   •   Z / F / Shift: ⚡ Búa sấm sét (Tay trái)"
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(clbl, 16)
	clbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_controls_bar.add_child(clbl)

func _process(delta: float) -> void:
	_time += delta
	if _title_wrap:
		_title_wrap.rotation_degrees = -2.0 + sin(_time * 2.2) * 1.1

	if _loading_phase == 0 and _load_started:
		var prog := []
		var status := ResourceLoader.load_threaded_get_status(MAIN_SCENE_PATH, prog)
		var target_pct := float(prog[0]) * 68.0 if not prog.is_empty() else 40.0
		_display_progress = lerpf(_display_progress, target_pct, clampf(delta * 8.0, 0.0, 1.0))
		_progress_bar.value = _display_progress
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_loading_phase = 1
			_status_label.text = "⚡ Đang chuẩn bị phép thuật sấm sét & bay..."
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
			_progress_bar.visible = false
			_status_label.text = "🌈 Sẵn sàng giải cứu ba chú thỏ!"
			_start_btn.disabled = false
			_start_btn.grab_focus()
			AudioManager.play_sfx("flower_bloom", 0.75, 1.1)

	elif _loading_phase == 2:
		var pulse := 1.0 + sin(_time * 4.8) * 0.045
		_start_btn.pivot_offset = _start_btn.size * 0.5
		_start_btn.scale = Vector2.ONE * pulse

func _unhandled_input(event: InputEvent) -> void:
	if not _scene_ready:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_F]:
			_on_start_pressed()
			get_viewport().set_input_as_handled()

func _on_start_pressed() -> void:
	if not _scene_ready:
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
