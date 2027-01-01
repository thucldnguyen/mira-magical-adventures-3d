class_name LabradorGuide
extends Control

# Labrador the Police Chief — 2D portrait help button (uses existing assets/ui/chief.png).
# Standing rules:
# - Never chases Mira around the screen; stays anchored in a safe corner.
# - Speaks gently once on a meaningful welcome event; stops obsolete welcome if Mira acts.
# - Deliberate tap (or H key on Mac) plays ONE context-relevant cue.
# - While speaking, ignores accidental double-taps. Tapping again after he finishes replays.
# - ZERO idle, proximity, retry, held-key, or periodic reminders!

signal help_requested(cue_id: String, has_audio: bool)

var help_provider: Callable = Callable()
var _button: Button
var _ring_style: StyleBoxFlat
var _portrait: TextureRect
var _active_welcome_cue: String = ""
var _bounce_timer: float = 0.0
var _tap_guard_timer: float = 0.0
var _pulse_time: float = 0.0
var _speaking: bool = false

const NORMAL_BORDER := Color(1.0, 0.86, 0.30, 0.96)
const SPEAKING_BORDER := Color(0.42, 0.94, 0.72, 1.0)
const NORMAL_BG := Color(0.16, 0.36, 0.68, 0.92)
const SPEAKING_BG := Color(0.20, 0.48, 0.84, 0.96)

func _ready() -> void:
	name = "LabradorGuide"
	custom_minimum_size = Vector2(96, 96)
	size = Vector2(96, 96)
	pivot_offset = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_button = Button.new()
	_button.name = "LabradorButton"
	_button.set_anchors_preset(Control.PRESET_FULL_RECT)
	_button.focus_mode = Control.FOCUS_NONE
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.tooltip_text = ""

	_ring_style = StyleBoxFlat.new()
	_ring_style.bg_color = NORMAL_BG
	_ring_style.border_color = NORMAL_BORDER
	_ring_style.set_border_width_all(5)
	_ring_style.set_corner_radius_all(48)
	_ring_style.shadow_color = Color(0.08, 0.12, 0.24, 0.48)
	_ring_style.shadow_size = 8
	_ring_style.shadow_offset = Vector2(0, 4)

	var pressed_style := _ring_style.duplicate() as StyleBoxFlat
	pressed_style.bg_color = SPEAKING_BG
	pressed_style.border_color = Color(1.0, 0.96, 0.65, 1.0)

	_button.add_theme_stylebox_override("normal", _ring_style)
	_button.add_theme_stylebox_override("hover", _ring_style)
	_button.add_theme_stylebox_override("pressed", pressed_style)
	_button.add_theme_stylebox_override("focus", _ring_style)

	# Clip portrait cleanly inside the circular badge
	var clip := Control.new()
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.offset_left = 6
	clip.offset_right = -6
	clip.offset_top = 6
	clip.offset_bottom = -6
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button.add_child(clip)

	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Frame Labrador's friendly face & police cap prominently in the badge!
	_portrait.anchor_left = 0.0
	_portrait.anchor_right = 1.0
	_portrait.anchor_top = 0.0
	_portrait.anchor_bottom = 1.48
	var tex := load("res://assets/ui/chief.png") as Texture2D
	if tex:
		_portrait.texture = tex
	clip.add_child(_portrait)

	_button.pressed.connect(request_help)
	add_child(_button)

	AudioManager.speaking_changed.connect(_on_speaking_changed)
	_speaking = AudioManager.is_speaking()

func _exit_tree() -> void:
	if AudioManager.speaking_changed.is_connected(_on_speaking_changed):
		AudioManager.speaking_changed.disconnect(_on_speaking_changed)

# Once per round, including Home revisits. Explicit help stays repeatable.
static var _heard_events: Dictionary = {}

func restart_guidance(cue_id: String) -> void:
	stop_speech()
	var prefix := cue_id.get_slice(".", 0) + "."
	for key in _heard_events.keys():
		if str(key).begins_with(prefix):
			_heard_events.erase(key)
	if not cue_id.is_empty():
		offer_once(cue_id)

func offer_once(cue_id: String) -> void:
	if not _heard_events.has(cue_id) and not AudioManager.is_speaking():
		if speak_welcome_once(cue_id):
			_heard_events[cue_id] = true
			# Movement alone should not cut off a useful sentence.
			_active_welcome_cue = ""

func speak_welcome_once(cue_id: String) -> bool:
	if cue_id.is_empty():
		return false
	if AudioManager.is_voice_actually_playing():
		return false
	# Only animate speaking welcome when the approved clip actually exists!
	if not AudioManager.has_voice_clip(cue_id):
		return false
	_active_welcome_cue = cue_id
	_bounce_timer = 0.32
	return AudioManager.play_labrador_cue(cue_id, false)

func notify_player_action() -> void:
	# If Mira begins playing during an introductory welcome line, stop obsolete instructions!
	if not _active_welcome_cue.is_empty() and AudioManager.current_line == _active_welcome_cue:
		AudioManager.cancel_line(_active_welcome_cue)
	_active_welcome_cue = ""

func request_help() -> void:
	# Deliberate request only. Ignore accidental double-taps while speaking or within brief tap guard!
	if AudioManager.is_voice_actually_playing() or _tap_guard_timer > 0.0:
		return
	var cue_id := ""
	if help_provider.is_valid():
		cue_id = str(help_provider.call())
	if cue_id.is_empty():
		return
	_active_welcome_cue = ""
	_tap_guard_timer = 0.65
	var had_audio := AudioManager.play_labrador_cue(cue_id, false)
	if had_audio:
		_bounce_timer = 0.38
	else:
		# Brief single tap acknowledgment without pretend speaking loop!
		_bounce_timer = 0.18
	help_requested.emit(cue_id, had_audio)

func stop_speech() -> void:
	_active_welcome_cue = ""
	_bounce_timer = 0.0
	_tap_guard_timer = 0.0
	AudioManager.clear_dialogue_queue()

func get_button() -> Button:
	return _button

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			request_help()
			get_viewport().set_input_as_handled()

func _on_speaking_changed(is_now_speaking: bool, _line_id: String) -> void:
	_speaking = is_now_speaking
	if not is_now_speaking:
		_active_welcome_cue = ""
	if _ring_style:
		_ring_style.bg_color = SPEAKING_BG if _speaking else NORMAL_BG
		_ring_style.border_color = SPEAKING_BORDER if _speaking else NORMAL_BORDER

func _process(delta: float) -> void:
	_pulse_time += delta
	if _bounce_timer > 0.0:
		_bounce_timer = maxf(0.0, _bounce_timer - delta)
	if _tap_guard_timer > 0.0:
		_tap_guard_timer = maxf(0.0, _tap_guard_timer - delta)
	if GameState.reduced_motion:
		scale = Vector2.ONE
		return
	var s := 1.0
	if _bounce_timer > 0.0:
		s += sin((_bounce_timer / 0.38) * PI) * 0.10
	elif _speaking and AudioManager.is_voice_actually_playing():
		s += sin(_pulse_time * 6.5) * 0.045
	scale = Vector2(s, s)
