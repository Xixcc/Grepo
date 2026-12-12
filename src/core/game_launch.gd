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
		elif arg == "--house":
			open_house = true
		elif arg.begins_with("--wood="):
			wood_override = float(arg.get_slice("=", 1))
