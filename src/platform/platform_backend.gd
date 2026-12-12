class_name PlatformBackend
extends RefCounted
## Interface every platform (local dev build, Steam, ...) implements.
## Game code only talks to the Platform autoload, never to a backend directly.


func backend_name() -> String:
	return "base"


func save_game(_slot: String, _data: Dictionary) -> bool:
	return false


func load_game(_slot: String) -> Dictionary:
	return {}


func has_save(_slot: String) -> bool:
	return false


func delete_save(_slot: String) -> void:
	pass


func unlock_achievement(_id: String) -> bool:
	## Returns true when the achievement was newly unlocked.
	return false


func is_achievement_unlocked(_id: String) -> bool:
	return false


func player_name() -> String:
	return "Player"
