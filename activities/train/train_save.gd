extends RefCounted

# Atomic, validated, versioned save storage for Rainbow Train.
# Uses user://mira_train_v1.json (never touches mira3d_save.json).
# Preserves separate boarded progress, target reversal, trip_index, and safe
# escort_id per mode (color / shape / size), even across reloads.
# Respects SaveManager.save_enabled and SaveManager.replay, and supports
# injecting a unique temporary path in automated tests.

const DEFAULT_SAVE_PATH := "user://mira_train_v1.json"
const SAVE_VERSION := 1

const VALID_RULES := ["color", "shape", "size"]
const RULE_PASSENGER_IDS := {
	"color": ["blue_waves", "gold_dots"],
	"shape": ["circle", "triangle"],
	"size": ["small", "large"],
}

var save_path: String = DEFAULT_SAVE_PATH

func _init(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		save_path = custom_path

func default_mode_entry() -> Dictionary:
	return {
		"reversed_targets": false,
		"trip_index": 0,
		"boarded_ids": [],
		"escort_id": "",
	}

func default_state() -> Dictionary:
	var modes := {}
	for r in VALID_RULES:
		modes[r] = default_mode_entry()
	return {
		"version": SAVE_VERSION,
		"rule": "color",
		"reversed_targets": false,
		"trip_index": 0,
		"boarded_ids": [],
		"welcomed": false,
		"modes": modes,
	}

func load_state() -> Dictionary:
	if not SaveManager.save_enabled and save_path == DEFAULT_SAVE_PATH:
		return default_state()
	if SaveManager.replay and save_path == DEFAULT_SAVE_PATH:
		return default_state()
	for candidate in [save_path, save_path + ".bak"]:
		var data := _read_and_validate(candidate)
		if not data.is_empty():
			return data
	return default_state()

func save_state(state: Dictionary) -> bool:
	if not SaveManager.save_enabled and save_path == DEFAULT_SAVE_PATH:
		return false
	if SaveManager.replay and save_path == DEFAULT_SAVE_PATH:
		return true
	var clean := _sanitize_state(state)
	var payload := JSON.stringify(clean, "\t")
	var tmp_path := save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	if f.get_error() != OK or f.get_length() != payload.to_utf8_buffer().size():
		f.close()
		return false
	f.close()

	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return false
	if FileAccess.file_exists(save_path) and not _read_and_validate(save_path).is_empty():
		var backup := save_path + ".bak"
		var bak_tmp := backup + ".tmp"
		if DirAccess.copy_absolute(save_path, bak_tmp) == OK:
			DirAccess.rename_absolute(bak_tmp, backup)
	return dir.rename(tmp_path.get_file(), save_path.get_file()) == OK

func delete_files() -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		var p := save_path + str(suffix)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _read_and_validate(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var raw = json.get_data()
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	if int(raw.get("version", -1)) != SAVE_VERSION:
		return {}
	var rule := str(raw.get("rule", ""))
	if not VALID_RULES.has(rule):
		return {}
	return _sanitize_state(raw)

func _sanitize_mode_entry(rule: String, raw_entry: Dictionary) -> Dictionary:
	var allowed: Array = RULE_PASSENGER_IDS[rule]
	var boarded_out: Array[String] = []
	var boarded_in = raw_entry.get("boarded_ids", [])
	if typeof(boarded_in) == TYPE_ARRAY:
		for item in boarded_in:
			var sid := str(item)
			if allowed.has(sid) and not boarded_out.has(sid):
				boarded_out.append(sid)
	var escort_id := str(raw_entry.get("escort_id", ""))
	if not allowed.has(escort_id) or boarded_out.has(escort_id):
		escort_id = ""
	return {
		"passengers_swapped": bool(raw_entry.get("passengers_swapped", false)),
		"reversed_targets": bool(raw_entry.get("reversed_targets", false)),
		"trip_index": maxi(0, int(raw_entry.get("trip_index", 0))),
		"boarded_ids": boarded_out,
		"escort_id": escort_id,
	}

func _sanitize_state(raw: Dictionary) -> Dictionary:
	var rule := str(raw.get("rule", "color"))
	if not VALID_RULES.has(rule):
		rule = "color"
	var modes_out := {}
	var raw_modes = raw.get("modes", {})
	var has_modes := typeof(raw_modes) == TYPE_DICTIONARY and not (raw_modes as Dictionary).is_empty()
	for r in VALID_RULES:
		if has_modes and (raw_modes as Dictionary).has(r) and typeof(raw_modes[r]) == TYPE_DICTIONARY:
			modes_out[r] = _sanitize_mode_entry(r, raw_modes[r])
		elif r == rule and not has_modes:
			# Migrate legacy v1 flat fields cleanly into the active mode entry
			modes_out[r] = _sanitize_mode_entry(r, raw)
		else:
			modes_out[r] = default_mode_entry()
	var active: Dictionary = modes_out[rule]
	return {
		"version": SAVE_VERSION,
		"rule": rule,
		"reversed_targets": bool(active["reversed_targets"]),
		"trip_index": int(active["trip_index"]),
		"boarded_ids": (active["boarded_ids"] as Array).duplicate(),
		"welcomed": bool(raw.get("welcomed", false)),
		"modes": modes_out,
	}
