class_name LocalPlatformBackend
extends PlatformBackend
## Development backend: JSON saves and achievements in the user data folder.
## The Steam build will swap this for a GodotSteam backend (cloud saves, Steam achievements).

const SAVE_DIR := "user://saves"
const ACH_PATH := "user://achievements.json"

var _achievements: Dictionary = {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(ACH_PATH, FileAccess.READ)
	if f:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_achievements = parsed


func backend_name() -> String:
	return "local"


func _path(slot: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, slot]


func save_game(slot: String, data: Dictionary) -> bool:
	var tmp := _path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(tmp, _path(slot))
	return true


func load_game(slot: String) -> Dictionary:
	var f := FileAccess.open(_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func has_save(slot: String) -> bool:
	return FileAccess.file_exists(_path(slot))


func delete_save(slot: String) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(_path(slot))


func unlock_achievement(id: String) -> bool:
	if _achievements.has(id):
		return false
	_achievements[id] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(ACH_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_achievements, "\t"))
	return true


func is_achievement_unlocked(id: String) -> bool:
	return _achievements.has(id)


func player_name() -> String:
	var n := OS.get_environment("USERNAME")
	return n if n != "" else "Oduncu"
