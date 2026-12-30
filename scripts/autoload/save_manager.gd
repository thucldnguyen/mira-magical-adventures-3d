extends Node

const SAVE_PATH := "user://mira3d_save.json"
signal save_failed
var replay := false
var active_save_path: String = SAVE_PATH

var save_enabled: bool = true

func _effective_path(path_override: String) -> String:
	if not path_override.is_empty():
		return path_override
	return active_save_path if not active_save_path.is_empty() else SAVE_PATH

func save_game(path_override: String = "") -> bool:
	if not save_enabled and path_override.is_empty():
		return false
	if path_override.is_empty() and replay:
		return true
	var target_path := _effective_path(path_override)
	if not _write(target_path):
		save_failed.emit()
		return false
	return true

func _write(target_path: String) -> bool:
	var tmp_path := target_path + ".tmp"
	var payload := JSON.stringify(GameState.export_state_dict(), "\t")
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	if f.get_error() != OK or f.get_length() != payload.to_utf8_buffer().size():
		f.close()
		return false
	f.close()
	var dir := DirAccess.open(target_path.get_base_dir())
	if dir == null:
		return false
	if FileAccess.file_exists(target_path) and _read(target_path) != null:
		var backup := target_path + ".bak"
		if DirAccess.copy_absolute(target_path, backup + ".tmp") != OK:
			return false
		if DirAccess.rename_absolute(backup + ".tmp", backup) != OK:
			return false
	var err := dir.rename(tmp_path.get_file(), target_path.get_file())
	return err == OK

func load_game(path_override: String = "") -> bool:
	var target_path := _effective_path(path_override)
	if path_override.is_empty() and (not save_enabled or replay):
		return false
	for candidate in [target_path, target_path + ".bak"]:
		var data = _read(candidate)
		if data != null and GameState.import_state_dict(data):
			return true
	return false

func restore_rescue_from_save(path_override: String = "") -> bool:
	# Restores durable rescue progress when ending a temporary rescue replay,
	# without overwriting any newer in-memory non-rescue activity state.
	var target_path := _effective_path(path_override)
	if path_override.is_empty() and not save_enabled:
		return false
	for candidate in [target_path, target_path + ".bak"]:
		var data = _read(candidate)
		if data != null and GameState.import_rescue_only_dict(data):
			return true
	# No durable rescue save on disk -> keep clean default rescue progress
	GameState.reset_progress_in_memory()
	return false

func _read(target_path: String) -> Variant:
	if not FileAccess.file_exists(target_path):
		return null
	var f := FileAccess.open(target_path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("SaveManager: invalid JSON save, recovering cleanly.")
		return null
	var data = json.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("SaveManager: corrupt save root, recovering cleanly.")
		return null
	if data.get("version") != 1 or not data.get("rabbit_states") is Dictionary:
		return null
	for rid in GameState.RABBIT_IDS:
		var state = data.rabbit_states.get(rid)
		if typeof(state) not in [TYPE_INT, TYPE_FLOAT] or state < 1 or state > 5 or state != int(state):
			return null
	return data

func delete_save(path_override: String = "") -> void:
	var target_path := _effective_path(path_override)
	for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
		var file := target_path + str(suffix)
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) != OK:
			save_failed.emit()
			return
