extends CanvasLayer
## In-game HUD: oxygen (biggest element), health, wood, goal, crosshair info,
## toasts, low-oxygen vignette, plus shop / pause / settings / chapter-complete overlays.

const AIR_SHADER := """
shader_type canvas_item;
// Bad-air post effect: wobbling view, colour fringes, sickly tint, heartbeat vignette.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float bad = 0.0;    // 0 = fine, 1 = toxic
uniform float toxic = 0.0;  // extra red pulse when hurting
uniform float pulse = 0.0;  // heartbeat 0..1
void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME;
	uv += vec2(sin(uv.y * 9.0 + t * 1.7), cos(uv.x * 7.0 + t * 1.3)) * 0.006 * bad;
	vec2 dir = (uv - 0.5) * 0.018 * bad;
	vec3 col = vec3(texture(screen, uv + dir).r, texture(screen, uv).g, texture(screen, uv - dir).b);
	// soft blur by mixing a lower mip
	col = mix(col, textureLod(screen, uv, 2.5).rgb, bad * 0.45);
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	vec3 sick = vec3(l) * vec3(0.92, 1.0, 0.62);
	col = mix(col, sick, bad * 0.75);
	float d = length(SCREEN_UV - 0.5);
	float edge = smoothstep(0.2 - pulse * 0.06 * bad, 0.75, d);
	col *= 1.0 - edge * bad * (0.8 + pulse * 0.2);
	col = mix(col, vec3(0.45, 0.03, 0.02), edge * toxic * (0.4 + pulse * 0.4));
	COLOR = vec4(col, 1.0);
}
"""

var player: Player
var _oxy_bar: ProgressBar
var _oxy_value: Label
var _oxy_rate: Label
var _oxy_tier: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _wood: Label
var _goal: Label
var _goal_trees: Label
var _look: Label
var _toasts: VBoxContainer
var _vignette: ColorRect
var _vig_mat: ShaderMaterial
var _damage_flash: ColorRect
var _downed: Label
var _hint: Label
var _modal: Control
var _modal_holder: CenterContainer
var _dim: ColorRect
var _shop: StorePanel
var _goods: Label
var _beat := 0.0
var _sprint_warned := false
var _quest_panel: PanelContainer
var _quest_head: Label
var _quest_text: Label
var _quest_bar: ProgressBar
var _quest_count: Label
var _quest_reward: Label
var _idle_check := 20.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	add_child(root)

	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = AIR_SHADER
	_vig_mat = ShaderMaterial.new()
	_vig_mat.shader = sh
	_vignette.material = _vig_mat
	root.add_child(_vignette)

	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.color = Color(0.9, 0.1, 0.05, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_damage_flash)

	# --- oxygen + health, top-left
	var oxy_panel := PanelContainer.new()
	oxy_panel.position = Vector2(24, 24)
	oxy_panel.custom_minimum_size = Vector2(420, 0)
	root.add_child(oxy_panel)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 6)
	oxy_panel.add_child(ov)
	var oh := HBoxContainer.new()
	ov.add_child(oh)
	oh.add_child(UI.label("O₂  " + tr("HUD_OXYGEN").to_upper(), 20, Color(0.75, 0.9, 1.0)))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oh.add_child(sp)
	_oxy_rate = UI.label("", 20)
	oh.add_child(_oxy_rate)
	var obar_row := HBoxContainer.new()
	obar_row.add_theme_constant_override("separation", 12)
	ov.add_child(obar_row)
	_oxy_bar = UI.bar(Color(0.4, 0.8, 1.0), 30.0)
	_oxy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_oxy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	obar_row.add_child(_oxy_bar)
	_oxy_value = UI.label("", 34)
	_oxy_value.custom_minimum_size.x = 80
	_oxy_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	obar_row.add_child(_oxy_value)
	_oxy_tier = UI.label("", 18)
	ov.add_child(_oxy_tier)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	ov.add_child(hh)
	hh.add_child(UI.label("♥", 20, UI.RED))
	_hp_bar = UI.bar(UI.RED, 14.0)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(_hp_bar)
	_hp_label = UI.label("", 16)
	_hp_label.custom_minimum_size.x = 80
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hh.add_child(_hp_label)

	# --- current quest, under the oxygen panel
	_quest_panel = PanelContainer.new()
	_quest_panel.position = Vector2(24, 214)
	_quest_panel.custom_minimum_size = Vector2(420, 0)
	root.add_child(_quest_panel)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	_quest_panel.add_child(qv)
	_quest_head = UI.label("", 15, UI.AMBER)
	qv.add_child(_quest_head)
	_quest_text = UI.label("", 20)
	_quest_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qv.add_child(_quest_text)
	var qh := HBoxContainer.new()
	qh.add_theme_constant_override("separation", 10)
	qv.add_child(qh)
	_quest_bar = UI.bar(UI.AMBER, 10.0)
	_quest_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	qh.add_child(_quest_bar)
	_quest_count = UI.label("", 16)
	qh.add_child(_quest_count)
	_quest_reward = UI.label("", 15, Color(1, 0.92, 0.6))
	qv.add_child(_quest_reward)

	# --- wood, top-right
	var wood_panel := PanelContainer.new()
	wood_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	wood_panel.position = Vector2(-24, 24)
	wood_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(wood_panel)
	var wv := VBoxContainer.new()
	wood_panel.add_child(wv)
	var money_title := UI.label(tr("CURRENCY_NAME").to_upper(), 16, Color(0.95, 0.85, 0.5))
	money_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(money_title)
	_wood = UI.label("0", 44, Color(1, 0.88, 0.4))
	_wood.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(_wood)
	_goods = UI.label("", 16, Color(0.95, 0.82, 0.65))
	_goods.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wv.add_child(_goods)

	# --- goal, top-center
	var goal_box := VBoxContainer.new()
	goal_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	goal_box.position = Vector2(-330, 24)
	goal_box.custom_minimum_size = Vector2(660, 0)
	goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(goal_box)
	_goal = UI.outlined(UI.label("", 20))
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_box.add_child(_goal)
	_goal_trees = UI.outlined(UI.label("", 18, Color(0.85, 1.0, 0.8)))
	_goal_trees.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_box.add_child(_goal_trees)

	# --- crosshair + look info
	var cross := UI.outlined(UI.label("+", 28))
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-8, -22)
	root.add_child(cross)
	_look = UI.outlined(UI.label("", 20))
	_look.set_anchors_preset(Control.PRESET_CENTER)
	_look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_look.position = Vector2(-300, 34)
	_look.custom_minimum_size = Vector2(600, 0)
	root.add_child(_look)

	# --- toasts, right side
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_toasts.position = Vector2(-444, -60)
	_toasts.custom_minimum_size = Vector2(420, 0)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)

	# --- controls hint, bottom
	_hint = UI.outlined(UI.label(tr("CONTROLS_HINT"), 18))
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-450, -48)
	_hint.custom_minimum_size = Vector2(900, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_hint)
	var tw := create_tween()
	tw.tween_interval(25.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 2.0)

	# --- downed overlay
	_downed = UI.outlined(UI.label("", 30, UI.CREAM), 8)
	_downed.set_anchors_preset(Control.PRESET_CENTER)
	_downed.position = Vector2(-400, -120)
	_downed.custom_minimum_size = Vector2(800, 0)
	_downed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_downed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_downed)

	# --- modal layer (shop, pause, settings, chapter complete)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0, 0, 0, 0.45)
	_dim.visible = false
	root.add_child(_dim)
	_modal_holder = CenterContainer.new()
	_modal_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_modal_holder)

	Platform.achievement_unlocked.connect(func(id: String) -> void:
		toast("🏆 " + tr("ACH_UNLOCKED") % tr(Platform.ACHIEVEMENTS[id]), UI.AMBER))
	Game.notify.connect(func(t: String) -> void: toast(t, Color(0.8, 0.8, 0.8)))
	Game.goal_reached.connect(func() -> void: toast(tr("HUD_GOAL_DONE") if Game.has_next_chapter() else tr("HUD_GOAL_DONE_%d" % Game.chapter), UI.GREEN))
	Game.chapter_started.connect(_show_zone_opened)
	Game.seeds_found.connect(func(_id: int, n: int) -> void: toast(tr("HUD_SEEDS_FOUND") % n, Color(0.75, 1.0, 0.55)))
	Game.quest_completed.connect(_on_quest_completed)


func bind(p: Player) -> void:
	player = p
	player.look_target_changed.connect(func(t: String) -> void: _look.text = t)


var _bar_col := Color(0, 0, 0, 0)


## Sets a label's font colour only when it changes (an override every frame makes the label
## redo its theme and redraw each frame).
func _font_color(l: Label, col: Color) -> void:
	if l.get_meta("font_col", Color(0, 0, 0, 0)) != col:
		l.set_meta("font_col", col)
		l.add_theme_color_override("font_color", col)


func _process(delta: float) -> void:
	var o := Game.oxygen
	_oxy_bar.value = o
	_oxy_value.text = "%d%%" % int(round(o))
	var rate := Game.shown_oxygen_rate()
	_oxy_rate.text = Num.rate(rate) + tr("HUD_PER_SEC")
	_font_color(_oxy_rate, UI.GREEN if rate >= 0.0 else UI.RED)
	var tier_col := Color(0.4, 0.8, 1.0) if o >= 60 else (UI.AMBER if o >= 30 else (Color(1.0, 0.5, 0.25) if o >= 10 else UI.RED))
	if tier_col != _bar_col:
		_bar_col = tier_col
		UI.set_bar_color(_oxy_bar, tier_col)
	var speed := int(round(Game.move_mult() * 100.0))
	_oxy_tier.text = tr(Game.tier_name_key()) + ("" if speed >= 100 else "  ·  " + tr("HUD_SPEED") % speed)
	_font_color(_oxy_tier, tier_col)
	var me := Game.local_player()
	_hp_bar.max_value = 100.0
	_hp_bar.value = me["hp"]
	_hp_label.text = "%d / %d" % [int(me["hp"]), int(Game.max_hp())]
	_wood.text = Num.fmt(Game.money)
	_goods.text = "%s %s  ·  %s %s  ·  %s %s" % [tr("PRODUCT_WOOD"), Num.fmt(floorf(Game.wood)),
		tr("PRODUCT_PLANK"), Num.fmt(Game.products["plank"]), tr("PRODUCT_FINE_PLANK"), Num.fmt(Game.products["fine_plank"])]
	if Game.chapter >= 2:
		_goods.text += "  ·  %s %s" % [tr("PRODUCT_SEED"), Num.fmt(floorf(Game.seeds))]
	if Game.chapter >= 3:
		_goods.text += "\n%s %s  ·  %s %s" % [tr("PRODUCT_BEAM"), Num.fmt(floorf(Game.products["beam"])), tr("PRODUCT_METAL"), Num.fmt(floorf(Game.products["metal"]))]
	if Game.chapter >= 4:
		_goods.text += "  ·  %s %s" % [tr("PRODUCT_BIOFUEL"), Num.fmt(floorf(Game.products["biofuel"]))]
	var cur := tr("CURRENCY")
	if Game.goal_met():
		_goal.text = tr("HUD_GATE_READY_%d" % Game.chapter) if Game.has_next_chapter() else tr("HUD_GOAL_DONE_%d" % Game.chapter)
		_font_color(_goal, UI.GREEN)
	elif Game.chapter == 1:
		_goal.text = tr("HUD_GOAL_1") % [Num.fmt(Game.gate_price()), cur, int(Game.oxygen_goal())]
		_font_color(_goal, UI.CREAM)
	elif Game.chapter == 3:
		_goal.text = tr("HUD_GOAL_3") % [Num.fmt(Game.wood_goal()), int(Game.oxygen_goal()), int(Game.hold_goal() / 60.0)]
		_font_color(_goal, UI.CREAM)
	elif Game.chapter == 4:
		_goal.text = tr("HUD_GOAL_4") % int(Game.oxygen_goal())
		_font_color(_goal, UI.CREAM)
	else:
		_goal.text = tr("HUD_GOAL_%d" % Game.chapter) % [Game.plant_goal(), Num.fmt(Game.wood_goal()), int(Game.oxygen_goal())]
		_font_color(_goal, UI.CREAM)
	if Game.chapter == 3:
		var hold := int(minf(Game.air_hold, Game.hold_goal()))
		var built := Game.level("lumber_factory") > 0
		_goal_trees.text = tr("HUD_CITY_PROGRESS") % ["✔" if built else "✘", Num.fmt(minf(floorf(Game.wood_chopped), Game.wood_goal())), Num.fmt(Game.wood_goal()),
			"%d:%02d" % [hold / 60, hold % 60], "%d:%02d" % [int(Game.hold_goal()) / 60, int(Game.hold_goal()) % 60]]
		if Game.has_next_chapter():
			_goal_trees.text += "  ·  " + tr("HUD_GATE_PROGRESS") % [Num.fmt(minf(Game.money, Game.gate_price())), Num.fmt(Game.gate_price()), cur]
	elif Game.chapter == 4:
		_goal_trees.text = tr("HUD_ROCKET_PROGRESS") % [Game.rocket_parts_done(), Game.ROCKET_PARTS.size(), int(Game.oxygen), int(Game.oxygen_goal())]
	elif Game.chapter == 1:
		_goal_trees.text = tr("HUD_GATE_PROGRESS") % [Num.fmt(minf(Game.money, Game.gate_price())), Num.fmt(Game.gate_price()), cur]
	else:
		_goal_trees.text = tr("HUD_PARK_PROGRESS") % [mini(Game.planted, Game.plant_goal()), Game.plant_goal(),
			Num.fmt(minf(floorf(Game.wood_chopped), Game.wood_goal())), Num.fmt(Game.wood_goal())]
		if Game.has_next_chapter():
			_goal_trees.text += "  ·  " + tr("HUD_GATE_PROGRESS") % [Num.fmt(minf(Game.money, Game.gate_price())), Num.fmt(Game.gate_price()), cur]
	_idle_check -= delta
	if _idle_check <= 0.0:
		_idle_check = 45.0
		if Game.robots.size() > Game.farm_workers() and Game.wild_trees_left() == 0:
			toast(tr("HUD_ROBOTS_IDLE"), UI.AMBER)
	_update_quest()
	var bad := clampf((60.0 - o) / 50.0, 0.0, 1.0)
	_beat += delta * lerpf(1.1, 2.6, bad)
	var pulse := pow(maxf(sin(_beat * TAU), 0.0), 6.0)
	_vig_mat.set_shader_parameter("bad", bad)
	_vig_mat.set_shader_parameter("toxic", clampf((12.0 - o) / 12.0, 0.0, 1.0))
	_vig_mat.set_shader_parameter("pulse", pulse)
	_vignette.visible = bad > 0.001
	if me["downed"]:
		_downed.text = tr("HUD_DOWNED") % int(ceil(me["respawn"]))
	else:
		_downed.text = ""
	if player and Input.is_action_pressed("sprint") and not Game.can_sprint() and player.input_enabled:
		if not _sprint_warned:
			_sprint_warned = true
			toast(tr("HUD_NO_SPRINT"), UI.AMBER)
	else:
		_sprint_warned = false


static func quest_text(q: Dictionary) -> String:
	var key := "QUEST_" + String(q["id"]).to_upper()
	var text := TranslationServer.translate(key)
	if "%d" in text:
		text = text % int(Game.quest_target(q))
	return text


func _update_quest() -> void:
	var q := Game.current_quest()
	var total: int = Game.quests().size()
	if q.is_empty():
		_quest_head.text = tr("QUEST_ALL_DONE")
		_quest_text.text = ""
		_quest_bar.visible = false
		_quest_count.text = ""
		_quest_reward.text = ""
		return
	_quest_head.text = tr("QUEST_HEADER") % [Game.quest_index + 1, total]
	_quest_text.text = quest_text(q)
	var target := Game.quest_target(q)
	var prog := minf(Game.quest_progress(q), target)
	_quest_bar.visible = true
	_quest_bar.max_value = target
	_quest_bar.value = prog
	if String(q["type"]) == "air_hold":
		_quest_count.text = "%d:%02d / %d:%02d" % [int(prog) / 60, int(prog) % 60, int(target) / 60, int(target) % 60]
	elif String(q["type"]) == "oxygen":
		_quest_count.text = "%d%% / %d%%" % [int(prog), int(target)]
	elif String(q["type"]) == "goal":
		_quest_count.text = ""
	else:
		_quest_count.text = "%s / %s" % [Num.fmt(prog), Num.fmt(target)]
	var reward := float(q.get("reward", 0)) * float(Game.scaling()["price"])
	_quest_reward.text = tr("QUEST_REWARD") % Num.fmt(reward) if reward > 0.0 else ""


func _on_quest_completed(quest_id: String, reward: float) -> void:
	var done := {}
	for q in Game.quests():
		if q["id"] == quest_id:
			done = q
	Music.sfx("quest", -3.0)
	toast("✔ " + tr("QUEST_DONE_TOAST") % [quest_text(done), Num.fmt(reward)], UI.GREEN)
	_quest_panel.pivot_offset = _quest_panel.size / 2
	var tw := create_tween()
	tw.tween_property(_quest_panel, "scale", Vector2(1.06, 1.06), 0.12)
	tw.tween_property(_quest_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func toast(text: String, color := UI.CREAM) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.panel())
	var l := UI.label(text, 18, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	_toasts.add_child(p)
	var tw := create_tween()
	p.modulate.a = 0.0
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func flash_damage() -> void:
	_damage_flash.color.a = 0.45
	create_tween().tween_property(_damage_flash, "color:a", 0.0, 0.6)


# ------------------------------------------------------------- modals

func _open_modal(c: Control) -> void:
	_close_modal()
	_modal = c
	_dim.visible = true
	_modal_holder.add_child(c)
	if player:
		player.set_input_enabled(false)


func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null
	_dim.visible = false
	get_tree().paused = false
	if player and not Game.completed:
		player.set_input_enabled(true)


func open_market() -> void:
	_shop = StorePanel.new("market")
	_shop.closed.connect(_close_modal)
	_open_modal(_shop)


func open_house() -> void:
	_shop = StorePanel.new("house")
	_shop.closed.connect(_close_modal)
	_open_modal(_shop)


func open_rocket() -> void:
	_shop = StorePanel.new("rocket")
	_shop.closed.connect(_close_modal)
	_open_modal(_shop)


func open_farm() -> void:
	_shop = StorePanel.new("farm")
	_shop.closed.connect(_close_modal)
	_open_modal(_shop)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _modal == null and not Game.completed:
		get_viewport().set_input_as_handled()
		_open_pause()


func _open_pause() -> void:
	var p := PanelContainer.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.custom_minimum_size = Vector2(380, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label(tr("MENU_PAUSED"), 34, UI.AMBER))
	var resume := UI.button(tr("MENU_RESUME"), _close_modal)
	v.add_child(resume)
	v.add_child(UI.button(tr("MENU_SETTINGS"), _open_settings))
	v.add_child(UI.button(tr("MENU_MAIN"), _to_menu))
	v.add_child(UI.button(tr("MENU_QUIT"), func() -> void:
		Game.save_now()
		get_tree().quit()))
	var esc := _EscCloser.new()
	esc.on_close = _close_modal
	p.add_child(esc)
	_open_modal(p)
	get_tree().paused = not Net.is_online()
	resume.grab_focus.call_deferred()


func _open_settings() -> void:
	var s := SettingsPanel.new()
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	s.closed.connect(_open_pause)
	_open_modal(s)
	get_tree().paused = not Net.is_online()


func _to_menu() -> void:
	Game.save_now()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


## A new zone just opened: say so, and list what the shops now sell.
func _show_zone_opened(n: int) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(720, 0)
	p.add_theme_stylebox_override("panel", UI.pad(UI.paper_box(UI.PAPER, 24, Color.TRANSPARENT, 28), 34, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(UI.icon("gate", 72))
	var titles := VBoxContainer.new()
	titles.add_child(UI.ink(tr("ZONE_OPENED_TITLE_%d" % n), 32, UI.ACCENT, true))
	var body := UI.ink(tr("ZONE_OPENED_BODY_%d" % n), 17, UI.INK_2)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 560
	titles.add_child(body)
	head.add_child(titles)
	v.add_child(head)
	var items: Array = Game.items_unlocked_by(n)
	if not items.is_empty():
		v.add_child(UI.ink(tr("ZONE_NEW_ITEMS"), 18, UI.INK_1, true))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 10)
		v.add_child(grid)
		for id in items:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(UI.icon(id, 40))
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 0)
			col.add_child(UI.ink(tr("ITEM_" + String(id).to_upper()), 17, UI.INK_1, true))
			var store_id: String = Game.item_def(id).get("store", "")
			var where: String = tr({"market": "SHOP_TITLE", "house": "HOUSE_TITLE", "rocket": "ROCKET_TITLE"}.get(store_id, "SHOP_TITLE"))
			col.add_child(UI.ink(where, 14, UI.INK_2))
			row.add_child(col)
			grid.add_child(row)
	var ok := UI.action_button(tr("ZONE_OPENED_OK"), _close_modal)
	ok.custom_minimum_size = Vector2(240, 52)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)
	var esc := _EscCloser.new()
	esc.on_close = _close_modal
	p.add_child(esc)
	_open_modal(p)
	ok.grab_focus.call_deferred()


class _EscCloser:
	extends Node
	var on_close: Callable

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			on_close.call()
