class_name ShopPanel
extends PanelContainer
## The counter's shop. Every item shows its price and its oxygen effect before buying.

signal closed

const ITEMS := [
	{"id": "iron_axe", "branch": "SHOP_BRANCH_TOOLS", "name": "ITEM_IRON_AXE", "desc": "ITEM_IRON_AXE_DESC"},
	{"id": "sharpen", "branch": "SHOP_BRANCH_TOOLS", "name": "ITEM_SHARPEN", "desc": "ITEM_SHARPEN_DESC"},
	{"id": "robot", "branch": "SHOP_BRANCH_WORKERS", "name": "ITEM_ROBOT", "desc": "ITEM_ROBOT_DESC"},
	{"id": "potted_plant", "branch": "SHOP_BRANCH_OXYGEN", "name": "ITEM_PLANT", "desc": "ITEM_PLANT_DESC"},
]

var _rows := {}
var _wood_label: Label


func _ready() -> void:
	theme = UI.theme()
	custom_minimum_size = Vector2(760, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UI.label(tr("SHOP_TITLE"), 36, UI.AMBER))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_wood_label = UI.label("", 26)
	head.add_child(_wood_label)
	v.add_child(head)
	var last_branch := ""
	for item in ITEMS:
		if item["branch"] != last_branch:
			last_branch = item["branch"]
			v.add_child(UI.label(tr(last_branch).to_upper(), 16, Color(0.8, 0.75, 0.65)))
		v.add_child(_make_row(item))
	var close := UI.button(tr("SHOP_CLOSE"), func() -> void: closed.emit())
	v.add_child(close)
	Game.changed.connect(refresh)
	refresh()


func _make_row(item: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.panel(Color(1, 1, 1, 0.07)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var title := UI.label(tr(item["name"]), 24)
	info.add_child(title)
	info.add_child(UI.label(tr(item["desc"]), 16, Color(0.85, 0.82, 0.75)))
	var meta := UI.label("", 16)
	info.add_child(meta)
	var buy := Button.new()
	buy.custom_minimum_size = Vector2(170, 56)
	buy.add_theme_font_size_override("font_size", 22)
	var id: String = item["id"]
	buy.pressed.connect(func() -> void: Game.request_buy(id))
	h.add_child(buy)
	_rows[id] = {"meta": meta, "buy": buy}
	return p


func refresh() -> void:
	if not is_inside_tree():
		return
	_wood_label.text = "%s: %s" % [tr("HUD_WOOD"), Num.fmt(Game.wood)]
	for id in _rows:
		var info := Game.item_info(id, Net.local_id())
		var row: Dictionary = _rows[id]
		var parts := []
		if id == "sharpen":
			parts.append(tr("SHOP_LEVEL") % [info["owned"], info["max"]])
		elif id != "iron_axe":
			parts.append(tr("SHOP_COUNT") % info["owned"])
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
			buy.text = tr("SHOP_FREE") if price <= 0.0 else "%s %s" % [Num.fmt(price), tr("HUD_WOOD").to_lower()]
			buy.disabled = not info["can_buy"]


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("interact") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		closed.emit()
