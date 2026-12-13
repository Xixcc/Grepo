class_name StorePanel
extends PanelContainer
## Shop window in the light "paper" style: a header with the money, category tabs on the left
## and item cards on the right. Used for the market (selling, automation, machines, oxygen,
## tree factory), the house (personal upgrades) and the tree factory office (robots + upgrades).
## Every card shows what the thing actually does, with numbers.

signal closed

const SECTIONS := {
	"market": ["sell", "workers", "machines", "oxygen", "farm"],
	"house": ["tools", "body", "trade", "nature"],
	"farm": ["farm"],
	"rocket": ["rocket"],
}
const SECTION_ICON := {
	"sell": "coin", "workers": "robot", "machines": "sawmill", "oxygen": "potted_plant", "farm": "tree_farm",
	"tools": "iron_axe", "body": "boots", "trade": "haggle", "nature": "seed_luck", "rocket": "rocket_capsule",
}
const ITEM_ORDER := ["iron_axe", "steel_axe", "chainsaw", "laser_cutter", "plasma_saw", "sharpen", "magnet", "boots", "lungs", "haggle", "seed_luck",
	"robot", "robot_upgrade", "cutter", "salvage_drone", "feeder", "cart", "bench", "sawmill", "lumber_factory", "bio_refinery", "potted_plant", "moss_tank",
	"electrolysis", "algae_reactor", "sprinkler", "tree_farm", "farm_plot", "fertilizer", "tree_pod", "tree_dome",
	"rocket_pad", "rocket_engine", "rocket_tank", "rocket_body", "rocket_capsule", "rocket_fuel"]

var store := "market"
var _section := ""
var _tabs := {}
var _content: VBoxContainer
var _scroll: ScrollContainer
var _money_label: Label
var _rows := {}
var _sell_rows := {}
var _sell_all: Button
var _sell_total: Label
var _farm_labels := {}
var _assign_minus: Button
var _assign_plus: Button
var _rocket_labels := {}


func _init(p_store := "market") -> void:
	store = p_store


func _ready() -> void:
	theme = UI.theme()
	custom_minimum_size = Vector2(1140, 720) if store != "farm" else Vector2(980, 700)
	add_theme_stylebox_override("panel", UI.paper_box(UI.PAPER, 24, Color.TRANSPARENT, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	v.add_child(_build_header())
	var line := ColorRect.new()
	line.color = UI.CARD_LINE
	line.custom_minimum_size.y = 1
	v.add_child(line)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	v.add_child(body)
	var sections := _visible_sections()
	if sections.size() > 1:
		body.add_child(_build_sidebar(sections))
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	_scroll.add_child(margin)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	margin.add_child(_content)
	Game.changed.connect(refresh)
	_show_section(sections[0])


func _visible_sections() -> Array:
	var out := []
	for s in SECTIONS[store]:
		if s == "sell" or not _section_items(s).is_empty():
			out.append(s)
	return out


func _section_items(section: String) -> Array:
	var ids := []
	for id in ITEM_ORDER:
		var def := Game.item_def(id)
		if def.get("section", "") == section and Game.item_available(id):
			if store == "farm" or def.get("store", "") == store:
				ids.append(id)
	if store == "farm":
		ids.append("robot")
	return ids


func _build_header() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 28)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 18)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	m.add_child(h)
	var head_icon: String = {"market": "coin", "house": "boots", "farm": "tree_farm", "rocket": "rocket_capsule"}[store]
	h.add_child(UI.icon(head_icon, 58))
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(titles)
	var key: String = {"market": "SHOP_TITLE", "house": "HOUSE_TITLE", "farm": "FARM_TITLE", "rocket": "ROCKET_TITLE"}[store]
	titles.add_child(UI.ink(tr(key), 30, UI.INK_1, true))
	var intro: String = {"market": "MARKET_INTRO", "house": "HOUSE_INTRO", "farm": "FARM_INTRO", "rocket": "ROCKET_INTRO"}[store]
	var sub := UI.ink(tr(intro), 16, UI.INK_2)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(sub)
	var money := PanelContainer.new()
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money.add_theme_stylebox_override("panel", UI.pad(UI.paper_box(Color("fbe9c2"), 16), 14, 6))
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 8)
	money.add_child(mh)
	mh.add_child(UI.icon("coin", 30))
	_money_label = UI.ink("", 24, Color("8a5a00"), true)
	mh.add_child(_money_label)
	h.add_child(money)
	var close := UI.flat_button("✕", func() -> void: closed.emit())
	close.alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.custom_minimum_size = Vector2(48, 48)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.tooltip_text = tr("SHOP_CLOSE")
	h.add_child(close)
	return m


func _build_sidebar(sections: Array) -> Control:
	var side := PanelContainer.new()
	side.custom_minimum_size.x = 236
	side.add_theme_stylebox_override("panel", UI.pad(UI.paper_box(UI.PAPER_2, 0), 14, 18))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	side.add_child(v)
	for s in sections:
		var b := UI.flat_button(tr("SHOP_BRANCH_" + s.to_upper()), _show_section.bind(s))
		b.icon = UI.icon(SECTION_ICON[s]).texture
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 30)
		b.add_theme_constant_override("h_separation", 12)
		b.custom_minimum_size.y = 52
		v.add_child(b)
		_tabs[s] = b
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	var hint := UI.ink(tr("SHOP_CLOSE_HINT"), 14, UI.INK_2)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	return side


func _show_section(section: String) -> void:
	_section = section
	for s in _tabs:
		UI.set_tab_selected(_tabs[s], s == section)
	for c in _content.get_children():
		c.queue_free()
	_rows.clear()
	_sell_rows.clear()
	_farm_labels.clear()
	_rocket_labels.clear()
	_sell_all = null
	_assign_minus = null
	_assign_plus = null
	_scroll.scroll_vertical = 0
	_content.add_child(UI.ink(tr("SHOP_BRANCH_" + section.to_upper()), 24, UI.INK_1, true))
	var blurb := UI.ink(tr("SHOP_BLURB_" + section.to_upper()), 15, UI.INK_2)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(blurb)
	if store == "farm":
		_content.add_child(_farm_status())
	if store == "rocket":
		_content.add_child(_rocket_status())
	if section == "sell":
		_content.add_child(_sell_all_card())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_content.add_child(grid)
	if section == "sell":
		for p in Game.PRODUCTS:
			if (Game.chapter >= 3 or not p in ["beam", "metal"]) and (Game.chapter >= 4 or p != "biofuel"):
				grid.add_child(_sell_card(p))
	else:
		for id in _section_items(section):
			grid.add_child(_item_card(id))
	refresh()


# ------------------------------------------------------------------ cards

func _card() -> Array:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.x = 380
	p.add_theme_stylebox_override("panel", UI.pad(UI.paper_box(UI.CARD, 16, UI.CARD_LINE, 6), 16, 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	return [p, h, info]


func _item_card(id: String) -> Control:
	var parts := _card()
	var h: HBoxContainer = parts[1]
	var info: VBoxContainer = parts[2]
	var ic := UI.icon(id, 64)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	h.add_child(info)
	info.add_child(UI.ink(tr("ITEM_" + id.to_upper()), 20, UI.INK_1, true))
	var desc := UI.ink(tr("ITEM_" + id.to_upper() + "_DESC"), 15, UI.INK_2)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	var lvl := UI.pill("", Color("efe7d8"), UI.INK_2)
	var oxy := UI.pill("", Color("dff3e4"), UI.ACCENT)
	chips.add_child(lvl)
	chips.add_child(oxy)
	info.add_child(chips)
	var stats := UI.ink("", 14, UI.SKY)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(stats)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(spacer)
	var bottom := HBoxContainer.new()
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	var buy := UI.action_button("", func() -> void: Game.request_buy(id))
	buy.custom_minimum_size = Vector2(176, 46)
	bottom.add_child(buy)
	info.add_child(bottom)
	_rows[id] = {"lvl": lvl, "oxy": oxy, "stats": stats, "buy": buy}
	return parts[0]


func _sell_card(product: String) -> Control:
	var parts := _card()
	var h: HBoxContainer = parts[1]
	var info: VBoxContainer = parts[2]
	h.add_child(UI.icon(product, 64))
	h.add_child(info)
	info.add_child(UI.ink(tr("PRODUCT_" + product.to_upper()), 20, UI.INK_1, true))
	var meta := UI.ink("", 15, UI.INK_2)
	info.add_child(meta)
	var b := UI.action_button("", func() -> void: Game.request_sell(product), UI.GOLD.darkened(0.08))
	b.custom_minimum_size = Vector2(176, 46)
	var row := HBoxContainer.new()
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	row.add_child(b)
	info.add_child(row)
	_sell_rows[product] = {"meta": meta, "buy": b}
	return parts[0]


func _sell_all_card() -> Control:
	var parts := _card()
	var h: HBoxContainer = parts[1]
	(parts[0] as PanelContainer).add_theme_stylebox_override("panel", UI.pad(UI.paper_box(Color("fdf3dc"), 16, Color("efd8a6"), 6), 18, 14))
	h.add_child(UI.icon("coin", 56))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.ink(tr("SELL_ALL"), 20, UI.INK_1, true))
	_sell_total = UI.ink("", 15, UI.INK_2)
	v.add_child(_sell_total)
	h.add_child(v)
	_sell_all = UI.action_button(tr("SELL_ALL"), func() -> void: Game.request_sell("all"), UI.GOLD.darkened(0.08))
	_sell_all.custom_minimum_size = Vector2(200, 50)
	_sell_all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_sell_all)
	return parts[0]


## Tree factory office: live numbers and the robot assignment control.
func _farm_status() -> Control:
	var parts := _card()
	var h: HBoxContainer = parts[1]
	(parts[0] as PanelContainer).add_theme_stylebox_override("panel", UI.pad(UI.paper_box(Color("eef7ea"), 18, Color("cfe5c6"), 6), 20, 16))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(grid)
	for k in ["FARM_READY", "FARM_REGROW", "FARM_OUTPUT", "FARM_IDLE", "FARM_PODS"]:
		grid.add_child(UI.ink(tr(k), 16, UI.INK_2))
		var val := UI.ink("", 17, UI.INK_1, true)
		grid.add_child(val)
		_farm_labels[k] = val
	var assign := VBoxContainer.new()
	assign.add_theme_constant_override("separation", 6)
	h.add_child(assign)
	var title := UI.ink(tr("FARM_WORKERS"), 16, UI.INK_2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	assign.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	assign.add_child(row)
	_assign_minus = UI.action_button("−", func() -> void: Game.request_assign(-1), Color("b98a5a"))
	_assign_minus.custom_minimum_size = Vector2(54, 54)
	row.add_child(_assign_minus)
	var count := UI.ink("", 36, UI.INK_1, true)
	count.custom_minimum_size.x = 64
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(count)
	_farm_labels["count"] = count
	_assign_plus = UI.action_button("+", func() -> void: Game.request_assign(1))
	_assign_plus.custom_minimum_size = Vector2(54, 54)
	row.add_child(_assign_plus)
	return parts[0]


## Rocket assembly: how far the rocket is, and the launch button (Part 2).
func _rocket_status() -> Control:
	var parts := _card()
	var h: HBoxContainer = parts[1]
	(parts[0] as PanelContainer).add_theme_stylebox_override("panel", UI.pad(UI.paper_box(Color("e8eef8"), 18, Color("c9d6ea"), 6), 20, 16))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	h.add_child(v)
	var head := UI.ink("", 20, UI.INK_1, true)
	v.add_child(head)
	var bar := UI.bar(Color(0.35, 0.55, 0.9), 18.0)
	bar.max_value = Game.ROCKET_PARTS.size()
	v.add_child(bar)
	var stock := UI.ink("", 15, UI.INK_2)
	stock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(stock)
	var launch := UI.action_button(tr("ROCKET_LAUNCH_SOON"), func() -> void: pass, Color("5b7fbf"))
	launch.custom_minimum_size = Vector2(230, 56)
	launch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	launch.disabled = true
	launch.tooltip_text = tr("ROCKET_LAUNCH_TIP")
	h.add_child(launch)
	_rocket_labels = {"head": head, "bar": bar, "stock": stock, "launch": launch}
	return parts[0]


## What an item actually does, with numbers (automation data the player asked to see).
func _stats(id: String) -> String:
	var d := Game.item_def(id)
	var cur := tr("CURRENCY")
	var me := Net.local_id()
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
			return tr("STAT_SEED_LUCK") % [int(float(d["chance_per_level"]) * 100), int(round(Game.seed_chance(2) * 100))]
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
		"electrolysis":
			return tr("STAT_ELECTRO") % [Num.rate(float(d["oxygen_per_sec"])), Num.fmt(Game.stock("metal"))]
		"lumber_factory":
			var per_min := 60.0 / float(d["seconds_per_unit"])
			var gain := (Game.sell_price("beam") - Game.sell_price("wood")) * per_min
			return tr("STAT_MACHINE") % [Num.fmt(Game.sell_price("wood")), Num.fmt(Game.sell_price("beam")), cur,
				Num.fmt(per_min), Num.fmt(gain), cur, int(d["capacity"])]
		"cutter":
			var hps := float(d["hits_per_sec"])
			return tr("STAT_CUTTER") % [Num.fmt(float(d["damage"])), Num.fmt(hps), Num.fmt(Game.robot_hits_per_sec())]
		"magnet":
			return tr("STAT_MAGNET") % [int(float(d["metal_mult_per_level"]) * 100), Num.fmt(Game.metal_per_hit(me))]
		"tree_farm":
			return tr("STAT_FARM") % [int(d["trees"]), int(d["regrow_seconds"])]
		"farm_plot":
			return tr("STAT_FARM_PLOT") % [int(d["trees"]), Game.farm_tree_count()]
		"fertilizer":
			return tr("STAT_FERTILIZER") % [int(float(d["regrow_speed_per_level"]) * 100), int(round(Game.farm_regrow_seconds()))]
		"tree_pod", "tree_dome":
			var cyc := Game.pod_cycle_seconds(id)
			return tr("STAT_POD") % [int(round(cyc)), Num.fmt(Game.pod_yield(id)), Num.fmt(Game.pod_yield(id) * 60.0 / cyc), Game.pod_indices(id).size()]
		"salvage_drone":
			var per := float(d.get("metal_per_sec", 0.0)) * Game.metal_mult()
			return tr("STAT_DRONE") % [Num.fmt(per), Num.fmt(per * Game.level("salvage_drone"))]
		"algae_reactor":
			return tr("STAT_ELECTRO") % [Num.rate(float(d["oxygen_per_sec"])), Num.fmt(Game.stock("metal"))]
		"bio_refinery":
			var per_min := 60.0 / float(d["seconds_per_unit"])
			return tr("STAT_REFINERY") % [Num.fmt(per_min), int(d["capacity"]), Num.fmt(Game.stock("biofuel"))]
		"rocket_pad", "rocket_engine", "rocket_tank", "rocket_body", "rocket_capsule", "rocket_fuel":
			return tr("STAT_ROCKET_PART") % [Game.ROCKET_PARTS.find(id) + 1, Game.ROCKET_PARTS.size()]
		"iron_axe", "steel_axe", "chainsaw", "laser_cutter", "plasma_saw":
			var t := Balance.tool_def(int(d["tier"]))
			var now := Game.wood_per_tree(me, "medium")
			var sharpen := 1.0 + Game.level("sharpen") * float(Game.item_def("sharpen")["wood_mult_per_level"])
			var then := now / Game.tool_wood_mult(me) * float(t["wood_mult"]) * sharpen
			return tr("STAT_AXE") % [Num.fmt(float(t["damage"])), Num.fmt(Game.tool_damage(me)), Num.fmt(then), Num.fmt(now)]
		"sharpen":
			return tr("STAT_SHARPEN") % [int(float(d["wood_mult_per_level"]) * 100), Num.fmt(Game.wood_per_tree(me, "medium"))]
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
	var cur := tr("CURRENCY")
	_money_label.text = Num.fmt(Game.money)
	var total := 0.0
	for p in _sell_rows:
		var r: Dictionary = _sell_rows[p]
		var amount := floorf(Game.stock(p))
		total += amount * Game.sell_price(p)
		r["meta"].text = tr("SELL_META") % [Num.fmt(amount), Num.fmt(Game.sell_price(p)), cur]
		r["buy"].text = tr("SELL_FOR") % [Num.fmt(amount * Game.sell_price(p)), cur]
		r["buy"].disabled = amount <= 0.0
	if _sell_all:
		_sell_total.text = tr("SELL_ALL_VALUE") % [Num.fmt(total), cur]
		_sell_all.disabled = total <= 0.0
	if _farm_labels.has("count"):
		_farm_labels["count"].text = str(Game.farm_workers())
		_farm_labels["FARM_READY"].text = "%d / %d" % [Game.farm_trees_ready(), Game.farm_tree_count()]
		_farm_labels["FARM_REGROW"].text = tr("UNIT_SECONDS") % int(round(Game.farm_regrow_seconds()))
		_farm_labels["FARM_OUTPUT"].text = tr("FARM_PER_MIN") % Num.fmt(Game.farm_wood_per_min())
		_farm_labels["FARM_IDLE"].text = str(Game.robots.size() - Game.farm_workers())
		_assign_minus.disabled = Game.farm_workers() == 0
		_assign_plus.disabled = not Game.farm_built() or Game.farm_workers() >= Game.robots.size()
		_farm_labels["FARM_PODS"].text = tr("FARM_PODS_VALUE") % [Game.pods.size(), Num.fmt(Game.pod_wood_per_min())]
	if _rocket_labels.has("head"):
		var done := Game.rocket_parts_done()
		_rocket_labels["head"].text = tr("ROCKET_READY") if Game.rocket_ready() else tr("ROCKET_PROGRESS") % [done, Game.ROCKET_PARTS.size()]
		_rocket_labels["bar"].value = done
		_rocket_labels["stock"].text = tr("ROCKET_STOCK") % [Num.fmt(floorf(Game.stock("metal"))), Num.fmt(floorf(Game.stock("biofuel")))]
	for id in _rows:
		var info := Game.item_info(id, Net.local_id())
		var row: Dictionary = _rows[id]
		row["stats"].text = _stats(id)
		var def := Game.item_def(id)
		var lvl_text := ""
		if def.get("kind", "") != "tool" and int(info["max"]) > 1:
			lvl_text = tr("SHOP_LEVEL") % [info["owned"], info["max"]]
		UI.set_pill(row["lvl"], lvl_text, Color("efe7d8"), UI.INK_2)
		var delta: float = info["oxygen_delta"]
		var oxy_text: String = tr("SHOP_OXY_EFFECT") % Num.rate(delta) if delta != 0.0 else ""
		UI.set_pill(row["oxy"], oxy_text, Color("dff3e4") if delta > 0 else Color("fbe1dc"), UI.ACCENT if delta > 0 else Color("c4473a"))
		var buy: Button = row["buy"]
		if info["reason"] != "":
			buy.text = tr(info["reason"])
			buy.disabled = true
		else:
			var price: float = info["price"]
			buy.text = tr("SHOP_FREE") if price <= 0.0 else "%s %s" % [Num.fmt(price), cur]
			var costs: Dictionary = info["costs"]
			for k in costs:
				buy.text += "  +  " + Num.fmt(float(costs[k])) + " " + tr("PRODUCT_" + String(k).to_upper())
			buy.disabled = not info["can_buy"]


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("interact") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		closed.emit()
