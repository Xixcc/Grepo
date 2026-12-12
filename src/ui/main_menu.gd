extends Control
## Main menu: new game / continue / co-op (later) / settings / quit. Plays the lobby music.

const SOLO_SLOT := "solo"

var _center: CenterContainer


func _ready() -> void:
	GameLaunch.parse_cmdline()
	Net.start_offline()
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.36, 0.62, 0.92))
	grad.set_color(1, Color(0.98, 0.83, 0.58))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)
	_draw_hills()
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	Music.play("lobby")
	if GameLaunch.autoshot != "":
		_start.call_deferred(false)
		return
	_show_main()


func _draw_hills() -> void:
	var hills := Control.new()
	hills.set_anchors_preset(Control.PRESET_FULL_RECT)
	hills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hills.draw.connect(func() -> void:
		var s := hills.size
		hills.draw_circle(Vector2(s.x * 0.2, s.y * 1.25), s.y * 0.55, Color(0.38, 0.62, 0.32))
		hills.draw_circle(Vector2(s.x * 0.8, s.y * 1.3), s.y * 0.6, Color(0.33, 0.56, 0.3))
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 26:
			var x := rng.randf() * s.x
			var y := s.y * rng.randf_range(0.78, 0.95)
			var r := rng.randf_range(18, 40)
			hills.draw_rect(Rect2(x - 4, y, 8, r * 1.2), Color(0.45, 0.3, 0.18))
			hills.draw_circle(Vector2(x, y), r, Color(0.25, 0.55, 0.27).lightened(rng.randf() * 0.15)))
	add_child(hills)


func _clear() -> void:
	for c in _center.get_children():
		c.queue_free()


func _show_main() -> void:
	_clear()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(420, 0)
	_center.add_child(v)
	var title := UI.outlined(UI.label(tr("GAME_TITLE"), 96, Color(1, 0.98, 0.9)), 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var tag := UI.outlined(UI.label(tr("GAME_TAGLINE"), 22), 8)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size.y = 20
	v.add_child(gap)
	var first: Button
	if _can_continue():
		first = UI.button(tr("MENU_CONTINUE"), func() -> void: _start(true))
		v.add_child(first)
	var new_btn := UI.button(tr("MENU_NEW"), func() -> void: _start(false))
	v.add_child(new_btn)
	if first == null:
		first = new_btn
	var coop := UI.button(tr("MENU_COOP"), func() -> void: pass)
	coop.disabled = true
	v.add_child(coop)
	v.add_child(UI.button(tr("MENU_SETTINGS"), _show_settings))
	v.add_child(UI.button(tr("MENU_QUIT"), func() -> void: get_tree().quit()))
	first.grab_focus.call_deferred()


func _show_settings() -> void:
	_clear()
	var s := SettingsPanel.new()
	s.closed.connect(_show_main)
	_center.add_child(s)


func _can_continue() -> bool:
	return Platform.has_save(SOLO_SLOT)


func _start(continue_save: bool) -> void:
	GameLaunch.continue_save = continue_save
	# screenshot runs use their own slot so they never touch the player's save
	var slot := "autoshot" if GameLaunch.autoshot != "" else SOLO_SLOT
	Game.slot = slot
	if not continue_save:
		Platform.delete_save(slot)
	get_tree().change_scene_to_file(GameLaunch.WORLD_SCENE)
