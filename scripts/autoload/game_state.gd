extends Node

enum RabbitState {
	LOST,
	GUARDED,
	AVAILABLE,
	FOLLOWING,
	RETURNING_HOME,
	HOME,
}

const RABBIT_IDS: Array[String] = ["white", "golden", "gray"]
const CREATURE_IDS: Array[String] = ["forest_puff", "bubble_mischief", "grumpy_cloud"]

const RABBIT_CREATURE_MAP := {
	"white": "forest_puff",
	"golden": "bubble_mischief",
	"gray": "grumpy_cloud",
}

signal rabbit_state_changed(rabbit_id: String, new_state: int)
signal creature_cleared_changed(creature_id: String, cleared: bool)
signal home_count_changed(count: int, rabbit_id: String)
signal reunion_triggered()
signal home_requested()
signal picnic_state_changed()
signal settings_changed()
signal game_reset_requested()
signal replay_requested()

var rabbit_states: Dictionary = {
	"white": RabbitState.GUARDED,
	"golden": RabbitState.GUARDED,
	"gray": RabbitState.GUARDED,
}

var creatures_cleared: Dictionary = {
	"forest_puff": false,
	"bubble_mischief": false,
	"grumpy_cloud": false,
}

var rescue_route: Array = []
var arrived_order: Array[String] = []
var reunion_completed: bool = false
var has_started_move: bool = false

# Independent activity progress (preserved across Home switches; separate from Rescue)
var active_activity: String = "home"
var has_booted_once: bool = false
var home_welcomed: bool = false
var picnic_state: Dictionary = {
	"slots": fresh_slots([], 5),
	"fed_friends": {},
	"delivered_counts": {},
	"mode": "blanket",
	"welcomed": false,
}

# Parent-configurable settings (child playtest defaults to zero words/numerals!)
var music_volume: float = 0.72
var voice_volume: float = 0.95
var sfx_volume: float = 0.88
var ambience_volume: float = 0.50
var reduced_motion: bool = false
var assist_strength: float = 1.0 # 0.5 = gentle, 1.0 = standard, 1.5 = extra helpful
var captions_enabled: bool = false

# Runtime tracking for tests & telemetry
var total_lightning_casts: int = 0
var total_takeoffs: int = 0
var total_tree_detours: int = 0
var reactions_triggered: Dictionary = {}

# Keep only reusable resources across scene changes. Never retain a game node.
var _shared_assets := {}

func shared_asset(path: String) -> Resource:
	if not _shared_assets.has(path):
		_shared_assets[path] = load(path)
	return _shared_assets[path]

const UI = preload("res://scripts/ui/playground_ui.gd")
const TOUCH_KEY := Vector2(112,112)

func _ready() -> void:
	reset_progress_in_memory()
	if OS.has_feature("web"):
		mobile_controls = bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches || navigator.maxTouchPoints > 0 && /Android|iPhone|iPad|Mobile/i.test(navigator.userAgent)"))
	if DisplayServer.get_name() != "headless":
		get_window().size_changed.connect(_fit_render_budget)
		_fit_render_budget()

func _fit_render_budget() -> void:
	# Bound the 3D pass on Retina and external displays. Keep the canvas,
	# picture cards and touch coordinates at native resolution.
	var window := get_window()
	var pixels := float(window.size.x) * window.size.y
	if pixels <= 0:
		return
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var budget := 1280.0 * 720 if compatibility else 1920.0 * 1080
	window.scaling_3d_scale = clampf(sqrt(budget / pixels), 0.25, 1.0)

# Match the web shell's touch test. Canvas units scale with the short edge.
var mobile_controls := OS.has_feature("android") or OS.has_feature("ios")
var _rotation_callback: JavaScriptObject
var _portrait_blocked := false
var _already_paused := false

func setup_mobile_pad(pad: GridContainer, release: Callable) -> void:
	if not mobile_controls:
		return
	# 62 -> 112 logical pixels, roughly 61 CSS pixels on a 390px-high phone.
	for key in pad.get_children():
		key.custom_minimum_size = TOUCH_KEY
	pad.offset_left = -380
	pad.offset_right = -28
	pad.offset_top = -252
	pad.offset_bottom = -20
	if not mobile_interrupted.is_connected(release):
		mobile_interrupted.connect(release)

signal mobile_interrupted

func enable_rotation_guard() -> void:
	if not OS.has_feature("web") or not mobile_controls:
		return
	_rotation_callback = JavaScriptBridge.create_callback(_on_orientation)
	var browser := JavaScriptBridge.get_interface("window")
	browser.miraSetPortrait = _rotation_callback
	JavaScriptBridge.eval("window.miraSyncOrientation?.()")

func _on_orientation(args: Array) -> void:
	var blocked := bool(args[0])
	if blocked == _portrait_blocked:
		return
	_portrait_blocked = blocked
	mobile_interrupted.emit()
	release_all_gameplay_inputs()
	if blocked:
		_already_paused = get_tree().paused
		get_tree().paused = true
	else:
		get_tree().paused = _already_paused

func _load_route(data: Dictionary) -> Array:
	var raw: Variant = data.get("rescue_route")
	return slots(raw, 3) if raw is Array and raw.size() == 3 else []

func new_rescue_route() -> Array:
	# The original closest den from the cottage is Golden.
	var previous: Array = rescue_route if not rescue_route.is_empty() else [1, 0, 2]
	return fresh_slots(previous, 3)

func reset_progress_in_memory() -> void:
	rescue_route.clear()
	for rid in RABBIT_IDS:
		rabbit_states[rid] = RabbitState.GUARDED
	for cid in CREATURE_IDS:
		creatures_cleared[cid] = false
	arrived_order.clear()
	reunion_completed = false
	has_started_move = false

func get_rabbit_state(rabbit_id: String) -> int:
	return rabbit_states.get(rabbit_id, RabbitState.LOST)

func set_rabbit_state(rabbit_id: String, new_state: int) -> void:
	if not rabbit_states.has(rabbit_id):
		return
	var old_state: int = rabbit_states[rabbit_id]
	if old_state == new_state:
		return
	# Never regress a rabbit that is already safely HOME (unless explicit reset)
	if old_state == RabbitState.HOME:
		return
	rabbit_states[rabbit_id] = new_state
	rabbit_state_changed.emit(rabbit_id, new_state)
	if new_state == RabbitState.HOME:
		if not arrived_order.has(rabbit_id):
			arrived_order.append(rabbit_id)
			var count := arrived_order.size()
			home_count_changed.emit(count, rabbit_id)
			if count >= RABBIT_IDS.size() and not reunion_completed:
				reunion_completed = true
				reunion_triggered.emit()
	SaveManager.save_game()

func mark_creature_cleared(creature_id: String) -> bool:
	if not creatures_cleared.has(creature_id):
		return false
	if creatures_cleared[creature_id]:
		return false # Prevent duplicate transformations
	creatures_cleared[creature_id] = true
	creature_cleared_changed.emit(creature_id, true)
	# Unlock the guarded rabbit associated with this creature
	for rid in RABBIT_CREATURE_MAP.keys():
		if RABBIT_CREATURE_MAP[rid] == creature_id:
			if rabbit_states[rid] == RabbitState.GUARDED:
				set_rabbit_state(rid, RabbitState.AVAILABLE)
	SaveManager.save_game()
	return true

func is_creature_cleared(creature_id: String) -> bool:
	return bool(creatures_cleared.get(creature_id, false))

func get_home_count() -> int:
	return arrived_order.size()

func get_following_rabbits() -> Array[String]:
	var out: Array[String] = []
	for rid in RABBIT_IDS:
		if rabbit_states[rid] == RabbitState.FOLLOWING:
			out.append(rid)
	return out

func register_reaction(reaction_name: String) -> void:
	reactions_triggered[reaction_name] = int(reactions_triggered.get(reaction_name, 0)) + 1

func is_picnic_friend_fed(friend_id: String) -> bool:
	var fed: Dictionary = picnic_state.get("fed_friends", {})
	return bool(fed.get(friend_id, false))

func get_picnic_delivery_count(friend_id: String) -> int:
	var counts: Dictionary = picnic_state.get("delivered_counts", {})
	return int(counts.get(friend_id, 0))

func record_picnic_delivery(friend_id: String, target_count: int = 1) -> int:
	var counts: Dictionary = picnic_state.get("delivered_counts", {})
	var fed: Dictionary = picnic_state.get("fed_friends", {})
	var current: int = int(counts.get(friend_id, 0))
	if current >= target_count:
		return 0 # Already full — never count extra or duplicate offers!
	current += 1
	counts[friend_id] = current
	picnic_state["delivered_counts"] = counts
	if current >= target_count:
		fed[friend_id] = true
		picnic_state["fed_friends"] = fed
	picnic_state_changed.emit()
	SaveManager.save_game()
	return current

# Save slot indices only. Legacy, duplicate or out-of-range layouts use the
# original board. JSON decodes numbers as floats.
func slots(raw: Variant, count: int) -> Array:
	if not raw is Array or raw.size() != count:
		return range(count)
	var result := []
	for value in raw:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or value != int(value) or value < 0 or value >= count or result.has(int(value)):
			return range(count)
		result.append(int(value))
	return result

func fresh_slots(previous: Variant, count: int) -> Array:
	# Sattolo shuffle moves every item to a different tested location.
	var order := slots(previous, count)
	for i in range(count - 1, 0, -1):
		var j := randi_range(0, i - 1)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	return order

func reset_picnic_progress(new_round: bool = false, welcome_now: bool = false) -> void:
	# Replay resets ONLY Animal Picnic, never Rabbit Rescue or other activities!
	picnic_state = {
		"fed_friends": {},
		"delivered_counts": {},
		"mode": str(picnic_state.get("mode", "blanket")),
		"welcomed": welcome_now,
		"slots": fresh_slots(picnic_state.get("slots"), 5) if new_round else range(5),
	}
	picnic_state_changed.emit()
	SaveManager.save_game()

func release_all_gameplay_inputs() -> void:
	for act in ["move_up", "move_down", "move_left", "move_right", "toggle_flight", "fire_lightning"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)

func return_to_home(tree: SceneTree) -> void:
	# Universal always-reachable Home cleanup: cancel speech, hum, held inputs, pause, timers.
	# If temporary rescue replay was active, end it and restore the durable rescue snapshot
	# BEFORE another activity can save, so original rescue progress is never lost or overwritten!
	if SaveManager.replay:
		SaveManager.replay = false
		SaveManager.restore_rescue_from_save()
	release_all_gameplay_inputs()
	AudioManager.set_flight_hum(false)
	AudioManager.clear_dialogue_queue()
	active_activity = "home"
	home_requested.emit()
	if tree:
		tree.paused = false
		tree.change_scene_to_file("res://scenes/StartScreen.tscn")

func apply_settings(new_settings: Dictionary) -> void:
	music_volume = clampf(float(new_settings.get("music_volume", music_volume)), 0.0, 1.0)
	voice_volume = clampf(float(new_settings.get("voice_volume", voice_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(new_settings.get("sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(new_settings.get("ambience_volume", ambience_volume)), 0.0, 1.0)
	reduced_motion = bool(new_settings.get("reduced_motion", reduced_motion))
	assist_strength = clampf(float(new_settings.get("assist_strength", assist_strength)), 0.5, 1.5)
	captions_enabled = bool(new_settings.get("captions_enabled", captions_enabled))
	AudioManager.apply_volumes()
	settings_changed.emit()
	SaveManager.save_game()

func export_state_dict() -> Dictionary:
	return {
		"version": 1,
		"rabbit_states": rabbit_states.duplicate(),
		"creatures_cleared": creatures_cleared.duplicate(),
		"arrived_order": arrived_order.duplicate(),
		"rescue_route": rescue_route.duplicate(),
		"reunion_completed": reunion_completed,
		"picnic_state": {
			"fed_friends": (picnic_state.get("fed_friends", {}) as Dictionary).duplicate(),
			"delivered_counts": (picnic_state.get("delivered_counts", {}) as Dictionary).duplicate(),
			"mode": str(picnic_state.get("mode", "blanket")),
			"welcomed": bool(picnic_state.get("welcomed", false)),
			"slots": slots(picnic_state.get("slots"), 5),
		},
		"settings": {
			"music_volume": music_volume,
			"voice_volume": voice_volume,
			"sfx_volume": sfx_volume,
			"ambience_volume": ambience_volume,
			"reduced_motion": reduced_motion,
			"assist_strength": assist_strength,
			"captions_enabled": captions_enabled,
		}
	}

func import_rescue_only_dict(data: Dictionary) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if data.has("creatures_cleared") and typeof(data["creatures_cleared"]) == TYPE_DICTIONARY:
		for cid in CREATURE_IDS:
			creatures_cleared[cid] = bool(data["creatures_cleared"].get(cid, false))
	else:
		for cid in CREATURE_IDS:
			creatures_cleared[cid] = false

	rescue_route = _load_route(data)
	arrived_order.clear()
	if data.has("arrived_order") and typeof(data["arrived_order"]) == TYPE_ARRAY:
		for item in data["arrived_order"]:
			var rid := str(item)
			if RABBIT_IDS.has(rid) and not arrived_order.has(rid):
				arrived_order.append(rid)

	if data.has("rabbit_states") and typeof(data["rabbit_states"]) == TYPE_DICTIONARY:
		for rid in RABBIT_IDS:
			var st := int(data["rabbit_states"].get(rid, RabbitState.GUARDED))
			if st < RabbitState.LOST or st > RabbitState.HOME:
				st = RabbitState.GUARDED
			if arrived_order.has(rid):
				st = RabbitState.HOME
			elif st == RabbitState.HOME and not arrived_order.has(rid):
				arrived_order.append(rid)
			elif st == RabbitState.GUARDED and creatures_cleared.get(RABBIT_CREATURE_MAP[rid], false):
				st = RabbitState.AVAILABLE
			rabbit_states[rid] = st
	else:
		for rid in RABBIT_IDS:
			rabbit_states[rid] = RabbitState.GUARDED

	reunion_completed = bool(data.get("reunion_completed", arrived_order.size() >= RABBIT_IDS.size()))
	if arrived_order.size() >= RABBIT_IDS.size():
		reunion_completed = true
	return true

func import_state_dict(data: Dictionary) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if data.has("settings") and typeof(data["settings"]) == TYPE_DICTIONARY:
		var s: Dictionary = data["settings"]
		music_volume = clampf(float(s.get("music_volume", 0.55)), 0.0, 1.0)
		voice_volume = clampf(float(s.get("voice_volume", 0.95)), 0.0, 1.0)
		sfx_volume = clampf(float(s.get("sfx_volume", 0.80)), 0.0, 1.0)
		ambience_volume = clampf(float(s.get("ambience_volume", 0.45)), 0.0, 1.0)
		reduced_motion = bool(s.get("reduced_motion", false))
		assist_strength = clampf(float(s.get("assist_strength", 1.0)), 0.5, 1.5)
		captions_enabled = bool(s.get("captions_enabled", false))

	if data.has("picnic_state") and typeof(data["picnic_state"]) == TYPE_DICTIONARY:
		var ps: Dictionary = data["picnic_state"]
		var fed_in: Dictionary = ps.get("fed_friends", {}) if typeof(ps.get("fed_friends")) == TYPE_DICTIONARY else {}
		var cnt_in: Dictionary = ps.get("delivered_counts", {}) if typeof(ps.get("delivered_counts")) == TYPE_DICTIONARY else {}
		var clean_fed: Dictionary = {}
		var clean_cnt: Dictionary = {}
		for k in fed_in.keys():
			clean_fed[str(k)] = bool(fed_in[k])
		for k in cnt_in.keys():
			clean_cnt[str(k)] = maxi(0, int(cnt_in[k]))
		picnic_state = {
			"fed_friends": clean_fed,
			"delivered_counts": clean_cnt,
			"mode": str(ps.get("mode", "blanket")),
			"welcomed": bool(ps.get("welcomed", false)),
			"slots": fresh_slots([], 5) if not ps.has("slots") and clean_fed.is_empty() else slots(ps.get("slots"), 5),
		}

	if data.has("creatures_cleared") and typeof(data["creatures_cleared"]) == TYPE_DICTIONARY:
		for cid in CREATURE_IDS:
			creatures_cleared[cid] = bool(data["creatures_cleared"].get(cid, false))

	rescue_route = _load_route(data)
	arrived_order.clear()
	if data.has("arrived_order") and typeof(data["arrived_order"]) == TYPE_ARRAY:
		for item in data["arrived_order"]:
			var rid := str(item)
			if RABBIT_IDS.has(rid) and not arrived_order.has(rid):
				arrived_order.append(rid)

	if data.has("rabbit_states") and typeof(data["rabbit_states"]) == TYPE_DICTIONARY:
		for rid in RABBIT_IDS:
			var st := int(data["rabbit_states"].get(rid, RabbitState.GUARDED))
			if st < RabbitState.LOST or st > RabbitState.HOME:
				st = RabbitState.GUARDED
			# Ensure consistency with arrived_order and cleared creatures
			if arrived_order.has(rid):
				st = RabbitState.HOME
			elif st == RabbitState.HOME and not arrived_order.has(rid):
				arrived_order.append(rid)
			elif st == RabbitState.GUARDED and creatures_cleared.get(RABBIT_CREATURE_MAP[rid], false):
				st = RabbitState.AVAILABLE
			rabbit_states[rid] = st

	reunion_completed = bool(data.get("reunion_completed", arrived_order.size() >= RABBIT_IDS.size()))
	if arrived_order.size() >= RABBIT_IDS.size():
		reunion_completed = true
	return true
