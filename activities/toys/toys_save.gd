extends RefCounted

# Isolated, versioned persistence for Missing Toys (user://mira_toys_v1.json).
# Preserves exact toy, draw, swap, and search progress independently per variant ("two", "three", "swap").
# Never touches user://mira3d_save.json. Respects SaveManager.save_enabled and SaveManager.replay.
# Supports injectable save_path for tests and manual QA isolation.

const DEFAULT_PATH := "user://mira_toys_v1.json"
const VALID_VARIANTS := ["two", "three", "swap"]
const VALID_ROUND_STATES := ["active", "found"]

var save_path: String = DEFAULT_PATH

func _init(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		save_path = custom_path

func default_variant_state(v: String) -> Dictionary:
	return {
		"initialized": false,
		"toy_index": 0,
		"target_basket_id": 0,
		"swap_pair": [0, 1],
		"swap_dir": 1,
		"round_state": "active",
		"open_baskets": [],
		"swapped": false,
		"in_search": false,
	}

func default_state() -> Dictionary:
	var vs := {}
	for v in VALID_VARIANTS:
		vs[v] = default_variant_state(v)
	return {
		"version": 1,
		"variant": "swap",
		"toy_index": 0,
		"target_basket_id": 0,
		"swap_pair": [0, 1],
		"swap_dir": 1,
		"round_state": "active",
		"rounds_played": 0,
		"welcomed": false,
		"variant_states": vs,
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

func _sanitize_variant_entry(v: String, raw_entry: Variant) -> Dictionary:
	var out := default_variant_state(v)
	if typeof(raw_entry) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = raw_entry
	var count := 3 if v != "two" else 2
	out["initialized"] = bool(d.get("initialized", false))
	out["toy_index"] = clampi(int(d.get("toy_index", 0)), 0, 1)
	out["target_basket_id"] = clampi(int(d.get("target_basket_id", 0)), 0, count - 1)
	var sp = d.get("swap_pair", [0, 1])
	if typeof(sp) == TYPE_ARRAY and sp.size() == 2:
		var a := clampi(int(sp[0]), 0, count - 1)
		var b := clampi(int(sp[1]), 0, count - 1)
		if a == b:
			b = (a + 1) % count
		out["swap_pair"] = [a, b]
	else:
		out["swap_pair"] = [0, 1]
	out["swap_dir"] = -1 if int(d.get("swap_dir", 1)) < 0 else 1
	var rs := str(d.get("round_state", "active"))
	out["round_state"] = rs if VALID_ROUND_STATES.has(rs) else "active"
	var clean_open: Array[int] = []
	var ob = d.get("open_baskets", [])
	if typeof(ob) == TYPE_ARRAY:
		for item in ob:
			var bid := clampi(int(item), 0, count - 1)
			if not clean_open.has(bid):
				clean_open.append(bid)
	out["open_baskets"] = clean_open
	out["swapped"] = bool(d.get("swapped", false)) and (v == "swap")
	out["in_search"] = bool(d.get("in_search", false)) and (out["round_state"] == "active")
	return out

func _sanitize(raw: Dictionary) -> Dictionary:
	var out := default_state()
	var variant := str(raw.get("variant", "two"))
	if not VALID_VARIANTS.has(variant):
		variant = "two"
	out["variant"] = variant
	var count := 3 if variant != "two" else 2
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
	out["swap_dir"] = -1 if int(raw.get("swap_dir", 1)) < 0 else 1
	var rs := str(raw.get("round_state", "active"))
	out["round_state"] = rs if VALID_ROUND_STATES.has(rs) else "active"
	out["rounds_played"] = maxi(0, int(raw.get("rounds_played", 0)))
	out["welcomed"] = bool(raw.get("welcomed", false))

	var vs_clean := {}
	var raw_vs = raw.get("variant_states", null)
	if typeof(raw_vs) == TYPE_DICTIONARY:
		for v in VALID_VARIANTS:
			vs_clean[v] = _sanitize_variant_entry(v, (raw_vs as Dictionary).get(v, null))
	else:
		# Keep the previous draw behind its picture. Introduce the new challenge
		# once on upgrade, then respect the last explicitly selected picture.
		out["variant"] = "swap"
		for v in VALID_VARIANTS:
			vs_clean[v] = default_variant_state(v)
		vs_clean[variant] = _sanitize_variant_entry(variant, {
			"initialized": true,
			"toy_index": out["toy_index"],
			"target_basket_id": out["target_basket_id"],
			"swap_pair": out["swap_pair"],
			"swap_dir": out["swap_dir"],
			"round_state": out["round_state"],
			"open_baskets": [],
			"swapped": false,
			"in_search": false,
		})
	out["variant_states"] = vs_clean
	return out
