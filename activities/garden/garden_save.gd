extends RefCounted

# Independent, versioned durable save for Mira's Little Garden.
# Uses atomic .tmp write + rename + .bak last-good recovery.
# Respects SaveManager.save_enabled and SaveManager.replay. Never touches mira3d_save.json.

const DEFAULT_SAVE_PATH := "user://mira_garden_v1.json"
const BED_IDS := ["bed_left", "bed_center", "bed_right"]
const VALID_STATES := ["empty", "dry", "ripe"]
const VALID_CROPS := ["", "carrot", "corn"]
const MAX_BASKET_VISIBLE := 999 # Unlimited harvest storage!

var save_path_override: String = ""

func get_effective_path() -> String:
	return save_path_override if not save_path_override.is_empty() else DEFAULT_SAVE_PATH

static func make_default_state() -> Dictionary:
	var beds := {}
	for bid in BED_IDS:
		beds[bid] = {"state": "empty", "crop": "", "water_count": 0}
	return {
		"version": 1,
		"beds": beds,
		"basket_crops": [],
	}

func save_state(state: Dictionary) -> bool:
	if save_path_override.is_empty():
		if not SaveManager.save_enabled or SaveManager.replay:
			return false
	var clean := sanitize_state(state)
	var target_path := get_effective_path()
	return _write_atomic(target_path, clean)

func load_state() -> Dictionary:
	if save_path_override.is_empty():
		if not SaveManager.save_enabled or SaveManager.replay:
			return make_default_state()
	var target_path := get_effective_path()
	for candidate in [target_path, target_path + ".bak"]:
		var data := _read_valid(candidate)
		if not data.is_empty():
			return sanitize_state(data)
	return make_default_state()

func delete_save() -> void:
	var target_path := get_effective_path()
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		var f := target_path + str(suffix)
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))

static func sanitize_state(raw: Dictionary) -> Dictionary:
	var out := make_default_state()
	out["stations"] = GameState.slots(raw.get("stations"), 3)
	var raw_beds = raw.get("beds", {})
	if typeof(raw_beds) == TYPE_DICTIONARY:
		for bid in BED_IDS:
			var entry = raw_beds.get(bid, {})
			if typeof(entry) == TYPE_DICTIONARY:
				var st := str(entry.get("state", "empty"))
				var cr := str(entry.get("crop", ""))
				var wc := int(entry.get("water_count", 3 if st == "ripe" else 0))
				if not VALID_STATES.has(st):
					st = "empty"
				if not VALID_CROPS.has(cr):
					cr = ""
				if st == "empty" or cr.is_empty():
					st = "empty"
					cr = ""
					wc = 0
				elif st == "ripe":
					wc = 3
				else:
					wc = clampi(wc, 0, 2)
				out["beds"][bid] = {"state": st, "crop": cr, "water_count": wc}
	var raw_basket = raw.get("basket_crops", [])
	if typeof(raw_basket) == TYPE_ARRAY:
		var clean_basket: Array[String] = []
		for item in raw_basket:
			var c := str(item)
			if c == "carrot" or c == "corn":
				clean_basket.append(c)
		if clean_basket.size() > MAX_BASKET_VISIBLE:
			clean_basket = clean_basket.slice(clean_basket.size() - MAX_BASKET_VISIBLE)
		out["basket_crops"] = clean_basket
	return out

func _write_atomic(target_path: String, data: Dictionary) -> bool:
	var tmp_path := target_path + ".tmp"
	var payload := JSON.stringify(data, "\t")
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	if f.get_error() != OK or f.get_length() != payload.to_utf8_buffer().size():
		f.close()
		return false
	f.close()

	var abs_target := ProjectSettings.globalize_path(target_path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_bak := abs_target + ".bak"
	if FileAccess.file_exists(target_path) and not _read_valid(target_path).is_empty():
		if DirAccess.copy_absolute(abs_target, abs_bak + ".tmp") == OK:
			DirAccess.rename_absolute(abs_bak + ".tmp", abs_bak)
	return DirAccess.rename_absolute(abs_tmp, abs_target) == OK

func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(txt) != OK:
		return {}
	var data = json.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	if int(data.get("version", 0)) != 1 or typeof(data.get("beds")) != TYPE_DICTIONARY:
		return {}
	return data
