extends Control

const MAIN_SCENE_PATH := "res://scenes/Main.tscn"
const PICNIC_SCENE_PATH := "res://scenes/PicnicActivity.tscn"

# Full 6-activity playground registry.
# Standing rule: Show EVERY available activity immediately. NEVER ship a dead or locked button!
const ACTIVITY_CATALOG := [
	{
		"id": "rescue",
		"scene": MAIN_SCENE_PATH,
		"art": "res://assets/ui/card_rescue.png",
		"border": Color(1.0, 0.84, 0.24, 1.0),
		"bg": Color(0.16, 0.44, 0.72, 0.96),
		"available": true,
	},
	{
		"id": "picnic",
		"scene": PICNIC_SCENE_PATH,
		"art": "res://assets/ui/card_picnic.png",
		"border": Color(1.0, 0.84, 0.24, 1.0),
		"bg": Color(0.12, 0.50, 0.46, 0.96),
		"available": true,
	},
	{
		"id": "garden",
		"scene": "",
		"art": "",
		"border": Color(0.98, 0.74, 0.28, 1.0),
		"bg": Color(0.24, 0.56, 0.28, 0.96),
		"available": false,
	},
	{
		"id": "toys",
		"scene": "",
		"art": "",
		"border": Color(0.98, 0.62, 0.78, 1.0),
		"bg": Color(0.56, 0.28, 0.56, 0.96),
		"available": false,
	},
	{
		"id": "train",
		"scene": "",
		"art": "",
		"border": Color(0.48, 0.82, 1.0, 1.0),
		"bg": Color(0.22, 0.36, 0.72, 0.96),
		"available": false,
	},
	{
		"id": "treehouse",
		"scene": "",
		"art": "",
		"border": Color(0.96, 0.68, 0.36, 1.0),
		"bg": Color(0.48, 0.32, 0.18, 0.96),
		"available": false,
	},
]

var _bg: TextureRect
var _hero_font: Font
var _loading_overlay: CanvasLayer
var _progress_bar: ProgressBar
var _cards_grid: GridContainer
var _activity_cards: Array[Dictionary] = []
var _selected_index: int = 0
var _labrador: LabradorGuide
var _parent_btn: Button
var _parent_overlay: Control
var _caption_panel: PanelContainer
var _caption_label: Label

# Kept for backward compatibility with perf/start verification tools
var _start_btn: Button
var _picnic_btn: Button

var _load_started: bool = false
var _scene_ready: bool = false
var _prewarmed_main: Node3D = null
var _boot_step := 0
var _boot_scenes: Dictionary = {}
var _boot_queue: Array[Dictionary] = []
var _time: float = 0.0
var _prewarm_frames: int = 0
var _loading_phase: int = 0 # 0=threaded load, 1=prewarm shaders, 2=ready!
var _input_guard_timer: float = 0.0
var _launch_token: int = 0
var _launching_activity: String = ""

func _ready() -> void:
	if "--smoke" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred(MAIN_SCENE_PATH)
		return

	GameState.active_activity = "home"
	GameState.release_all_gameplay_inputs()
	SaveManager.load_game()
	AudioManager.apply_volumes()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()

	set_anchors_preset(Control.PRESET_FULL_RECT)
	if GameState.has_booted_once:
		_input_guard_timer = 0.28
		_build_menu()
		_unlock_menu()
	else:
		hide()
		AudioManager.boot_muted = true
		_build_loader()

func _build_menu() -> void:
	_hero_font = load("res://assets/fonts/BeVietnamPro-ExtraBold.ttf") as Font
	_build_ui()
	AudioManager.caption_changed.connect(_on_caption_changed)

func _unlock_menu() -> void:
	GameState.release_all_gameplay_inputs()
	GameState.has_booted_once = true
	_loading_phase = 2
	_scene_ready = true
	show()
	_set_cards_enabled(true)
	_update_card_selection(0)
	if _loading_overlay:
		_loading_overlay.hide()
		_loading_overlay.queue_free()
		if OS.has_feature("web"):
			JavaScriptBridge.eval("document.getElementById('mira-load')?.remove()")
		AudioManager.start_home_audio()
		GameState.enable_rotation_guard()

func _input(_event: InputEvent) -> void:
	if not _scene_ready:
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if AudioManager.caption_changed.is_connected(_on_caption_changed):
		AudioManager.caption_changed.disconnect(_on_caption_changed)
	# If an unused prewarmed Main instance is still parked, clean it up safely
	if is_instance_valid(_prewarmed_main) and _prewarmed_main != get_tree().current_scene:
		_prewarmed_main.queue_free()
		_prewarmed_main = null

func _apply_font(ctrl: Control, sz: int) -> void:
	if _hero_font:
		ctrl.add_theme_font_override("font", _hero_font)
	ctrl.add_theme_font_size_override("font_size", sz)

func _get_available_activities() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in ACTIVITY_CATALOG:
		if bool(entry.get("available", false)):
			out.append(entry)
			continue
		var id := str(entry["id"])
		var scene := "res://activities/%s/main.tscn" % id
		var art := "res://activities/%s/card.png" % id
		if ResourceLoader.exists(scene, "PackedScene") and ResourceLoader.exists(art, "Texture2D"):
			var activity: Dictionary = entry.duplicate()
			activity.merge({"scene":scene, "art":art, "available":true}, true)
			out.append(activity)
	return out

func _build_ui() -> void:
	# 1. Full-bleed Rainbow Valley illustrated backdrop (zero baked-in words/buttons)
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var available := _get_available_activities()
	var playground := available.size() > 2
	var tex := GameState.shared_asset("res://assets/ui/playground_bg.png" if playground else "res://assets/ui/start_screen_bg.png") as Texture2D
	if tex:
		_bg.texture = tex
	add_child(_bg)
	if playground:
		_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_bg.stretch_mode = TextureRect.STRETCH_SCALE
		resized.connect(_fit_playground)
		_fit_playground()

	# Smooth vertical gradient scrim (0% top -> 26% bottom) so cards pop with zero hard horizon line!
	var scrim := TextureRect.new()
	scrim.anchor_left = 0.0
	scrim.anchor_right = 1.0
	scrim.anchor_top = 0.36
	scrim.anchor_bottom = 1.0
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.set_color(0, Color(0.06, 0.12, 0.22, 0.0))
	grad.set_color(1, Color(0.06, 0.12, 0.22, 0.28))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	gtex.width = 4
	gtex.height = 64
	scrim.texture = gtex
	add_child(scrim)

	# 2. Illustrated Activity Cards Grid
	# At two choices, place cards cleanly in the lower half so Mira's smiling face & eyes
	# on the title artwork stay completely visible and unobstructed!
	var center := CenterContainer.new()
	center.name = "ActivityMenuCenter"
	center.anchor_left = 0.33 if playground else 0.04
	center.anchor_right = 0.96
	center.anchor_top = 0.49 if available.size() <= 2 else 0.18
	center.anchor_bottom = 0.96 if available.size() <= 2 else 0.94
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_cards_grid = GridContainer.new()
	_cards_grid.name = "ActivityCardsGrid"
	_cards_grid.columns = mini(3, maxi(1, available.size()))
	_cards_grid.add_theme_constant_override("h_separation", 28)
	_cards_grid.add_theme_constant_override("v_separation", 22)
	center.add_child(_cards_grid)

	var card_size := _compute_card_size(available.size())
	resized.connect(_on_menu_resized)
	for i in range(available.size()):
		var act: Dictionary = available[i]
		var card_info := _create_activity_card(act, i, card_size)
		_activity_cards.append(card_info)
		if act["id"] == "rescue":
			_start_btn = card_info["btn"]
		elif act["id"] == "picnic":
			_picnic_btn = card_info["btn"]

	# 3. Top-Right: Labrador 2D Police Chief Guide + subtle icon-only Adult Parent Controls!
	_labrador = LabradorGuide.new()
	_labrador.anchor_left = 1.0
	_labrador.anchor_right = 1.0
	_labrador.anchor_top = 0.0
	_labrador.anchor_bottom = 0.0
	_labrador.offset_left = -196
	_labrador.offset_right = -100
	_labrador.offset_top = 18
	_labrador.offset_bottom = 114
	_labrador.help_provider = _get_home_help_cue
	add_child(_labrador)

	_parent_btn = Button.new()
	_parent_btn.name = "ParentGearButton"
	_parent_btn.icon = load("res://assets/ui/gear_icon.svg") as Texture2D
	_parent_btn.expand_icon = true
	_parent_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_parent_btn.focus_mode = Control.FOCUS_NONE
	_parent_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_parent_btn.anchor_left = 1.0
	_parent_btn.anchor_right = 1.0
	_parent_btn.anchor_top = 0.0
	_parent_btn.anchor_bottom = 0.0
	_parent_btn.offset_left = -78
	_parent_btn.offset_right = -20
	_parent_btn.offset_top = 34
	_parent_btn.offset_bottom = 92
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.24, 0.16, 0.42, 0.86)
	psb.border_color = Color(1.0, 0.86, 0.30, 0.90)
	psb.set_border_width_all(3)
	psb.set_corner_radius_all(29)
	psb.set_content_margin_all(12)
	var psb_h := psb.duplicate() as StyleBoxFlat
	psb_h.bg_color = Color(0.36, 0.24, 0.58, 0.96)
	_parent_btn.add_theme_stylebox_override("normal", psb)
	_parent_btn.add_theme_stylebox_override("hover", psb_h)
	_parent_btn.add_theme_stylebox_override("pressed", psb_h)
	_parent_btn.pressed.connect(_toggle_parent_menu)
	add_child(_parent_btn)

	# 5. Optional Captions Bar (hidden by default; adult toggle in Parent Menu!)
	_build_caption_bar()
	_build_parent_menu()

func _build_loader() -> void:
	_loading_overlay = CanvasLayer.new()
	_loading_overlay.layer = 120
	add_child(_loading_overlay)
	var curtain := ColorRect.new()
	curtain.color = Color("231d47")
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.add_child(curtain)
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false # Zero numerals in child UI!
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.24, 0.18, 0.42, 0.95)
	bg_sb.border_color = Color(1.0, 0.88, 0.30, 0.9)
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(14)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(1.0, 0.78, 0.16, 1.0)
	fill_sb.set_corner_radius_all(12)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	curtain.add_child(_progress_bar)
	_progress_bar.anchor_left = 0.27
	_progress_bar.anchor_right = 0.73
	_progress_bar.anchor_top = 0.48
	_progress_bar.anchor_bottom = 0.52
	_progress_bar.custom_minimum_size.y = 16
	_set_progress(3)

func _set_progress(percent: float) -> void:
	_progress_bar.value = maxf(_progress_bar.value, percent)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.miraProgress?.(%f)" % (50 + _progress_bar.value * 0.5))

func _create_activity_card(act: Dictionary, index: int, card_size: Vector2) -> Dictionary:
	var btn := Button.new()
	btn.name = "ActivityCard_" + str(act["id"])
	btn.custom_minimum_size = card_size
	btn.disabled = not GameState.has_booted_once
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pivot_offset = card_size * 0.5

	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(0.98, 0.96, 0.90, 0.96)
	normal_sb.border_color = Color(1.0, 1.0, 1.0, 0.94)
	normal_sb.set_border_width_all(6)
	normal_sb.set_corner_radius_all(28)
	normal_sb.shadow_color = Color(0.06, 0.06, 0.16, 0.52)
	normal_sb.shadow_size = 14
	normal_sb.shadow_offset = Vector2(0, 7)

	var selected_sb := normal_sb.duplicate() as StyleBoxFlat
	selected_sb.border_color = act["border"]
	selected_sb.set_border_width_all(9)
	selected_sb.shadow_color = Color(1.0, 0.84, 0.24, 0.72)
	selected_sb.shadow_size = 20

	var pressed_sb := selected_sb.duplicate() as StyleBoxFlat
	pressed_sb.shadow_size = 6
	pressed_sb.shadow_offset = Vector2(0, 2)

	var disabled_sb := normal_sb.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color(0.24, 0.24, 0.34, 0.72)
	disabled_sb.border_color = Color(0.76, 0.74, 0.68, 0.65)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", selected_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("hover_pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", selected_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)

	# Rounded-corner clip mask so the Nano Banana 3 storybook painting fills the card cleanly!
	var art_clip := Panel.new()
	art_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_clip.offset_left = 8
	art_clip.offset_right = -8
	art_clip.offset_top = 8
	art_clip.offset_bottom = -8
	art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var clip_sb := StyleBoxFlat.new()
	clip_sb.bg_color = Color.WHITE
	clip_sb.set_corner_radius_all(20)
	art_clip.add_theme_stylebox_override("panel", clip_sb)
	btn.add_child(art_clip)

	var art_rect := TextureRect.new()
	art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_path := str(act.get("art", ""))
	if not art_path.is_empty() and ResourceLoader.exists(art_path):
		art_rect.texture = GameState.shared_asset(art_path) as Texture2D
	art_clip.add_child(art_rect)

	btn.mouse_entered.connect(func(): _update_card_selection(index))
	btn.pressed.connect(func(): _launch_activity(str(act["id"])))
	_cards_grid.add_child(btn)
	return {
		"id": str(act["id"]),
		"btn": btn,
		"normal_sb": normal_sb,
		"selected_sb": selected_sb,
		"accent": act["border"],
	}

# Keep Mira on the left as wide phones and narrower tablets crop the landscape.
func _fit_playground() -> void:
	var vp := get_viewport_rect().size
	var art := _bg.texture.get_size()
	_bg.size = art * maxf(vp.x / art.x, vp.y / art.y)
	_bg.position = (vp - _bg.size) * Vector2(0.22, 0.40)

func _compute_card_size(count: int) -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1280.0, 720.0)
	var cols := mini(3, maxi(1, count))
	var gap := 28.0 * float(cols - 1)
	var max_w := (vp.x * (0.88 if count <= 2 else 0.63) - gap) / float(cols)
	var max_h := vp.y * (0.41 if count <= 2 else 0.34)
	var cap_w := 448.0 if count <= 2 else 340.0
	var w := minf(cap_w, minf(max_w, max_h * 1.5))
	var h := w / 1.5
	return Vector2(roundf(maxf(220.0, w)), roundf(maxf(148.0, h)))

func _on_menu_resized() -> void:
	if _activity_cards.is_empty():
		return
	var cs := _compute_card_size(_activity_cards.size())
	for card in _activity_cards:
		var b: Button = card["btn"]
		b.custom_minimum_size = cs
		b.pivot_offset = cs * 0.5

func _set_cards_enabled(enabled: bool) -> void:
	for card in _activity_cards:
		var b: Button = card["btn"]
		b.disabled = not enabled

func _update_card_selection(index: int) -> void:
	if _activity_cards.is_empty():
		return
	_selected_index = posmod(index, _activity_cards.size())
	for i in range(_activity_cards.size()):
		var card: Dictionary = _activity_cards[i]
		var b: Button = card["btn"]
		var is_sel := (i == _selected_index)
		var sb: StyleBoxFlat = card["selected_sb"] if is_sel else card["normal_sb"]
		b.add_theme_stylebox_override("normal", sb)
		b.scale = Vector2(1.03, 1.03) if (is_sel and not GameState.reduced_motion) else Vector2.ONE

func _get_home_help_cue() -> String:
	return "home.hello"

func _process(delta: float) -> void:
	_time += delta
	if _input_guard_timer > 0.0:
		_input_guard_timer = maxf(0.0, _input_guard_timer - delta)

	if not _scene_ready:
		_advance_boot()
	elif _loading_phase == 2 and not _activity_cards.is_empty():
		# Gentle border pulse on currently highlighted picture card (respects reduced motion)
		var card: Dictionary = _activity_cards[_selected_index]
		var sb: StyleBoxFlat = card["selected_sb"]
		if sb:
			sb.border_color.a = 1.0 if GameState.reduced_motion else (0.72 + 0.28 * sin(_time * 4.2))

# Separate frames let the renderer present each milestone before expensive work.
func _advance_boot() -> void:
	if _boot_step == 0:
		_boot_step += 1
		return
	if _boot_step == 1:
		AudioManager.prepare_home_audio()
		_set_progress(12)
		_boot_step += 1
		return
	if _boot_step == 2:
		_build_menu()
		_boot_queue = _get_available_activities()
		_set_progress(25)
		_boot_step += 1
		return
	if not _boot_queue.is_empty():
		var path := str(_boot_queue[0].scene)
		if not _load_started:
			_load_started = ResourceLoader.load_threaded_request(path) == OK
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		var fraction := float(progress[0]) if not progress.is_empty() else 0.0
		_set_progress(25 + 40 * (_boot_scenes.size() + fraction) / (_boot_scenes.size() + _boot_queue.size()))
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var packed := (ResourceLoader.load_threaded_get(path) if status == ResourceLoader.THREAD_LOAD_LOADED else load(path)) as PackedScene
		if not packed:
			push_error("Cannot load " + path)
			set_process(false)
			return
		_boot_scenes[path] = packed
		_boot_queue.pop_front()
		_load_started = false
		_set_progress(25 + 40.0 * _boot_scenes.size() / (_boot_scenes.size() + _boot_queue.size()))
		return
	if _loading_phase == 0:
		# These are also used by the other five activities. Keep the packed
		# scenery alive when the warm Rescue instance is discarded.
		for kind in ["CommonTree_3", "CommonTree_5", "CherryBlossom_5", "Pine_4", "Rock_Big_1"]:
			GameState.shared_asset("res://assets/quaternius/%s.gltf" % kind)
		_loading_phase = 1
		_prewarmed_main = (_boot_scenes[MAIN_SCENE_PATH] as PackedScene).instantiate() as Node3D
		_prewarmed_main.set("defer_intro_dialogue", true)
		get_tree().root.add_child(_prewarmed_main)
		_prewarmed_main.process_mode = Node.PROCESS_MODE_DISABLED
		_prewarmed_main.hud.process_mode = Node.PROCESS_MODE_DISABLED
		_prewarmed_main.call("prewarm_effects")
		_set_progress(76)
		return
	if _prewarm_frames < 6:
		_prewarm_frames += 1
		_set_progress(76 + 4 * _prewarm_frames)
		return
	_prewarmed_main.hide()
	_unlock_menu()

func _unhandled_input(event: InputEvent) -> void:
	if _parent_overlay and _parent_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_P]:
			_toggle_parent_menu()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P:
			_toggle_parent_menu()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			# Cancel any pending launch if Mira hits Esc mid-load!
			_cancel_pending_launch()
			get_viewport().set_input_as_handled()
			return
		if not _scene_ready or _input_guard_timer > 0.0:
			return
		if event.keycode in [KEY_LEFT, KEY_A]:
			_update_card_selection(_selected_index - 1)
			AudioManager.play_sfx("footstep_snow_000", 0.25, 1.35)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_RIGHT, KEY_D]:
			_update_card_selection(_selected_index + 1)
			AudioManager.play_sfx("footstep_snow_000", 0.25, 1.35)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_UP, KEY_W]:
			_update_card_selection(_selected_index - _cards_grid.columns)
			AudioManager.play_sfx("footstep_snow_000", 0.25, 1.35)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_DOWN, KEY_S]:
			_update_card_selection(_selected_index + _cards_grid.columns)
			AudioManager.play_sfx("footstep_snow_000", 0.25, 1.35)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if _selected_index >= 0 and _selected_index < _activity_cards.size():
				get_viewport().set_input_as_handled()
				_launch_activity(str(_activity_cards[_selected_index]["id"]))

func _cancel_pending_launch() -> void:
	_launch_token += 1
	_launching_activity = ""
	if is_instance_valid(_labrador):
		_labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	_set_cards_enabled(_scene_ready)

func _launch_activity(activity_id: String) -> void:
	if not _scene_ready or _input_guard_timer > 0.0:
		return
	if not _launching_activity.is_empty():
		return
	if _parent_overlay and _parent_overlay.visible:
		return

	_launching_activity = activity_id
	_launch_token += 1
	var my_token := _launch_token
	if is_instance_valid(_labrador):
		_labrador.stop_speech()
	else:
		AudioManager.clear_dialogue_queue()
	GameState.release_all_gameplay_inputs()
	AudioManager.play_sfx("transform_sparkle", 0.78)

	if activity_id == "rescue":
		_enter_rescue(my_token)
	elif activity_id == "picnic":
		_enter_picnic(my_token)
	else:
		for activity in _get_available_activities():
			if activity.id == activity_id:
				GameState.active_activity = activity_id
				if is_instance_valid(_prewarmed_main):
					_prewarmed_main.queue_free()
					_prewarmed_main = null
				if get_tree().change_scene_to_file(activity.scene) == OK:
					return
				break
		GameState.active_activity = "home"
		_launching_activity = ""

func _enter_rescue(expected_token: int) -> void:
	if expected_token != _launch_token:
		return
	GameState.active_activity = "rescue"
	if is_instance_valid(_prewarmed_main):
		var main_node := _prewarmed_main
		_prewarmed_main = null
		main_node.visible = true
		main_node.hud.process_mode = Node.PROCESS_MODE_ALWAYS
		main_node.process_mode = Node.PROCESS_MODE_PAUSABLE
		get_tree().current_scene = main_node
		if main_node.has_method("begin_adventure"):
			main_node.call("begin_adventure")
		queue_free()
	else:
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _enter_picnic(expected_token: int) -> void:
	if expected_token != _launch_token:
		return
	GameState.active_activity = "picnic"
	# Free unused prewarmed rescue world so Animal Picnic loads leanly with low memory!
	if is_instance_valid(_prewarmed_main):
		_prewarmed_main.queue_free()
		_prewarmed_main = null
	get_tree().change_scene_to_file(PICNIC_SCENE_PATH)

# Preserved entrypoint for tools/verify_start_and_perf.gd
func _on_start_pressed() -> void:
	_input_guard_timer = 0.0
	_launch_activity("rescue")

func _build_caption_bar() -> void:
	_caption_panel = PanelContainer.new()
	_caption_panel.anchor_left = 0.5
	_caption_panel.anchor_right = 0.5
	_caption_panel.anchor_top = 1.0
	_caption_panel.anchor_bottom = 1.0
	_caption_panel.offset_left = -300
	_caption_panel.offset_right = 300
	_caption_panel.offset_top = -76
	_caption_panel.offset_bottom = -16
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.12, 0.26, 0.88)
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
		{"t": "Tiếp tục", "c": Color(0.20, 0.68, 0.36), "cb": _toggle_parent_menu},
		{"t": "Xóa lưu", "c": Color(0.88, 0.48, 0.18), "cb": _on_parent_delete_save},
		{"t": "Thoát", "c": Color(0.82, 0.22, 0.26), "cb": _on_parent_quit},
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

func _on_parent_delete_save() -> void:
	# The parked valley still contains the old family and encounter nodes.
	if is_instance_valid(_prewarmed_main):
		_prewarmed_main.queue_free()
		_prewarmed_main = null
	var route := GameState.new_rescue_route()
	SaveManager.delete_save()
	GameState.reset_progress_in_memory()
	GameState.rescue_route = route
	GameState.reset_picnic_progress(true)
	_toggle_parent_menu()

func _on_parent_quit() -> void:
	get_tree().quit()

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

func _toggle_parent_menu() -> void:
	_parent_overlay.visible = not _parent_overlay.visible
