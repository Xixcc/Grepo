class_name UI
## Shared look for all menus and the HUD: warm, rounded, readable.

const CREAM := Color(1.0, 0.97, 0.9)
const INK := Color(0.2, 0.16, 0.12)
const GREEN := Color(0.35, 0.8, 0.42)
const RED := Color(0.95, 0.35, 0.3)
const AMBER := Color(1.0, 0.75, 0.3)
const PANEL_BG := Color(0.13, 0.11, 0.09, 0.82)

# ---- "paper" look for the shops: light, calm, rounded
const PAPER := Color("f7f2e8")
const PAPER_2 := Color("eee5d4")
const CARD := Color("fffdf8")
const CARD_LINE := Color("e3d6c0")
const INK_1 := Color("2f2820")
const INK_2 := Color("7b6f5e")
const ACCENT := Color("3f9d5a")
const ACCENT_HOVER := Color("4fb36b")
const GOLD := Color("e0a32e")
const SKY := Color("3c7fb8")

static var _theme: Theme
static var _fonts := {}
static var _icons := {}


## Windows' own UI font when it's there (Segoe UI), the engine default otherwise.
static func font(weight := 500) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI Variable Display", "Segoe UI", "Bahnschrift", "Noto Sans", "Arial"])
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	_fonts[weight] = f
	return f


static func icon(id: String, px := 56) -> TextureRect:
	var r := TextureRect.new()
	if not _icons.has(id):
		var path := "res://assets/icons/%s.png" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	r.texture = _icons[id]
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Label in the paper style (dark ink). bold = semibold title weight.
static func ink(text: String, size := 17, color := INK_1, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font(700))
	return l


static func paper_box(color: Color, radius := 18, line := Color.TRANSPARENT, shadow := 0) -> StyleBoxFlat:
	var s := _box(color, radius, line, 1 if line.a > 0.0 else 0)
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.28 if shadow > 10 else 0.07)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.25)
	return s


static func pad(s: StyleBoxFlat, x: float, y: float) -> StyleBoxFlat:
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s


## A small rounded tag ("Lv 2/5", "+0.45 O₂/s").
static func pill(text: String, bg: Color, fg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pad(paper_box(bg, 10), 9, 3))
	var l := ink(text, 14, fg, true)
	p.add_child(l)
	p.set_meta("label", l)
	return p


static func set_pill(p: PanelContainer, text: String, bg: Color, fg: Color) -> void:
	p.visible = text != ""
	var l: Label = p.get_meta("label")
	l.text = text
	l.add_theme_color_override("font_color", fg)
	(p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = bg


## Filled green action button (buy / sell / build).
static func action_button(text: String, cb: Callable, color := ACCENT) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", font(700))
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", pad(paper_box(color, 12), 18, 9))
	b.add_theme_stylebox_override("hover", pad(paper_box(color.lightened(0.12), 12), 18, 9))
	b.add_theme_stylebox_override("pressed", pad(paper_box(color.darkened(0.12), 12), 18, 9))
	b.add_theme_stylebox_override("focus", pad(paper_box(Color.TRANSPARENT, 12, INK_1, 0), 18, 9))
	b.add_theme_stylebox_override("disabled", pad(paper_box(Color("e7dfd1"), 12), 18, 9))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("a3968a"))
	return b


## Plain flat button used for tabs and the close cross.
static func flat_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", font(600))
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", pad(paper_box(Color.TRANSPARENT, 12), 14, 10))
	b.add_theme_stylebox_override("hover", pad(paper_box(Color("e4d8c3"), 12), 14, 10))
	b.add_theme_stylebox_override("pressed", pad(paper_box(Color("dccdb3"), 12), 14, 10))
	b.add_theme_stylebox_override("focus", pad(paper_box(Color.TRANSPARENT, 12, ACCENT, 0), 14, 10))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, INK_1)
	return b


static func set_tab_selected(b: Button, on: bool) -> void:
	var bg := ACCENT if on else Color.TRANSPARENT
	b.add_theme_stylebox_override("normal", pad(paper_box(bg, 12), 14, 10))
	b.add_theme_stylebox_override("hover", pad(paper_box(ACCENT_HOVER if on else Color("e4d8c3"), 12), 14, 10))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE if on else INK_1)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(600)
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
