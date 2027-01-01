extends RefCounted

# Pure logic & durable versioned persistence for Mira's Treehouse (Activity 6).
# - Stores ONLY completed part IDs and installed decorations.
# - Never stores held item, world transforms, or timer state.
# - Atomic temp-write + backup + recovery; respects SaveManager.save_enabled and replay.
# - Supports injectable test save path so family saves are never touched.

const SAVE_VERSION := 1
const DEFAULT_SAVE_PATH := "user://mira_treehouse_v1.json"

const PART_IDS: Array[String] = ["platform", "ladder", "window", "roof"]
const DECORATION_IDS: Array[String] = ["planter", "bunting", "lantern"]

var save_path: String = DEFAULT_SAVE_PATH
var supply_slots := range(4)
var placed_parts: Array[String] = []
var decorations: Array[String] = []
# Keep the most recent ornament readable by the original valley snapshot.
var decoration: String:
	get:
		return "" if decorations.is_empty() else decorations.back()

func is_finished() -> bool:
	return is_complete() and decorations.size() == DECORATION_IDS.size()
var last_load_recovered_from_backup: bool = false

func _init(p_save_path: String = DEFAULT_SAVE_PATH) -> void:
	save_path = p_save_path if not p_save_path.is_empty() else DEFAULT_SAVE_PATH

func is_part_placed(part_id: String) -> bool:
	return placed_parts.has(part_id)

func get_missing_parts() -> Array[String]:
	var missing: Array[String] = []
	for pid in PART_IDS:
		if not placed_parts.has(pid):
			missing.append(pid)
	return missing

func is_complete() -> bool:
	return placed_parts.size() == PART_IDS.size()

func try_place_part(carried_part_id: String, socket_id: String, persist: bool = true) -> bool:
	if not PART_IDS.has(carried_part_id) or not PART_IDS.has(socket_id):
		return false
	if carried_part_id != socket_id:
		return false
	if placed_parts.has(socket_id):
		return false
	placed_parts.append(socket_id)
	if persist:
		save()
	return true

func set_decoration(decor_id: String, persist: bool = true) -> bool:
	if not DECORATION_IDS.has(decor_id):
		return false
	if decorations.has(decor_id):
		return false
	decorations.append(decor_id)
	if persist:
		save()
	return true

func reset_in_memory() -> void:
	supply_slots = range(4)
	placed_parts.clear()
	decorations.clear()
	last_load_recovered_from_backup = false

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"supply_slots": supply_slots.duplicate(),
		"placed_parts": placed_parts.duplicate(),
		"decoration": decoration,
		"decorations": decorations.duplicate(),
	}

func from_dict(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var dict: Dictionary = data
	var ver = dict.get("version", null)
	if typeof(ver) not in [TYPE_INT, TYPE_FLOAT] or int(ver) != SAVE_VERSION:
		return false
	if not dict.has("placed_parts") or typeof(dict["placed_parts"]) != TYPE_ARRAY:
		return false

	var clean_parts: Array[String] = []
	for item in dict["placed_parts"]:
		var pid := str(item)
		if PART_IDS.has(pid) and not clean_parts.has(pid):
			clean_parts.append(pid)

	var raw_decor := str(dict.get("decoration", ""))
	var clean_decor := raw_decor if DECORATION_IDS.has(raw_decor) else ""

	supply_slots = GameState.slots(dict.get("supply_slots"), 4)
	placed_parts = clean_parts
	decorations.clear()
	var saved = dict.get("decorations", [])
	if saved is Array:
		for id in saved:
			if id is String and DECORATION_IDS.has(id) and not decorations.has(id):
				decorations.append(id)
	if decorations.is_empty() and not clean_decor.is_empty():
		decorations.append(clean_decor)
	return true

func _can_access_disk() -> bool:
	if save_path != DEFAULT_SAVE_PATH:
		return true
	if Engine.is_editor_hint():
		return false
	var sm := _get_save_manager()
	if sm != null:
		if not bool(sm.get("save_enabled")):
			return false
		if bool(sm.get("replay")):
			return false
	return true

func _get_save_manager() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveManager"):
		return tree.root.get_node("SaveManager")
	return null

func save() -> bool:
	if not _can_access_disk():
		return false
	return _write_atomic(save_path, to_dict())

func load_state() -> bool:
	last_load_recovered_from_backup = false
	if not _can_access_disk():
		reset_in_memory()
		return false
	var primary = _read_json(save_path)
	if primary != null and from_dict(primary):
		return true
	var backup = _read_json(save_path + ".bak")
	if backup != null and from_dict(backup):
		last_load_recovered_from_backup = true
		return true
	reset_in_memory()
	return false

static func get_valley_snapshot(p_save_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	# Optional local read-only snapshot for future Rainbow Valley display (never modifies disk).
	var helper := new(p_save_path)
	var primary = helper._read_json(p_save_path)
	if primary == null or not helper.from_dict(primary):
		var backup = helper._read_json(p_save_path + ".bak")
		if backup == null or not helper.from_dict(backup):
			helper.reset_in_memory()
	return {
		"version": SAVE_VERSION,
		"placed_parts": helper.placed_parts.duplicate(),
		"decoration": helper.decoration,
		"completed": helper.is_complete(),
		"count": helper.placed_parts.size(),
	}

func _write_atomic(target_path: String, payload_dict: Dictionary) -> bool:
	var tmp_path := target_path + ".tmp"
	var payload := JSON.stringify(payload_dict, "\t")
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	if f.get_error() != OK or f.get_length() != payload.to_utf8_buffer().size():
		f.close()
		return false
	f.close()

	var base_dir := target_path.get_base_dir()
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return false

	# Preserve last-good primary into .bak before replacing
	if FileAccess.file_exists(target_path) and _read_json(target_path) != null:
		var bak_path := target_path + ".bak"
		var bak_tmp := bak_path + ".tmp"
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(target_path), ProjectSettings.globalize_path(bak_tmp)) != OK:
			return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(bak_tmp), ProjectSettings.globalize_path(bak_path)) != OK:
			return false

	return dir.rename(tmp_path.get_file(), target_path.get_file()) == OK

func _read_json(path: String) -> Variant:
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
	return data

static func delete_save_files(target_path: String) -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		var full := target_path + str(suffix)
		if FileAccess.file_exists(full):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(full))
