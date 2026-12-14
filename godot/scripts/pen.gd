extends RefCounted
## Small drawing helpers used by every script that draws shapes.
## They all take the CanvasItem to draw on as the first argument.

const C = preload("res://scripts/config.gd")

static var _glow: Texture2D
static var _font_title: Font
static var _font_body: Font


# ---------------------------------------------------------------- fonts
static func title_font() -> Font:
	if _font_title == null:
		_font_title = load("res://fonts/bungee-latin.woff2")
	return _font_title


static func body_font() -> Font:
	if _font_body == null:
		var base: Font = load("res://fonts/rubik-latin.woff2")
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.6
		_font_body = fv
	return _font_body


## Draws text with an outline. align: -1 left, 0 center, 1 right. y is the vertical middle.
static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: int = 0,
		outline: int = 4, ocol: Color = Color(0.04, 0.016, 0.12, 0.85), title: bool = true) -> void:
	if s == "":
		return
	var f := title_font() if title else body_font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x
	if align == 0:
		x -= w * 0.5
	elif align == 1:
		x -= w
	var y := pos.y + (f.get_ascent(size) - f.get_descent(size)) * 0.5
	if outline > 0 and ocol.a > 0.0:
		ci.draw_string_outline(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, ocol)
	ci.draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func text_width(s: String, size: int, title: bool = true) -> float:
	var f := title_font() if title else body_font()
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


# ---------------------------------------------------------------- glow
## A soft round light. Looks best on a layer with additive blending.
static func glow_tex() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_glow = t
	return _glow


static func glow(ci: CanvasItem, p: Vector2, r: float, col: Color, a: float = 1.0) -> void:
	if a <= 0.004 or r <= 0.5:
		return
	var c := col
	c.a *= a
	ci.draw_texture_rect(glow_tex(), Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), false, c)


# ---------------------------------------------------------------- shapes
static func rr_pts(x: float, y: float, w: float, h: float, r: float, seg: int = 5) -> PackedVector2Array:
	r = minf(r, minf(w, h) * 0.5)
	var pts := PackedVector2Array()
	var corners := [Vector2(x + w - r, y + r), Vector2(x + w - r, y + h - r), Vector2(x + r, y + h - r), Vector2(x + r, y + r)]
	var start := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for i in 4:
		for k in seg + 1:
			var a: float = start[i] + PI * 0.5 * k / seg
			pts.append(corners[i] + Vector2(cos(a), sin(a)) * r)
	return pts


static func ell_pts(c: Vector2, a: float, b: float, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var t := TAU * i / n
		pts.append(c + Vector2(cos(t) * a, sin(t) * b))
	return pts


static func arc_pts(c: Vector2, r: float, a0: float, a1: float, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := lerpf(a0, a1, float(i) / n)
		pts.append(c + Vector2(cos(t), sin(t)) * r)
	return pts


## Adds a cubic bezier curve (without its first point) to pts.
static func bez(pts: PackedVector2Array, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n: int = 10) -> void:
	for i in range(1, n + 1):
		var t := float(i) / n
		var u := 1.0 - t
		pts.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)


## Adds a quadratic bezier curve (without its first point) to pts.
static func quad(pts: PackedVector2Array, p0: Vector2, p1: Vector2, p2: Vector2, n: int = 8) -> void:
	for i in range(1, n + 1):
		var t := float(i) / n
		var u := 1.0 - t
		pts.append(p0 * u * u + p1 * 2.0 * u * t + p2 * t * t)


## Triangulates a shape. Shapes that cross over themselves fall back to their outer hull,
## so a slightly bent curve never makes a part vanish.
static func _prep(pts: PackedVector2Array) -> Array:
	var idx := Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		var clean := PackedVector2Array()
		for p in pts:
			if clean.is_empty() or clean[clean.size() - 1].distance_squared_to(p) > 0.0001:
				clean.append(p)
		if clean.size() > 2 and clean[0].distance_squared_to(clean[clean.size() - 1]) < 0.0001:
			clean.remove_at(clean.size() - 1)
		idx = Geometry2D.triangulate_polygon(clean)
		pts = clean
		if idx.is_empty():
			pts = Geometry2D.convex_hull(clean)
			if pts.size() > 1:
				pts.remove_at(pts.size() - 1)
			idx = Geometry2D.triangulate_polygon(pts)
	return [pts, idx]


static func _tris(ci: CanvasItem, pts: PackedVector2Array, idx: PackedInt32Array, cols: PackedColorArray) -> void:
	if idx.size() >= 3:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3 or col.a <= 0.0:
		return
	var r := _prep(pts)
	var cols := PackedColorArray()
	cols.resize(r[0].size())
	cols.fill(col)
	_tris(ci, r[0], r[1], cols)


## Fills a shape with a top-to-bottom gradient.
static func fill_v(ci: CanvasItem, pts: PackedVector2Array, top: Color, bot: Color, y0: float, y1: float) -> void:
	if pts.size() < 3:
		return
	var r := _prep(pts)
	var cols := PackedColorArray()
	for p in r[0]:
		cols.append(top.lerp(bot, clampf((p.y - y0) / maxf(0.001, y1 - y0), 0.0, 1.0)))
	_tris(ci, r[0], r[1], cols)


## Fills a shape with a left-to-right gradient.
static func fill_h(ci: CanvasItem, pts: PackedVector2Array, left: Color, right: Color, x0: float, x1: float) -> void:
	if pts.size() < 3:
		return
	var r := _prep(pts)
	var cols := PackedColorArray()
	for p in r[0]:
		cols.append(left.lerp(right, clampf((p.x - x0) / maxf(0.001, x1 - x0), 0.0, 1.0)))
	_tris(ci, r[0], r[1], cols)


static func outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float = 1.5) -> void:
	if pts.size() < 2:
		return
	var p2 := pts.duplicate()
	p2.append(pts[0])
	ci.draw_polyline(p2, col, w, true)


## A thick line with round ends and joints, like an arm or leg.
static func limb(ci: CanvasItem, pts: PackedVector2Array, w: float, col: Color) -> void:
	ci.draw_polyline(pts, col, w, true)
	for p in pts:
		ci.draw_circle(p, w * 0.5, col, true, -1.0, true)


static func circle(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(p, r, col, true, -1.0, true)


static func ring(ci: CanvasItem, p: Vector2, r: float, col: Color, w: float = 2.0) -> void:
	ci.draw_arc(p, r, 0.0, TAU, maxi(16, int(r * 0.6)), col, w, true)


static func ell(ci: CanvasItem, c: Vector2, a: float, b: float, col: Color) -> void:
	ci.draw_ellipse(c, absf(a), absf(b), col, true, -1.0, true)


static func hexagon(r: float, rot: float = 0.5236) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := i / 6.0 * TAU + rot
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


static func star_pts(c: Vector2, r_out: float, r_in: float, n: int = 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := i / float(n * 2) * TAU - PI * 0.5
		var rr := r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


# ---------------------------------------------------------------- power-up icons
## The little hexagon badge for a power-up or weapon. Drawn around (0,0) after a transform.
static func icon(ci: CanvasItem, k: String, p: Vector2, s: float = 1.0, a: float = 1.0) -> void:
	var col := C.col(C.ITEM_COLS.get(k, "#cfc3ff"), a)
	ci.draw_set_transform(p, 0.0, Vector2(s, s))
	if k == "coin":
		var pts := ell_pts(Vector2.ZERO, 12, 12, 24)
		fill_v(ci, pts, C.col("#fff1a0", a), C.col("#ffb52e", a), -12, 12)
		ci.draw_arc(Vector2.ZERO, 12, 0, TAU, 24, C.col("#a86a10", a), 2.0, true)
		ci.draw_arc(Vector2.ZERO, 7, 0, TAU, 18, C.col("#a86a10", a * 0.7), 1.5, true)
		ci.draw_line(Vector2(0, -4), Vector2(0, 4), C.col("#a86a10", a), 2.0, true)
	else:
		fill(ci, hexagon(15), Color(0.04, 0.016, 0.12, 0.85 * a))
		outline(ci, hexagon(15), col, 2.0)
		icon_glyph(ci, k, col)
	ci.draw_set_transform(Vector2.ZERO)


static func icon_glyph(ci: CanvasItem, k: String, col: Color) -> void:
	var w := 2.2
	match k:
		"twin":
			for sx in [-5.0, 5.0]:
				ci.draw_line(Vector2(sx, 8), Vector2(sx, -6), col, w, true)
				ci.draw_polyline(PackedVector2Array([Vector2(sx - 4, -2), Vector2(sx, -8), Vector2(sx + 4, -2)]), col, w, true)
		"anchor":
			ci.draw_line(Vector2(0, -9), Vector2(0, 8), col, w, true)
			ci.draw_line(Vector2(-5, -4), Vector2(5, -4), col, w, true)
			var pts := PackedVector2Array([Vector2(-8, 2)])
			quad(pts, Vector2(-8, 2), Vector2(-6, 9), Vector2(0, 8))
			quad(pts, Vector2(0, 8), Vector2(6, 9), Vector2(8, 2))
			ci.draw_polyline(pts, col, w, true)
		"laser":
			fill(ci, PackedVector2Array([Vector2(2, -10), Vector2(-5, 1), Vector2(1, 1), Vector2(-2, 10), Vector2(6, -2), Vector2(0, -2)]), col)
		"kunai":
			for a in [-0.35, 0.0, 0.35]:
				var d := Vector2(sin(a), -cos(a))
				var n := Vector2(-d.y, d.x)
				fill(ci, PackedVector2Array([d * 10, d * 2 + n * 2.2, d * -1, d * 2 - n * 2.2]), col)
				ci.draw_line(d * -1, d * -7, col, 1.6, true)
		"thunder":
			ci.draw_line(Vector2(0, 8), Vector2(0, -4), col, w, true)
			ci.draw_polyline(PackedVector2Array([Vector2(-4, 0), Vector2(0, -8), Vector2(4, 0)]), col, w, true)
			ci.draw_polyline(PackedVector2Array([Vector2(5, -6), Vector2(9, -1), Vector2(6, 1), Vector2(10, 6)]), col, 1.6, true)
		"shield":
			var pts := PackedVector2Array([Vector2(0, -9), Vector2(8, -5)])
			quad(pts, Vector2(8, -5), Vector2(8, 6), Vector2(0, 10))
			quad(pts, Vector2(0, 10), Vector2(-8, 6), Vector2(-8, -5))
			outline(ci, pts, col, w)
		"warp":
			outline(ci, PackedVector2Array([Vector2(-6, -9), Vector2(6, -9), Vector2(-6, 9), Vector2(6, 9)]), col, w)
		"freeze":
			for i in 3:
				var a := i * 1.047
				ci.draw_line(Vector2(cos(a), sin(a)) * 9, -Vector2(cos(a), sin(a)) * 9, col, w, true)
		"nova":
			fill(ci, star_pts(Vector2.ZERO, 10, 4), col)
		"clock":
			ci.draw_arc(Vector2.ZERO, 8, 0, TAU, 20, col, w, true)
			ci.draw_polyline(PackedVector2Array([Vector2(0, -5), Vector2.ZERO, Vector2(4, 2)]), col, w, true)
		"life":
			var pts := PackedVector2Array([Vector2(0, 8)])
			bez(pts, Vector2(0, 8), Vector2(-12, -1), Vector2(-6, -11), Vector2(0, -4))
			bez(pts, Vector2(0, -4), Vector2(6, -11), Vector2(12, -1), Vector2(0, 8))
			fill(ci, pts, col)
		_:
			ci.draw_line(Vector2(0, 8), Vector2(0, -6), col, w, true)
			ci.draw_polyline(PackedVector2Array([Vector2(-5, -1), Vector2(0, -8), Vector2(5, -1)]), col, w, true)


## The fox head used for lives.
static func fox_icon(ci: CanvasItem, p: Vector2, fur: Color = Color("#ff8a3d"), visor: Color = Color("#45f0ff")) -> void:
	fill(ci, PackedVector2Array([p + Vector2(-7, -2), p + Vector2(-8, -12), p + Vector2(-2, -6), p + Vector2(2, -6), p + Vector2(8, -12), p + Vector2(7, -2)]), fur)
	circle(ci, p, 7, fur)
	ci.draw_rect(Rect2(p.x - 5, p.y - 2, 10, 2.5), visor)
