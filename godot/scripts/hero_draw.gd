extends RefCounted
## Draws the fox ronin, with the outfit picked in the Dojo.
## draw(canvas, player) draws the hero; draw_scarf draws the scarf behind it.

const C = preload("res://scripts/config.gd")
const Pen = preload("res://scripts/pen.gd")

static var _a := 1.0   # alpha for the hero being drawn


static func _k(c: Color) -> Color:
	var o := c
	o.a *= _a
	return o


static func _xf(ci: CanvasItem, m: Transform2D) -> void:
	ci.draw_set_transform_matrix(m)


static func palette(look: Dictionary) -> Dictionary:
	var fur: Array = C.shop_item("fur", str(look.get("fur", "ember")))["c"]
	var coat: Array = C.shop_item("coat", str(look.get("coat", "ronin")))["c"]
	var scarf: Array = C.shop_item("scarf", str(look.get("scarf", "magenta")))["c"]
	var top := C.col(coat[0])
	var bot := C.col(coat[1])
	return {
		"fur": C.col(fur[0]), "belly": C.col(fur[1]), "ear": C.col(fur[2]),
		"coat_top": top, "coat_bot": bot, "arm": top.lerp(bot, 0.5), "glow": C.col(coat[2]), "belt": C.col(coat[3]),
		"leg": bot.lerp(Color(0.1, 0.13, 0.3), 0.35), "leg_back": bot.darkened(0.3), "boot": bot.darkened(0.55),
		"scarf": C.col(scarf[0]), "scarf_dark": C.col(scarf[1]),
	}


## Draws the hero. ground is the floor height used for the shadow.
static func draw(ci: CanvasItem, p, alpha: float = 1.0, ghost: bool = false, win: bool = false,
		dead_t: float = 0.0, ground: float = C.FLOOR) -> void:
	_a = alpha
	var pal := palette(p.look)
	var t: float = p.t
	var f: float = float(p.face)
	var moving: bool = absf(p.vx) > 30.0
	var b: float = p.bob()
	var run: float = p.run
	var shoot: bool = p.shoot_t > 0.0
	var cyan := Color(0.27, 0.94, 1.0)
	var fur: Color = cyan if ghost else pal["fur"]
	var coat: Color = cyan if ghost else pal["arm"]
	var leg_c: Color = cyan if ghost else pal["leg"]
	var glow_c: Color = pal["glow"]
	var base := Transform2D(0.0, Vector2(p.x, p.y))

	if not ghost:
		_xf(ci, base)
		Pen.ell(ci, Vector2(0, ground - p.y + 1), 18, 5, _k(Color(0, 0, 0, 0.35)))
	var m := base
	if p.dead:
		m = m * Transform2D(p.dy * 0.002 * f + dead_t * 6.0 * f, Vector2.ZERO)
	m = m * Transform2D.IDENTITY.scaled(Vector2(f, 1.0))
	var lean: float = 0.4 if p.dash_t > 0.0 else clampf(absf(p.vx) / 275.0, 0.0, 1.0) * 0.12
	var swing: float = sin(run * 2.0) if moving else 0.0

	# tail
	_xf(ci, m * Transform2D(-1.25 + sin(t * 3.0 + run) * 0.22 - lean, Vector2(-8, -22 + b)))
	var tail := PackedVector2Array([Vector2.ZERO])
	Pen.bez(tail, Vector2.ZERO, Vector2(9, -8), Vector2(11, -26), Vector2(0, -36))
	Pen.bez(tail, Vector2(0, -36), Vector2(-10, -26), Vector2(-9, -8), Vector2.ZERO)
	tail.remove_at(tail.size() - 1)
	Pen.fill(ci, tail, _k(fur))
	if not ghost:
		var tip := PackedVector2Array([Vector2(-5, -28)])
		Pen.bez(tip, Vector2(-5, -28), Vector2(-4, -33), Vector2(3, -37), Vector2(0, -36), 6)
		Pen.bez(tip, Vector2(0, -36), Vector2(5, -32), Vector2(6, -28), Vector2(3, -25), 6)
		Pen.fill(ci, tip, _k(pal["belly"]))

	# legs
	_xf(ci, m)
	_leg(ci, pal, -3.0, -0.3 if win else swing * 0.85, false, b, ghost, leg_c)
	_leg(ci, pal, 4.0, 0.3 if win else -swing * 0.85, true, b, ghost, leg_c)

	var mb := m * Transform2D(lean, Vector2(0, -22 + b))
	_xf(ci, mb)
	if not ghost:
		Pen.limb(ci, PackedVector2Array([Vector2(-3, -20), Vector2(-6 - swing * 6, -6)]), 6, _k(pal["leg_back"]))
	# torso
	var torso := Pen.rr_pts(-10, -30, 21, 32, 8, 4)
	if ghost:
		Pen.fill(ci, torso, _k(coat))
	else:
		Pen.fill_v(ci, torso, _k(pal["coat_top"]), _k(pal["coat_bot"]), -30, 2)
		ci.draw_rect(Rect2(-10, -3, 21, 4), _k(pal["belt"]))
		Pen.glow(ci, Vector2(3, -17), 12, glow_c, (0.7 + 0.3 * sin(t * 5.0)) * _a)
		Pen.fill(ci, PackedVector2Array([Vector2(3, -22), Vector2(7, -17), Vector2(3, -12), Vector2(-1, -17)]), _k(glow_c))
		ci.draw_line(Vector2(-8, -26), Vector2(-8, -6), _k(Color(glow_c, 0.6)), 1.2, true)
		Pen.fill(ci, PackedVector2Array([Vector2(-6, -31), Vector2(9, -31), Vector2(5, -25), Vector2(-2, -25)]), _k(pal["belly"].darkened(0.06)))

	# head
	var mh := mb * Transform2D(-0.12 if win else 0.0, Vector2(2, -40))
	var tw := 0.3 if sin(t * 1.7) > 0.96 else 0.0
	var hat := str(p.look.get("hat", "none"))
	if hat != "kasa" and hat != "kabuto":
		_xf(ci, mh * Transform2D(-0.1 - tw, Vector2.ZERO))
		Pen.fill(ci, PackedVector2Array([Vector2(-10, -6), Vector2(-13, -24), Vector2(-1, -11)]), _k(fur))
		if not ghost:
			Pen.fill(ci, PackedVector2Array([Vector2(-9, -8), Vector2(-11, -19), Vector2(-4, -11)]), _k(pal["ear"]))
		_xf(ci, mh * Transform2D(0.12 + tw * 0.5, Vector2.ZERO))
		Pen.fill(ci, PackedVector2Array([Vector2(2, -11), Vector2(9, -26), Vector2(12, -7)]), _k(fur))
		if not ghost:
			Pen.fill(ci, PackedVector2Array([Vector2(4, -11), Vector2(8, -20), Vector2(10, -9)]), _k(pal["ear"]))
	_xf(ci, mh)
	Pen.circle(ci, Vector2.ZERO, 12.5, _k(fur))
	if not ghost:
		var muz := PackedVector2Array([Vector2(-2, 4)])
		Pen.quad(muz, Vector2(-2, 4), Vector2(8, 1), Vector2(18, 3))
		Pen.quad(muz, Vector2(18, 3), Vector2(14, 11), Vector2(2, 11))
		Pen.fill(ci, muz, _k(pal["belly"]))
		Pen.circle(ci, Vector2(17.5, 2.5), 2.4, _k(Color("#1a0b2e")))
		Pen.fill(ci, Pen.rr_pts(-12, -9, 24, 4, 2, 2), _k(pal["scarf"]))
		# visor
		Pen.fill(ci, PackedVector2Array([Vector2(-3, -5), Vector2(15, -6), Vector2(15.5, 0), Vector2(-2, 1)]), _k(Color("#0b0f2a")))
		Pen.fill_h(ci, PackedVector2Array([Vector2(0, -4), Vector2(14, -5), Vector2(14.5, -1), Vector2(1, 0)]),
			_k(glow_c.darkened(0.35)), _k(glow_c.lightened(0.45)), -3, 16)
		Pen.glow(ci, Vector2(9, -2.5), 14, glow_c, 0.8 * _a)
		var gx := fmod(t * 0.6, 2.0) * 22.0 - 4.0
		if gx < 15.0 and gx > -1.0:
			ci.draw_rect(Rect2(gx, -4.5, 2, 4), _k(Color(1, 1, 1, 0.85)))
		if p.hurt_t > 0.0:
			for cx in [3.0, 10.0]:
				ci.draw_line(Vector2(cx - 2, -4.5), Vector2(cx + 2, -0.5), _k(Color.WHITE), 1.4, true)
				ci.draw_line(Vector2(cx + 2, -4.5), Vector2(cx - 2, -0.5), _k(Color.WHITE), 1.4, true)
		_hat(ci, hat, t, pal)

	# front arm and gauntlet
	_xf(ci, mb)
	var wc := C.col(C.WEAPONS.get(p.weapon, C.WEAPONS["hook"])["col"])
	if shoot or win:
		Pen.limb(ci, PackedVector2Array([Vector2(4, -24), Vector2(8, -38), Vector2(8, -50)]), 6, _k(coat))
		_gaunt(ci, Vector2(8, -52), pal, wc, ghost, coat)
		if shoot and not ghost:
			Pen.glow(ci, Vector2(8, -60), 22, Color.WHITE, 0.9 * _a)
	else:
		Pen.limb(ci, PackedVector2Array([Vector2(4, -22), Vector2(7 + swing * 7, -10), Vector2(10 + swing * 5, -4)]), 6, _k(coat))
		_gaunt(ci, Vector2(10 + swing * 5, -3), pal, wc, ghost, coat)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	_a = 1.0


static func _leg(ci: CanvasItem, pal: Dictionary, hx: float, a: float, front: bool, b: float, ghost: bool, leg_c: Color) -> void:
	var hy := -22.0 + b
	var kx := hx + sin(a) * 11.0
	var ky := hy + cos(a) * 11.0
	var bend := maxf(0.0, -a) * 0.9 + 0.1
	var fx := kx + sin(a - bend) * 11.0
	var fy := minf(ky + cos(a - bend) * 11.0, 0.0)
	var c: Color = leg_c if (front or ghost) else pal["leg_back"]
	Pen.limb(ci, PackedVector2Array([Vector2(hx, hy), Vector2(kx, ky), Vector2(fx, fy)]), 7, _k(c))
	Pen.fill(ci, Pen.rr_pts(fx - 4, fy - 5, 13, 7, 3, 2), _k(leg_c if ghost else pal["boot"]))
	if not ghost:
		ci.draw_rect(Rect2(fx - 3, fy + 1, 11, 1.5), _k(pal["glow"]))


static func _gaunt(ci: CanvasItem, p: Vector2, pal: Dictionary, wc: Color, ghost: bool, coat: Color) -> void:
	Pen.fill(ci, Pen.rr_pts(p.x - 5, p.y - 6, 11, 12, 3, 2), _k(coat if ghost else pal["boot"]))
	if not ghost:
		ci.draw_rect(Rect2(p.x - 4, p.y - 5, 9, 2.5), _k(wc))
		Pen.glow(ci, p + Vector2(0, -4), 12, wc, 0.8 * _a)


static func _hat(ci: CanvasItem, hat: String, t: float, pal: Dictionary) -> void:
	match hat:
		"headband":
			var sw := sin(t * 6.0) * 2.0
			Pen.limb(ci, PackedVector2Array([Vector2(-12, -7), Vector2(-20, -5 + sw), Vector2(-27, -1 - sw)]), 2.6, _k(pal["scarf"]))
			Pen.limb(ci, PackedVector2Array([Vector2(-12, -7), Vector2(-19, -1 - sw), Vector2(-24, 5 + sw)]), 2.2, _k(pal["scarf_dark"]))
			Pen.circle(ci, Vector2(-12, -7), 2.6, _k(pal["scarf_dark"]))
		"kasa":
			var hat_pts := PackedVector2Array([Vector2(-24, -6), Vector2(-4, -21), Vector2(4, -21), Vector2(24, -6), Vector2(20, -3), Vector2(-20, -3)])
			Pen.fill_v(ci, hat_pts, _k(Color("#f2d48a")), _k(Color("#b8863a")), -21, -3)
			for i in range(-3, 4):
				ci.draw_line(Vector2(i * 2.0, -20), Vector2(i * 7.0, -4), _k(Color(0.45, 0.3, 0.1, 0.5)), 1.0, true)
			ci.draw_line(Vector2(-20, -4), Vector2(20, -4), _k(Color("#8a5a20")), 1.6, true)
			ci.draw_line(Vector2(-8, -4), Vector2(-4, 10), _k(Color(0.3, 0.2, 0.1, 0.8)), 1.0, true)
		"oni":
			for s in [-1.0, 1.0]:
				var hx: float = s * 6.0
				var horn := PackedVector2Array([Vector2(hx - 3.5 * s, -9), Vector2(hx + 3.5 * s, -10)])
				Pen.quad(horn, Vector2(hx + 3.5 * s, -10), Vector2(hx + 8 * s, -20), Vector2(hx + 3 * s, -27), 6)
				Pen.quad(horn, Vector2(hx + 3 * s, -27), Vector2(hx + 1 * s, -18), Vector2(hx - 3.5 * s, -9), 6)
				horn.remove_at(horn.size() - 1)
				Pen.fill_v(ci, horn, _k(Color("#ffd23f")), _k(Color("#ff3a4a")), -27, -10)
		"kabuto":
			var dome := Pen.arc_pts(Vector2(0, -2), 14.0, PI, TAU, 18)
			dome.append(Vector2(15, 2))
			dome.append(Vector2(-15, 2))
			Pen.fill_v(ci, dome, _k(Color("#4a5070")), _k(Color("#1a1e30")), -16, 2)
			Pen.fill(ci, Pen.rr_pts(-16, -3, 32, 4, 2, 2), _k(Color("#2a2f45")))
			var crest := PackedVector2Array([Vector2(-2, -14), Vector2(-12, -30), Vector2(-8, -30), Vector2(0, -17),
				Vector2(8, -30), Vector2(12, -30), Vector2(2, -14)])
			Pen.fill(ci, crest, _k(Color("#ffd23f")))
			Pen.glow(ci, Vector2(0, -16), 10, Color("#ffd23f"), 0.6 * _a)
			Pen.circle(ci, Vector2(0, -15), 2.6, _k(pal["glow"]))
		"halo":
			var hy := -27.0 + sin(t * 2.0) * 1.5
			Pen.glow(ci, Vector2(0, hy), 18, Color("#fff2a8"), 0.7 * _a)
			ci.draw_arc(Vector2(0, hy), 11, 0, TAU, 28, _k(Color("#ffe27a")), 2.4, true)
		"crown":
			var cr := PackedVector2Array([Vector2(-10, -9), Vector2(-12, -22), Vector2(-5, -15), Vector2(0, -24),
				Vector2(5, -15), Vector2(12, -22), Vector2(10, -9)])
			Pen.fill_v(ci, cr, _k(Color("#fff1a0")), _k(Color("#ffb52e")), -24, -9)
			Pen.outline(ci, cr, _k(Color("#8a5a10")), 1.2)
			Pen.circle(ci, Vector2(0, -13), 1.8, _k(Color("#ff3fa4")))
			Pen.glow(ci, Vector2(0, -16), 14, Color("#ffd23f"), 0.5 * _a)


## The scarf trails behind the hero. Drawn before the hero.
static func draw_scarf(ci: CanvasItem, p, alpha: float = 1.0) -> void:
	var pal := palette(p.look)
	var it := C.shop_item("scarf", str(p.look.get("scarf", "magenta")))
	var fx := str(it.get("fx", ""))
	var a: PackedVector2Array = p.scarf
	var t: float = p.t
	for pass_i in 2:
		var off := Vector2(0, 2.5) if pass_i == 0 else Vector2(-1.5, 0)
		for i in range(1, a.size()):
			var col: Color = pal["scarf_dark"] if pass_i == 0 else pal["scarf"]
			if fx == "rainbow":
				col = Color.from_hsv(fmod(t * 0.4 + i * 0.12, 1.0), 0.75 if pass_i else 0.9, 1.0 if pass_i else 0.6)
			elif fx == "flame":
				var k := float(i) / a.size()
				col = Color("#fff27a").lerp(Color("#ff3a1a"), k + 0.15 * sin(t * 20.0 + i))
				if pass_i == 0:
					col = col.darkened(0.45)
			col.a *= alpha
			var w := maxf(1.5, 7.0 - i * 0.6)
			ci.draw_line(a[i - 1] + off, a[i] + off, col, w, true)
			ci.draw_circle(a[i] + off, w * 0.5, col, true, -1.0, true)
	if fx == "flame" and alpha > 0.5:
		Pen.glow(ci, a[a.size() - 1], 10, Color("#ff8a2a"), 0.5 + 0.3 * sin(t * 17.0))
