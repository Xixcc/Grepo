class_name UI
## Shared look for all menus and the HUD: warm, rounded, readable.

const CREAM := Color(1.0, 0.97, 0.9)
const INK := Color(0.2, 0.16, 0.12)
const GREEN := Color(0.35, 0.8, 0.42)
const RED := Color(0.95, 0.35, 0.3)
const AMBER := Color(1.0, 0.75, 0.3)
const PANEL_BG := Color(0.13, 0.11, 0.09, 0.82)

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 20
	var btn := _box(Color(0.98, 0.78, 0.35), 12)
	btn.content_margin_left = 18
	btn.content_margin_right = 18
	btn.content_margin_top = 8
	btn.content_margin_bottom = 8
	var btn_hover := btn.duplicate()
	btn_hover.bg_color = Color(1.0, 0.86, 0.5)
	var btn_pressed := btn.duplicate()
	btn_pressed.bg_color = Color(0.9, 0.65, 0.25)
	var btn_disabled := btn.duplicate()
	btn_disabled.bg_color = Color(0.45, 0.42, 0.38)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", _box(Color(1, 1, 1, 0.0), 12, Color(1, 1, 1), 3))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.75, 0.72, 0.68))
	t.set_color("font_focus_color", "Button", INK)
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_color("font_color", "Label", CREAM)
	t.set_constant("outline_size", "Label", 0)
	_theme = t
	return t


static func _box(color: Color, radius: int, border := Color.TRANSPARENT, border_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	if border_w > 0:
		s.border_color = border
		s.set_border_width_all(border_w)
	return s


static func panel(color := PANEL_BG) -> StyleBoxFlat:
	var s := _box(color, 16)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


static func label(text: String, size := 20, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func outlined(l: Label, size := 6) -> Label:
	l.add_theme_constant_override("outline_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	return l


static func bar(fill: Color, height := 18.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.45), 8))
	b.add_theme_stylebox_override("fill", _box(fill, 8))
	return b


static func set_bar_color(b: ProgressBar, fill: Color) -> void:
	var sb: StyleBoxFlat = b.get_theme_stylebox("fill")
	sb.bg_color = fill


static func button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.add_theme_font_size_override("font_size", 22)
	return b
