extends Node
## Player settings, stored in user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

var language := "tr"
var mouse_sensitivity := 0.25
var fov := 75.0
var master_volume := 0.8
var music_volume := 0.6
var fullscreen := false
var short_numbers := true
## Graphics quality: 0 = low, 1 = medium, 2 = high.
var graphics := 2


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		language = cfg.get_value("game", "language", language)
		mouse_sensitivity = cfg.get_value("game", "mouse_sensitivity", mouse_sensitivity)
		fov = cfg.get_value("game", "fov", fov)
		master_volume = cfg.get_value("audio", "master", master_volume)
		music_volume = cfg.get_value("audio", "music", music_volume)
		fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
		short_numbers = cfg.get_value("game", "short_numbers", short_numbers)
		graphics = cfg.get_value("video", "graphics", graphics)
	apply()


func apply() -> void:
	Loc.set_language(language)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	changed.emit()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "language", language)
	cfg.set_value("game", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("game", "fov", fov)
	cfg.set_value("game", "short_numbers", short_numbers)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "graphics", graphics)
	cfg.save(PATH)
