extends Node
## Headless logic tests.  Run:
##   godot --headless --path . res://tests/test_runner.tscn
## Exits with code 1 when anything fails.

var failures := 0
var root: Window


func _ready() -> void:
	root = get_tree().root
	await get_tree().process_frame
	_compile_all("res://src")
	_test_prices()
	_test_oxygen_and_chopping()
	_test_health_tiers()
	_test_save_roundtrip()
	_test_number_format()
	_test_quests()
	_test_chapter2()
	await _test_scene_boots()
	print("\n%s: %d failure(s)" % ["FAILED" if failures else "ALL TESTS PASSED", failures])
	get_tree().quit(1 if failures else 0)


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FAIL ", msg)


func _compile_all(dir: String) -> void:
	var d := DirAccess.open(dir)
	for f in d.get_files():
		if f.ends_with(".gd"):
			var s: Script = load(dir + "/" + f)
			check(s != null and s.can_instantiate() or s is Script, "compiles " + dir + "/" + f)
	for sub in d.get_directories():
		_compile_all(dir + "/" + sub)


func _fresh(n_trees := 40) -> void:
	Game.new_run("test")
	for i in n_trees:
		Game.register_tree(i, ["small", "medium", "big"][i % 3], Vector3(i * 3.0, 0, 0))
	for k in 6:
		Game.register_tree(1000 + k, "sapling", Vector3(k * 2.0, 0, 30), 0)
	Game.robot_home = Vector3(-5, 0, 0)
	Game.start()


func _test_prices() -> void:
	print("prices")
	check(Balance.price(100.0, 0, 1) == 100.0, "base price")
	check(Balance.price(100.0, 1, 1) == 115.0, "1.15 growth")
	check(Balance.price(100.0, 0, 4) == 190.0, "4 player price scaling")
	_fresh()
	var info: Dictionary = Game.item_info("robot", 1)
	check(info["price"] == 0.0, "first robot free in solo")
	var plant: Dictionary = Game.item_info("potted_plant", 1)
	check(plant["price"] == 20.0, "solo oxygen device discount (25 -> 20)")


func _test_oxygen_and_chopping() -> void:
	print("oxygen & chopping")
	_fresh()
	var start_rate: float = Game.oxygen_rate()
	check(start_rate > 0.0, "untouched garden makes oxygen (%.2f/s)" % start_rate)
	# chop tree 1 (medium, 7 hp) with the stone axe
	for i in 7:
		Game.request_hit(1, Vector3.ZERO)
	check(not Game.trees[1]["alive"], "medium tree falls after 7 stone-axe hits")
	check(Game.trees_cut == 1, "trees_cut counts")
	check(is_equal_approx(Game.wood, 7 * 2.0 + 10.0), "wood = hits*2 + fell bonus (%s)" % Game.wood)
	check(Game.money == 5.0, "first-tree quest pays 5 coins (%s)" % Game.money)
	check(Game.oxygen_rate() < start_rate, "felled tree lowers oxygen rate")
	# buy free robot, it should walk and chop
	Game.request_buy("robot")
	check(Game.owned["robot"] == 1 and Game.robots.size() == 1, "robot bought")
	var wood_before: float = Game.wood
	for i in 600:
		Game.simulate(0.1)
	check(Game.wood > wood_before, "robot produces wood (%.0f -> %.0f)" % [wood_before, Game.wood])
	# plants raise the rate
	Game.money = 5000.0
	var r0: float = Game.oxygen_rate()
	Game.request_buy("potted_plant")
	check(Game.oxygen_rate() > r0, "plant raises oxygen rate")
	Game.request_buy("iron_axe")
	check(Game.tool_tier[1] == 1, "iron axe bought")
	check(Game.item_info("iron_axe", 1)["reason"] == "SHOP_OWNED", "iron axe can't be bought twice")
	# economy: sell, process, sell for more
	Game.wood = 100.0
	var m0: float = Game.money
	Game.request_sell("wood")
	check(Game.wood == 0.0 and Game.money >= m0 + 100.0, "100 wood sells for 100 coins (+quest reward)")
	Game.request_buy("bench")
	check(Game.machines.size() == 1, "bench bought -> machine exists")
	Game.wood = 30.0
	Game.request_deposit(0)
	check(Game.wood == 0.0 and Game.machines[0]["queue"] == 30.0, "wood loaded into the bench")
	Game.oxygen = 90.0
	for i in 600:
		Game.simulate(0.1)
	check(Game.products["plank"] >= 30.0, "bench turned 30 wood into planks (%s)" % Game.products["plank"])
	var m1: float = Game.money
	Game.request_sell("plank")
	check(Game.money - m1 >= 30.0 * 3.0, "planks sell for 3x wood")
	Game.request_buy("field")
	var field_alive := 0
	for id in Game.trees:
		if Game.trees[id]["field"] == 0 and Game.trees[id]["alive"]:
			field_alive += 1
	check(Game.level("field") == 1, "field bought")
	Game.request_buy("boots")
	check(Game.move_mult() > 1.0, "boots raise move speed")
	Game.oxygen = 20.0
	check(Game.move_mult() < 1.0, "bad air slows the player")
	# goal
	for id in Game.trees.keys():
		Game.trees[id]["alive"] = false
	Game.trees_cut = 40
	Game.oxygen = 55.0
	check(Game.goal_met(), "goal met with enough trees and oxygen >= 50")
	Game.oxygen = 45.0
	check(not Game.goal_met(), "goal not met when oxygen < 50")


func _test_health_tiers() -> void:
	print("health")
	_fresh()
	Game.oxygen = 20.0
	Game.simulate(0.01)
	check(Game.max_hp() == 50.0, "stifling air caps hp at 50")
	check(Game.local_player()["hp"] <= 50.0, "hp clamped to cap")
	check(not Game.can_sprint(), "no sprint below 30")
	Game.request_buy("robot")
	check(Game.item_info("robot", 1)["reason"] == "SHOP_LOCKED_AIR", "machines blocked below 30")
	# toxic air: player goes down, team wipe resets oxygen to 20
	for id in Game.trees:
		Game.trees[id]["alive"] = false
	Game.oxygen = 5.0
	for i in 200:
		Game.simulate(0.1)
		if Game.local_player()["downed"]:
			break
	check(Game.local_player()["downed"], "toxic air knocks the player out")
	check(Game.oxygen >= 20.0, "solo knock-out = team wipe, oxygen back to 20")
	for i in 60:
		Game.simulate(0.1)
	check(not Game.local_player()["downed"], "player wakes up after respawn time")


func _test_save_roundtrip() -> void:
	print("save")
	_fresh()
	for i in 4:
		Game.request_hit(0, Vector3.ZERO)
	Game.request_hit(2, Vector3.ZERO)
	Game.wood = 321.0
	Game.money = 55.0
	var data: Dictionary = Game.to_save()
	var json := JSON.stringify(data)
	_fresh()
	Game.apply_save(JSON.parse_string(json))
	check(Game.wood == 321.0 and Game.money == 55.0, "wood and money restored")
	check(not Game.trees[0]["alive"], "felled tree restored")
	check(Game.trees[2]["hp"] < Game.trees[2]["max_hp"], "damaged tree hp restored")


func _test_number_format() -> void:
	print("numbers")
	TranslationServer.set_locale("tr")
	check(Num.fmt(1200.0) == "1,2 B", "tr short 1200 -> %s" % Num.fmt(1200.0))
	check(Num.fmt(45000000.0) == "45,0 M", "tr 45M -> %s" % Num.fmt(45000000.0))
	TranslationServer.set_locale("en")
	check(Num.fmt(1200.0) == "1.2K", "en short -> %s" % Num.fmt(1200.0))
	check(Num.rate(-1.2) == "−1.2", "rate format -> %s" % Num.rate(-1.2))
	TranslationServer.set_locale("tr")


func _test_quests() -> void:
	print("quests")
	_fresh()
	check(Game.current_quest()["id"] == "first_tree", "first quest is cut a tree")
	for i in 4:
		Game.request_hit(0, Vector3.ZERO)  # small tree, 4 hp
	check(Game.quest_index >= 1, "cutting a tree completes quest 1")
	check(Game.money == 5.0, "quest reward paid in coins (%.0f)" % Game.money)
	Game.wood = 30.0
	Game.request_sell("all")
	check(Game.current_quest()["id"] == "robot_1", "selling completes the money quest, next is robot")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	_fresh()
	Game.apply_save(saved)
	check(Game.current_quest()["id"] == "robot_1", "quest progress survives save/load")
	var keys_ok := true
	for ch in Balance.data["quests"]:
		for q in Balance.data["quests"][ch]:
			if TranslationServer.translate("QUEST_" + String(q["id"]).to_upper()) == "QUEST_" + String(q["id"]).to_upper():
				keys_ok = false
				print("       missing QUEST_" + String(q["id"]).to_upper())
	check(keys_ok, "every quest has a translation")
	var items_ok := true
	for id in Balance.data["items"]:
		for suffix in ["", "_DESC"]:
			var key: String = "ITEM_" + String(id).to_upper() + suffix
			if TranslationServer.translate(key) == key:
				items_ok = false
				print("       missing " + key)
	check(items_ok, "every item has a name and description")


func _test_chapter2() -> void:
	print("chapter 2")
	_fresh()
	Game.money = 2000.0
	Game.request_buy("robot")
	Game.request_buy("bench")
	check(not Game.item_available("moss_tank"), "moss tank hidden in chapter 1")
	check(Game.item_available("field"), "fields sold in chapter 1")
	Game.trees_cut = 30
	Game.oxygen = 80.0
	Game.request_finish_chapter()
	check(Game.completed, "chapter 1 finished")
	var robots := Game.level("robot")
	Game.begin_chapter(2)
	check(Game.chapter == 2 and not Game.completed, "chapter 2 started")
	check(Game.level("robot") == robots and Game.money >= 1000.0, "robots and money carry over")
	check(not Game.item_available("field") and Game.item_available("moss_tank"), "chapter 2 shop items")
	check(Game.current_quest()["id"] == "park_tree", "chapter 2 quests start fresh")
	# rebuild the park state as the scene would: trees + plots, then load the carried-over save
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	Game.new_run("test")
	Game.chapter = 2
	for i in 10:
		Game.register_tree(i, "medium", Vector3(i * 3.0, 0, 0))
	for k in 4:
		Game.register_plot(Vector3(k * 2.0, 0, 20))
	Game.apply_save(saved)
	Game.start()
	check(Game.trees[0]["max_hp"] == 14.0, "park trees are tougher (hp x2)")
	var before := Game.wood
	Game.request_hit(0, Vector3.ZERO)
	check(is_equal_approx(Game.wood - before, 8.0), "park trees give x4 wood (%.1f)" % (Game.wood - before))
	Game.seeds = 0.0
	check(not Game._do_plant(0), "can't plant without seeds")
	Game.seeds = 2.0
	check(Game._do_plant(0) and Game.planted == 1 and Game.seeds == 1.0, "planting uses a seed")
	var rate := Game.oxygen_rate()
	for i in 600:
		Game.simulate(0.1)
	check(int(Game.plots[0]["state"]) == 2, "sapling grows into a protected tree")
	check(Game.oxygen_rate() > rate, "grown sapling adds oxygen")
	for i in range(1, 10):
		for k in 15:
			Game.request_hit(i, Vector3.ZERO)
	check(Game.seeds_total > 0.0, "felled park trees drop seeds (%d)" % Game.seeds_total)
	var s2: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	Game.new_run("test")
	Game.chapter = 2
	for k in 4:
		Game.register_plot(Vector3(k * 2.0, 0, 20))
	Game.apply_save(s2)
	check(int(Game.plots[0]["state"]) == 2 and Game.planted == 1, "plots survive save/load")


func _test_scene_boots() -> void:
	print("scene")
	Game.slot = "test"
	var scene: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(scene)
	for i in 30:
		await get_tree().process_frame
	check(Game.trees.size() == 58, "chapter 1 spawns 40 garden + 18 field trees (%d)" % Game.trees.size())
	check(Game.running, "game running after scene start")
	var p = scene.get("player")
	check(p != null and p.is_inside_tree(), "player spawned")
	scene.queue_free()
	await get_tree().process_frame
	Game.new_run("test")
	Game.begin_chapter(2)
	GameLaunch.continue_save = true
	var park: Node = load("res://scenes/park.tscn").instantiate()
	root.add_child(park)
	for i in 30:
		await get_tree().process_frame
	check(Game.chapter == 2 and Game.trees.size() == 56, "park spawns 56 trees (%d)" % Game.trees.size())
	check(Game.plots.size() == 24, "park has 24 planting spots (%d)" % Game.plots.size())
	check(Game.running, "park running")
	park.queue_free()
	GameLaunch.continue_save = false
	await get_tree().process_frame
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 5:
		await get_tree().process_frame
	check(menu.is_inside_tree(), "main menu boots")
	menu.queue_free()
	Platform.delete_save("test")
