extends Control

const MAIN_SCENE_PATH := "res://scenes/Main.tscn"

var _bg: TextureRect
var _title_card: PanelContainer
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
	# Skip start screen only for automated --smoke CLI checks
	if "--smoke" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)
		return

	# Ensure zero dialogue plays while on the Start Screen!
	AudioManager.clear_dialogue_queue()

	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()

	# Begin real background threaded loading of Main.tscn!
	ResourceLoader.load_threaded_request(MAIN_SCENE_PATH)
	_load_started = true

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

	# Subtle bottom vignette for crisp legibility of the progress bar & Start button
	var grad := ColorRect.new()
	grad.anchor_left = 0.0
	grad.anchor_right = 1.0
	grad.anchor_top = 0.68
	grad.anchor_bottom = 1.0
	grad.color = Color(0.06, 0.12, 0.22, 0.42)
	add_child(grad)

	# 2. Eye-catching storybook title crest in upper-right sky (keeps Mira's face 100% clear!)
	_title_card = PanelContainer.new()
	_title_card.anchor_left = 0.50
	_title_card.anchor_right = 0.97
	_title_card.anchor_top = 0.04
	_title_card.anchor_bottom = 0.25
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.14, 0.24, 0.46, 0.72)
	tsb.border_color = Color(1.0, 0.86, 0.30, 0.96)
	tsb.set_border_width_all(4)
	tsb.set_corner_radius_all(26)
	tsb.set_content_margin_all(14)
	tsb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	tsb.shadow_size = 10
	_title_card.add_theme_stylebox_override("panel", tsb)
	add_child(_title_card)

	var tvbox := VBoxContainer.new()
	tvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tvbox.add_theme_constant_override("separation", 4)
	_title_card.add_child(tvbox)

	var title := Label.new()
	title.text = "⚡ MIRA · THUNG LŨNG CẦU VỒNG 🌈"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.48))
	title.add_theme_color_override("font_outline_color", Color(0.20, 0.10, 0.06))
	title.add_theme_constant_override("outline_size", 5)
	tvbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Tập 1 · Mira và ba chú thỏ đi lạc"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	tvbox.add_child(subtitle)

	# 3. Bottom-center Loading Progress Bar + Big Friendly Start Button
	var center_box := VBoxContainer.new()
	center_box.anchor_left = 0.24
	center_box.anchor_right = 0.76
	center_box.anchor_top = 0.71
	center_box.anchor_bottom = 0.92
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 10)
	add_child(center_box)

	_status_label = Label.new()
	_status_label.text = "✨ Đang mở Thung Lũng Cầu Vồng..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 19)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_status_label.add_theme_color_override("font_outline_color", Color(0.10, 0.14, 0.22))
	_status_label.add_theme_constant_override("outline_size", 4)
	center_box.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(460, 26)
	_progress_bar.show_percentage = true
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.12, 0.18, 0.28, 0.85)
	bg_sb.border_color = Color(1.0, 0.92, 0.55, 0.9)
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(13)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.98, 0.76, 0.22, 1.0)
	fill_sb.set_corner_radius_all(11)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	center_box.add_child(_progress_bar)

	_start_btn = Button.new()
	_start_btn.text = "▶  BẮT ĐẦU CHƠI!"
	_start_btn.disabled = true
	_start_btn.custom_minimum_size = Vector2(300, 62)
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_btn.add_theme_font_size_override("font_size", 26)
	_start_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_start_btn.add_theme_color_override("font_disabled_color", Color(0.85, 0.85, 0.85, 0.65))

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.92, 0.24, 0.28, 1.0)
	btn_normal.border_color = Color(1.0, 0.88, 0.34, 1.0)
	btn_normal.set_border_width_all(4)
	btn_normal.set_corner_radius_all(30)
	btn_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	btn_normal.shadow_size = 8

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.98, 0.32, 0.34, 1.0)

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.45, 0.46, 0.52, 0.72)
	btn_disabled.border_color = Color(0.75, 0.75, 0.80, 0.5)

	_start_btn.add_theme_stylebox_override("normal", btn_normal)
	_start_btn.add_theme_stylebox_override("hover", btn_hover)
	_start_btn.add_theme_stylebox_override("pressed", btn_hover)
	_start_btn.add_theme_stylebox_override("disabled", btn_disabled)
	_start_btn.pressed.connect(_on_start_pressed)
	center_box.add_child(_start_btn)

	# 4. Friendly visual controls legend along the bottom edge (shows left-hand lightning keys!)
	_controls_bar = PanelContainer.new()
	_controls_bar.anchor_left = 0.16
	_controls_bar.anchor_right = 0.84
	_controls_bar.anchor_top = 0.93
	_controls_bar.anchor_bottom = 0.985
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.10, 0.16, 0.26, 0.76)
	csb.set_corner_radius_all(14)
	_controls_bar.add_theme_stylebox_override("panel", csb)
	add_child(_controls_bar)

	var clbl := Label.new()
	clbl.text = "⬅⬆⬇➡ Di chuyển (Tay phải)   •   Space: Bay lên (Tay trái)   •   Z / F / Shift / Enter: ⚡ Búa sấm sét (Tay trái)"
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clbl.add_theme_font_size_override("font_size", 15)
	clbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98))
	_controls_bar.add_child(clbl)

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
			_status_label.text = "⚡ Đang chuẩn bị phép thuật sấm sét & bay..."
			var packed := ResourceLoader.load_threaded_get(MAIN_SCENE_PATH) as PackedScene
			if packed:
				_prewarmed_main = packed.instantiate() as Node3D
				_prewarmed_main.set("defer_intro_dialogue", true)
				# Keep visible behind the opaque StartScreen during prewarm so OpenGL compiles VFX shaders NOW!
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
			_status_label.text = "🌈 Thung Lũng Cầu Vồng đã sẵn sàng!"
			_start_btn.disabled = false
			_start_btn.grab_focus()
			AudioManager.play_sfx("flower_bloom", 0.75, 1.1)

	elif _loading_phase == 2:
		# Gentle joyful pulse on the enabled Start button!
		var pulse := 1.0 + sin(_time * 4.5) * 0.04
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
