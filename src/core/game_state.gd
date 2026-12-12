extends Node
## The whole simulation of a run: economy, trees, oxygen, health, robots, chapter goal.
## It knows nothing about 3D scenes. The host (or the single-player game) is the only
## one that changes it; other peers call request_* which are forwarded to the host,
## and receive the resulting state through sync. This keeps co-op cheat-free and consistent.

signal changed
signal tree_hit(tree_id: int, wood: float, by_peer: int)
signal tree_felled(tree_id: int, fall_dir: Vector3)
signal player_downed(peer: int)
signal player_respawned(peer: int)
signal team_wiped
signal goal_reached
signal chapter_completed
signal item_bought(item_id: String, peer: int)
signal notify(text: String)
signal quest_completed(quest_id: String, reward: float)

const SYNC_INTERVAL := 0.2
const ROBOT_SPEED := 3.0
const ROBOT_REACH := 1.6

var running := false
var chapter := 1
var slot := "solo"

var wood := 0.0
var owned := {}            # upgrade id -> count (team-wide)
var tool_tier := {}        # peer id -> tool index (personal)
var oxygen := 70.0
var min_oxygen := 70.0
var elapsed := 0.0
var trees_cut := 0
var plants_placed := 0
var goal_was_reached := false
var completed := false
var wood_earned := 0.0
var quest_index := 0

## tree id -> {kind, hp, max_hp, alive, pos: Vector3}
var trees := {}
## peer id -> {hp, downed, respawn}
var players := {}
## [{pos: Vector3, target: int, cooldown: float}]
var robots: Array = []
var robot_home := Vector3.ZERO

var _sync_timer := 0.0
var _autosave_timer := 0.0


# ---------------------------------------------------------------- setup

func new_run(p_slot: String) -> void:
	slot = p_slot
	chapter = 1
	wood = 0.0
	owned = {"sharpen": 0, "robot": 0, "potted_plant": 0}
	tool_tier = {}
	oxygen = float(Balance.get_value("oxygen.start", 70.0))
	min_oxygen = oxygen
	elapsed = 0.0
	trees_cut = 0
	goal_was_reached = false
	completed = false
	wood_earned = 0.0
	quest_index = 0
	trees = {}
	players = {}
	robots = []
	add_player(Net.local_id())
	running = false


## The world registers its trees (same seed on every peer) before the run starts.
func register_tree(id: int, kind: String, pos: Vector3) -> void:
	var def: Dictionary = Balance.get_value("trees." + kind)
	trees[id] = {"kind": kind, "hp": float(def["hp"]), "max_hp": float(def["hp"]), "alive": true, "pos": pos}


func start() -> void:
	_sync_robot_count()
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

func scaling() -> Dictionary:
	return Balance.scaling(player_count())


func tier() -> Dictionary:
	return Balance.oxygen_tier(oxygen)


func tier_name_key() -> String:
	return "TIER_" + String(tier()["id"]).to_upper()


func max_hp() -> float:
	return float(tier()["max_hp"])


func chop_mult() -> float:
	return float(tier()["chop_mult"])


func can_sprint() -> bool:
	return bool(tier()["sprint"])


func machines_blocked() -> bool:
	return bool(tier().get("blocks_machines", false))


func alive_tree_weight() -> float:
	var total := 0.0
	for t in trees.values():
		if t["alive"]:
			total += float(Balance.get_value("trees.%s.oxygen_weight" % t["kind"], 1.0))
	return total


func oxygen_rate() -> float:
	var o: Dictionary = Balance.data["oxygen"]
	var up: Dictionary = Balance.data["upgrades"]
	var produce := alive_tree_weight() * float(o["per_tree"])
	produce += float(owned.get("potted_plant", 0)) * float(up["potted_plant"]["oxygen_per_sec"])
	var consume := float(o["per_player_breath"]) * float(scaling()["breath"])
	consume += float(owned.get("robot", 0)) * float(up["robot"]["oxygen_cost"])
	return produce - consume


func wood_per_hit(peer: int, tree_kind: String) -> float:
	var tool := Balance.tool_def(tool_tier.get(peer, 0))
	var base := float(Balance.get_value("trees.%s.wood_per_hit" % tree_kind, 1.0))
	var sharpen := 1.0 + float(owned.get("sharpen", 0)) * float(Balance.get_value("upgrades.sharpen.wood_mult_per_level", 0.2))
	return base * float(tool["wood_mult"]) * sharpen


func robot_wood_per_hit(tree_kind: String) -> float:
	return float(Balance.get_value("trees.%s.wood_per_hit" % tree_kind, 1.0))


func swing_time(peer: int) -> float:
	return float(Balance.tool_def(tool_tier.get(peer, 0))["swing_time"]) / chop_mult()


func trees_goal() -> int:
	var base := int(Balance.get_value("chapters.1.trees_to_clear", 24))
	return mini(int(round(base * float(scaling()["goal"]))), trees.size())


func oxygen_goal() -> float:
	return float(Balance.get_value("chapters.1.min_oxygen", 50.0))


func goal_met() -> bool:
	return trees_cut >= trees_goal() and oxygen >= oxygen_goal()


# ---------------------------------------------------------------- shop

## Returns {price, can_buy, reason_key, owned, max, oxygen_delta}
func item_info(item_id: String, peer: int) -> Dictionary:
	var info := {"price": 0.0, "can_buy": false, "reason": "", "owned": 0, "max": 1, "oxygen_delta": 0.0}
	var sc := scaling()
	match item_id:
		"iron_axe":
			var tool := Balance.tool_def(1)
			info["price"] = round(float(tool["price"]) * float(sc["price"]))
			info["owned"] = 1 if tool_tier.get(peer, 0) >= 1 else 0
		"sharpen", "robot", "potted_plant":
			var def: Dictionary = Balance.data["upgrades"][item_id]
			var n: int = owned.get(item_id, 0)
			info["owned"] = n
			info["max"] = int(def["max"])
			var price := Balance.price(float(def["base_price"]), n, player_count())
			if item_id == "potted_plant":
				price = round(price * (1.0 - float(sc["oxygen_device_discount"])))
				info["oxygen_delta"] = float(def["oxygen_per_sec"])
			if item_id == "robot":
				info["oxygen_delta"] = -float(def["oxygen_cost"])
				if n == 0 and bool(sc["free_robot"]):
					price = 0.0
			info["price"] = price
	if info["owned"] >= info["max"]:
		info["reason"] = "SHOP_MAXED" if item_id != "iron_axe" else "SHOP_OWNED"
	elif item_id == "robot" and machines_blocked():
		info["reason"] = "SHOP_LOCKED_AIR"
	info["can_buy"] = info["reason"] == "" and wood >= float(info["price"])
	return info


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
	wood -= float(info["price"])
	match item_id:
		"iron_axe":
			tool_tier[peer] = 1
			Platform.unlock("iron_axe")
		"robot":
			owned["robot"] = owned.get("robot", 0) + 1
			_sync_robot_count()
			Platform.unlock("first_robot")
		_:
			owned[item_id] = owned.get(item_id, 0) + 1
			if item_id == "potted_plant" and owned[item_id] >= 5:
				Platform.unlock("green_thumb")
	item_bought.emit(item_id, peer)
	check_quests()
	changed.emit()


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


func _do_hit(tree_id: int, peer: int, from_pos: Vector3, robot := false) -> void:
	if not running or not trees.has(tree_id):
		return
	var t: Dictionary = trees[tree_id]
	if not t["alive"]:
		return
	if not robot and players.has(peer) and players[peer]["downed"]:
		return
	var damage := 1.0 if robot else float(Balance.tool_def(tool_tier.get(peer, 0))["damage"])
	var gained := robot_wood_per_hit(t["kind"]) if robot else wood_per_hit(peer, t["kind"])
	t["hp"] = float(t["hp"]) - damage
	if t["hp"] <= 0.0:
		t["alive"] = false
		gained += float(Balance.get_value("trees.%s.fell_bonus" % t["kind"], 0.0))
		trees_cut += 1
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
	wood_earned += gained
	check_quests()
	changed.emit()


func _emit_hit(tree_id: int, gained: float, peer: int) -> void:
	tree_hit.emit(tree_id, gained, peer)
	if Net.is_online():
		_rpc_tree_hit.rpc(tree_id, gained, peer)


func _emit_felled(tree_id: int, dir: Vector3) -> void:
	tree_felled.emit(tree_id, dir)
	if Net.is_online():
		_rpc_tree_felled.rpc(tree_id, dir)


@rpc("authority", "call_remote", "reliable")
func _rpc_tree_hit(tree_id: int, gained: float, peer: int) -> void:
	tree_hit.emit(tree_id, gained, peer)


@rpc("authority", "call_remote", "reliable")
func _rpc_tree_felled(tree_id: int, dir: Vector3) -> void:
	if trees.has(tree_id):
		trees[tree_id]["alive"] = false
	tree_felled.emit(tree_id, dir)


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


# ---------------------------------------------------------------- chapter

func request_finish_chapter() -> void:
	if Net.is_authority():
		_finish_chapter()
	else:
		_rpc_finish.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_finish() -> void:
	_finish_chapter()


func _finish_chapter() -> void:
	if completed or not goal_met():
		return
	completed = true
	running = false
	Platform.unlock("chapter1")
	if min_oxygen >= 30.0:
		Platform.unlock("clean_air")
	save_now()
	chapter_completed.emit()
	if Net.is_online():
		_rpc_completed.rpc()


@rpc("authority", "call_remote", "reliable")
func _rpc_completed() -> void:
	completed = true
	chapter_completed.emit()


# ---------------------------------------------------------------- quests

func quests() -> Array:
	return Balance.get_value("quests", [])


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
		"wood_earned": return wood_earned
		"tool": return float(tool_tier.get(Net.local_id(), 0))
		"oxygen": return oxygen
		"goal": return 1.0 if goal_met() else 0.0
		var t:
			return float(owned.get(t, 0))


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
		wood += reward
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
	oxygen = clampf(oxygen + oxygen_rate() * delta, 0.0, 100.0)
	min_oxygen = minf(min_oxygen, oxygen)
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
		var dps := float(t["damage_per_sec"])
		if dps > 0.0:
			_damage(peer, dps * delta)
		elif oxygen >= float(Balance.data["oxygen"]["tiers"][0].get("regen_above", 80.0)):
			p["hp"] = minf(float(p["hp"]) + float(Balance.get_value("oxygen.hp_regen_per_sec", 4.0)) * delta, cap)
		if p["hp"] > cap:
			p["hp"] = cap
	_simulate_robots(delta)
	check_quests()
	if not goal_was_reached and goal_met():
		goal_was_reached = true
		goal_reached.emit()


func _sync_robot_count() -> void:
	while robots.size() < owned.get("robot", 0):
		robots.append({"pos": robot_home + Vector3(robots.size() * 0.8, 0, 0), "target": -1, "cooldown": 0.0})


func _simulate_robots(delta: float) -> void:
	var hit_interval := 1.0 / (float(Balance.get_value("upgrades.robot.hits_per_sec", 0.5)) * chop_mult())
	var taken := {}
	for r in robots:
		if r["target"] != -1 and (not trees.has(r["target"]) or not trees[r["target"]]["alive"]):
			r["target"] = -1
		if r["target"] == -1:
			r["target"] = _nearest_free_tree(r["pos"], taken)
		if r["target"] == -1:
			continue
		taken[r["target"]] = true
		var tp: Vector3 = trees[r["target"]]["pos"]
		var to: Vector3 = tp - r["pos"]
		to.y = 0.0
		if to.length() > ROBOT_REACH:
			r["pos"] += to.normalized() * minf(ROBOT_SPEED * delta, to.length() - ROBOT_REACH * 0.9)
		else:
			r["cooldown"] = float(r["cooldown"]) - delta
			if r["cooldown"] <= 0.0:
				r["cooldown"] = hit_interval
				_do_hit(r["target"], 0, r["pos"], true)


func _nearest_free_tree(from: Vector3, taken: Dictionary) -> int:
	var best := -1
	var best_d := INF
	for id in trees:
		var t: Dictionary = trees[id]
		if not t["alive"] or taken.has(id):
			continue
		var d := from.distance_squared_to(t["pos"])
		if d < best_d:
			best_d = d
			best = id
	return best


# ---------------------------------------------------------------- sync & save

func snapshot() -> Dictionary:
	var robot_list := []
	for r in robots:
		robot_list.append([r["pos"].x, r["pos"].z, r["target"]])
	var tree_hp := {}
	for id in trees:
		tree_hp[id] = [trees[id]["hp"], trees[id]["alive"]]
	return {
		"wood": wood, "owned": owned, "tool_tier": tool_tier, "oxygen": oxygen,
		"elapsed": elapsed, "trees_cut": trees_cut, "players": players,
		"robots": robot_list, "trees": tree_hp, "min_oxygen": min_oxygen,
		"quest_index": quest_index, "wood_earned": wood_earned,
	}


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync(s: Dictionary) -> void:
	wood = s["wood"]
	owned = s["owned"]
	tool_tier = s["tool_tier"]
	oxygen = s["oxygen"]
	elapsed = s["elapsed"]
	trees_cut = s["trees_cut"]
	players = s["players"]
	min_oxygen = s["min_oxygen"]
	quest_index = s["quest_index"]
	wood_earned = s["wood_earned"]
	robots = []
	for r in s["robots"]:
		robots.append({"pos": Vector3(r[0], 0, r[1]), "target": r[2], "cooldown": 0.0})
	changed.emit()


func to_save() -> Dictionary:
	var felled := []
	var damaged := {}
	for id in trees:
		if not trees[id]["alive"]:
			felled.append(id)
		elif trees[id]["hp"] < trees[id]["max_hp"]:
			damaged[str(id)] = trees[id]["hp"]
	var my_tool: int = tool_tier.get(Net.local_id(), 0)
	return {
		"version": 1, "chapter": chapter, "wood": wood, "owned": owned, "tool": my_tool,
		"oxygen": oxygen, "min_oxygen": min_oxygen, "elapsed": elapsed, "trees_cut": trees_cut,
		"felled": felled, "damaged": damaged, "completed": completed,
		"quest_index": quest_index, "wood_earned": wood_earned,
	}


## Call after the world registered its trees.
func apply_save(d: Dictionary) -> void:
	if d.is_empty():
		return
	wood = float(d.get("wood", 0.0))
	var o: Dictionary = d.get("owned", {})
	for k in o:
		owned[k] = int(o[k])
	tool_tier[Net.local_id()] = int(d.get("tool", 0))
	oxygen = float(d.get("oxygen", oxygen))
	min_oxygen = float(d.get("min_oxygen", oxygen))
	elapsed = float(d.get("elapsed", 0.0))
	trees_cut = int(d.get("trees_cut", 0))
	quest_index = int(d.get("quest_index", 0))
	wood_earned = float(d.get("wood_earned", wood))
	for id in d.get("felled", []):
		if trees.has(int(id)):
			trees[int(id)]["alive"] = false
	var dmg: Dictionary = d.get("damaged", {})
	for id in dmg:
		if trees.has(int(id)):
			trees[int(id)]["hp"] = float(dmg[id])
	goal_was_reached = goal_met()


func save_now() -> void:
	if Net.is_authority():
		Platform.save_game(slot, to_save())


func dev_toggle_speed() -> void:
	Engine.time_scale = 10.0 if Engine.time_scale < 2.0 else 1.0
