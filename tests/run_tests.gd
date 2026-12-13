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
	_test_tree_farm()
	_test_chapter2()
	_test_chapter3()
	_test_pods()
	_test_chapter4()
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
	for k in 16:
		Game.register_tree(2000 + k, "farm", Vector3(k * 2.0, 0, -20), 1, k / 8)
	Game.robot_home = Vector3(-5, 0, 0)
	Game.farm_home = Vector3(0, 0, -16)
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
	check(Game.farm_tree_count() == 0, "factory trees hidden before the factory is built")
	# chop tree 1 (medium, 10 hp) with the stone axe
	for i in 10:
		Game.request_hit(1, Vector3.ZERO)
	check(not Game.trees[1]["alive"], "medium tree falls after 10 stone-axe hits")
	check(Game.trees_cut == 1, "trees_cut counts")
	check(is_equal_approx(Game.wood, 10 * 1.5 + 10.0), "wood = hp*1.5 + fell bonus (%s)" % Game.wood)
	check(Game.money == 5.0, "first-tree quest pays 5 coins (%s)" % Game.money)
	check(Game.oxygen_rate() < start_rate, "felled tree lowers oxygen rate")
	# better axes: fewer hits and more wood from the same tree
	var stone := Game.wood_per_tree(1, "medium")
	Game.tool_tier[1] = 1
	check(Game.wood_per_tree(1, "medium") > stone * 1.3, "iron axe gets more wood per tree (%.0f -> %.0f)" % [stone, Game.wood_per_tree(1, "medium")])
	var w0 := Game.wood
	for i in 5:
		Game.request_hit(4, Vector3.ZERO)
	check(not Game.trees[4]["alive"], "iron axe fells a medium tree in 5 hits")
	check(Game.wood - w0 > 25.0 * 1.3, "and that tree gave more wood (%.1f)" % (Game.wood - w0))
	Game.tool_tier[1] = 0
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
	Game.request_buy("boots")
	check(Game.move_mult() > 1.0, "boots raise move speed")
	Game.oxygen = 20.0
	check(Game.move_mult() < 1.0, "bad air slows the player")
	# goal of chapter 1: money for the park gate + breathable air
	Game.money = Game.gate_price() + 10.0
	Game.oxygen = 55.0
	check(Game.goal_met(), "goal met with gate money and oxygen >= 50")
	Game.oxygen = 45.0
	check(not Game.goal_met(), "goal not met when oxygen < 50")
	Game.oxygen = 55.0
	Game.money = Game.gate_price() - 1.0
	check(not Game.goal_met(), "goal not met without the gate money")


func _test_tree_farm() -> void:
	print("tree factory")
	_fresh()
	Game.money = 20000.0
	Game.oxygen = 90.0
	check(Game.item_info("farm_plot", 1)["reason"] == "SHOP_NEEDS_TREE_FARM", "expansion needs the factory")
	check(not Game._do_assign(1), "can't assign robots without a factory")
	Game.request_buy("tree_farm")
	check(Game.farm_built() and Game.farm_tree_count() == 8, "factory comes with 8 trees (%d)" % Game.farm_tree_count())
	Game.request_buy("farm_plot")
	check(Game.farm_tree_count() == 16, "expansion adds 8 more trees")
	for i in 3:
		Game.request_buy("robot")
	Game.request_assign(1)
	Game.request_assign(1)
	check(Game.farm_workers() == 2, "two robots assigned to the factory")
	# no wild trees left: free robots idle, factory robots keep working
	for id in Game.trees:
		if int(Game.trees[id]["farm"]) < 0:
			Game.trees[id]["alive"] = false
	var cut0 := Game.trees_cut
	var w0 := Game.wood
	for i in 3000:
		Game.simulate(0.1)
		Game.oxygen = 90.0
	check(Game.trees_cut - cut0 >= 15, "factory robots keep felling trees (%d in 5 min)" % (Game.trees_cut - cut0))
	check(Game.wood > w0, "factory makes wood (%.0f)" % (Game.wood - w0))
	check(Game.farm_trees_ready() > 0, "factory trees grow back")
	check(Game.wild_trees_left() == 0, "wild trees are gone")
	var est := Game.farm_wood_per_min()
	check(est > 0.0, "factory output estimate (%.0f wood/min)" % est)
	Game.request_assign(-1)
	check(Game.farm_workers() == 1, "a robot can be taken back out")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	_fresh()
	Game.apply_save(saved)
	check(Game.farm_tree_count() == 16 and Game.farm_workers() == 1, "factory and assignment survive save/load")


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
	for i in 6:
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
	for i in 6:
		Game.request_hit(0, Vector3.ZERO)  # small tree, 6 hp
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
	print("chapter 2 (park zone)")
	Game.new_run("test")
	for i in 4:
		Game.register_tree(i, "medium", Vector3(i * 3.0, 0, 0), 1)
	for i in 10:
		Game.register_tree(100 + i, "medium", Vector3(i * 3.0, 0, 40), 2)
	for k in 4:
		Game.register_plot(Vector3(k * 2.0, 0, 50))
	Game.zone_splits = [27.0]
	Game.robot_home = Vector3(-5, 0, 0)
	Game.start()
	Game.oxygen = 80.0
	check(Game.trees[100]["max_hp"] == 20.0, "park trees are tougher (hp x2)")
	check(not Game.item_available("moss_tank"), "moss tank hidden before the park opens")
	check(Game.item_max("robot") == 6, "6 robots in chapter 1")
	Game.money = 2000.0
	Game.request_buy("robot")
	for id in range(0, 4):
		Game.trees[id]["alive"] = false
	for i in 300:
		Game.simulate(0.1)
	check(Game.trees[100]["hp"] == Game.trees[100]["max_hp"], "robots stay out of the closed park")
	check(not Game.can_open_gate(), "gate too expensive with 2000")
	Game.request_open_gate()
	check(Game.chapter == 1, "gate stays shut without the money")
	Game.money = Game.gate_price() + 500.0
	Game.oxygen = 80.0
	var rate1 := Game.oxygen_rate()
	Game.request_open_gate()
	check(Game.chapter == 2 and is_equal_approx(Game.money, 500.0), "gate bought: park open, price paid")
	check(Game.level("robot") == 1 and Game.trees.size() == 14, "nothing moved: robots and trees stay")
	check(Game.oxygen_rate() > rate1, "the park's trees now add oxygen")
	check(Game.item_available("moss_tank") and Game.item_available("chainsaw"), "chapter 2 items unlocked")
	check(Game.item_max("robot") == 12, "robot limit raised to 12")
	check(Game.items_unlocked_by(2).has("fertilizer"), "unlock list for the new-area panel")
	check(Game.current_quest()["id"] == "park_tree", "chapter 2 quests start fresh")
	# a robot walks through the gate corridor into the park and chops there
	for i in 900:
		Game.simulate(0.1)
		Game.oxygen = 80.0
	var hurt := 0
	for i in 10:
		if Game.trees[100 + i]["hp"] < Game.trees[100 + i]["max_hp"] or not Game.trees[100 + i]["alive"]:
			hurt += 1
	check(hurt > 0, "robot crossed into the park and chopped (%d trees)" % hurt)
	var before := Game.wood
	Game.request_hit(109, Vector3.ZERO)
	check(is_equal_approx(Game.wood - before, 6.0), "park trees give x4 wood (%.1f)" % (Game.wood - before))
	Game.seeds = 0.0
	check(not Game._do_plant(0), "can't plant without seeds")
	Game.seeds = 2.0
	check(Game._do_plant(0) and Game.planted == 1 and Game.seeds == 1.0, "planting uses a seed")
	var rate := Game.oxygen_rate()
	for i in 600:
		Game.simulate(0.1)
	check(int(Game.plots[0]["state"]) == 2, "sapling grows into a protected tree")
	check(Game.oxygen_rate() > rate - 0.2, "grown sapling adds oxygen")
	var s0 := Game.seeds_total
	for i in range(100, 110):
		for k in 25:
			Game.request_hit(i, Vector3.ZERO)
	check(Game.seeds_total > s0, "felled park trees drop seeds (%d)" % Game.seeds_total)
	var s2: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	Game.new_run("test")
	for k in 4:
		Game.register_plot(Vector3(k * 2.0, 0, 50))
	Game.apply_save(s2)
	check(Game.chapter == 2 and int(Game.plots[0]["state"]) == 2 and Game.planted == 1, "chapter and plots survive save/load")
	# a save from before the open map: finished chapter 1 with two fields
	Game.new_run("test")
	for k in 16:
		Game.register_tree(2000 + k, "farm", Vector3(k * 2.0, 0, -20), 1, k / 8)
	Game.apply_save({"version": 3, "chapter": 1, "completed": true, "money": 900.0,
		"owned": {"field": 2, "robot": 2}, "quest_index": 9})
	check(Game.chapter == 2 and Game.quest_index == 0, "old finished save opens the park")
	check(Game.farm_built() and Game.level("farm_plot") == 1 and Game.farm_tree_count() == 16, "old fields became the tree factory")


func _test_chapter3() -> void:
	print("chapter 3 (city garden)")
	Game.new_run("test")
	for i in 4:
		Game.register_tree(i, "medium", Vector3(i * 3.0, 0, 0), 1)
	for i in 4:
		Game.register_tree(100 + i, "medium", Vector3(i * 3.0, 0, 60), 2)
	for i in 6:
		Game.register_tree(300 + i, "medium", Vector3(i * 3.0, 0, 140), 3)
	for i in 3:
		Game.register_tree(3000 + i, "scrap", Vector3(10 + i * 3.0, 0, 120), 3)
	Game.zone_splits = [27.0, 100.0]
	Game.robot_home = Vector3(-5, 0, 0)
	Game.chapter = 2
	Game.start()
	Game.oxygen = 80.0
	var rate_closed := Game.oxygen_rate()
	check(not Game.item_available("electrolysis") and not Game.item_available("laser_cutter"), "city items hidden before the gate")
	check(Game.zone_of(Vector3(0, 0, 140)) == 3 and Game.zone_of(Vector3(0, 0, 60)) == 2, "three zones along the map")
	Game.money = Game.gate_price()
	check(Game.gate_price() == 25000.0, "city gate price %.0f" % Game.gate_price())
	Game.oxygen = 40.0
	check(not Game.can_open_gate(), "city gate needs clean air (50%)")
	Game.oxygen = 80.0
	Game.request_open_gate()
	check(Game.chapter == 3 and Game.money == 0.0, "city gate bought")
	check(is_equal_approx(Game.oxygen_rate(), rate_closed + 6 * 0.025), "city trees add oxygen, scrap heaps don't")
	check(Game.trees[300]["max_hp"] == 40.0 and Game.trees[3000]["max_hp"] == 32.0, "city trees and scrap are tough (hp x4)")
	check(Game.item_max("sharpen") == 12 and Game.item_max("robot") == 18, "house and robot limits raised")
	for id in ["laser_cutter", "magnet", "cutter", "lumber_factory", "electrolysis"]:
		check(Game.items_unlocked_by(3).has(id), "new in the city: " + id)
	# scrap gives metal, not wood
	var w0 := Game.wood
	for k in 40:
		Game.request_hit(3000, Vector3.ZERO)
	check(Game.wood == w0 and Game.products["metal"] == 38.0, "scrap heap gives 38 metal (%.1f)" % Game.products["metal"])
	check(not Game.trees[3000]["alive"], "heap cleared")
	for i in 950:
		Game.simulate(0.1)
		Game.oxygen = 80.0
	check(Game.trees[3000]["alive"], "a new heap is dumped later")
	# machines cost metal
	Game.money = 100000.0
	Game.products["metal"] = 10.0
	var info := Game.item_info("electrolysis", Net.local_id())
	check(info["metal"] == 30.0 and not info["can_buy"], "electrolysis needs 30 metal")
	Game.products["metal"] = 400.0
	var r0 := Game.oxygen_rate()
	Game.request_buy("electrolysis")
	check(Game.level("electrolysis") == 1 and Game.products["metal"] == 370.0, "electrolysis bought with metal")
	check(is_equal_approx(Game.oxygen_rate() - r0, 1.0), "electrolysis +1.0 oxygen/s")
	Game.request_sell("all")
	check(Game.products["metal"] == 370.0, "sell all keeps the metal")
	Game.request_buy("cutter")
	check(Game.robots.size() == 1 and Game.robots[0]["cutter"], "cutting machine joins the robots")
	Game.request_buy("lumber_factory")
	check(Game.machines.size() == 1 and Game.machines[0]["type"] == "lumber_factory", "lumber factory built")
	Game.wood = 1000.0
	Game.request_deposit(0)
	for i in 100:
		Game.simulate(0.1)
		Game.oxygen = 80.0
	check(Game.made["beam"] >= 40.0, "factory makes beams (%.0f)" % Game.made["beam"])
	# goal: factory + wood + 5 minutes of clean air in a row
	Game.wood_chopped = Game.wood_goal()
	Game.money = 0.0
	check(not Game.goal_met(), "goal waits for the clean-air timer")
	Game.oxygen = 70.0
	Game.air_hold = 0.0
	Game.simulate(1.0)
	check(Game.air_hold > 0.9, "clean air timer runs")
	Game.oxygen = 50.0
	Game.simulate(0.1)
	check(Game.air_hold == 0.0, "bad air resets the timer")
	Game.oxygen = 90.0
	for i in 31:
		Game.oxygen = 90.0
		Game.simulate(10.0)
	check(not Game.goal_met(), "city goal also needs the rocket base gate money")
	Game.money = Game.gate_price()
	check(Game.goal_met(), "city goal met after 5 clean minutes + gate money")
	var s3: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	Game.new_run("test")
	for i in 3:
		Game.register_tree(3000 + i, "scrap", Vector3(10 + i * 3.0, 0, 120), 3)
	Game.apply_save(s3)
	check(Game.chapter == 3 and Game.products["metal"] > 0.0 and Game.made["beam"] > 0.0 and Game.robots[0]["cutter"], "city progress survives save/load")
	# a version 4 save (chapter 2) loads without the new fields
	Game.new_run("test")
	Game.apply_save({"version": 4, "chapter": 2, "money": 1234.0, "products": {"plank": 3.0, "fine_plank": 1.0}, "owned": {"robot": 3}})
	check(Game.chapter == 2 and Game.products["metal"] == 0.0 and Game.products["plank"] == 3.0 and Game.robots.size() == 3, "old park save migrates")


func _test_pods() -> void:
	print("glass tree pods")
	Game.new_run("test")
	Game.chapter = 1
	Game.start()
	Game.money = 1.0e7
	check(not Game.item_available("tree_pod"), "no pods in the garden chapter")
	Game.chapter = 2
	check(Game.item_available("tree_pod") and not Game.item_available("tree_dome"), "small pod opens in the park, the dome later")
	check(Game.item_max("tree_pod") == 6, "6 pods in the park")
	Game.request_buy("tree_pod")
	check(Game.pods.size() == 1 and Game.pods[0]["type"] == "tree_pod", "pod bought")
	Game.pods[0]["t"] = 0.0
	var w0 := Game.wood
	var cycle := Game.pod_cycle_seconds("tree_pod")
	check(is_equal_approx(cycle, 22.5), "pod cycle 20 s grow + 2.5 s cut (%.1f)" % cycle)
	Game.oxygen = 90.0
	for i in 230:
		Game.simulate(0.1)
		Game.oxygen = 90.0
	check(is_equal_approx(Game.wood - w0, 40.0 * 4.0), "one cut in the park gives 40 x4 wood (%.0f)" % (Game.wood - w0))
	check(Game.wood_chopped >= 160.0, "pod wood counts as chopped wood")
	var r0 := Game.oxygen_rate()
	Game.request_buy("fertilizer")
	check(Game.pod_cycle_seconds("tree_pod") < cycle, "fertilizer speeds up the pods")
	check(is_equal_approx(Game.oxygen_rate(), r0), "pods need no oxygen")
	Game.chapter = 3
	check(Game.item_available("tree_dome") and Game.item_max("tree_pod") == 8, "big dome in the city, more pods")
	Game.products["metal"] = 0.0
	check(not Game.item_info("tree_dome", Net.local_id())["can_buy"], "dome needs metal")
	Game.products["metal"] = 500.0
	Game.request_buy("tree_dome")
	check(Game.pod_indices("tree_dome").size() == 1 and Game.products["metal"] == 350.0, "dome built with 150 metal")
	check(Game.pod_yield("tree_dome") == 4000.0 and Game.pod_yield("tree_pod") == 400.0, "dome gives 10x a pod; both follow the zone")
	check(Game.pod_wood_per_min() > 0.0, "pod output shown per minute")
	var s: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	Game.new_run("test")
	Game.apply_save(s)
	check(Game.pods.size() == 2, "pods come back after loading")


func _test_chapter4() -> void:
	print("chapter 4 (rocket base)")
	Game.new_run("test")
	for i in 4:
		Game.register_tree(500 + i, "medium", Vector3(i * 3.0, 0, 224), 4)
	Game.zone_splits = [27.0, 100.0, 180.0]
	Game.chapter = 3
	Game.start()
	Game.oxygen = 80.0
	check(not Game.item_available("rocket_pad") and not Game.item_available("plasma_saw"), "rocket items hidden before the gate")
	check(Game.zone_of(Vector3(0, 0, 224)) == 4, "fourth zone along the map")
	check(Game.gate_price() == 150000.0, "rocket base gate price %.0f" % Game.gate_price())
	Game.money = 150000.0
	Game.request_open_gate()
	check(Game.chapter == 4 and Game.money == 0.0, "rocket base gate bought")
	check(Game.trees[500]["max_hp"] == 80.0, "base pines are tough (hp x8)")
	for id in ["plasma_saw", "salvage_drone", "algae_reactor", "bio_refinery"]:
		check(Game.items_unlocked_by(4).has(id), "new at the base: " + id)
	check(not Game.items_unlocked_by(4).has("rocket_pad"), "rocket parts are not listed as shop items")
	check(Game.item_max("robot") == 24 and Game.item_max("tree_dome") == 6 and Game.item_max("tree_pod") == 10, "limits raised again")
	# rocket parts go in order and cost money + metal (fuel costs biofuel)
	Game.money = 1.0e8
	Game.products["metal"] = 100.0
	var pad := Game.item_info("rocket_pad", Net.local_id())
	check(pad["costs"].get("metal", 0.0) == 500.0 and not pad["can_buy"], "launch pad needs 500 metal")
	check(Game.item_info("rocket_engine", Net.local_id())["reason"] == "SHOP_NEEDS_PART", "engines wait for the pad")
	Game.products["metal"] = 20000.0
	for id in Game.ROCKET_PARTS:
		Game.request_buy(id)
	check(Game.rocket_parts_done() == 5 and Game.level("rocket_fuel") == 0, "five parts built, fuelling needs biofuel")
	check(Game.products["metal"] == 20000.0 - 12000.0, "parts used 12000 metal (%.0f)" % Game.products["metal"])
	# biofuel from the refinery
	Game.request_buy("bio_refinery")
	check(Game.machines.size() == 1 and Game.machines[0]["type"] == "bio_refinery", "refinery built")
	Game.wood = 40000.0
	Game.request_deposit(0)
	for i in 400:
		Game.simulate(1.0)
		Game.oxygen = 90.0
	check(Game.made["biofuel"] >= 19000.0, "refinery makes biofuel (%.0f)" % Game.made["biofuel"])
	Game.request_sell("all")
	check(Game.products["biofuel"] >= 19000.0, "sell all keeps the biofuel")
	Game.products["biofuel"] = 30000.0
	check(not Game.goal_met(), "goal waits for the fuel")
	Game.request_buy("rocket_fuel")
	check(Game.rocket_ready() and Game.products["biofuel"] == 0.0, "rocket fuelled")
	Game.oxygen = 60.0
	check(not Game.goal_met(), "goal needs 70% oxygen")
	Game.oxygen = 75.0
	check(Game.goal_met(), "rocket base goal met")
	# drones and algae
	var m0 := float(Game.products["metal"])
	Game.request_buy("salvage_drone")
	Game.simulate(10.0)
	check(Game.products["metal"] > m0 + 30.0, "salvage drone brings metal (%.0f)" % (Game.products["metal"] - m0))
	var r0 := Game.oxygen_rate()
	Game.request_buy("algae_reactor")
	check(is_equal_approx(Game.oxygen_rate() - r0, 2.5), "algae reactor +2.5 oxygen/s")
	var s: Dictionary = JSON.parse_string(JSON.stringify(Game.to_save()))
	Game.new_run("test")
	Game.apply_save(s)
	check(Game.chapter == 4 and Game.rocket_ready() and Game.machines[0]["type"] == "bio_refinery", "rocket base survives save/load")
	# a chapter 3 save from before the rocket base loads fine
	Game.new_run("test")
	Game.apply_save({"version": 5, "chapter": 3, "money": 5000.0, "products": {"metal": 40.0, "beam": 3.0}, "owned": {"electrolysis": 2}})
	check(Game.chapter == 3 and Game.products["biofuel"] == 0.0 and Game.products["metal"] == 40.0 and Game.pods.is_empty(), "old city save migrates")


func _test_scene_boots() -> void:
	print("scene")
	Game.slot = "test"
	GameLaunch.continue_save = false
	var scene: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(scene)
	for i in 30:
		await get_tree().process_frame
	check(Game.trees.size() == 394, "world spawns 50 garden + 86 park + 94 city + 110 rocket base trees, 22 scrap heaps, 32 factory trees (%d)" % Game.trees.size())
	var per_zone := {}
	for t in Game.trees.values():
		if int(t["farm"]) < 0 and t["kind"] != "scrap":
			per_zone[int(t["zone"])] = int(per_zone.get(int(t["zone"]), 0)) + 1
	check(per_zone.get(1, 0) < per_zone.get(2, 0) and per_zone.get(2, 0) < per_zone.get(3, 0) and per_zone.get(3, 0) < per_zone.get(4, 0), "later zones have more trees %s" % str(per_zone))
	check(Game.plots.size() == 24, "park has 24 planting spots (%d)" % Game.plots.size())
	check(Game.chapter == 1 and Game.running, "game running in chapter 1")
	var p = scene.get("player")
	check(p != null and p.is_inside_tree(), "player spawned")
	Game.money = 99999.0
	Game.oxygen = 90.0
	Game.request_open_gate()
	for i in 10:
		await get_tree().process_frame
	check(Game.chapter == 2 and scene.is_inside_tree(), "park gate opens in place (no scene change)")
	Game.request_buy("tree_farm")
	await get_tree().process_frame
	check(Game.farm_tree_count() == 8, "factory built in the world")
	Game.money = 99999.0
	Game.oxygen = 90.0
	Game.request_open_gate()
	for i in 10:
		await get_tree().process_frame
	check(Game.chapter == 3, "city gate opens from the park")
	Game.money = 99999.0
	Game.products["metal"] = 500.0
	Game.request_buy("lumber_factory")
	Game.request_buy("electrolysis")
	Game.request_buy("cutter")
	for i in 10:
		await get_tree().process_frame
	var hall: Node3D = null
	for c in scene.get_children():
		if c is MachineNode and c.type == "lumber_factory":
			hall = c
	check(hall != null and hall.global_position.distance_to(scene.city.factory_spot()) < 0.1, "lumber factory stands on its city plot")
	var cutters := 0
	for c in scene.get_children():
		if c is RobotWorker and c._cutter:
			cutters += 1
	check(cutters == 1, "cutting machine spawned")
	# pods: a small one in the park, a big dome in the city
	Game.money = 999999.0
	Game.products["metal"] = 5000.0
	Game.request_buy("tree_pod")
	Game.request_buy("tree_dome")
	for i in 5:
		await get_tree().process_frame
	var pods := []
	for c in scene.find_children("*", "TreePod", true, false):
		pods.append(c)
	check(pods.size() == 2, "tree pod and bio-dome stand in the world (%d)" % pods.size())
	var big_pod_in_city := false
	for pd in pods:
		if pd.big and scene.city.outside(pd.global_position) < 0.0:
			big_pod_in_city = true
	check(big_pod_in_city, "bio-dome stands in the city garden")
	# rocket base
	Game.money = 999999.0
	Game.oxygen = 90.0
	Game.request_open_gate()
	for i in 10:
		await get_tree().process_frame
	check(Game.chapter == 4, "rocket base gate opens from the city")
	Game.money = 1.0e8
	Game.products["metal"] = 50000.0
	Game.products["biofuel"] = 50000.0
	Game.request_buy("bio_refinery")
	Game.request_buy("salvage_drone")
	Game.request_buy("algae_reactor")
	for id in Game.ROCKET_PARTS:
		Game.request_buy(id)
	for i in 10:
		await get_tree().process_frame
	check(Game.rocket_ready(), "rocket fully built")
	var refinery: Node3D = null
	for c in scene.get_children():
		if c is MachineNode and c.type == "bio_refinery":
			refinery = c
	check(refinery != null and scene.rocket.outside(refinery.global_position) < 0.0, "refinery stands in the rocket base")
	check(scene.rocket._stages["rocket_capsule"].visible and not scene.rocket._site.visible, "rocket parts appear on the pad")
	scene.hud.open_rocket()
	await get_tree().process_frame
	check(scene.hud._shop != null and scene.hud._shop.store == "rocket", "rocket assembly panel opens")
	scene.hud._close_modal()
	scene.queue_free()
	await get_tree().process_frame
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 5:
		await get_tree().process_frame
	check(menu.is_inside_tree(), "main menu boots")
	menu.queue_free()
	Platform.delete_save("test")
