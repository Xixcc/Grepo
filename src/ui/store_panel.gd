class_name StorePanel
extends PanelContainer
## Market (sell wood/products, automation, machines, oxygen, land) or House (personal upgrades).
## Every row shows its price in money and, for automation, what it actually does.

signal closed

const SECTIONS := {
	"market": ["workers", "machines", "oxygen", "land"],
	"house": ["tools", "body", "trade", "nature"],
}
const ITEM_ORDER := ["iron_axe", "steel_axe", "chainsaw", "sharpen", "boots", "lungs", "haggle", "seed_luck",
	"robot", "robot_upgrade", "feeder", "cart", "bench", "sawmill", "potted_plant", "moss_tank", "sprinkler", "field"]

var store := "market"
var _rows := {}
var _sell_rows := {}
var _money_label: Label


func _init(p_store := "market") -> void:
	store = p_store


func _ready() -> void:
	theme = UI.theme()
	custom_minimum_size = Vector2(860, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UI.label(tr("SHOP_TITLE" if store == "market" else "HOUSE_TITLE"), 36, UI.AMBER))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_money_label = UI.label("", 26, Color(1, 0.9, 0.45))
	head.add_child(_money_label)
	v.add_child(head)
	v.add_child(UI.label(tr("MARKET_INTRO" if store == "market" else "HOUSE_INTRO"), 16, Color(0.85, 0.82, 0.75)))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	if store == "market":
		list.add_child(UI.label(tr("SHOP_BRANCH_SELL").to_upper(), 16, Color(0.8, 0.75, 0.65)))
		for p in Game.PRODUCTS:
			list.add_child(_make_sell_row(p))
		var all := UI.button(tr("SELL_ALL"), func() -> void: Game.request_sell("all"))
		list.add_child(all)
	for section in SECTIONS[store]:
		var ids := []
		for id in ITEM_ORDER:
			var def := Game.item_def(id)
			if def.get("store", "") == store and def.get("section", "") == section and Game.item_available(id):
				ids.append(id)
		if ids.is_empty():
			continue
		list.add_child(UI.label(tr("SHOP_BRANCH_" + section.to_upper()).to_upper(), 16, Color(0.8, 0.75, 0.65)))
		for id in ids:
			list.add_child(_make_row(id))
	var close := UI.button(tr("SHOP_CLOSE"), func() -> void: closed.emit())
	v.add_child(close)
	Game.changed.connect(refresh)
	refresh()


func _row_box() -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.panel(Color(1, 1, 1, 0.07)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	return [p, h, info]


func _make_sell_row(product: String) -> Control:
	var parts := _row_box()
	var info: VBoxContainer = parts[2]
	info.add_child(UI.label(tr("PRODUCT_" + product.to_upper()), 22))
	var meta := UI.label("", 16)
	info.add_child(meta)
	var b := Button.new()
	b.custom_minimum_size = Vector2(190, 50)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func() -> void: Game.request_sell(product))
	parts[1].add_child(b)
	_sell_rows[product] = {"meta": meta, "buy": b}
	return parts[0]


func _make_row(id: String) -> Control:
	var parts := _row_box()
	var info: VBoxContainer = parts[2]
	info.add_child(UI.label(tr("ITEM_" + id.to_upper()), 22))
	var desc := UI.label(tr("ITEM_" + id.to_upper() + "_DESC"), 15, Color(0.85, 0.82, 0.75))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var stats := UI.label("", 15, Color(0.7, 0.9, 1.0))
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(stats)
	var meta := UI.label("", 15)
	info.add_child(meta)
	var buy := Button.new()
	buy.custom_minimum_size = Vector2(190, 56)
	buy.add_theme_font_size_override("font_size", 20)
	buy.pressed.connect(func() -> void: Game.request_buy(id))
	parts[1].add_child(buy)
	_rows[id] = {"meta": meta, "buy": buy, "stats": stats}
	return parts[0]


## What an item actually does, with numbers (automation data the player asked to see).
func _stats(id: String) -> String:
	var d := Game.item_def(id)
	var cur := tr("CURRENCY")
	match id:
		"robot":
			var hps := Game.robot_hits_per_sec()
			var per_min := hps * 60.0 * Game.robot_wood_per_hit("medium")
			return tr("STAT_ROBOT") % [Num.fmt(hps), Num.fmt(per_min)]
		"robot_upgrade":
			return tr("STAT_ROBOT_UP") % [int(float(d["hits_mult_per_level"]) * 100), Num.fmt(Game.robot_hits_per_sec())]
		"moss_tank":
			return tr("STAT_MOSS") % Num.rate(float(d["oxygen_per_sec"]))
		"sprinkler":
			return tr("STAT_SPRINKLER") % [int(float(d["grow_speed_per_level"]) * 100), int(round(Game.grow_seconds()))]
		"seed_luck":
			return tr("STAT_SEED_LUCK") % [int(float(d["chance_per_level"]) * 100), int(round(Game.seed_chance() * 100))]
		"feeder":
			return tr("STAT_FEEDER") % Num.fmt(float(d["units_per_sec"]) * 60.0)
		"cart":
			return tr("STAT_CART") % [int(d["interval"]), int(float(d["price_cut"]) * 100)]
		"bench", "sawmill":
			var out: String = d["output"]
			var per_min := 60.0 / float(d["seconds_per_unit"])
			var gain := (Game.sell_price(out) - Game.sell_price("wood")) * per_min
			return tr("STAT_MACHINE") % [Num.fmt(Game.sell_price("wood")), Num.fmt(Game.sell_price(out)), cur,
				Num.fmt(per_min), Num.fmt(gain), cur, int(d["capacity"])]
		"potted_plant":
			return tr("STAT_PLANT") % Num.rate(float(d["oxygen_per_sec"]))
		"field":
			return tr("STAT_FIELD") % [int(d["trees"]), int(d["regrow_seconds"])]
		"iron_axe", "steel_axe", "chainsaw":
			var t := Balance.tool_def(int(d["tier"]))
			return tr("STAT_AXE") % [Num.fmt(float(t["damage"])), Num.fmt(float(t["wood_mult"]))]
		"sharpen":
			return tr("STAT_SHARPEN") % int(float(d["wood_mult_per_level"]) * 100)
		"boots":
			return tr("STAT_BOOTS") % int(float(d["speed_per_level"]) * 100)
		"lungs":
			return tr("STAT_LUNGS") % int(float(d["penalty_cut_per_level"]) * 100)
		"haggle":
			return tr("STAT_HAGGLE") % int(float(d["sell_bonus_per_level"]) * 100)
	return ""


func refresh() -> void:
	if not is_inside_tree():
		return
	_money_label.text = "%s %s" % [Num.fmt(Game.money), tr("CURRENCY")]
	var cur := tr("CURRENCY")
	for p in _sell_rows:
		var r: Dictionary = _sell_rows[p]
		var amount := floorf(Game.stock(p))
		r["meta"].text = tr("SELL_META") % [Num.fmt(amount), Num.fmt(Game.sell_price(p)), cur]
		r["buy"].text = tr("SELL_FOR") % [Num.fmt(amount * Game.sell_price(p)), cur]
		r["buy"].disabled = amount <= 0.0
	for id in _rows:
		var info := Game.item_info(id, Net.local_id())
		var row: Dictionary = _rows[id]
		row["stats"].text = _stats(id)
		var parts := []
		var def := Game.item_def(id)
		if def.get("kind", "") != "tool":
			if int(info["max"]) > 1:
				parts.append(tr("SHOP_LEVEL") % [info["owned"], info["max"]])
		var delta: float = info["oxygen_delta"]
		if delta != 0.0:
			parts.append(tr("SHOP_OXY_EFFECT") % Num.rate(delta))
		var meta: Label = row["meta"]
		meta.text = "  ·  ".join(parts)
		meta.add_theme_color_override("font_color", UI.RED if delta < 0 else (UI.GREEN if delta > 0 else UI.CREAM))
		var buy: Button = row["buy"]
		if info["reason"] != "":
			buy.text = tr(info["reason"])
			buy.disabled = true
		else:
			var price: float = info["price"]
			buy.text = tr("SHOP_FREE") if price <= 0.0 else "%s %s" % [Num.fmt(price), cur]
			buy.disabled = not info["can_buy"]


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("interact") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		closed.emit()
