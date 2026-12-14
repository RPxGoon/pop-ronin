extends Node2D
## The animated background of a world: four painted layers that scroll at
## different speeds (parallax), plus live effects on top of them such as rain,
## flying cars, drips, fireflies, jellyfish, embers, lightning, petals and snow.
## The painted layers come from tools/make_art.py (art/worlds/w0 ... w7).

const C = preload("res://scripts/config.gd")
const Pen = preload("res://scripts/pen.gd")
const Layer = preload("res://scripts/layer.gd")

# How much each layer moves with the camera (1 = moves with the ground),
# plus a small extra shift that follows the hero, like the first version.
const FACTOR := {"sky": 0.05, "far": 0.25, "mid": 0.5, "floor": 1.0}
const DEPTH := {"sky": 4.0, "far": 14.0, "mid": 30.0, "floor": 0.0}

var art := -1
var meta := {}
var tex := {}
var t := 0.0
var cam_x := 480.0
var view_w := 960.0
var par := 0.0
var flash_sky := 0.0
var d := {}            # per-world animation state
var layers := {}

var _sky: Node2D
var _sky_n: Node2D
var _sky_fx: Node2D
var _far: Node2D
var _far_fx: Node2D
var _mid: Node2D
var _mid_fx: Node2D
var _front: Node2D
var _front_fx: Node2D
var _floor: Node2D


func _ready() -> void:
	_sky = Layer.create(self, func(ci): _tex_layer(ci, "sky"))
	_sky_n = Layer.create(self, _paint_sky_n)
	_sky_fx = Layer.create(self, _paint_sky_fx, true)
	_far = Layer.create(self, func(ci): _tex_layer(ci, "far"))
	_far_fx = Layer.create(self, _paint_far_fx, true)
	_mid = Layer.create(self, func(ci): _tex_layer(ci, "mid"))
	_mid_fx = Layer.create(self, _paint_mid_fx, true)
	_front = Layer.create(self, _paint_front)
	_front_fx = Layer.create(self, _paint_front_fx, true)
	_floor = Layer.create(self, func(ci): _tex_layer(ci, "floor"))


func set_world(w: int) -> void:
	if w == art:
		return
	art = w
	var f := FileAccess.open("res://art/worlds/w%d.json" % w, FileAccess.READ)
	meta = JSON.parse_string(f.get_as_text()) if f else {}
	layers = meta.get("layers", {})
	tex.clear()
	for k in ["sky", "far", "mid", "floor"]:
		tex[k] = load("res://art/worlds/w%d_%s.png" % [w, k])
	RenderingServer.set_default_clear_color(C.col(C.WORLDS[w]["edge"]))
	_init_state()
	# The picture layers only redraw when the world changes.
	for l in [_sky, _far, _mid, _floor]:
		l.queue_redraw()


func _init_state() -> void:
	d = {}
	var r := RandomNumberGenerator.new()
	r.seed = 7 + art
	match art:
		0:
			d["cars"] = []
			d["car_t"] = 0.5
			d["rain"] = _many(r, 110, func(): return {"x": r.randf_range(-300, 1260), "y": r.randf_range(-20, 492), "v": r.randf_range(520, 760), "l": r.randf_range(10, 22)})
		1:
			d["spores"] = _many(r, 34, func(): return {"x": r.randf_range(-300, 1260), "y": r.randf_range(0, 540), "v": r.randf_range(8, 26), "z": r.randf_range(1, 3), "ph": r.randf() * 6.0, "c": ["#45f0ff", "#b98cff", "#6bffd0"][r.randi() % 3]})
			d["drops"] = []
		2:
			d["clouds"] = _many(r, 6, func(): return {"x": r.randf_range(-200, 1600), "y": r.randf_range(40, 200), "v": r.randf_range(8, 18), "s": r.randf_range(0.8, 1.6)})
			d["vines"] = _many(r, 9, func(): return {"x": r.randf_range(-250, 1210), "l": r.randf_range(60, 150), "ph": r.randf() * 6.0})
			d["flies"] = _many(r, 26, func(): return {"x": r.randf_range(-250, 1210), "y": r.randf_range(240, 470), "s": r.randf_range(0.6, 1.4), "ph": r.randf() * 6.0})
			d["bird_t"] = 3.0
			d["birds"] = null
		3:
			d["kelp"] = _many(r, 12, func(): return {"x": r.randf_range(-250, 1210), "h": r.randf_range(60, 150), "ph": r.randf() * 6.0, "c": ["#1f6a52", "#2a8a6a", "#165040"][r.randi() % 3]})
			d["jelly"] = _many(r, 6, func(): return {"x": r.randf_range(-200, 1160), "y": r.randf_range(80, 460), "s": r.randf_range(0.5, 1.0), "ph": r.randf() * 6.0, "c": ["#ff8ad8", "#8ad8ff", "#b98cff"][r.randi() % 3]})
			d["bub"] = _many(r, 40, func(): return {"x": r.randf_range(-250, 1210), "y": r.randf_range(0, 492), "v": r.randf_range(20, 60), "z": r.randf_range(1.5, 4), "ph": r.randf() * 6.0})
			d["fish_x"] = -300.0
			d["fish"] = _many(r, 12, func(): return {"y": r.randf_range(-10, 10), "o": r.randf() * 6.0})
		4:
			d["erupt_t"] = 2.0
			d["sparks"] = []
			d["chains"] = _many(r, 6, func(): return {"x": r.randf_range(-200, 1160), "l": r.randf_range(80, 200), "ph": r.randf() * 6.0})
			d["smoke"] = _many(r, 8, func(): return {"x": r.randf_range(-200, 1160), "y": r.randf_range(60, 300), "v": r.randf_range(6, 16), "s": r.randf_range(40, 90)})
			d["emb"] = _many(r, 60, func(): return {"x": r.randf_range(-250, 1210), "y": r.randf_range(0, 540), "v": r.randf_range(30, 90), "z": r.randf_range(1, 2.5), "ph": r.randf() * 6.0})
		5:
			d["bolt_t"] = 2.5
			d["bolt"] = null
			d["clouds"] = _many(r, 9, func(): return {"x": r.randf_range(-300, 1700), "y": r.randf_range(10, 230), "v": r.randf_range(14, 40), "s": r.randf_range(1.0, 2.2)})
			d["runes"] = _many(r, 10, func(): return {"a": r.randf() * TAU, "r": r.randf_range(140, 300)})
			d["rain"] = _many(r, 130, func(): return {"x": r.randf_range(-300, 1460), "y": r.randf_range(-20, 492), "v": r.randf_range(600, 860), "l": r.randf_range(12, 26)})
		6:
			d["petals"] = _many(r, 70, func(): return {"x": r.randf_range(-300, 1260), "y": r.randf_range(-20, 540), "v": r.randf_range(26, 60), "s": r.randf_range(2.5, 5), "ph": r.randf() * 6.0, "spin": r.randf_range(1, 4)})
			d["flies"] = _many(r, 20, func(): return {"x": r.randf_range(-250, 1210), "y": r.randf_range(260, 470), "s": r.randf_range(0.6, 1.4), "ph": r.randf() * 6.0})
		7:
			d["snow"] = _many(r, 140, func(): return {"x": r.randf_range(-300, 1260), "y": r.randf_range(-20, 540), "v": r.randf_range(24, 70), "z": r.randf_range(1, 3.2), "ph": r.randf() * 6.0})
			d["gust_t"] = 4.0
			d["gust"] = 0.0


func _many(_r: RandomNumberGenerator, n: int, maker: Callable) -> Array:
	var out := []
	for i in n:
		out.append(maker.call())
	return out


## Called by the game every frame.
func tick(dt: float, camera_x: float, vw: float, hero_x: float) -> void:
	t += dt
	cam_x = camera_x
	view_w = vw
	par = clampf((hero_x - cam_x) / (vw * 0.5), -1.0, 1.0)
	var off := cam_x - C.W * 0.5
	for pair in [[_sky, "sky"], [_sky_n, "sky"], [_sky_fx, "sky"], [_far, "far"], [_far_fx, "far"],
			[_mid, "mid"], [_mid_fx, "mid"], [_floor, "floor"]]:
		var k: String = pair[1]
		pair[0].position.x = off * (1.0 - FACTOR[k]) - par * DEPTH[k]
	_front.position.x = off
	_front_fx.position.x = off
	_step(dt)
	for l in [_sky_n, _sky_fx, _far_fx, _mid_fx, _front, _front_fx]:
		l.queue_redraw()


func _tex_layer(ci: CanvasItem, k: String) -> void:
	if not tex.has(k) or not layers.has(k):
		return
	var L: Dictionary = layers[k]
	ci.draw_texture_rect(tex[k], Rect2(L["x"], L["y"], L["w"], L["h"]), false)


# Visible x range for the screen-fixed front layers.
func _x0() -> float:
	return C.W * 0.5 - view_w * 0.5 - 60.0


func _x1() -> float:
	return C.W * 0.5 + view_w * 0.5 + 60.0


func _step(dt: float) -> void:
	var x0 := _x0()
	var x1 := _x1()
	match art:
		0:
			d["car_t"] -= dt
			if d["car_t"] < 0.0:
				d["car_t"] = randf_range(1.0, 2.6)
				var dir := 1.0 if randf() < 0.5 else -1.0
				d["cars"].append({"x": x0 - 40 if dir > 0 else x1 + 40, "y": randf_range(80, 260), "v": dir * randf_range(160, 320), "c": ["#45f0ff", "#ff3fa4", "#ffd23f"].pick_random()})
			for k in d["cars"]:
				k["x"] += k["v"] * dt
			d["cars"] = d["cars"].filter(func(k): return k["x"] > x0 - 100 and k["x"] < x1 + 100)
			for p in d["rain"]:
				p["y"] += p["v"] * dt
				p["x"] -= p["v"] * dt * 0.15
				if p["y"] > C.FLOOR:
					p["y"] = -20.0
					p["x"] = randf_range(x0, x1 + 80)
		1:
			for p in d["spores"]:
				p["y"] -= p["v"] * dt
				if p["y"] < -10.0:
					p["y"] = C.H
					p["x"] = randf_range(x0, x1)
			var tips: Array = meta.get("tips", [])
			if randf() < dt * 1.4 and tips.size() > 0:
				var tp: Array = tips.pick_random()
				d["drops"].append({"x": tp[0], "y": tp[1], "v": 0.0, "splash": 0.0})
			for p in d["drops"]:
				p["v"] += C.G * dt
				p["y"] += p["v"] * dt
			d["drops"] = d["drops"].filter(func(p): return p["y"] < C.FLOOR)
		2:
			for k in d["clouds"]:
				k["x"] += k["v"] * dt
				if k["x"] > 1700:
					k["x"] = -250.0
			d["bird_t"] -= dt
			if d["bird_t"] < 0.0 and d["birds"] == null:
				d["birds"] = {"x": x0 - 60, "y": randf_range(60, 180)}
				d["bird_t"] = randf_range(6, 12)
			if d["birds"] != null:
				d["birds"]["x"] += 70 * dt
				if d["birds"]["x"] > x1 + 100:
					d["birds"] = null
		3:
			for j in d["jelly"]:
				j["ph"] += dt
				j["y"] += sin(j["ph"] * 1.4) * dt * -22.0 - 4.0 * dt
				j["x"] += sin(j["ph"] * 0.3) * dt * 10.0
				if j["y"] < -40.0:
					j["y"] = C.FLOOR
					j["x"] = randf_range(x0, x1)
			for b in d["bub"]:
				b["y"] -= b["v"] * dt
				if b["y"] < -10.0:
					b["y"] = C.FLOOR
					b["x"] = randf_range(x0, x1)
			d["fish_x"] += 60.0 * dt
			if d["fish_x"] > x1 + 300:
				d["fish_x"] = x0 - 300
		4:
			d["erupt_t"] -= dt
			var peaks: Array = meta.get("peaks", [])
			if d["erupt_t"] < 0.0 and peaks.size() > 0:
				d["erupt_t"] = randf_range(2, 5)
				var pk: Array = peaks.pick_random()
				for i in 24:
					d["sparks"].append({"x": pk[0], "y": pk[1], "vx": randf_range(-120, 120), "vy": randf_range(-380, -160), "life": randf_range(1, 2), "c": ["#ffb02e", "#ff6a1f", "#ffd27a"].pick_random()})
			for p in d["sparks"]:
				p["vy"] += 420 * dt
				p["x"] += p["vx"] * dt
				p["y"] += p["vy"] * dt
				p["life"] -= dt
			d["sparks"] = d["sparks"].filter(func(p): return p["life"] > 0.0)
			for s in d["smoke"]:
				s["x"] += s["v"] * dt
				if s["x"] > x1 + 80:
					s["x"] = x0 - 80
			for p in d["emb"]:
				p["y"] -= p["v"] * dt
				p["x"] += sin(t * 2.0 + p["ph"]) * 20.0 * dt
				if p["y"] < -10.0:
					p["y"] = C.H
					p["x"] = randf_range(x0, x1)
		5:
			for k in d["clouds"]:
				k["x"] += k["v"] * dt
				if k["x"] > 1800:
					k["x"] = -400.0
			d["bolt_t"] -= dt
			if d["bolt_t"] < 0.0:
				d["bolt_t"] = randf_range(2.5, 6.0)
				var pts := PackedVector2Array()
				var x := randf_range(x0 + 100, x1 - 100)
				var y := -10.0
				var end := randf_range(220, C.FLOOR)
				while y < end:
					pts.append(Vector2(x, y))
					x += randf_range(-40, 40)
					y += randf_range(20, 46)
				d["bolt"] = {"pts": pts, "t": 0.22}
				flash_sky = 0.5
				Sound.play("thunder", 0.45, 1.0, 0.15)
			if d["bolt"] != null:
				d["bolt"]["t"] -= dt
				if d["bolt"]["t"] <= 0.0:
					d["bolt"] = null
			for u in d["runes"]:
				u["a"] += dt * 0.15
			for p in d["rain"]:
				p["y"] += p["v"] * dt
				p["x"] -= p["v"] * dt * 0.25
				if p["y"] > C.FLOOR:
					p["y"] = -20.0
					p["x"] = randf_range(x0, x1 + 200)
			flash_sky = maxf(0.0, flash_sky - dt * 2.0)
		6:
			for p in d["petals"]:
				p["y"] += p["v"] * dt
				p["x"] += (sin(t * 0.9 + p["ph"]) * 30.0 + 18.0) * dt
				if p["y"] > C.FLOOR + 6 or p["x"] > x1 + 20:
					p["y"] = randf_range(-30, -10)
					p["x"] = randf_range(x0 - 100, x1)
		7:
			d["gust_t"] -= dt
			if d["gust_t"] < 0.0:
				d["gust_t"] = randf_range(5, 9)
				d["gust"] = 1.0
			d["gust"] = maxf(0.0, d["gust"] - dt * 0.4)
			for p in d["snow"]:
				p["y"] += p["v"] * dt
				p["x"] += (sin(t * 1.1 + p["ph"]) * 14.0 + d["gust"] * 160.0 * p["z"] * 0.4) * dt
				if p["y"] > C.FLOOR + 4 or p["x"] > x1 + 20:
					p["y"] = randf_range(-30, -5)
					p["x"] = randf_range(x0 - 120, x1)


# ---------------------------------------------------------------- painters
func _paint_sky_n(ci: CanvasItem) -> void:
	match art:
		2:
			for k in d["clouds"]:
				var s: float = k["s"]
				for i in 4:
					Pen.ell(ci, Vector2(k["x"] + i * 28 * s, k["y"] + sin(i) * 6), 40 * s, 14 * s, Color(1, 0.67, 0.75, 0.2))
		5:
			for k in d["clouds"]:
				var s: float = k["s"]
				for i in 5:
					Pen.ell(ci, Vector2(k["x"] + i * 36 * s, k["y"] + sin(i * 1.7) * 8 * s), 54 * s, 20 * s, Color(0.1, 0.07, 0.2, 0.55))
					Pen.ell(ci, Vector2(k["x"] + i * 36 * s, k["y"] - 6 * s + sin(i * 1.7) * 8 * s), 40 * s, 10 * s, Color(0.35, 0.27, 0.55, 0.18 + flash_sky * 0.5))


func _paint_sky_fx(ci: CanvasItem) -> void:
	match art:
		2:
			var o := Vector2(480, 320)
			for i in 12:
				var a := t * 0.05 + i * 0.5236
				var dir := Vector2(sin(a), -cos(a))
				var n := Vector2(dir.y, -dir.x)
				Pen.fill(ci, PackedVector2Array([o, o + dir * 760 + n * 34, o + dir * 760 - n * 34]), Color(1, 0.86, 0.55, 0.05))
		3:
			for i in 8:
				var x := -40.0 + i * 160 + sin(t * 0.4 + i) * 40
				Pen.fill(ci, PackedVector2Array([Vector2(x - 20, -40), Vector2(x + 20, -40), Vector2(x + 90 + sin(t * 0.3 + i) * 30, C.FLOOR), Vector2(x - 40, C.FLOOR)]), Color(0.47, 0.86, 1, 0.05))
		7:
			# aurora ribbons
			for band in 3:
				var pts := PackedVector2Array()
				var cols := PackedColorArray()
				var base_y := 60.0 + band * 34
				var col: Color = [Color(0.3, 1, 0.75), Color(0.45, 0.75, 1), Color(0.8, 0.5, 1)][band]
				for i in 25:
					var x := -260.0 + i * 70
					var y := base_y + sin(x * 0.006 + t * 0.35 + band) * 26
					pts.append(Vector2(x, y))
					cols.append(Color(col, 0.0))
				for i in range(24, -1, -1):
					var x := -260.0 + i * 70
					var y := base_y + sin(x * 0.006 + t * 0.35 + band) * 26 + 70 + sin(x * 0.02 + t) * 12
					pts.append(Vector2(x, y))
					cols.append(Color(col, 0.16 + 0.06 * sin(t * 0.8 + i * 0.4 + band)))
				ci.draw_polygon(pts, cols)


func _paint_far_fx(ci: CanvasItem) -> void:
	match art:
		4:
			for pk in meta.get("peaks", []):
				Pen.glow(ci, Vector2(pk[0], pk[1]), 90 + sin(t * 3.0 + pk[0]) * 14, Color("#ff6a1f"), 0.5)
			for p in d["sparks"]:
				Pen.glow(ci, Vector2(p["x"], p["y"]), 6, C.col(p["c"]), clampf(p["life"], 0, 1))
				ci.draw_circle(Vector2(p["x"], p["y"]), 1.8, C.col(p["c"], clampf(p["life"], 0, 1)), true, -1.0, true)
		1:
			for p in d["drops"]:
				Pen.ell(ci, Vector2(p["x"], p["y"]), 1.6, 3.5, Color(0.59, 0.94, 1, 0.8))


func _paint_mid_fx(ci: CanvasItem) -> void:
	match art:
		0:
			for s in meta.get("signs", []):
				var on := 1.0 if (sin(t * 2.3 + s[5]) > -0.85 and sin(t * 19.0 + s[5] * 5.0) < 0.96) else 0.15
				var c := C.col(s[4])
				ci.draw_rect(Rect2(s[0], s[1], s[2], 2), Color(c, 0.6 * on))
				ci.draw_rect(Rect2(s[0], s[1] + s[3] - 2, s[2], 2), Color(c, 0.6 * on))
				ci.draw_rect(Rect2(s[0] + 3, s[1] + 3, s[2] - 6, s[3] - 6), Color(c, 0.22 * on))
				Pen.glow(ci, Vector2(s[0] + s[2] * 0.5, s[1] + s[3] * 0.5), s[2] * 0.7, c, 0.35 * on)
			for b in meta.get("beacons", []):
				var a := (sin(t * 4.0 + b[2]) + 1.0) * 0.5
				Pen.glow(ci, Vector2(b[0], b[1]), 10 + a * 6, Color("#ff2a2a"), a)
		1:
			for k in meta.get("cr", []):
				Pen.glow(ci, Vector2(k[0], k[1]), k[2], C.col(k[3]), 0.18 + 0.16 * sin(t * 1.6 + k[4]))
		2:
			for s in meta.get("shrines", []):
				Pen.glow(ci, Vector2(s[0], s[1]), 70 + sin(t * 2.0) * 8, Color("#ffc44d"), 0.45)
		3:
			for p in meta.get("ports", []):
				Pen.glow(ci, Vector2(p[0], p[1]), 60, Color("#3dffc8"), 0.18 + 0.08 * sin(t * 1.3 + p[0]))
		4:
			Pen.glow(ci, Vector2(cam_x, C.FLOOR + 30), 560, Color("#ff4a10"), 0.25 + 0.08 * sin(t * 2.0))
		6:
			for l in meta.get("lanterns", []):
				var fl := 0.75 + 0.25 * sin(t * 7.0 + l[0]) * sin(t * 3.1 + l[0] * 0.3)
				Pen.glow(ci, Vector2(l[0], l[1]), 46, Color("#ffcf7a"), 0.55 * fl)
		7:
			for p in meta.get("ice", []):
				for k in 4:
					var a := maxf(0.0, sin(t * 1.5 + k * 1.7 + p[0]))
					Pen.glow(ci, Vector2(p[0] + (k - 1.5) * 26, p[1] - 30 + k * 9), 14 + a * 10, Color("#dffaff"), a * 0.8)


func _paint_front(ci: CanvasItem) -> void:
	match art:
		0:
			for k in d["cars"]:
				Pen.fill(ci, Pen.rr_pts(k["x"] - 16, k["y"] - 5, 32, 10, 5, 3), Color("#120626"))
			var pts := PackedVector2Array()
			for p in d["rain"]:
				pts.append(Vector2(p["x"], p["y"]))
				pts.append(Vector2(p["x"] + p["l"] * 0.15, p["y"] - p["l"]))
			ci.draw_multiline(pts, Color(0.7, 0.78, 1, 0.32), 1.0)
		2:
			for v in d["vines"]:
				var sw := sin(t * 1.2 + v["ph"]) * 12.0
				var pts := PackedVector2Array([Vector2(v["x"], -10)])
				Pen.quad(pts, Vector2(v["x"], -10), Vector2(v["x"] + sw, v["l"] * 0.5), Vector2(v["x"] + sw * 1.6, v["l"]))
				ci.draw_polyline(pts, Color("#1c3a12"), 3.0, true)
				for k in range(1, 5):
					var yy: float = v["l"] * k / 5.0
					var xx: float = v["x"] + sw * 1.6 * pow(k / 5.0, 1.5)
					Pen.ell(ci, Vector2(xx + 5, yy), 6, 3, Color("#2d5a1c"))
			if d["birds"] != null:
				for i in 5:
					var bx: float = d["birds"]["x"] - absf(i - 2) * 22
					var by: float = d["birds"]["y"] + absf(i - 2) * 12
					var f := sin(t * 10.0 + i) * 5.0
					ci.draw_polyline(PackedVector2Array([Vector2(bx - 8, by - f), Vector2(bx, by), Vector2(bx + 8, by - f)]), Color("#2a0d22"), 2.0, true)
		3:
			for k in d["kelp"]:
				var pts := PackedVector2Array([Vector2(k["x"], C.FLOOR + 4)])
				for i in range(1, 9):
					pts.append(Vector2(k["x"] + sin(t * 1.3 + k["ph"] + i * 0.5) * i * 2.2, C.FLOOR - k["h"] * i / 8.0))
				Pen.limb(ci, pts, 7, C.col(k["c"]))
			for i in d["fish"].size():
				var f: Dictionary = d["fish"][i]
				var fx: float = d["fish_x"] - (i % 4) * 22 - floor(i / 4.0) * 14
				var fy: float = 150 + f["y"] + sin(t * 2.0 + f["o"]) * 6 + floor(i / 4.0) * 16
				Pen.fill(ci, PackedVector2Array([Vector2(fx + 8, fy), Vector2(fx - 6, fy - 4), Vector2(fx - 6, fy + 4)]), Color(0.04, 0.16, 0.27, 0.8))
				Pen.fill(ci, PackedVector2Array([Vector2(fx - 6, fy), Vector2(fx - 11, fy - 4), Vector2(fx - 11, fy + 4)]), Color(0.04, 0.16, 0.27, 0.8))
		4:
			for k in d["chains"]:
				var sw := sin(t * 0.8 + k["ph"]) * 6.0
				var i := 0.0
				while i < k["l"]:
					ci.draw_arc(Vector2(k["x"] + sw * i / k["l"], i), 4.0, 0, TAU, 10, Color("#2b0c09"), 2.5, true)
					i += 10.0
			for s in d["smoke"]:
				Pen.circle(ci, Vector2(s["x"], s["y"] + sin(t * 0.5 + s["s"]) * 8), s["s"], Color(0.24, 0.12, 0.11, 0.18))
		5:
			var pts := PackedVector2Array()
			for p in d["rain"]:
				pts.append(Vector2(p["x"], p["y"]))
				pts.append(Vector2(p["x"] + p["l"] * 0.25, p["y"] - p["l"]))
			ci.draw_multiline(pts, Color(0.75, 0.67, 1, 0.3), 1.0)
			if flash_sky > 0.0:
				ci.draw_rect(Rect2(_x0() - 200, -100, view_w + 600, 800), Color(0.78, 0.7, 1, flash_sky * 0.35))
		6:
			for p in d["petals"]:
				var a: float = t * p["spin"] + p["ph"]
				var s: float = p["s"]
				var c := Color(1, 0.72, 0.85, 0.9) if int(p["ph"] * 10) % 3 else Color(1, 0.9, 0.95, 0.9)
				Pen.ell(ci, Vector2(p["x"], p["y"]), s, s * absf(cos(a)) * 0.55 + 0.6, c)
		7:
			for p in d["snow"]:
				ci.draw_circle(Vector2(p["x"], p["y"]), p["z"], Color(1, 1, 1, 0.55 + p["z"] * 0.1), true, -1.0, true)


func _paint_front_fx(ci: CanvasItem) -> void:
	match art:
		0:
			for k in d["cars"]:
				var sg := signf(k["v"])
				Pen.glow(ci, Vector2(k["x"] + sg * 16, k["y"]), 16, C.col(k["c"]), 0.9)
				Pen.glow(ci, Vector2(k["x"] - sg * 16, k["y"]), 10, Color("#ff2a2a"), 0.8)
				ci.draw_rect(Rect2(k["x"] - 90 if sg > 0 else k["x"] + 16, k["y"] - 1, 74, 2), C.col(k["c"], 0.25))
		1:
			for p in d["spores"]:
				Pen.glow(ci, Vector2(p["x"] + sin(t + p["ph"]) * 14, p["y"]), p["z"] * 4, C.col(p["c"]), 0.7)
		2:
			for p in d["flies"]:
				var a := (sin(t * 3.0 * p["s"] + p["ph"]) + 1.0) * 0.5
				Pen.glow(ci, Vector2(p["x"] + sin(t * 0.7 * p["s"] + p["ph"]) * 30, p["y"] + cos(t * 0.9 * p["s"] + p["ph"]) * 16), 7, Color("#fff27a"), a)
		3:
			for j in d["jelly"]:
				var pu := 1.0 + sin(j["ph"] * 2.8) * 0.12
				var c := C.col(j["c"])
				var s: float = j["s"]
				var pos := Vector2(j["x"], j["y"])
				Pen.glow(ci, pos, 46 * s, c, 0.35)
				var dome := Pen.arc_pts(pos, 20 * s * pu, PI, TAU, 14)
				Pen.fill(ci, dome, Color(c, 0.45))
				for i in 5:
					var x0: float = pos.x + (-14 + i * 7) * s
					var tent := PackedVector2Array([Vector2(x0, pos.y + 2 * s)])
					Pen.quad(tent, tent[0], Vector2(x0 + sin(t * 3.0 + i) * 6 * s, pos.y + 22 * s / pu), Vector2(x0 + sin(t * 2.0 + i) * 8 * s, pos.y + 44 * s / pu), 5)
					ci.draw_polyline(tent, Color(c, 0.45), 1.5, true)
			for b in d["bub"]:
				ci.draw_arc(Vector2(b["x"] + sin(t * 2.0 + b["ph"]) * 4, b["y"]), b["z"], 0, TAU, 10, Color(0.7, 0.94, 1, 0.5), 1.0, true)
		4:
			for p in d["emb"]:
				Pen.glow(ci, Vector2(p["x"], p["y"]), p["z"] * 3.5, Color("#ff8a2a"), 0.6 + 0.4 * sin(t * 9.0 + p["ph"]))
		5:
			for u in d["runes"]:
				var x: float = 480 + cos(u["a"]) * u["r"] * 1.6
				var y: float = 230 + sin(u["a"]) * u["r"] * 0.35
				Pen.glow(ci, Vector2(x, y), 14, Color("#b77dff"), 0.6)
				ci.draw_rect(Rect2(x - 4, y - 4, 8, 8), Color(0.86, 0.75, 1, 0.6), false, 1.5)
			if d["bolt"] != null:
				var bt: float = d["bolt"]["t"]
				ci.draw_polyline(d["bolt"]["pts"], Color(0.63, 0.4, 1, bt * 1.5), 9.0, true)
				ci.draw_polyline(d["bolt"]["pts"], Color(0.86, 0.78, 1, bt * 4.0), 3.0, true)
		6:
			for p in d["flies"]:
				var a := (sin(t * 3.0 * p["s"] + p["ph"]) + 1.0) * 0.5
				Pen.glow(ci, Vector2(p["x"] + sin(t * 0.7 * p["s"] + p["ph"]) * 30, p["y"] + cos(t * 0.9 * p["s"] + p["ph"]) * 16), 8, Color("#ffd27a"), a * 0.8)
		7:
			if d["gust"] > 0.05:
				for i in 6:
					var y := 120.0 + i * 55 + sin(t + i) * 10
					var x := fmod(t * 600.0 + i * 270.0, view_w + 600) + _x0() - 300
					ci.draw_line(Vector2(x, y), Vector2(x + 140, y - 6), Color(1, 1, 1, 0.12 * d["gust"]), 2.0, true)
