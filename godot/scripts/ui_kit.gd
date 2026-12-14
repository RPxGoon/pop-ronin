extends RefCounted
## Building blocks for the menus: neon buttons, panels and labels.
## Every menu in ui.gd is put together from these.

const C = preload("res://scripts/config.gd")
const Pen = preload("res://scripts/pen.gd")
const PAINT = preload("res://scripts/paint.gd")

const INK := Color(0.04, 0.016, 0.12)
const CYAN := Color("#45f0ff")
const PINK := Color("#ff3fa4")
const GOLD := Color("#ffd23f")
const VIOLET := Color("#7a5cff")


static func box(bg: Color, edge: Color, radius: int = 14, border: int = 2, glow: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.corner_detail = 6
	s.anti_aliasing = true
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if glow > 0.0:
		s.shadow_color = Color(edge, glow)
		s.shadow_size = 10
	return s


## A big glowing menu button. kind: "main" (pink), "alt" (cyan), "gold" or "dim".
static func button(text: String, kind: String = "alt", font_size: int = 26, min_w: float = 260.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(min_w, font_size * 2.1)
	var edge := CYAN
	match kind:
		"main": edge = PINK
		"gold": edge = GOLD
		"dim": edge = Color(1, 1, 1, 0.35)
	b.add_theme_stylebox_override("normal", box(Color(0.06, 0.03, 0.16, 0.82), edge, 16, 3, 0.35))
	b.add_theme_stylebox_override("hover", box(Color(edge.darkened(0.55), 0.9), edge.lightened(0.3), 16, 3, 0.6))
	b.add_theme_stylebox_override("pressed", box(Color(edge.darkened(0.3), 0.95), Color.WHITE, 16, 3, 0.8))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color.WHITE, 16, 3, 0.0))
	b.add_theme_stylebox_override("disabled", box(Color(0.06, 0.03, 0.12, 0.6), Color(1, 1, 1, 0.15), 16, 2))
	b.add_theme_font_override("font", Pen.title_font())
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 6)
	b.pressed.connect(func(): Sound.play("ui_click"))
	return b


static func label(text: String, font_size: int = 20, col: Color = Color.WHITE, title: bool = false,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Pen.title_font() if title else Pen.body_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6 if title else 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(edge: Color = VIOLET) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(Color(0.05, 0.02, 0.13, 0.86), Color(edge, 0.8), 22, 3, 0.4)
	s.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", s)
	return p


static func vbox(sep: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	return v


static func hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h


## A Control that draws itself with a function, for logos, stars and previews.
static func painted(paint: Callable, min_size: Vector2 = Vector2.ZERO, animate: bool = false) -> Control:
	var c: Control = PAINT.new()
	c.painter = paint
	c.animate = animate
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Draws a row of stars, filled up to n.
static func stars(ci: CanvasItem, center: Vector2, n: int, r: float = 14.0, total: int = 3, gap: float = 6.0) -> void:
	var w := total * r * 2.0 + (total - 1) * gap
	for i in total:
		var c := center + Vector2(-w * 0.5 + r + i * (r * 2.0 + gap), 0)
		var pts := Pen.star_pts(c, r, r * 0.45)
		if i < n:
			Pen.glow(ci, c, r * 2.0, GOLD, 0.35)
			Pen.fill_v(ci, pts, Color("#fff4b0"), Color("#ffae1f"), c.y - r, c.y + r)
			Pen.outline(ci, pts, Color("#7a4a00"), 1.5)
		else:
			Pen.fill(ci, pts, Color(1, 1, 1, 0.08))
			Pen.outline(ci, pts, Color(1, 1, 1, 0.3), 1.5)


static func lock_icon(ci: CanvasItem, c: Vector2, s: float = 1.0, col: Color = Color(1, 1, 1, 0.85)) -> void:
	ci.draw_arc(c + Vector2(0, -6 * s), 8 * s, PI, TAU, 16, col, 3.5 * s, true)
	ci.draw_line(c + Vector2(-8 * s, -6 * s), c + Vector2(-8 * s, 0), col, 3.5 * s, true)
	ci.draw_line(c + Vector2(8 * s, -6 * s), c + Vector2(8 * s, 0), col, 3.5 * s, true)
	Pen.fill(ci, Pen.rr_pts(c.x - 12 * s, c.y - 1 * s, 24 * s, 18 * s, 4 * s), col)
	Pen.circle(ci, c + Vector2(0, 7 * s), 2.5 * s, INK)
