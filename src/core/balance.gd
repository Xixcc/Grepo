extends Node
## Loads data/balance.json. Every price and coefficient in the game comes from here,
## so balancing never touches gameplay code.

const PATH := "res://data/balance.json"

var data: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("balance.json missing")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		data = parsed
	else:
		push_error("balance.json is not valid JSON")


func get_value(path: String, default: Variant = null) -> Variant:
	var cur: Variant = data
	for key in path.split("."):
		if cur is Dictionary and cur.has(key):
			cur = cur[key]
		elif cur is Array and key.is_valid_int() and int(key) < cur.size():
			cur = cur[int(key)]
		else:
			return default
	return cur


func scaling(player_count: int) -> Dictionary:
	var key := str(clampi(player_count, 1, 4))
	return data["player_scaling"][key]


## Exponential incremental price curve: base * growth^owned * player price scaling.
func price(base: float, owned: int, player_count: int) -> float:
	var growth: float = data.get("price_growth", 1.15)
	return round(base * pow(growth, owned) * float(scaling(player_count)["price"]))


func oxygen_tier(oxygen: float) -> Dictionary:
	for tier in data["oxygen"]["tiers"]:
		if oxygen >= float(tier["min"]):
			return tier
	return data["oxygen"]["tiers"][-1]


func tool_def(index: int) -> Dictionary:
	var tools: Array = data["tools"]
	return tools[clampi(index, 0, tools.size() - 1)]
