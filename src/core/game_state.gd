extends Node
## The whole simulation of a run: economy, trees, oxygen, health, robots, machines,
## fields, quests and the chapter goal. It knows nothing about 3D scenes.
## The host (or the single-player game) is the only one that changes it; other peers
## call request_* which are forwarded to the host, and receive state through sync.
##
## The world is one open map: each chapter is a zone. `chapter` is the newest zone the team
## has opened; the next zone's gate is bought with money.
##
## Economy: chopping gives raw wood. Wood is sold at the market for money, or put into
## machines that turn it into more valuable products first. Everything is bought with money:
## personal upgrades at the house, automation / machines / land at the market.

signal changed
signal tree_hit(tree_id: int, wood: float, by_peer: int)
signal tree_felled(tree_id: int, fall_dir: Vector3)
signal tree_regrown(tree_id: int)
signal player_downed(peer: int)
signal player_respawned(peer: int)
signal team_wiped
signal goal_reached
signal item_bought(item_id: String, peer: int)
signal sold(money: float)
signal notify(text: String)
signal quest_completed(quest_id: String, reward: float)
signal seeds_found(tree_id: int, amount: int)
signal plot_changed(index: int)
signal chapter_started(chapter: int)
## A glass tree pod finished a cycle: its tree was cut and the logs went to the stock.
signal pod_harvested(index: int, wood: float)

const SYNC_INTERVAL := 0.2
const ROBOT_SPEED := 3.0
const ROBOT_REACH := 1.6
const PRODUCTS := ["wood", "plank", "fine_plank", "beam", "metal", "biofuel"]
## What "sell all" sells: metal and biofuel are kept, machines and the rocket are built with them.
const SELL_ALL := ["wood", "plank", "fine_plank", "beam"]

var running := false
## oxygen_rate() as simulate() computed it, and in which frame (the HUD shows it instead of
## counting the few hundred trees a second time every frame).
var last_rate := 0.0
var last_rate_frame := -1
var chapter := 1
var slot := "solo"

var wood := 0.0
var money := 0.0
var products := {"plank": 0.0, "fine_plank": 0.0, "beam": 0.0, "metal": 0.0, "biofuel": 0.0}
var made := {"plank": 0.0, "fine_plank": 0.0, "beam": 0.0, "biofuel": 0.0}
var owned := {}            # item id -> count (team-wide)
var tool_tier := {}        # peer id -> tool index (personal)
var oxygen := 70.0
var min_oxygen := 70.0
var elapsed := 0.0
var trees_cut := 0
var goal_was_reached := false
var completed := false
var money_earned := 0.0
var quest_index := 0
## Chapter 2+: seeds drop from felled trees and are planted on plots that grow into protected trees.
var seeds := 0.0
var seeds_total := 0.0
var planted := 0
var wood_chopped := 0.0
## Chapter 3+: metal dug from scrap heaps (all time, for quests) and how long the air has
## stayed at the chapter's oxygen target without a break (seconds).
var metal_total := 0.0
var air_hold := 0.0
## [{pos: Vector3, state: 0 empty / 1 growing / 2 grown, t: seconds left}]
var plots: Array = []

## tree id -> {kind, hp, max_hp, alive, pos: Vector3, zone: int, farm: int (-1 = wild, else farm block), locked, regrow}
var trees := {}
## Zones are lined up along +z. Robots walking between zones go through the gate corridors
## at these z values (x = 0); empty = one zone only. zone_of(p) = 1 + splits south of p.
var zone_splits: Array = []
## Idle spot for factory robots.
var farm_home := Vector3.ZERO
## Where the player stood when saving (INF = use the spawn point).
var player_pos := Vector3.INF
var player_yaw := 0.0
## peer id -> {hp, downed, respawn}
var players := {}
## [{pos: Vector3, target: int, cooldown: float, farm: bool}]
var robots: Array = []
var robot_home := Vector3.ZERO
## [{type: String, queue: float, progress: float}]
var machines: Array = []
## Glass tree pods (chapter 2+) and big bio-domes (chapter 3+): a tree grows inside, a saw cuts
## it, the logs go to the stock, again and again. [{type: String, t: seconds into the cycle}]
var pods: Array = []

var _sync_timer := 0.0
var _autosave_timer := 0.0
var _cart_timer := 0.0


# ---------------------------------------------------------------- setup

func new_run(p_slot: String) -> void:
	slot = p_slot
	chapter = 1
	wood = 0.0
	money = 0.0
	products = {"plank": 0.0, "fine_plank": 0.0, "beam": 0.0, "metal": 0.0, "biofuel": 0.0}
	made = {"plank": 0.0, "fine_plank": 0.0, "beam": 0.0, "biofuel": 0.0}
	metal_total = 0.0
	air_hold = 0.0
	owned = {}
	for id in Balance.data["items"]:
		owned[id] = 0
	tool_tier = {}
	oxygen = float(Balance.get_value("oxygen.start", 70.0))
	min_oxygen = oxygen
	elapsed = 0.0
	trees_cut = 0
	goal_was_reached = false
	completed = false
	money_earned = 0.0
	quest_index = 0
	seeds = 0.0
	seeds_total = 0.0
	planted = 0
	wood_chopped = 0.0
	plots = []
	trees = {}
	player_pos = Vector3.INF
	players = {}
	robots = []
	machines = []
	pods = []
	_cart_timer = 0.0
	add_player(Net.local_id())
	running = false


## The world registers its trees (same seed on every peer) before the run starts.
## zone = the chapter area the tree stands in. farm >= 0 marks a tree-factory tree of that
## block: hidden until the block is built, then it grows back after every felling.
func register_tree(id: int, kind: String, pos: Vector3, zone := 1, farm := -1) -> void:
	var locked := farm >= 0
	var w := float(Balance.data["trees"].get(kind, {}).get("oxygen_weight", 1.0))
	trees[id] = {"kind": kind, "hp": 0.0, "max_hp": 0.0, "alive": not locked,
		"pos": pos, "zone": zone, "farm": farm, "locked": locked, "regrow": 0.0, "w": w}
	_reset_hp(trees[id])


## Chapter settings that apply to a tree: its zone's, or the newest zone's for factory trees
## (the factory keeps up with the team).
func tree_conf(t: Dictionary) -> Dictionary:
	var z := chapter if int(t.get("farm", -1)) >= 0 else int(t.get("zone", 1))
	return Balance.data["chapters"].get(str(z), {})


func _reset_hp(t: Dictionary) -> void:
	var hp := float(Balance.get_value("trees.%s.hp" % t["kind"], 5.0)) * float(tree_conf(t).get("hp_mult", 1.0))
	t["hp"] = hp
	t["max_hp"] = hp


func zone_open(zone: int) -> bool:
	return zone <= chapter


func register_plot(pos: Vector3) -> void:
	plots.append({"pos": pos, "state": 0, "t": 0.0})


func start() -> void:
	_sync_robot_count()
	_sync_machines()
	_sync_pods()
	running = true
	changed.emit()


func stop() -> void:
	running = false


func add_player(peer: int) -> void:
	if players.has(peer):
		return
	players[peer] = {"hp": 100.0, "downed": false, "respawn": 0.0}
	if not tool_tier.has(peer):
		tool_tier[peer] = 0
	changed.emit()


func remove_player(peer: int) -> void:
	players.erase(peer)
	changed.emit()


func player_count() -> int:
	return maxi(players.size(), 1)


# ---------------------------------------------------------------- derived values

## This chapter's settings from balance.json.
func chap() -> Dictionary:
	return Balance.data["chapters"].get(str(chapter), {})


func item_def(id: String) -> Dictionary:
	return Balance.data["items"].get(id, {})


func level(id: String) -> int:
	return int(owned.get(id, 0))


func scaling() -> Dictionary:
	return Balance.scaling(player_count())


func tier() -> Dictionary:
	return Balance.oxygen_tier(oxygen)


func tier_name_key() -> String:
	return "TIER_" + String(tier()["id"]).to_upper()


## Share of the bad-air penalty that still applies (lungs upgrade reduces it).
func penalty_left() -> float:
	return maxf(0.0, 1.0 - level("lungs") * float(item_def("lungs")["penalty_cut_per_level"]))


func max_hp() -> float:
	return float(tier()["max_hp"])


func chop_mult() -> float:
	return 1.0 - (1.0 - float(tier()["chop_mult"])) * penalty_left()


func move_mult() -> float:
	var air := 1.0 - (1.0 - float(tier()["move_mult"])) * penalty_left()
	return air * (1.0 + level("boots") * float(item_def("boots")["speed_per_level"]))


func can_sprint() -> bool:
	return bool(tier()["sprint"])


func machines_blocked() -> bool:
	return bool(tier().get("blocks_machines", false))


## Oxygen weight of the standing trees in the opened zones (cached per tree at registration:
## this runs every frame over a few hundred trees).
func alive_tree_weight() -> float:
	var total := 0.0
	for t in trees.values():
		if t["alive"] and int(t["zone"]) <= chapter:
			total += float(t.get("w", 1.0))
	return total


## oxygen_rate() of this frame when the simulation already worked it out, else computed now.
func shown_oxygen_rate() -> float:
	if last_rate_frame == Engine.get_process_frames():
		return last_rate
	return oxygen_rate()


func oxygen_rate() -> float:
	var o: Dictionary = Balance.data["oxygen"]
	var produce := alive_tree_weight() * float(o["per_tree"])
	produce += grown_plots() * float(chap().get("plant_oxygen", 0.0))
	var consume := float(o["per_player_breath"]) * float(scaling()["breath"])
	# every owned device: oxygen makers (plants, tanks, electrolysis, algae) and users (robots, machines)
	for id in owned:
		var n := int(owned[id])
		if n <= 0:
			continue
		var def := item_def(id)
		produce += n * float(def.get("oxygen_per_sec", 0.0))
		consume += n * float(def.get("oxygen_cost", 0.0))
	return produce - consume


## Wood multiplier of a player's tool + sharpening.
func tool_wood_mult(peer: int) -> float:
	var tool := Balance.tool_def(tool_tier.get(peer, 0))
	var sharpen := 1.0 + level("sharpen") * float(item_def("sharpen")["wood_mult_per_level"])
	return float(tool["wood_mult"]) * sharpen


func tool_damage(peer: int) -> float:
	return float(Balance.tool_def(tool_tier.get(peer, 0))["damage"])


## Wood for one full-damage hit by this player on a tree of this kind in the newest zone.
func wood_per_hit(peer: int, tree_kind: String) -> float:
	var base := float(Balance.get_value("trees.%s.wood_per_hit" % tree_kind, 1.0))
	return base * tool_damage(peer) * tool_wood_mult(peer) * float(chap().get("wood_mult", 1.0))


func metal_mult() -> float:
	return 1.0 + level("magnet") * float(item_def("magnet").get("metal_mult_per_level", 0.0))


## Metal for one full hit on a scrap heap (the axe's damage counts, its wood bonus doesn't).
func metal_per_hit(peer: int) -> float:
	return float(Balance.get_value("trees.scrap.metal_per_hit", 1.0)) * tool_damage(peer) * metal_mult()


func robot_wood_per_hit(tree_kind: String) -> float:
	return float(Balance.get_value("trees.%s.wood_per_hit" % tree_kind, 1.0)) * float(item_def("robot").get("wood_mult", 1.0)) * float(chap().get("wood_mult", 1.0))


## Total wood a tree of `kind` in the newest zone gives a player with their current tool.
func wood_per_tree(peer: int, kind: String) -> float:
	var c := chap()
	var hp := float(Balance.get_value("trees.%s.hp" % kind, 5.0)) * float(c.get("hp_mult", 1.0))
	var base := float(Balance.get_value("trees.%s.wood_per_hit" % kind, 1.0))
	var bonus := float(Balance.get_value("trees.%s.fell_bonus" % kind, 0.0))
	return (hp * base + bonus) * tool_wood_mult(peer) * float(c.get("wood_mult", 1.0))


func robot_hits_per_sec() -> float:
	var up := 1.0 + level("robot_upgrade") * float(item_def("robot_upgrade")["hits_mult_per_level"])
	return float(item_def("robot")["hits_per_sec"]) * up * chop_mult()


func grown_plots() -> int:
	var n := 0
	for p in plots:
		if int(p["state"]) == 2:
			n += 1
	return n


func seed_chance(zone := -1) -> float:
	var c: Dictionary = chap() if zone < 0 else Balance.data["chapters"].get(str(zone), {})
	var base := float(c.get("seed_chance", 0.0))
	if base <= 0.0:
		return 0.0
	return base + level("seed_luck") * float(item_def("seed_luck")["chance_per_level"])


# ---------------------------------------------------------------- tree factory

## Wild trees still standing in the opened zones (what free robots can chop).
func wild_trees_left() -> int:
	var n := 0
	for t in trees.values():
		if t["alive"] and int(t["farm"]) < 0 and t["kind"] != "scrap" and zone_open(int(t["zone"])):
			n += 1
	return n


func farm_built() -> bool:
	return level("tree_farm") > 0


## Number of factory blocks with trees (first block comes with the factory).
func farm_blocks() -> int:
	return (1 + level("farm_plot")) if farm_built() else 0


func farm_tree_count() -> int:
	var n := 0
	for t in trees.values():
		if int(t["farm"]) >= 0 and not t["locked"]:
			n += 1
	return n


func farm_trees_ready() -> int:
	var n := 0
	for t in trees.values():
		if int(t["farm"]) >= 0 and not t["locked"] and t["alive"]:
			n += 1
	return n


func farm_regrow_seconds() -> float:
	var speed := 1.0 + level("fertilizer") * float(item_def("fertilizer")["regrow_speed_per_level"])
	return float(item_def("tree_farm")["regrow_seconds"]) / speed


func farm_workers() -> int:
	var n := 0
	for r in robots:
		if r.get("farm", false):
			n += 1
	return n


## Rough factory output in wood per minute: limited by the robots or by how fast trees regrow.
func farm_wood_per_min() -> float:
	var trees_n := farm_tree_count()
	var workers := farm_workers()
	if trees_n == 0 or workers == 0:
		return 0.0
	var hp := float(Balance.get_value("trees.farm.hp", 6.0)) * float(chap().get("hp_mult", 1.0))
	var per_tree := robot_wood_per_hit("farm") * hp + float(Balance.get_value("trees.farm.fell_bonus", 5.0)) * float(item_def("robot").get("wood_mult", 1.0)) * float(chap().get("wood_mult", 1.0))
	var robot_trees := workers * robot_hits_per_sec() / hp * 60.0 * 0.8  # walking time
	var grow_trees := trees_n / farm_regrow_seconds() * 60.0
	return minf(robot_trees, grow_trees) * per_tree


# ---------------------------------------------------------------- glass tree pods

const POD_TYPES := ["tree_pod", "tree_dome"]


func _sync_pods() -> void:
	for type in POD_TYPES:
		var have := 0
		for p in pods:
			if p["type"] == type:
				have += 1
		while have < level(type):
			# new pods start at a different point of the cycle so they don't all chop at once
			pods.append({"type": type, "t": float(pods.size() % 5) * 3.0})
			have += 1


## Indices in `pods` of one pod type, in the order they were bought (the world places them so).
func pod_indices(type: String) -> Array:
	var out := []
	for i in pods.size():
		if pods[i]["type"] == type:
			out.append(i)
	return out


## Fertilizer speeds up the pods just like the factory trees.
func pod_speed() -> float:
	return 1.0 + level("fertilizer") * float(item_def("fertilizer").get("regrow_speed_per_level", 0.0))


func pod_cycle_seconds(type: String) -> float:
	var d := item_def(type)
	return (float(d.get("grow_seconds", 20.0)) + float(d.get("chop_seconds", 2.0))) / pod_speed()


## Wood one cut gives: keeps up with the newest zone like the factory trees.
func pod_yield(type: String) -> float:
	return float(item_def(type).get("wood", 0.0)) * float(chap().get("wood_mult", 1.0))


func pod_wood_per_min() -> float:
	var total := 0.0
	for p in pods:
		total += pod_yield(p["type"]) * 60.0 / pod_cycle_seconds(p["type"])
	return total * chop_mult()


func _simulate_pods(delta: float) -> void:
	var step := delta * pod_speed() * chop_mult()
	for i in pods.size():
		var p: Dictionary = pods[i]
		var d := item_def(p["type"])
		var cycle := float(d.get("grow_seconds", 20.0)) + float(d.get("chop_seconds", 2.0))
		p["t"] = float(p["t"]) + step
		while float(p["t"]) >= cycle:
			p["t"] = float(p["t"]) - cycle
			var gained := pod_yield(p["type"])
			wood += gained
			wood_chopped += gained
			pod_harvested.emit(i, gained)


## Moves one robot into (+1) or out of (-1) the tree factory.
func request_assign(delta: int) -> void:
	if Net.is_authority():
		_do_assign(delta)
	else:
		_rpc_assign.rpc_id(1, delta)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_assign(delta: int) -> void:
	if Net.is_authority():
		_do_assign(delta)


func _do_assign(delta: int) -> bool:
	if delta > 0 and not farm_built():
		return false
	for r in robots:
		if bool(r.get("farm", false)) != (delta > 0):
			r["farm"] = delta > 0
			r["target"] = -1
			check_quests()
			changed.emit()
			return true
	return false


func grow_seconds() -> float:
	var speed := 1.0 + level("sprinkler") * float(item_def("sprinkler")["grow_speed_per_level"])
	return float(chap().get("plot_grow_seconds", 60.0)) / speed


func swing_time(peer: int) -> float:
	return float(Balance.tool_def(tool_tier.get(peer, 0))["swing_time"]) / chop_mult()


func sell_price(product: String) -> float:
	var base := float(Balance.get_value("products.%s.price" % product, 1.0))
	return base * (1.0 + level("haggle") * float(item_def("haggle")["sell_bonus_per_level"]))


func stock(product: String) -> float:
	return wood if product == "wood" else float(products.get(product, 0.0))


func trees_goal() -> int:
	var base := int(chap().get("trees_to_clear", 0))
	return int(round(base * float(scaling()["goal"])))


func plant_goal() -> int:
	var base := int(chap().get("plant", 0))
	var goal := int(round(base * float(scaling()["goal"])))
	return mini(goal, plots.size()) if not plots.is_empty() else goal


func wood_goal() -> float:
	return round(float(chap().get("wood", 0.0)) * float(scaling()["goal"]))


## Seconds the air must stay at the oxygen target in a row (chapter 3), 0 = no such goal.
func hold_goal() -> float:
	return float(chap().get("hold_seconds", 0.0))


func oxygen_goal() -> float:
	return float(chap().get("min_oxygen", 50.0))


## Next zone's settings ({} when there is none yet).
func next_chap() -> Dictionary:
	return Balance.data["chapters"].get(str(chapter + 1), {})


func gate_price() -> float:
	return round(float(next_chap().get("gate_price", 0.0)) * float(scaling()["price"]))


## The chapter's goal: its own targets, plus enough money for the next zone's gate.
func goal_met() -> bool:
	if trees_cut < trees_goal() or planted < plant_goal() or wood_chopped < wood_goal() or oxygen < oxygen_goal():
		return false
	if air_hold < hold_goal():
		return false
	if chap().has("needs_item") and level(String(chap()["needs_item"])) <= 0:
		return false
	for id in chap().get("needs_items", []):
		if level(String(id)) <= 0:
			return false
	return next_chap().is_empty() or money >= gate_price()


## Rocket base (chapter 4): the rocket is built from these parts, in this order.
const ROCKET_PARTS := ["rocket_pad", "rocket_engine", "rocket_tank", "rocket_body", "rocket_capsule", "rocket_fuel"]


func rocket_parts_done() -> int:
	var n := 0
	for id in ROCKET_PARTS:
		if level(id) > 0:
			n += 1
	return n


func rocket_ready() -> bool:
	return rocket_parts_done() == ROCKET_PARTS.size()


# ---------------------------------------------------------------- store

## Returns {price, can_buy, reason, owned, max, oxygen_delta}
func item_info(item_id: String, peer: int) -> Dictionary:
	var def := item_def(item_id)
	var info := {"price": 0.0, "can_buy": false, "reason": "", "owned": 0, "max": 1, "oxygen_delta": 0.0, "metal": 0.0, "costs": {}}
	if def.is_empty():
		info["reason"] = "SHOP_MAXED"
		return info
	var sc := scaling()
	var n := level(item_id)
	if not item_available(item_id):
		info["reason"] = "SHOP_LOCKED_CHAPTER"
		return info
	if def.get("kind", "") == "tool":
		var t := int(def["tier"])
		info["price"] = round(float(Balance.tool_def(t)["price"]) * float(sc["price"]))
		info["owned"] = 1 if tool_tier.get(peer, 0) >= t else 0
		if tool_tier.get(peer, 0) < int(def.get("requires_tier", 0)):
			info["reason"] = "SHOP_NEEDS_PREVIOUS"
		if info["owned"] >= 1:
			info["reason"] = "SHOP_OWNED"
	else:
		info["owned"] = n
		info["max"] = item_max(item_id)
		var price := 0.0
		if def.has("prices"):
			var prices: Array = def["prices"]
			price = round(float(prices[mini(n, prices.size() - 1)]) * float(sc["price"]))
		else:
			price = Balance.price(float(def["base_price"]), n, player_count())
		if def.has("oxygen_per_sec"):
			price = round(price * (1.0 - float(sc["oxygen_device_discount"])))
			info["oxygen_delta"] = float(def["oxygen_per_sec"])
		elif def.has("oxygen_cost"):
			info["oxygen_delta"] = -float(def["oxygen_cost"])
		if item_id == "robot" and n == 0 and bool(sc["free_robot"]):
			price = 0.0
		info["price"] = price
		if n >= info["max"]:
			info["reason"] = "SHOP_MAXED"
		elif def.has("requires") and level(String(def["requires"])) <= 0:
			info["reason"] = String(def.get("requires_key", "SHOP_NEEDS_" + String(def["requires"]).to_upper()))
		elif def.has("oxygen_cost") and machines_blocked():
			info["reason"] = "SHOP_LOCKED_AIR"
	# goods it is built from besides money: metal (grows with each one owned) and fixed "costs"
	var costs := {}
	if def.has("metal_cost"):
		costs["metal"] = round(float(def["metal_cost"]) * pow(1.15, n) * float(sc["price"]))
	var fixed: Dictionary = def.get("costs", {})
	for k in fixed:
		costs[k] = float(costs.get(k, 0.0)) + round(float(fixed[k]) * float(sc["price"]))
	info["costs"] = costs
	info["metal"] = float(costs.get("metal", 0.0))
	var enough := true
	for k in costs:
		if stock(k) < float(costs[k]):
			enough = false
	info["can_buy"] = info["reason"] == "" and money >= float(info["price"]) and enough
	return info


func item_max(item_id: String) -> int:
	var def := item_def(item_id)
	var m := int(def.get("max", 1))
	var by: Dictionary = def.get("max_from_chapter", {})
	for c in by:
		if chapter >= int(c):
			m = maxi(m, int(by[c]))
	return m


## Items appear from their chapter on ("from_chapter").
func item_available(item_id: String) -> bool:
	var def := item_def(item_id)
	if chapter < int(def.get("from_chapter", 1)):
		return false
	if def.has("only_chapter") and chapter != int(def["only_chapter"]):
		return false
	return true


func request_buy(item_id: String) -> void:
	if Net.is_authority():
		_do_buy(item_id, Net.local_id())
	else:
		_rpc_buy.rpc_id(1, item_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_buy(item_id: String) -> void:
	if Net.is_authority():
		_do_buy(item_id, multiplayer.get_remote_sender_id())


func _do_buy(item_id: String, peer: int) -> void:
	var info := item_info(item_id, peer)
	if not info["can_buy"]:
		return
	money -= float(info["price"])
	var costs: Dictionary = info["costs"]
	for k in costs:
		if k == "wood":
			wood -= float(costs[k])
		else:
			products[k] = float(products.get(k, 0.0)) - float(costs[k])
	var def := item_def(item_id)
	if def.get("kind", "") == "tool":
		tool_tier[peer] = int(def["tier"])
		Platform.unlock("iron_axe")
	else:
		owned[item_id] = level(item_id) + 1
		match item_id:
			"robot", "cutter":
				_sync_robot_count()
				Platform.unlock("first_robot")
			"bench", "sawmill", "lumber_factory", "bio_refinery":
				_sync_machines()
			"tree_pod", "tree_dome":
				_sync_pods()
			"tree_farm":
				_unlock_farm(0)
				Platform.unlock("tree_farm")
			"farm_plot":
				_unlock_farm(level("farm_plot"))
			"potted_plant":
				if level(item_id) >= 5:
					Platform.unlock("green_thumb")
	item_bought.emit(item_id, peer)
	check_quests()
	changed.emit()


func _unlock_farm(block: int) -> void:
	for id in trees:
		var t: Dictionary = trees[id]
		if int(t["farm"]) == block and t["locked"]:
			t["locked"] = false
			t["alive"] = true
			_reset_hp(t)
			_emit_regrown(id)


# ---------------------------------------------------------------- selling & machines

func request_sell(product: String) -> void:
	if Net.is_authority():
		_do_sell(product)
	else:
		_rpc_sell.rpc_id(1, product)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_sell(product: String) -> void:
	if Net.is_authority():
		_do_sell(product)


## product = "wood", "plank", "fine_plank" or "all"
func _do_sell(product: String, price_mult := 1.0) -> float:
	var list: Array = SELL_ALL if product == "all" else [product]
	var gained := 0.0
	for p in list:
		var amount := floorf(stock(p))
		if amount <= 0.0:
			continue
		gained += amount * sell_price(p) * price_mult
		if p == "wood":
			wood -= amount
		else:
			products[p] = float(products[p]) - amount
	if gained > 0.0:
		money += gained
		money_earned += gained
		sold.emit(gained)
		check_quests()
		changed.emit()
	return gained


func machine_capacity(index: int) -> float:
	return float(item_def(machines[index]["type"]).get("capacity", 200))


## Put the team's raw wood into machine `index` (as much as fits).
func request_deposit(index: int) -> void:
	if Net.is_authority():
		_do_deposit(index)
	else:
		_rpc_deposit.rpc_id(1, index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_deposit(index: int) -> void:
	if Net.is_authority():
		_do_deposit(index)


func _do_deposit(index: int) -> float:
	if index < 0 or index >= machines.size():
		return 0.0
	var m: Dictionary = machines[index]
	var room := machine_capacity(index) - float(m["queue"])
	var amount := floorf(minf(wood, room))
	if amount <= 0.0:
		return 0.0
	wood -= amount
	m["queue"] = float(m["queue"]) + amount
	changed.emit()
	return amount


func _sync_machines() -> void:
	for type in ["bench", "sawmill", "lumber_factory", "bio_refinery"]:
		var have := 0
		for m in machines:
			if m["type"] == type:
				have += 1
		while have < level(type):
			machines.append({"type": type, "queue": 0.0, "progress": 0.0})
			have += 1


func _simulate_machines(delta: float) -> void:
	# feeders move raw wood from the stock into the emptiest machine
	var feed := level("feeder") * float(item_def("feeder")["units_per_sec"]) * delta
	while feed > 0.0001 and wood >= 1.0 and not machines.is_empty():
		var best := -1
		var best_fill := INF
		for i in machines.size():
			var fill := float(machines[i]["queue"]) / machine_capacity(i)
			if fill < best_fill and float(machines[i]["queue"]) < machine_capacity(i) - 1.0:
				best_fill = fill
				best = i
		if best == -1:
			break
		var step := minf(feed, minf(wood, 1.0))
		machines[best]["queue"] = float(machines[best]["queue"]) + step
		wood -= step
		feed -= step
	# machines turn wood into products, slowed by bad air
	for m in machines:
		if float(m["queue"]) < 1.0:
			m["progress"] = 0.0
			continue
		var def := item_def(m["type"])
		m["progress"] = float(m["progress"]) + delta * chop_mult()
		var per := float(def["seconds_per_unit"])
		while float(m["progress"]) >= per and float(m["queue"]) >= 1.0:
			m["progress"] = float(m["progress"]) - per
			m["queue"] = float(m["queue"]) - 1.0
			var out: String = def["output"]
			products[out] = float(products[out]) + 1.0
			made[out] = float(made[out]) + 1.0
	# sales cart sells finished products automatically
	if level("cart") > 0:
		_cart_timer += delta
		if _cart_timer >= float(item_def("cart")["interval"]):
			_cart_timer = 0.0
			var cut := float(item_def("cart")["price_cut"])
			_do_sell("plank", 1.0 - cut)
			_do_sell("fine_plank", 1.0 - cut)
			_do_sell("beam", 1.0 - cut)
	# salvage drones (rocket base) dig metal out of the scrap on their own
	var drones := level("salvage_drone")
	if drones > 0:
		var m := drones * float(item_def("salvage_drone").get("metal_per_sec", 0.0)) * metal_mult() * chop_mult() * delta
		products["metal"] = float(products["metal"]) + m
		metal_total += m


# ---------------------------------------------------------------- chopping

func request_hit(tree_id: int, from_pos: Vector3) -> void:
	if Net.is_authority():
		_do_hit(tree_id, Net.local_id(), from_pos)
	else:
		_rpc_hit.rpc_id(1, tree_id, from_pos)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hit(tree_id: int, from_pos: Vector3) -> void:
	if Net.is_authority():
		_do_hit(tree_id, multiplayer.get_remote_sender_id(), from_pos)


## robot_power > 0: a robot (or cutting machine) of that hit damage swings, not a player.
func _do_hit(tree_id: int, peer: int, from_pos: Vector3, robot := false, robot_power := 1.0, robot_mult := -1.0) -> void:
	if not running or not trees.has(tree_id):
		return
	var t: Dictionary = trees[tree_id]
	if not t["alive"]:
		return
	if not robot and players.has(peer) and players[peer]["downed"]:
		return
	var conf := tree_conf(t)
	var damage := minf(robot_power if robot else tool_damage(peer), float(t["hp"]))
	if t["kind"] == "scrap":
		_hit_scrap(tree_id, t, damage, peer, from_pos)
		return
	var mult := (robot_mult if robot_mult >= 0.0 else float(item_def("robot").get("wood_mult", 1.0))) if robot else tool_wood_mult(peer)
	mult *= float(conf.get("wood_mult", 1.0))
	var gained := float(Balance.get_value("trees.%s.wood_per_hit" % t["kind"], 1.0)) * damage * mult
	t["hp"] = float(t["hp"]) - damage
	if t["hp"] <= 0.001:
		t["alive"] = false
		if int(t["farm"]) >= 0:
			t["regrow"] = farm_regrow_seconds()
		gained += float(Balance.get_value("trees.%s.fell_bonus" % t["kind"], 0.0)) * mult
		trees_cut += 1
		var sc := seed_chance(int(t["zone"])) if int(t["farm"]) < 0 else 0.0
		if sc > 0.0:
			var found := 0
			var chance := sc * (1.5 if t["kind"] == "big" else 1.0)
			while chance > 0.0:
				if randf() < minf(chance, 1.0):
					found += 1
				chance -= 1.0
			if found > 0:
				seeds += found
				seeds_total += found
				seeds_found.emit(tree_id, found)
				if Net.is_online():
					_rpc_seeds.rpc(tree_id, found)
		var dir: Vector3 = (t["pos"] - from_pos)
		dir.y = 0.0
		if dir.length() < 0.01:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		Platform.unlock("first_tree")
		_emit_hit(tree_id, gained, peer)
		_emit_felled(tree_id, dir)
	else:
		_emit_hit(tree_id, gained, peer)
	wood += gained
	wood_chopped += gained
	check_quests()
	changed.emit()


## Scrap heaps give metal instead of wood (no axe bonus, the magnet helps) and come back later.
func _hit_scrap(tree_id: int, t: Dictionary, damage: float, peer: int, from_pos: Vector3) -> void:
	var magnet := metal_mult()
	var gained := float(Balance.get_value("trees.scrap.metal_per_hit", 1.0)) * damage * magnet
	t["hp"] = float(t["hp"]) - damage
	_emit_hit(tree_id, gained, peer)
	if t["hp"] <= 0.001:
		t["alive"] = false
		t["regrow"] = float(Balance.get_value("trees.scrap.respawn_seconds", 90.0))
		gained += float(Balance.get_value("trees.scrap.fell_bonus", 0.0)) * magnet
		var dir: Vector3 = t["pos"] - from_pos
		dir.y = 0.0
		_emit_felled(tree_id, dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD)
	products["metal"] = float(products["metal"]) + gained
	metal_total += gained
	check_quests()
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_seeds(tree_id: int, amount: int) -> void:
	seeds_found.emit(tree_id, amount)


# ---------------------------------------------------------------- planting (chapter 2+)

func request_plant(index: int) -> void:
	if Net.is_authority():
		_do_plant(index)
	else:
		_rpc_plant.rpc_id(1, index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_plant(index: int) -> void:
	if Net.is_authority():
		_do_plant(index)


func _do_plant(index: int) -> bool:
	if index < 0 or index >= plots.size() or seeds < 1.0:
		return false
	var p: Dictionary = plots[index]
	if int(p["state"]) != 0:
		return false
	seeds -= 1.0
	p["state"] = 1
	p["t"] = grow_seconds()
	planted += 1
	_emit_plot(index)
	check_quests()
	changed.emit()
	return true


func _emit_plot(index: int) -> void:
	plot_changed.emit(index)
	if Net.is_online():
		_rpc_plot.rpc(index, int(plots[index]["state"]))


@rpc("authority", "call_remote", "reliable")
func _rpc_plot(index: int, state: int) -> void:
	if index < plots.size():
		plots[index]["state"] = state
	plot_changed.emit(index)


func _simulate_plots(delta: float) -> void:
	var speed := 1.0 + level("sprinkler") * float(item_def("sprinkler")["grow_speed_per_level"])
	for i in plots.size():
		var p: Dictionary = plots[i]
		if int(p["state"]) != 1:
			continue
		p["t"] = float(p["t"]) - delta * speed * chop_mult()
		if p["t"] <= 0.0:
			p["state"] = 2
			_emit_plot(i)


func _emit_hit(tree_id: int, gained: float, peer: int) -> void:
	tree_hit.emit(tree_id, gained, peer)
	if Net.is_online():
		_rpc_tree_hit.rpc(tree_id, gained, peer)


func _emit_felled(tree_id: int, dir: Vector3) -> void:
	tree_felled.emit(tree_id, dir)
	if Net.is_online():
		_rpc_tree_felled.rpc(tree_id, dir)


func _emit_regrown(tree_id: int) -> void:
	tree_regrown.emit(tree_id)
	if Net.is_online():
		_rpc_tree_regrown.rpc(tree_id)


@rpc("authority", "call_remote", "reliable")
func _rpc_tree_hit(tree_id: int, gained: float, peer: int) -> void:
	tree_hit.emit(tree_id, gained, peer)


@rpc("authority", "call_remote", "reliable")
func _rpc_tree_felled(tree_id: int, dir: Vector3) -> void:
	if trees.has(tree_id):
		trees[tree_id]["alive"] = false
	tree_felled.emit(tree_id, dir)


@rpc("authority", "call_remote", "reliable")
func _rpc_tree_regrown(tree_id: int) -> void:
	if trees.has(tree_id):
		trees[tree_id]["alive"] = true
		trees[tree_id]["locked"] = false
	tree_regrown.emit(tree_id)


func _simulate_regrowth(delta: float) -> void:
	for id in trees:
		var t: Dictionary = trees[id]
		if t["alive"] or t["locked"] or (int(t["farm"]) < 0 and t["kind"] != "scrap"):
			continue
		t["regrow"] = float(t["regrow"]) - delta
		if t["regrow"] <= 0.0:
			t["alive"] = true
			_reset_hp(t)
			_emit_regrown(id)


# ---------------------------------------------------------------- health

func request_damage(peer: int, amount: float) -> void:
	if Net.is_authority():
		_damage(peer, amount)


func _damage(peer: int, amount: float) -> void:
	if not players.has(peer):
		return
	var p: Dictionary = players[peer]
	if p["downed"]:
		return
	p["hp"] = float(p["hp"]) - amount
	if p["hp"] <= 0.0:
		p["hp"] = 0.0
		p["downed"] = true
		p["respawn"] = float(Balance.get_value("oxygen.respawn_seconds", 5.0))
		Platform.unlock("passed_out")
		player_downed.emit(peer)
		var all_down := true
		for other in players.values():
			if not other["downed"]:
				all_down = false
		if all_down:
			oxygen = maxf(oxygen, float(Balance.get_value("oxygen.team_wipe_reset_to", 20.0)))
			team_wiped.emit()


## Co-op: a teammate revives a downed player with an oxygen tank.
func request_revive(target_peer: int) -> void:
	if Net.is_authority():
		_revive(target_peer)
	else:
		_rpc_revive.rpc_id(1, target_peer)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_revive(target_peer: int) -> void:
	if Net.is_authority():
		_revive(target_peer)


func _revive(peer: int) -> void:
	if players.has(peer) and players[peer]["downed"]:
		players[peer]["downed"] = false
		players[peer]["hp"] = max_hp() * 0.5
		player_respawned.emit(peer)


func local_player() -> Dictionary:
	return players.get(Net.local_id(), {"hp": 100.0, "downed": false, "respawn": 0.0})


# ---------------------------------------------------------------- chapter (zones)

func has_next_chapter() -> bool:
	return not next_chap().is_empty()


## Buys the gate into the next zone. Nothing moves: the gate opens, the new area's trees,
## items and quests become available, and everything the team owns stays.
func request_open_gate() -> void:
	if Net.is_authority():
		_open_gate()
	else:
		_rpc_open_gate.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_open_gate() -> void:
	if Net.is_authority():
		_open_gate()


func can_open_gate() -> bool:
	return has_next_chapter() and money >= gate_price() and oxygen >= oxygen_goal()


func _open_gate() -> bool:
	if not can_open_gate():
		return false
	money -= gate_price()
	Platform.unlock("chapter%d" % chapter)
	if min_oxygen >= 30.0:
		Platform.unlock("clean_air")
	begin_chapter(chapter + 1)
	return true


## Items that become available when zone n opens (for the "new area" panel).
func items_unlocked_by(n: int) -> Array:
	var out := []
	for id in Balance.data["items"]:
		var def: Dictionary = Balance.data["items"][id]
		if def.get("kind", "") == "rocket":
			continue  # rocket parts are introduced by the assembly console
		if int(def.get("from_chapter", 1)) == n:
			out.append(id)
		elif Dictionary(def.get("max_from_chapter", {})).has(str(n)):
			out.append(id)
	return out


func begin_chapter(n: int) -> void:
	chapter = n
	trees_cut = 0
	wood_chopped = 0.0
	planted = 0
	quest_index = 0
	money_earned = 0.0
	goal_was_reached = false
	completed = false
	min_oxygen = oxygen
	air_hold = 0.0
	for id in trees:
		var t: Dictionary = trees[id]
		if int(t["farm"]) >= 0 and t["alive"]:
			_reset_hp(t)
	save_now()
	chapter_started.emit(n)
	if Net.is_online():
		_rpc_chapter_started.rpc(n)


@rpc("authority", "call_remote", "reliable")
func _rpc_chapter_started(n: int) -> void:
	chapter = n
	chapter_started.emit(n)


# ---------------------------------------------------------------- quests

func quests() -> Array:
	return Balance.data["quests"].get(str(chapter), [])


## Current quest or {} when all are done.
func current_quest() -> Dictionary:
	var q := quests()
	return q[quest_index] if quest_index < q.size() else {}


func quest_target(q: Dictionary) -> float:
	var t := float(q.get("target", 1))
	if q.get("scales", false):
		t = round(t * float(scaling()["goal"]))
	return t


func quest_progress(q: Dictionary) -> float:
	match String(q.get("type", "")):
		"trees_cut": return float(trees_cut)
		"money_earned": return money_earned
		"made_plank": return float(made["plank"]) + float(made["fine_plank"])
		"planted": return float(planted)
		"farm_workers": return float(farm_workers())
		"seeds": return seeds_total
		"metal": return metal_total
		"made_beam": return float(made["beam"])
		"made_biofuel": return float(made.get("biofuel", 0.0))
		"air_hold": return air_hold
		"wood_chopped": return wood_chopped
		"tool": return float(tool_tier.get(Net.local_id(), 0))
		"oxygen": return oxygen
		"goal": return 1.0 if goal_met() else 0.0
		var t:
			return float(level(t))


func check_quests() -> void:
	if not Net.is_authority():
		return
	var guard := 0
	while guard < 20:
		guard += 1
		var q := current_quest()
		if q.is_empty() or quest_progress(q) < quest_target(q):
			return
		var reward := float(q.get("reward", 0)) * float(scaling()["price"])
		money += reward
		quest_index += 1
		quest_completed.emit(String(q["id"]), reward)
		if Net.is_online():
			_rpc_quest_done.rpc(String(q["id"]), reward)


@rpc("authority", "call_remote", "reliable")
func _rpc_quest_done(quest_id: String, reward: float) -> void:
	quest_completed.emit(quest_id, reward)


# ---------------------------------------------------------------- simulation

func _process(delta: float) -> void:
	if not running or not Net.is_authority():
		return
	simulate(delta)
	_sync_timer += delta
	if _sync_timer >= SYNC_INTERVAL:
		_sync_timer = 0.0
		changed.emit()
		if Net.is_online():
			_rpc_sync.rpc(snapshot())
	_autosave_timer += delta
	if _autosave_timer >= float(Balance.get_value("autosave_seconds", 30.0)):
		_autosave_timer = 0.0
		save_now()
		notify.emit(tr("HUD_SAVED"))


## Pure step, also used by headless tests and the balance simulator.
func simulate(delta: float) -> void:
	elapsed += delta
	last_rate = oxygen_rate()
	last_rate_frame = Engine.get_process_frames()
	oxygen = clampf(oxygen + last_rate * delta, 0.0, 100.0)
	min_oxygen = minf(min_oxygen, oxygen)
	if hold_goal() > 0.0:
		air_hold = air_hold + delta if oxygen >= oxygen_goal() else 0.0
	var t := tier()
	var cap := float(t["max_hp"])
	for peer in players:
		var p: Dictionary = players[peer]
		if p["downed"]:
			p["respawn"] = float(p["respawn"]) - delta
			if p["respawn"] <= 0.0:
				p["downed"] = false
				p["hp"] = cap
				player_respawned.emit(peer)
			continue
		var dps := float(t["damage_per_sec"]) * penalty_left()
		if dps > 0.0:
			_damage(peer, dps * delta)
		elif oxygen >= float(Balance.data["oxygen"]["tiers"][0].get("regen_above", 80.0)):
			p["hp"] = minf(float(p["hp"]) + float(Balance.get_value("oxygen.hp_regen_per_sec", 4.0)) * delta, cap)
		if p["hp"] > cap:
			p["hp"] = cap
	_simulate_robots(delta)
	_simulate_machines(delta)
	_simulate_pods(delta)
	_simulate_regrowth(delta)
	_simulate_plots(delta)
	check_quests()
	if not goal_was_reached and goal_met():
		goal_was_reached = true
		if not has_next_chapter():
			Platform.unlock("chapter%d" % chapter)
		goal_reached.emit()


## Lumberjack robots and (chapter 3) the big cutting machines walk the same way; a cutter
## just hits much harder.
func _sync_robot_count() -> void:
	for kind in ["robot", "cutter"]:
		var have := 0
		for r in robots:
			if bool(r.get("cutter", false)) == (kind == "cutter"):
				have += 1
		while have < level(kind):
			robots.append({"pos": robot_home + Vector3(robots.size() * 0.8, 0, 0), "target": -1, "cooldown": 0.0, "farm": false, "cutter": kind == "cutter"})
			have += 1


func zone_of(p: Vector3) -> int:
	var z := 1
	for s in zone_splits:
		if p.z > float(s):
			z += 1
	return z


## Next point to walk to: straight to the target, or through the gate corridor when the
## target is in another zone.
func _route(from: Vector3, to: Vector3) -> Vector3:
	var zf := zone_of(from)
	var zt := zone_of(to)
	if zone_splits.is_empty() or zf == zt:
		return to
	var north := zt > zf
	var split := float(zone_splits[zf - 1 if north else zf - 2])
	var door := Vector3(0, 0, split)
	var in_corridor := absf(from.x) < 0.8 and absf(from.z - split) < 3.2
	if in_corridor:
		return door + Vector3(0, 0, 3.0 if north else -3.0)
	return door + Vector3(0, 0, -2.5 if north else 2.5)


func _simulate_robots(delta: float) -> void:
	var hit_interval := 1.0 / maxf(robot_hits_per_sec(), 0.01)
	var cdef := item_def("cutter")
	var cut_interval := 1.0 / maxf(float(cdef.get("hits_per_sec", 1.0)) * (robot_hits_per_sec() / maxf(float(item_def("robot")["hits_per_sec"]), 0.01)), 0.01)
	var taken := {}
	var idle_i := 0
	for r in robots:
		var farm: bool = r.get("farm", false)
		if r["target"] != -1 and (not trees.has(r["target"]) or not trees[r["target"]]["alive"]):
			r["target"] = -1
		if r["target"] == -1:
			# idle robots look for work once a second, not every frame (a few hundred trees)
			r["retry"] = float(r.get("retry", 0.0)) - delta
			if r["retry"] <= 0.0:
				r["target"] = _nearest_free_tree(r["pos"], taken, farm)
				if r["target"] == -1:
					r["retry"] = 1.0
		var dest: Vector3
		if r["target"] == -1:
			# nothing to chop: wait at the factory or at home
			var home := farm_home if farm else robot_home
			dest = home + Vector3((idle_i % 4) * 0.9, 0, (idle_i / 4) * 0.9)
			idle_i += 1
			_step_robot(r, _route(r["pos"], dest), delta, 0.05)
			continue
		taken[r["target"]] = true
		var tp: Vector3 = trees[r["target"]]["pos"]
		dest = _route(r["pos"], tp)
		if dest != tp:
			_step_robot(r, dest, delta, 0.05)
			continue
		var to: Vector3 = tp - r["pos"]
		to.y = 0.0
		if to.length() > ROBOT_REACH:
			_step_robot(r, tp, delta, ROBOT_REACH * 0.9)
		else:
			r["cooldown"] = float(r["cooldown"]) - delta
			if r["cooldown"] <= 0.0:
				if r.get("cutter", false):
					r["cooldown"] = cut_interval
					_do_hit(r["target"], 0, r["pos"], true, float(cdef.get("damage", 1.0)), float(cdef.get("wood_mult", 1.0)))
				else:
					r["cooldown"] = hit_interval
					_do_hit(r["target"], 0, r["pos"], true)


func _step_robot(r: Dictionary, dest: Vector3, delta: float, stop: float) -> void:
	var to: Vector3 = dest - r["pos"]
	to.y = 0.0
	var d := to.length()
	if d > stop:
		r["pos"] += to.normalized() * minf(ROBOT_SPEED * delta, d - stop * 0.9)


## Factory robots only chop factory trees; the others only wild trees in opened zones.
func _nearest_free_tree(from: Vector3, taken: Dictionary, farm := false) -> int:
	var best := -1
	var best_d := INF
	for id in trees:
		var t: Dictionary = trees[id]
		if not t["alive"] or taken.has(id) or (int(t["farm"]) >= 0) != farm or t["kind"] == "scrap":
			continue
		if not zone_open(int(t["zone"])):
			continue
		var d := from.distance_squared_to(t["pos"])
		if zone_of(from) != zone_of(t["pos"]):
			d += 900.0  # prefer trees on this side of the gate
		if d < best_d:
			best_d = d
			best = id
	return best


# ---------------------------------------------------------------- sync & save

func snapshot() -> Dictionary:
	var robot_list := []
	for r in robots:
		robot_list.append([r["pos"].x, r["pos"].z, r["target"], r.get("farm", false), r.get("cutter", false)])
	var pod_list := []
	for p in pods:
		pod_list.append([p["type"], p["t"]])
	return {
		"wood": wood, "money": money, "products": products, "made": made, "owned": owned,
		"tool_tier": tool_tier, "oxygen": oxygen, "elapsed": elapsed, "trees_cut": trees_cut,
		"players": players, "robots": robot_list, "machines": machines, "min_oxygen": min_oxygen,
		"quest_index": quest_index, "money_earned": money_earned,
		"seeds": seeds, "seeds_total": seeds_total, "planted": planted, "wood_chopped": wood_chopped,
		"chapter": chapter, "metal_total": metal_total, "air_hold": air_hold, "pods": pod_list,
	}


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync(s: Dictionary) -> void:
	wood = s["wood"]
	money = s["money"]
	products = s["products"]
	made = s["made"]
	owned = s["owned"]
	tool_tier = s["tool_tier"]
	oxygen = s["oxygen"]
	elapsed = s["elapsed"]
	trees_cut = s["trees_cut"]
	players = s["players"]
	machines = s["machines"]
	min_oxygen = s["min_oxygen"]
	quest_index = s["quest_index"]
	money_earned = s["money_earned"]
	seeds = s["seeds"]
	seeds_total = s["seeds_total"]
	planted = s["planted"]
	wood_chopped = s["wood_chopped"]
	robots = []
	chapter = int(s.get("chapter", chapter))
	metal_total = float(s.get("metal_total", 0.0))
	air_hold = float(s.get("air_hold", 0.0))
	for r in s["robots"]:
		robots.append({"pos": Vector3(r[0], 0, r[1]), "target": r[2], "cooldown": 0.0, "farm": bool(r[3]), "cutter": r.size() > 4 and bool(r[4])})
	pods = []
	for p in s.get("pods", []):
		pods.append({"type": String(p[0]), "t": float(p[1])})
	changed.emit()


func to_save() -> Dictionary:
	var felled := []
	var damaged := {}
	for id in trees:
		var t: Dictionary = trees[id]
		if not t["alive"] and not t["locked"] and int(t["farm"]) < 0:
			felled.append(id)
		elif t["alive"] and t["hp"] < t["max_hp"]:
			damaged[str(id)] = t["hp"]
	var my_tool: int = tool_tier.get(Net.local_id(), 0)
	var pos := []
	if player_pos != Vector3.INF:
		pos = [player_pos.x, player_pos.y, player_pos.z, player_yaw]
	return {
		"version": 5, "chapter": chapter, "metal_total": metal_total, "air_hold": air_hold, "seeds": seeds, "seeds_total": seeds_total,
		"planted": planted, "wood_chopped": wood_chopped, "plots": _plot_states(), "wood": wood, "money": money, "products": products,
		"made": made, "owned": owned, "tool": my_tool, "machines": machines,
		"oxygen": oxygen, "min_oxygen": min_oxygen, "elapsed": elapsed, "trees_cut": trees_cut,
		"felled": felled, "damaged": damaged, "completed": completed,
		"quest_index": quest_index, "money_earned": money_earned, "farm_workers": farm_workers(),
		"player": pos,
	}


## Call after the world registered its trees and plots. Saves from before the open map
## (version < 4) keep money, upgrades, tools and quests; the trees start fresh.
func apply_save(d: Dictionary) -> void:
	if d.is_empty():
		return
	var version := int(d.get("version", 1))
	wood = float(d.get("wood", 0.0))
	tool_tier[Net.local_id()] = int(d.get("tool", 0))
	oxygen = float(d.get("oxygen", oxygen))
	min_oxygen = float(d.get("min_oxygen", oxygen))
	elapsed = float(d.get("elapsed", 0.0))
	trees_cut = int(d.get("trees_cut", 0))
	chapter = int(d.get("chapter", 1))
	if version < 2:
		money = wood  # convert the old wood stash into money once
		wood = 0.0
		return
	money = float(d.get("money", 0.0))
	money_earned = float(d.get("money_earned", 0.0))
	quest_index = int(d.get("quest_index", 0))
	var pr: Dictionary = d.get("products", {})
	for k in pr:
		products[k] = float(pr[k])
	var md: Dictionary = d.get("made", {})
	for k in md:
		made[k] = float(md[k])
	var o: Dictionary = d.get("owned", {})
	for k in o:
		if owned.has(k):
			owned[k] = int(o[k])
	if version < 4 and int(o.get("field", 0)) > 0:
		# old buyable fields become the tree factory
		owned["tree_farm"] = 1
		owned["farm_plot"] = mini(int(o["field"]) - 1, item_max("farm_plot"))
	if version < 4 and bool(d.get("completed", false)) and has_next_chapter():
		chapter += 1  # finished chapter 1 in the old game: the park is open
		quest_index = 0
		trees_cut = 0
	machines = []
	for m in d.get("machines", []):
		machines.append({"type": String(m["type"]), "queue": float(m["queue"]), "progress": 0.0})
	if farm_built():
		for i in farm_blocks():
			_unlock_farm(i)
	seeds = float(d.get("seeds", 0.0))
	seeds_total = float(d.get("seeds_total", 0.0))
	planted = int(d.get("planted", 0))
	wood_chopped = float(d.get("wood_chopped", 0.0))
	metal_total = float(d.get("metal_total", 0.0))
	air_hold = float(d.get("air_hold", 0.0))
	var ps: Array = d.get("plots", [])
	for i in mini(ps.size(), plots.size()):
		plots[i]["state"] = int(ps[i][0])
		plots[i]["t"] = float(ps[i][1])
	if version >= 4:
		for id in d.get("felled", []):
			if trees.has(int(id)):
				trees[int(id)]["alive"] = false
		var dmg: Dictionary = d.get("damaged", {})
		for id in dmg:
			if trees.has(int(id)):
				trees[int(id)]["hp"] = float(dmg[id])
		var pp: Array = d.get("player", [])
		if pp.size() == 4:
			player_pos = Vector3(pp[0], pp[1], pp[2])
			player_yaw = pp[3]
	for id in trees:
		if int(trees[id]["farm"]) >= 0 and trees[id]["alive"]:
			_reset_hp(trees[id])
	_sync_robot_count()
	_sync_pods()
	var workers := int(d.get("farm_workers", 0))
	for i in mini(workers, robots.size()):
		robots[i]["farm"] = true
	goal_was_reached = goal_met()


func _plot_states() -> Array:
	var out := []
	for p in plots:
		out.append([int(p["state"]), float(p["t"])])
	return out


func save_now() -> void:
	if Net.is_authority():
		Platform.save_game(slot, to_save())


func dev_toggle_speed() -> void:
	Engine.time_scale = 10.0 if Engine.time_scale < 2.0 else 1.0
