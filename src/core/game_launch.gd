class_name GameLaunch
## Options passed from the menu (or the command line) to the game scene.

static var continue_save := false
## Dev/test: --autoshot=<path.png> starts a game, saves a screenshot and quits.
static var autoshot := ""
## Dev/test: --oxygen=<n> starts the run with this oxygen.
static var oxygen_override := -1.0
## Dev/test: --shop opens the counter right away (for screenshots).
static var open_shop := false
## Dev/test: --wood=<n> starting wood.
static var wood_override := -1.0
static var money_override := -1.0
static var open_house := false
## Dev/test: --pos=x,y,z and --yaw=deg place the camera for the screenshot.
static var shot_pos := Vector3.INF
static var shot_yaw := 0.0
## Dev/test: --chapter=N starts a new game directly in chapter N.
static var start_chapter := 0
## Dev/test: --bench prints fps / draw calls before the screenshot.
static var bench := false
## Dev/test: --setup=farm buys the factory and robots; --ui=farm|zone opens that window.
static var dev_setup := ""
static var dev_ui := ""


## Every chapter lives on the same open map.
const WORLD_SCENE := "res://scenes/game.tscn"


static func scene_for(_chapter: int) -> String:
	return WORLD_SCENE


static func parse_cmdline() -> void:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--autoshot="):
			autoshot = arg.get_slice("=", 1)
		elif arg.begins_with("--oxygen="):
			oxygen_override = float(arg.get_slice("=", 1))
		elif arg == "--shop":
			open_shop = true
		elif arg.begins_with("--money="):
			money_override = float(arg.get_slice("=", 1))
		elif arg.begins_with("--setup="):
			dev_setup = arg.get_slice("=", 1)
		elif arg.begins_with("--ui="):
			dev_ui = arg.get_slice("=", 1)
		elif arg == "--bench":
			bench = true
		elif arg == "--house":
			open_house = true
		elif arg.begins_with("--pos="):
			var v := arg.get_slice("=", 1).split(",")
			shot_pos = Vector3(float(v[0]), float(v[1]), float(v[2]))
		elif arg.begins_with("--yaw="):
			shot_yaw = deg_to_rad(float(arg.get_slice("=", 1)))
		elif arg.begins_with("--chapter="):
			start_chapter = int(arg.get_slice("=", 1))
		elif arg.begins_with("--wood="):
			wood_override = float(arg.get_slice("=", 1))
