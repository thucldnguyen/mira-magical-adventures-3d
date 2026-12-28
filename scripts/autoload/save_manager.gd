extends Node

const SAVE_PATH := "user://mira3d_save.json"
const SAVE_TMP_PATH := "user://mira3d_save.json.tmp"

var save_enabled: bool = true

func save_game(path_override: String = "") -> bool:
	if not save_enabled and path_override.is_empty():
		return false
	var target_path := path_override if not path_override.is_empty() else SAVE_PATH
	var tmp_path := target_path + ".tmp"
	var payload := JSON.stringify(GameState.export_state_dict(), "\t")
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	f.close()
	var dir := DirAccess.open(target_path.get_base_dir())
	if dir == null:
		return false
	var err := dir.rename(tmp_path.get_file(), target_path.get_file())
	return err == OK

func load_game(path_override: String = "") -> bool:
	var target_path := path_override if not path_override.is_empty() else SAVE_PATH
	if not FileAccess.file_exists(target_path):
		return false
	var f := FileAccess.open(target_path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("SaveManager: invalid JSON save, recovering cleanly.")
		return false
	var data = json.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("SaveManager: corrupt save root, recovering cleanly.")
		return false
	return GameState.import_state_dict(data)

func delete_save(path_override: String = "") -> void:
	var target_path := path_override if not path_override.is_empty() else SAVE_PATH
	if FileAccess.file_exists(target_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(target_path))
