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

var arrived_order: Array[String] = []
var reunion_completed: bool = false
var has_started_move: bool = false

# Independent activity progress (preserved across Home switches; separate from Rescue)
var active_activity: String = "home"
var has_booted_once: bool = false
var home_welcomed: bool = false
var picnic_state: Dictionary = {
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

func _ready() -> void:
	reset_progress_in_memory()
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

func reset_progress_in_memory() -> void:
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

func reset_picnic_progress() -> void:
	# Replay resets ONLY Animal Picnic, never Rabbit Rescue or other activities!
	picnic_state = {
		"fed_friends": {},
		"delivered_counts": {},
		"mode": str(picnic_state.get("mode", "blanket")),
		"welcomed": bool(picnic_state.get("welcomed", false)),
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
		"reunion_completed": reunion_completed,
		"picnic_state": {
			"fed_friends": (picnic_state.get("fed_friends", {}) as Dictionary).duplicate(),
			"delivered_counts": (picnic_state.get("delivered_counts", {}) as Dictionary).duplicate(),
			"mode": str(picnic_state.get("mode", "blanket")),
			"welcomed": bool(picnic_state.get("welcomed", false)),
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
		}

	if data.has("creatures_cleared") and typeof(data["creatures_cleared"]) == TYPE_DICTIONARY:
		for cid in CREATURE_IDS:
			creatures_cleared[cid] = bool(data["creatures_cleared"].get(cid, false))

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
