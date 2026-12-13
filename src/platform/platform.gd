extends Node
## Platform layer: saves, achievements, player identity (and later lobbies/invites).
## Dev builds use LocalPlatformBackend; the Steam build will select a Steam backend here.

signal achievement_unlocked(id: String)

## Achievement ids -> translation keys. 15-25 planned; chapter 1 defines these.
const ACHIEVEMENTS := {
	"first_tree": "ACH_FIRST_TREE",
	"iron_axe": "ACH_IRON_AXE",
	"first_robot": "ACH_FIRST_ROBOT",
	"green_thumb": "ACH_GREEN_THUMB",
	"chapter1": "ACH_CHAPTER1",
	"chapter2": "ACH_CHAPTER2",
	"chapter3": "ACH_CHAPTER3",
	"chapter4": "ACH_CHAPTER4",
	"clean_air": "ACH_CLEAN_AIR",
	"passed_out": "ACH_PASSED_OUT",
	"tree_farm": "ACH_TREE_FARM",
}

var backend: PlatformBackend


func _ready() -> void:
	# Future: if Engine.has_singleton("Steam"): backend = SteamPlatformBackend.new()
	backend = LocalPlatformBackend.new()


func save_game(slot: String, data: Dictionary) -> bool:
	return backend.save_game(slot, data)


func load_game(slot: String) -> Dictionary:
	return backend.load_game(slot)


func has_save(slot: String) -> bool:
	return backend.has_save(slot)


func delete_save(slot: String) -> void:
	backend.delete_save(slot)


func unlock(id: String) -> void:
	if not ACHIEVEMENTS.has(id):
		push_warning("unknown achievement " + id)
		return
	if backend.unlock_achievement(id):
		achievement_unlocked.emit(id)


func player_name() -> String:
	return backend.player_name()
