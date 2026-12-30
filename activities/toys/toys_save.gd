extends RefCounted

# Isolated, versioned persistence for Missing Toys (user://mira_toys_v1.json).
# Never touches user://mira3d_save.json. Respects SaveManager.save_enabled and SaveManager.replay.
# Supports injectable save_path for tests and manual QA isolation.

const DEFAULT_PATH := "user://mira_toys_v1.json"
const VALID_VARIANTS := ["two", "three", "swap"]
const VALID_ROUND_STATES := ["active", "found"]

var save_path: String = DEFAULT_PATH

func _init(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		save_path = custom_path

func default_state() -> Dictionary:
	return {
		"version": 1,
		"variant": "two",
		"toy_index": 0,
		"target_basket_id": 0,
		"swap_pair": [0, 1],
		"swap_dir": 1,
		"round_state": "active",
		"rounds_played": 0,
		"welcomed": false,
	}

func save_state(state: Dictionary) -> bool:
	if not SaveManager.save_enabled or SaveManager.replay:
		return false
	var clean := _sanitize(state)
	var target := save_path
	var tmp := target + ".tmp"
	var payload := JSON.stringify(clean, "\t")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	if f.get_error() != OK or f.get_length() != payload.to_utf8_buffer().size():
		f.close()
		return false
	f.close()
	var dir := DirAccess.open(target.get_base_dir())
	if dir == null:
		return false
	if FileAccess.file_exists(target) and _read_valid(target) != null:
		var bak := target + ".bak"
		if DirAccess.copy_absolute(target, bak + ".tmp") == OK:
			DirAccess.rename_absolute(bak + ".tmp", bak)
	return dir.rename(tmp.get_file(), target.get_file()) == OK

func load_state() -> Dictionary:
	if not SaveManager.save_enabled or SaveManager.replay:
		return default_state()
	for candidate in [save_path, save_path + ".bak"]:
		var data = _read_valid(candidate)
		if data != null:
			return _sanitize(data)
	return default_state()

func delete_save() -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		var p := save_path + str(suffix)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _read_valid(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	var data = json.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		return null
	if int(data.get("version", 0)) != 1:
		return null
	var variant := str(data.get("variant", ""))
	if not VALID_VARIANTS.has(variant):
		return null
	return data

func _sanitize(raw: Dictionary) -> Dictionary:
	var out := default_state()
	var variant := str(raw.get("variant", "two"))
	if not VALID_VARIANTS.has(variant):
		variant = "two"
	out["variant"] = variant
	var count := 3 if variant == "three" else 2
	out["toy_index"] = clampi(int(raw.get("toy_index", 0)), 0, 1)
	out["target_basket_id"] = clampi(int(raw.get("target_basket_id", 0)), 0, count - 1)
	var sp = raw.get("swap_pair", [0, 1])
	if typeof(sp) == TYPE_ARRAY and sp.size() == 2:
		var a := clampi(int(sp[0]), 0, count - 1)
		var b := clampi(int(sp[1]), 0, count - 1)
		if a == b:
			b = (a + 1) % count
		out["swap_pair"] = [a, b]
	else:
		out["swap_pair"] = [0, 1]
	var sdir := int(raw.get("swap_dir", 1))
	out["swap_dir"] = -1 if sdir < 0 else 1
	var rs := str(raw.get("round_state", "active"))
	out["round_state"] = rs if VALID_ROUND_STATES.has(rs) else "active"
	out["rounds_played"] = maxi(0, int(raw.get("rounds_played", 0)))
	out["welcomed"] = bool(raw.get("welcomed", false))
	return out
