class_name SettingsPanel
extends PanelContainer
## Settings: language, mouse sensitivity, FOV, volume, music, fullscreen, number format.

signal closed

var _grid: GridContainer


func _ready() -> void:
	theme = UI.theme()
	custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	v.add_child(UI.label(tr("MENU_SETTINGS"), 34, UI.AMBER))
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(_grid)

	var lang := OptionButton.new()
	for i in Loc.locales.size():
		lang.add_item(Loc.language_name(Loc.locales[i]), i)
		if Loc.locales[i] == Settings.language:
			lang.select(i)
	lang.item_selected.connect(func(i: int) -> void:
		Settings.language = Loc.locales[i]
		_commit())
	_row("SET_LANGUAGE", lang)

	_row("SET_SENS", _slider(0.05, 1.0, Settings.mouse_sensitivity, func(x: float) -> void: Settings.mouse_sensitivity = x))
	_row("SET_FOV", _slider(60.0, 100.0, Settings.fov, func(x: float) -> void: Settings.fov = x))
	_row("SET_VOLUME", _slider(0.0, 1.0, Settings.master_volume, func(x: float) -> void: Settings.master_volume = x))
	_row("SET_MUSIC", _slider(0.0, 1.0, Settings.music_volume, func(x: float) -> void: Settings.music_volume = x))

	var fs := CheckButton.new()
	fs.button_pressed = Settings.fullscreen
	fs.toggled.connect(func(on: bool) -> void:
		Settings.fullscreen = on
		_commit())
	_row("SET_FULLSCREEN", fs)

	var gfx := OptionButton.new()
	for i in 3:
		gfx.add_item(tr(["GFX_LOW", "GFX_MEDIUM", "GFX_HIGH"][i]), i)
	gfx.select(Settings.graphics)
	gfx.item_selected.connect(func(i: int) -> void:
		Settings.graphics = i
		_commit())
	_row("SET_GRAPHICS", gfx)

	var nums := OptionButton.new()
	nums.add_item(tr("NUM_SHORT"), 0)
	nums.add_item(tr("NUM_FULL"), 1)
	nums.select(0 if Settings.short_numbers else 1)
	nums.item_selected.connect(func(i: int) -> void:
		Settings.short_numbers = i == 0
		_commit())
	_row("SET_NUMBERS", nums)

	var back := UI.button(tr("MENU_BACK"), func() -> void: closed.emit())
	v.add_child(back)
	back.grab_focus.call_deferred()


func _row(key: String, control: Control) -> void:
	_grid.add_child(UI.label(tr(key), 20))
	control.custom_minimum_size.x = 260
	_grid.add_child(control)


func _slider(lo: float, hi: float, value: float, setter: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 100.0
	s.value = value
	s.value_changed.connect(func(x: float) -> void:
		setter.call(x)
		_commit())
	return s


func _commit() -> void:
	Settings.apply()
	Settings.save()
