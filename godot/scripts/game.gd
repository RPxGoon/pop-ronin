extends Node2D
## The playfield: orbs, hero, bosses, power-ups, hazards, particles and the level flow.
## main.gd starts a level with start_level(), start_endless() or start_demo(),
## and listens to the "finished" signal for the result.

const C = preload("res://scripts/config.gd")
const Pen = preload("res://scripts/pen.gd")
const Layer = preload("res://scripts/layer.gd")
const Hero = preload("res://scripts/hero_draw.gd")
const Player = preload("res://scripts/player.gd")
const WorldBG = preload("res://scripts/world_bg.gd")

signal finished(result: Dictionary)

enum { DEMO, PLAY, ENDLESS }
const ENDLESS_ARTS := [0, 6, 1, 2, 7, 3, 4, 5]
const CONFETTI := ["#ff3fa4", "#45f0ff", "#ffd23f", "#8dff5a", "#b77dff"]
const HYPE := ["NICE!", "SWEET!", "SLICK!", "SICK!", "RONIN RAMPAGE!", "UNSTOPPABLE!"]


# ---------------------------------------------------------------- objects
class Orb:
	var x: float
	var y: float
	var s: int
	var r: float
	var vx: float
	var vy: float
	var t: String
	var hp: int
	var sq := 0.0
	var blink: float
	var ph: float

	func _init(px: float, py: float, size: int, typ: String, dir: float, pvy: float) -> void:
		x = px
		y = py
		s = size
		r = C.R[size]
		vx = dir * C.VX[size]
		vy = pvy
		t = typ
		hp = 2 if typ == "a" else 1
		blink = randf_range(1, 5)
		ph = randf() * TAU

	func ghost_a() -> float:
		return (sin(ph) + 1.0) * 0.5

	func hidden() -> bool:
		return t == "g" and ghost_a() < 0.28


class Boss:
	var x := 480.0
	var y := 150.0
	var r := 70.0
	var hp := 44.0
	var max_hp := 44.0
	var t := 0.0
	var spit_t := 2.6
	var slam_t := 8.0
	var mode := "float"
	var vy := 0.0
	var wt := 0.0
	var hit_t := 0.0
	var phase := 1
	var mouth := 0.0
	var death_t := 0.0
	var idx := 0
	var def := {}
	var tex: Texture2D

	func _init(i: int) -> void:
		idx = i
		def = C.BOSSES[i]
		hp = def["hp"]
		max_hp = hp
		r = def["r"]
		spit_t = 2.6
		tex = load("res://art/orbs/boss_%d.png" % i)


# ---------------------------------------------------------------- state
var mode := DEMO
var running := true
var bot := false           # the computer plays (title screen and automatic tests)
var god := false           # the hero cannot be hurt (automatic tests)

var in_left := false
var in_right := false
var in_fire := false
var dash_q := false

var bg: Node2D
var cam: Camera2D
var view_w := 960.0
var view_h := 540.0
var cam_x := 480.0
var cam_y := 270.0
var zoom_punch := 0.0

var season := 0
var lidx := 0
var lv := {}
var art := 0
var LW := 960.0
var plats: Array = []
var orbs: Array = []
var ropes: Array = []
var bolts: Array = []
var items: Array = []
var parts: Array = []
var texts: Array = []
var pending: Array = []
var zaps: Array = []
var strikes: Array = []
var boss: Boss = null
var player
var T := 0.0

var score := 0
var lives := 5
var time_left := 60.0
var t_total := 60.0
var combo := 0
var combo_t := 0.0
var max_combo := 0
var hurt_count := 0
var coins_got := 0
var pops := 0
var ready_t := 0.0
var done := false
var dead := false
var done_t := 0.0
var dead_t := 0.0
var lt := 0.0
var forced_drop := ""
var fx_warp := 0.0
var fx_freeze := 0.0
var slow_t := 0.0
var hit_stop := 0.0
var shake := 0.0
var flash := 0.0
var flash_col := Color.WHITE
var ice := false
var storm := false
var storm_t := 4.0
var wave := 0
var wave_t := -1.0
var tip_key := ""
var reported := false
var orb_tex := {}

var _l_plat: Node2D
var _l_back: Node2D
var _l_main: Node2D
var _l_front: Node2D
var _l_text: Node2D


func _ready() -> void:
	bg = WorldBG.new()
	add_child(bg)
	_l_plat = Layer.create(self, _paint_plats)
	_l_back = Layer.create(self, _paint_back, true)
	_l_main = Layer.create(self, _paint_main)
	_l_main.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_l_front = Layer.create(self, _paint_front, true)
	_l_text = Layer.create(self, _paint_text)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	for k in ["n0", "n1", "n2", "n3", "n4", "a", "t", "v", "g"]:
		orb_tex[k] = load("res://art/orbs/orb_%s.png" % k)
	start_demo()


# ---------------------------------------------------------------- starting
func _reset_common(def: Dictionary, world: int) -> void:
	art = world
	bg.set_world(world)
	lv = def
	# Normal levels stretch to fill wide phone screens; the layout stays centred.
	var off := 0.0
	if def.has("wide"):
		LW = float(def["wide"])
	else:
		LW = maxf(C.W, floorf(get_viewport_rect().size.x - 8.0)) if is_inside_tree() else C.W
		off = (LW - C.W) * 0.5
	plats = []
	for p in def.get("p", []):
		plats.append({"x0": float(p[0]) + off, "x": float(p[0]) + off, "y": float(p[1]), "w": float(p[2]), "h": float(p[3]),
			"amp": float(p[4]) if p.size() > 4 else 0.0, "per": float(p[5]) if p.size() > 5 else 1.0})
	orbs = []
	for o in def.get("o", []):
		var s: int = o[1]
		orbs.append(Orb.new(float(o[0]) + off, maxf(C.R[s] + 24.0, 150.0 - s * 6.0), s, o[2], float(o[3]), 0.0))
	ropes = []
	bolts = []
	items = []
	parts = []
	texts = []
	pending = []
	zaps = []
	strikes = []
	boss = Boss.new(int(def["boss"])) if def.has("boss") else null
	player = Player.new(LW * 0.5, C.FLOOR, Save.look())
	time_left = float(def.get("t", 60))
	t_total = time_left
	combo = 0
	combo_t = 0.0
	max_combo = 0
	hurt_count = 0
	fx_warp = 0.0
	fx_freeze = 0.0
	slow_t = 0.0
	hit_stop = 0.0
	shake = 0.0
	flash = 0.0
	ready_t = 1.5
	done = false
	dead = false
	done_t = 0.0
	dead_t = 0.0
	lt = 0.0
	forced_drop = str(def.get("drop", ""))
	ice = bool(def.get("ice", false))
	storm = bool(def.get("storm", false))
	storm_t = 4.0
	tip_key = str(def.get("tip", ""))
	reported = false
	cam_x = _cam_target()
	running = true


func start_level(s: int, i: int) -> void:
	mode = PLAY
	season = s
	lidx = i
	var def: Dictionary = C.level(s, i)
	_reset_common(def, C.SEASONS[s]["art"])
	score = 0
	lives = C.START_LIVES
	coins_got = 0
	pops = 0
	Sound.music("boss" if def.has("boss") else C.WORLDS[art]["music"])


func start_endless() -> void:
	mode = ENDLESS
	wave = 0
	score = 0
	lives = C.START_LIVES
	coins_got = 0
	pops = 0
	_next_wave()


func _next_wave() -> void:
	wave += 1
	var w: int = ENDLESS_ARTS[int((wave - 1) / 5) % ENDLESS_ARTS.size()]
	var def := _gen_wave(wave, w)
	var keep_lives := lives
	var keep_score := score
	_reset_common(def, w)
	lives = keep_lives
	score = keep_score
	ready_t = 1.2
	wave_t = -1.0
	Sound.music(C.WORLDS[w]["music"])
	_text(Vector2(LW * 0.5, 170), "WAVE %d" % wave, Color("#45f0ff"), 44, 1.6)


## Builds an endless wave: more and bigger orbs, more orb types and moving platforms as waves go up.
func _gen_wave(n: int, w: int) -> Dictionary:
	var pool := ["n"]
	if n >= 3: pool.append("g")
	if n >= 5: pool.append("a")
	if n >= 7: pool.append("t")
	if n >= 9: pool.append("v")
	var max_s := mini(4, 1 + int(n / 3))
	var count := mini(6, 1 + int(n / 4))
	var o := []
	var pop_total := 0.0
	for i in count:
		var s := clampi(max_s - (i % 2), 0, 4)
		var typ: String = "n" if i == 0 and n < 6 else pool.pick_random()
		var x := lerpf(140.0, 820.0, (i + 0.5) / count) + randf_range(-40, 40)
		o.append([x, s, typ, 1 if i % 2 == 0 else -1])
		pop_total += (pow(2, s + 1) - 1) * (1.6 if typ == "t" else 1.0)
	var p := []
	if n >= 4 and randf() < 0.7:
		var k := randi_range(1, 2)
		for i in k:
			var px := randf_range(80, 720)
			var row := [px, randf_range(210, 300), randf_range(120, 180), 22]
			if n >= 8 and randf() < 0.5:
				row.append(randf_range(60, 140) * (1 if randf() < 0.5 else -1))
				row.append(randf_range(5, 8))
			p.append(row)
	return {"n": "Wave %d" % n, "t": int(20 + pop_total * 1.7), "o": o, "p": p,
		"ice": w == 7, "storm": w == 5 and n >= 10}


## The attract mode on the title screen: the computer plays in the background.
func start_demo(world: int = -1) -> void:
	mode = DEMO
	if world < 0:
		world = 0
		for s in C.SEASONS.size():
			if Save.season_unlocked(s):
				world = C.SEASONS[s]["art"]
	var def := {"t": 999, "o": [[200, 3, "n", 1], [700, 2, "v", -1], [480, 1, "t", 1], [860, 2, "a", -1], [100, 1, "g", 1]]}
	_reset_common(def, world)
	for o in orbs:
		o.y = randf_range(120, 300)
		o.vy = randf_range(-200, 0)
	ready_t = 0.0
	score = 0
	lives = 5
	Sound.music("menu")


# ---------------------------------------------------------------- frame loop
func _process(delta: float) -> void:
	var vr := get_viewport_rect().size
	view_w = vr.x
	view_h = vr.y
	if not running:
		return
	var dt := minf(delta, 0.05)
	T += dt
	player.t += dt
	if bot or mode == DEMO:
		_ai()
	_step(dt)
	_update_camera(dt)
	bg.tick(dt, cam_x, view_w, player.x)
	for l in [_l_plat, _l_back, _l_main, _l_front, _l_text]:
		l.queue_redraw()


func _cam_target() -> float:
	var lo := minf(LW * 0.5, view_w * 0.5 - 40.0)
	var hi := maxf(LW * 0.5, LW - view_w * 0.5 + 40.0)
	return clampf(player.x if player else LW * 0.5, lo, hi)


func _update_camera(dt: float) -> void:
	cam_x = lerpf(cam_x, _cam_target(), minf(1.0, dt * 6.0))
	var bottom := 540.0 + minf(40.0, maxf(0.0, view_h - 540.0) * 0.3)
	cam_y = bottom - view_h * 0.5
	var sh := shake if bool(Save.opt("shake")) else 0.0
	zoom_punch = maxf(0.0, zoom_punch - dt * 0.5)
	cam.position = Vector2(cam_x + randf_range(-sh, sh) * 0.5, cam_y + randf_range(-sh, sh) * 0.5)
	cam.zoom = Vector2.ONE * (1.0 + zoom_punch)


func _step(dt: float) -> void:
	if hit_stop > 0.0:
		hit_stop -= dt
		_update_parts(dt * 0.15)
		return
	if slow_t > 0.0:
		slow_t -= dt
	var d := dt * (0.32 if slow_t > 0.0 else 1.0)
	lt += d
	if ready_t > 0.0:
		var before := ready_t
		ready_t -= d
		if mode != DEMO:
			if before > 0.75 and ready_t <= 0.75:
				Sound.play("ready")
			if before > 0.0 and ready_t <= 0.0:
				Sound.play("go")
	_update_player(d)
	fx_warp -= d
	fx_freeze -= d
	var sf := 0.0 if fx_freeze > 0.0 else (0.45 if fx_warp > 0.0 else 1.0)
	var od := 0.0 if ready_t > 0.0 else d * sf
	for p in plats:
		if p["amp"] != 0.0:
			p["x"] = p["x0"] + sin(lt * TAU / p["per"]) * p["amp"]
	if od > 0.0:
		var n := 2 if od > 0.018 else 1
		for k in n:
			for o in orbs:
				_update_orb(o, od / n)
	for o in orbs:
		o.ph += d * 1.5
		o.sq = maxf(0.0, o.sq - d * 3.5)
		o.blink -= d
		if o.blink < -0.12:
			o.blink = randf_range(2, 5)
	if boss:
		_update_boss(d, 0.0 if ready_t > 0.0 else (0.0 if sf == 0.0 else (0.55 if sf < 1.0 else 1.0)))
	_update_ropes(d)
	_update_bolts(d)
	_update_items(d)
	for i in range(pending.size() - 1, -1, -1):
		var q: Dictionary = pending[i]
		q["t"] -= d
		if q["t"] <= 0.0:
			pending.remove_at(i)
			if q["o"] in orbs:
				if q.get("hit", false):
					_hit_orb(q["o"])
				else:
					_pop_orb(q["o"])
	if storm and mode != DEMO:
		_update_storm(d)
	if not done and not dead and not player.dead and mode != DEMO:
		for o in orbs:
			if o.hidden():
				continue
			if _orb_hits_player(o):
				_hurt(false)
				break
	if not done and not dead and ready_t <= 0.0 and mode != DEMO:
		var before_t := time_left
		time_left -= d
		if time_left < 10.0 and floor(before_t) != floor(time_left):
			Sound.play("tick")
		if time_left <= 0.0:
			time_left = 20.0
			player.inv = 0.0
			player.dinv = 0.0
			_text(Vector2(player.x, 220), "TIME!", Color("#ff4f8b"), 44, 1.2)
			_hurt(true)
	combo_t -= d
	if combo_t <= 0.0:
		combo = 0
	if not done and not dead and orbs.is_empty() and boss == null and pending.is_empty():
		if mode == DEMO:
			_demo_refill()
		elif mode == ENDLESS:
			if wave_t < 0.0:
				wave_t = 1.6
				var bonus := 1000 + wave * 250
				score += bonus
				Sound.play("clear")
				_text(Vector2(player.x, 200), "WAVE CLEAR +%s" % C.fmt(bonus), Color("#ffd23f"), 30, 1.4)
				for i in 30:
					_part(Vector2(cam_x + randf_range(-view_w * 0.5, view_w * 0.5), -10), Vector2(randf_range(-60, 60), randf_range(50, 220)), randf_range(1.5, 2.8), C.col(CONFETTI.pick_random()), randf_range(3, 6), "conf", 220)
		else:
			_level_cleared()
	if mode == ENDLESS and wave_t >= 0.0:
		wave_t -= dt
		if wave_t < 0.0:
			_next_wave()
	if done:
		done_t += dt
		if done_t > 1.9 and not reported:
			reported = true
			_report_clear()
	if dead:
		dead_t += dt
		if dead_t > 1.5 and not reported:
			reported = true
			_report_over()
	_update_parts(d)


func _demo_refill() -> void:
	for i in 3:
		var o := Orb.new(randf_range(120, 840), randf_range(80, 160), randi_range(1, 3), ["n", "n", "a", "t", "v", "g"].pick_random(), 1.0 if randf() < 0.5 else -1.0, randf_range(-200, 0))
		orbs.append(o)


# ---------------------------------------------------------------- hero
func _update_player(d: float) -> void:
	var p = player
	if p.dead:
		p.dy += 1300.0 * d
		p.y = minf(p.y + p.dy * d, C.H + 120)
		p.update_scarf(d)
		return
	var dir := (-1 if in_left else 0) + (1 if in_right else 0)
	if done:
		p.vx = lerpf(p.vx, 0.0, minf(1.0, d * 10.0))
		p.y = C.FLOOR - absf(sin(done_t * 7.0)) * 16.0
	else:
		if dash_q and p.dash_cd <= 0.0 and p.dash_t <= 0.0:
			p.dash_t = C.DASH_TIME
			p.dash_cd = C.DASH_COOLDOWN
			if dir != 0:
				p.face = dir
			p.dinv = 0.32
			Sound.play("dash")
			Sound.buzz(12, 0.3)
			_burst(Vector2(p.x, C.FLOOR - 20), Color("#45f0ff"), 14, 200, 2.5, "spark")
			_ring(Vector2(p.x, C.FLOOR - 24), 40, Color("#45f0ff"), 0.25)
		if p.dash_t > 0.0:
			p.dash_t -= d
			p.vx = p.face * C.DASH_SPEED
			p.trail_t -= d
			if p.trail_t <= 0.0:
				p.trail_t = 0.025
				p.trail.append({"x": p.x, "y": p.y, "f": p.face, "run": p.run, "a": 0.5})
		else:
			var accel := 3.2 if ice else 16.0
			p.vx = lerpf(p.vx, dir * C.PLAYER_SPEED, minf(1.0, d * accel))
			if dir != 0:
				p.face = dir
	dash_q = false
	p.dash_cd -= d
	p.dinv -= d
	p.inv -= d
	p.hurt_t -= d
	p.shoot_t -= d
	p.fire_cd -= d
	var nx: float = clampf(p.x + p.vx * d, 16.0, LW - 16.0)
	if nx != p.x + p.vx * d and ice:
		p.vx *= -0.3
	p.x = nx
	p.run += absf(p.vx) * d * 0.045
	if p.weapon != p.base_weapon:
		p.weapon_t -= d
		if p.weapon_t <= 0.0:
			p.weapon = p.base_weapon
			_text(Vector2(p.x, C.FLOOR - 90), C.WEAPONS[p.weapon]["name"], Color("#cfc3ff"), 16, 0.7)
	for tr in p.trail:
		tr["a"] -= d * 2.2
	p.trail = p.trail.filter(func(tr): return tr["a"] > 0.0)
	if absf(p.vx) > 200.0 and randf() < d * 12.0 and p.dash_t <= 0.0:
		_part(Vector2(p.x - p.face * 8, C.FLOOR - 2), Vector2(-p.face * randf_range(20, 80), randf_range(-60, -20)), 0.4, Color(1, 1, 1, 0.5), randf_range(2, 4), "smoke", 0)
	if ice and absf(p.vx) > 120.0 and randf() < d * 20.0:
		_part(Vector2(p.x, C.FLOOR - 1), Vector2(-p.vx * 0.2, randf_range(-50, -10)), 0.35, Color(0.85, 0.97, 1, 0.8), 1.6, "spark", 200)
	if in_fire and not done and ready_t <= 0.2:
		_try_fire()
	p.update_scarf(d)


func _rope_top(x: float) -> float:
	var top := 0.0
	for p in plats:
		if x >= p["x"] and x <= p["x"] + p["w"]:
			top = maxf(top, p["y"] + p["h"])
	return top


func _try_fire() -> void:
	var p = player
	if p.fire_cd > 0.0 or p.dead:
		return
	var w: String = p.weapon
	var hx: float = p.x + p.face * 9
	match w:
		"laser":
			bolts.append({"x": hx, "y": C.FLOOR - 64, "vx": 0.0, "vy": -1350.0, "k": "laser"})
			bolts.append({"x": hx + 6, "y": C.FLOOR - 54, "vx": 0.0, "vy": -1350.0, "k": "laser"})
			p.fire_cd = 0.14
			p.shoot_t = 0.14
			Sound.play("laser", 0.7)
		"kunai":
			for a in [-0.26, 0.0, 0.26]:
				bolts.append({"x": hx, "y": C.FLOOR - 60, "vx": sin(a) * 1100.0, "vy": -cos(a) * 1100.0, "k": "kunai"})
			p.fire_cd = 0.38
			p.shoot_t = 0.2
			Sound.play("shoot", 0.8, 1.25)
			_burst(Vector2(hx, C.FLOOR - 60), Color("#8dff5a"), 6, 160, 2, "spark")
		_:
			var max_ropes := 2 if w == "twin" else 1
			if ropes.size() >= max_ropes:
				return
			ropes.append({"x": hx, "tip": C.FLOOR - 56, "top": _rope_top(hx), "stuck": 0.0, "sticky": w == "anchor",
				"thunder": w == "thunder", "t": 0.0})
			p.fire_cd = 0.16
			p.shoot_t = 0.22
			Sound.play("shoot")
			_burst(Vector2(hx, C.FLOOR - 60), C.col(C.WEAPONS[w]["col"]), 6, 160, 2, "spark")


func _hurt(force: bool) -> void:
	var p = player
	if done or dead or mode == DEMO:
		return
	if not force and p.untouchable():
		return
	if god:
		return
	if p.shield and not force:
		p.shield = false
		p.inv = 1.3
		Sound.play("shield")
		_ring(Vector2(p.x, C.FLOOR - 30), 80, Color("#6bffd0"), 0.5)
		_burst(Vector2(p.x, C.FLOOR - 30), Color("#6bffd0"), 24, 300, 3, "spark")
		shake = 8.0
		_push_away(140)
		return
	lives -= 1
	hurt_count += 1
	p.inv = C.HURT_INVULN
	p.hurt_t = 0.5
	shake = 16.0
	flash = 0.45
	flash_col = Color("#ff3355")
	Sound.play("hurt")
	Sound.buzz(60, 0.8)
	hit_stop = 0.14
	combo = 0
	_burst(Vector2(p.x, C.FLOOR - 30), Color("#ff5a7a"), 26, 320, 3.5)
	_push_away(170)
	if lives <= 0:
		lives = 0
		dead = true
		dead_t = 0.0
		p.dead = true
		p.dy = -420.0
		Sound.play("over")


func _push_away(rad: float) -> void:
	for o in orbs:
		if absf(o.x - player.x) < rad + o.r and o.y > C.FLOOR - 260:
			o.vy = -C.bounce_v(o.s) * 0.85
			o.vx = signf(o.x - player.x if o.x != player.x else 1.0) * absf(o.vx)


func _orb_hits_player(o: Orb) -> bool:
	var p = player
	var nx := clampf(o.x, p.x - 11, p.x + 11)
	var ny := clampf(o.y, C.FLOOR - 54, C.FLOOR - 4)
	return Vector2(o.x - nx, o.y - ny).length() < o.r * 0.86


# ---------------------------------------------------------------- orbs
func _update_orb(o: Orb, d: float) -> void:
	o.vy += C.G * d
	o.x += o.vx * d
	o.y += o.vy * d
	if o.y + o.r > C.FLOOR:
		o.y = C.FLOOR - o.r
		o.vy = -C.bounce_v(o.s)
		o.sq = 1.0
		if o.s >= 3:
			shake = maxf(shake, 1.5)
			for i in 4:
				_part(Vector2(o.x + randf_range(-o.r, o.r) * 0.6, C.FLOOR - 2), Vector2(randf_range(-80, 80), randf_range(-80, -20)), 0.4, Color(1, 1, 1, 0.35), randf_range(2, 5), "smoke", 0)
	if o.x - o.r < 0.0:
		o.x = o.r
		o.vx = absf(o.vx)
	if o.x + o.r > LW:
		o.x = LW - o.r
		o.vx = -absf(o.vx)
	if o.y - o.r < 0.0:
		o.y = o.r
		o.vy = absf(o.vy)
	for p in plats:
		var nx := clampf(o.x, p["x"], p["x"] + p["w"])
		var ny := clampf(o.y, p["y"], p["y"] + p["h"])
		var dx := o.x - nx
		var dy := o.y - ny
		var dd := sqrt(dx * dx + dy * dy)
		if dd < o.r:
			if dd == 0.0:
				dx = 0.0
				dy = -1.0 if o.y < p["y"] + p["h"] * 0.5 else 1.0
				dd = 1.0
				o.y = p["y"] - o.r if dy < 0.0 else p["y"] + p["h"] + o.r
			else:
				var k := (o.r - dd) / dd
				o.x += dx * k
				o.y += dy * k
			if absf(dy) >= absf(dx):
				if dy < 0.0:
					o.vy = -C.bounce_v(o.s)
					o.sq = 1.0
				else:
					o.vy = absf(o.vy)
			else:
				o.vx = signf(dx) * absf(o.vx)


func _hit_orb(o: Orb) -> bool:
	if o.hidden():
		return false
	if o.t == "a" and o.hp > 1:
		o.hp -= 1
		o.sq = 0.7
		Sound.play("armor")
		_burst(Vector2(o.x, o.y - o.r * 0.5), Color("#e8f2ff"), 14, 260, 2.5, "spark")
		shake = maxf(shake, 4.0)
		score += 25
		_text(Vector2(o.x, o.y - o.r - 6), "CRACK", Color("#cfe3ff"), 16, 0.6)
		return true
	_pop_orb(o)
	return true


func _pop_orb(o: Orb) -> void:
	var i := orbs.find(o)
	if i < 0:
		return
	orbs.remove_at(i)
	pops += 1
	combo += 1
	combo_t = C.COMBO_TIME
	max_combo = maxi(max_combo, combo)
	var mult := mini(8, 1 + int((combo - 1) / 3))
	var pts: int = C.POP_PTS[o.s] * mult
	if mode != DEMO:
		score += pts
		_text(Vector2(o.x, o.y - 10), ("%d x%d" % [pts, mult]) if mult > 1 else str(pts), Color("#ffd23f") if mult > 1 else Color.WHITE, 20 if mult > 1 else 16, 0.9)
	Sound.play("pop%d" % o.s)
	if combo >= 3 and mode != DEMO:
		Sound.play("combo", 0.8, 1.0 + minf(0.6, combo * 0.03))
		if combo % 6 == 0:
			_text(Vector2(player.x, C.FLOOR - 130), HYPE[mini(int(combo / 6) - 1, HYPE.size() - 1)], Color("#ff3fa4"), 30, 1.1)
	var col := C.col(C.orb_col(o.t, o.s))
	var pos := Vector2(o.x, o.y)
	_burst(pos, col, 10 + o.s * 6, 220 + o.s * 60, 3 + o.s * 0.6)
	_burst(pos, Color.WHITE, 6 + o.s * 2, 300 + o.s * 50, 2, "spark")
	_ring(pos, o.r * 2.2, col, 0.35)
	for k in 4 + o.s * 2:
		_part(pos, Vector2(randf_range(-160, 160), randf_range(-260, -40)), randf_range(0.5, 1), col, randf_range(3, 6 + o.s), "drop", 900)
	shake = maxf(shake, 2 + o.s * 1.6)
	hit_stop = maxf(hit_stop, 0.05 if o.s >= 3 else 0.018)
	if mode != DEMO:
		Sound.buzz(8 + o.s * 4, 0.25 + o.s * 0.1)
	if o.s > 0:
		var n := 3 if o.t == "t" else 2
		var dirs := [-1.0, 0.3, 1.0] if n == 3 else [-1.0, 1.0]
		var ct := "g" if o.t == "g" else "n"
		for k in n:
			var ch := Orb.new(o.x + dirs[k] * o.r * 0.4, o.y, o.s - 1, ct, dirs[k], -maxf(330.0, C.bounce_v(o.s - 1) * 0.72))
			ch.vx = dirs[k] * C.VX[o.s - 1]
			if n == 3 and k == 1:
				ch.vx = C.VX[o.s - 1] * 0.3 * (-1.0 if randf() < 0.5 else 1.0)
			ch.sq = 0.6
			ch.y = maxf(ch.r + 2, ch.y)
			orbs.append(ch)
	if o.t == "v":
		_explode(pos)
	_drop(pos)
	# The last orb of a level gets a slow-motion zoom.
	if mode == PLAY and orbs.is_empty() and boss == null and pending.is_empty():
		zoom_punch = 0.12
		slow_t = maxf(slow_t, 0.6)


func _explode(pos: Vector2) -> void:
	Sound.play("boom")
	Sound.buzz(40, 0.7)
	shake = maxf(shake, 12.0)
	flash = 0.25
	flash_col = Color("#ffb060")
	_ring(pos, 150, Color("#ffb060"), 0.45)
	_ring(pos, 90, Color("#fff2c0"), 0.3)
	_burst(pos, Color("#ffb02e"), 40, 420, 4)
	_burst(pos, Color("#ff4f1a"), 20, 260, 6, "smoke")
	_text(pos + Vector2(0, -30), "BOOM", Color("#ffb060"), 26, 0.8)
	for o in orbs:
		if pos.distance_to(Vector2(o.x, o.y)) < 150 + o.r and not _is_pending(o):
			pending.append({"o": o, "t": 0.08 + randf() * 0.08})
	if boss and boss.mode != "dead" and pos.distance_to(Vector2(boss.x, boss.y)) < 170 + boss.r:
		_damage_boss(4, pos)


func _is_pending(o: Orb) -> bool:
	for q in pending:
		if q["o"] == o:
			return true
	return false


func _drop(pos: Vector2) -> void:
	if mode == DEMO:
		return
	var k := ""
	if forced_drop != "":
		k = forced_drop
		forced_drop = ""
	else:
		var r := randf()
		if r < C.POWERUP_CHANCE:
			var tot := 0.0
			for pw in C.POWERUPS:
				tot += pw[1]
			var q := randf() * tot
			for pw in C.POWERUPS:
				q -= pw[1]
				if q <= 0.0:
					k = pw[0]
					break
		elif r < C.POWERUP_CHANCE + C.COIN_CHANCE:
			k = "coin"
	if k != "":
		items.append({"k": k, "x": clampf(pos.x, 20, LW - 20), "y": clampf(pos.y, 20, C.FLOOR - 20), "vy": -220.0,
			"life": 6.0 if k == "coin" else 8.0, "t": 0.0})


func _apply_item(k: String) -> void:
	var p = player
	if k == "coin":
		Sound.play("coin")
		score += 250
		coins_got += C.COIN_PICKUP
		_text(Vector2(p.x, C.FLOOR - 80), "+250", Color("#ffd23f"), 16, 0.7)
		return
	Sound.play("power")
	Sound.buzz(20, 0.4)
	var col := C.col(C.ITEM_COLS.get(k, "#ffffff"))
	_text(Vector2(p.x, C.FLOOR - 90), C.ITEM_NAMES.get(k, k), col, 22, 1.1)
	_ring(Vector2(p.x, C.FLOOR - 30), 60, col, 0.4)
	match k:
		"twin", "anchor", "laser", "kunai", "thunder":
			p.weapon = k
			p.weapon_t = C.WEAPONS[k]["time"]
		"shield":
			p.shield = true
			Sound.play("shield")
		"warp":
			fx_warp = 7.0
			Sound.play("warp")
		"freeze":
			fx_freeze = 4.5
			Sound.play("freeze")
		"nova":
			flash = 0.4
			flash_col = Color("#ffd27a")
			_ring(Vector2(p.x, C.FLOOR - 30), 900, Color("#ffd27a"), 0.7)
			var i := 0
			for o in orbs:
				pending.append({"o": o, "t": 0.05 + i * 0.04})
				i += 1
			if boss:
				_damage_boss(6, Vector2(boss.x, boss.y))
		"clock":
			time_left += 15.0
		"life":
			lives = mini(9, lives + 1)


# ---------------------------------------------------------------- weapons in flight
func _update_ropes(d: float) -> void:
	for i in range(ropes.size() - 1, -1, -1):
		var r: Dictionary = ropes[i]
		var kill := false
		r["t"] += d
		if r["stuck"] > 0.0:
			r["stuck"] -= d
			if r["stuck"] <= 0.0:
				kill = true
		else:
			r["tip"] -= C.ROPE_SPEED * d
			if r["tip"] <= r["top"]:
				r["tip"] = r["top"]
				if r["sticky"]:
					r["stuck"] = C.ANCHOR_STICK
					_burst(Vector2(r["x"], r["top"] + 4), Color("#ffd23f"), 8, 160, 2, "spark")
				else:
					kill = true
					_burst(Vector2(r["x"], r["top"] + 2), Color("#45f0ff"), 6, 140, 2, "spark")
		if not kill:
			for o in orbs:
				if absf(o.x - r["x"]) < o.r + 2 and o.y + o.r > r["tip"] and o.y - o.r < C.FLOOR:
					if _hit_orb(o):
						kill = true
						if r["thunder"]:
							_chain_zap(o)
						break
		if not kill and boss and boss.mode != "dead" and absf(boss.x - r["x"]) < boss.r * 0.9 and boss.y + boss.r > r["tip"]:
			_damage_boss(1, Vector2(r["x"], maxf(r["tip"], boss.y)))
			kill = true
		if kill:
			ropes.remove_at(i)


## Thunder Hook: the hit arcs to the nearest other orb.
func _chain_zap(from: Orb) -> void:
	var best: Orb = null
	var bd := 260.0
	for o in orbs:
		if o == from or o.hidden() or _is_pending(o):
			continue
		var dd := Vector2(o.x - from.x, o.y - from.y).length()
		if dd < bd:
			bd = dd
			best = o
	if best:
		zaps.append({"a": Vector2(from.x, from.y), "b": Vector2(best.x, best.y), "t": 0.25})
		pending.append({"o": best, "t": 0.08, "hit": true})
		Sound.play("thunder", 0.35, 1.6)


func _update_bolts(d: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		var kill := false
		b["x"] += b["vx"] * d
		b["y"] += b["vy"] * d
		if b["y"] < 0.0 or b["x"] < 0.0 or b["x"] > LW:
			kill = true
		for p in plats:
			if b["x"] >= p["x"] and b["x"] <= p["x"] + p["w"] and b["y"] <= p["y"] + p["h"] and b["y"] >= p["y"] - 30:
				kill = true
				_burst(Vector2(b["x"], p["y"] + p["h"]), C.col(C.WEAPONS[b["k"]]["col"]), 4, 120, 2, "spark")
				break
		if not kill:
			for o in orbs:
				if not o.hidden() and Vector2(o.x - b["x"], o.y - b["y"]).length() < o.r + 4:
					_hit_orb(o)
					kill = true
					break
		if not kill and boss and boss.mode != "dead" and Vector2(boss.x - b["x"], boss.y - b["y"]).length() < boss.r:
			_damage_boss(0.4 if b["k"] == "laser" else 0.8, Vector2(b["x"], b["y"]))
			kill = true
		if kill:
			bolts.remove_at(i)


func _update_items(d: float) -> void:
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		it["t"] += d
		it["vy"] += 900.0 * d
		it["y"] += it["vy"] * d
		if it["y"] > C.FLOOR - 16:
			it["y"] = C.FLOOR - 16
			it["vy"] = 0.0
		it["life"] -= d
		if not player.dead and absf(it["x"] - player.x) < 30 and it["y"] > C.FLOOR - 90:
			_apply_item(it["k"])
			items.remove_at(i)
		elif it["life"] <= 0.0:
			items.remove_at(i)


# ---------------------------------------------------------------- storm hazard
func _update_storm(d: float) -> void:
	if ready_t <= 0.0 and not done and not dead:
		storm_t -= d
		if storm_t <= 0.0:
			storm_t = randf_range(3.5, 6.0)
			var x := clampf(player.x + randf_range(-160, 160), 30, LW - 30)
			strikes.append({"x": x, "warn": 1.1, "hit": 0.0, "pts": PackedVector2Array()})
	for i in range(strikes.size() - 1, -1, -1):
		var s: Dictionary = strikes[i]
		if s["warn"] > 0.0:
			s["warn"] -= d
			if s["warn"] <= 0.0:
				s["hit"] = 0.3
				var pts := PackedVector2Array()
				var x: float = s["x"]
				var y := -20.0
				while y < C.FLOOR:
					pts.append(Vector2(x, y))
					x = s["x"] + randf_range(-18, 18)
					y += randf_range(24, 44)
				pts.append(Vector2(s["x"], C.FLOOR))
				s["pts"] = pts
				Sound.play("thunder", 0.9)
				Sound.buzz(30, 0.6)
				shake = maxf(shake, 10.0)
				flash = maxf(flash, 0.25)
				flash_col = Color("#c8b4ff")
				_burst(Vector2(s["x"], C.FLOOR - 4), Color("#d8c8ff"), 24, 340, 3, "spark")
				_ring(Vector2(s["x"], C.FLOOR - 6), 70, Color("#b77dff"), 0.4)
				if absf(player.x - s["x"]) < 30:
					_hurt(false)
				for o in orbs:
					if absf(o.x - s["x"]) < o.r + 26 and not _is_pending(o):
						pending.append({"o": o, "t": 0.05, "hit": true})
		else:
			s["hit"] -= d
			if s["hit"] <= 0.0:
				strikes.remove_at(i)


# ---------------------------------------------------------------- bosses
func _damage_boss(n: float, pos: Vector2) -> void:
	var b := boss
	if b == null or b.mode == "dead":
		return
	b.hp -= n
	b.hit_t = 0.14
	Sound.play("boss_hit")
	_burst(pos, Color("#d6a8ff"), 10, 260, 3, "spark")
	shake = maxf(shake, 3.0)
	score += int(40 * n)
	if b.phase == 1 and b.hp <= b.max_hp * 0.5:
		b.phase = 2
		flash = 0.4
		flash_col = Color("#ff3a6a")
		_text(Vector2(b.x, 140), "ENRAGED", Color("#ff4f8b"), 40, 1.4)
		shake = 14.0
		Sound.play("boom")
		Sound.buzz(50, 0.8)
	if b.hp <= 0.0:
		b.hp = 0.0
		b.mode = "dead"
		b.death_t = 0.0
		slow_t = 0.8
		score += 10000
		_text(Vector2(b.x, b.y - 90), "+10,000", Color("#ffd23f"), 32, 1.6)
		var i := 0
		for o in orbs:
			pending.append({"o": o, "t": 0.4 + i * 0.06})
			i += 1


func _update_boss(d: float, sf: float) -> void:
	var b := boss
	b.t += d
	b.hit_t -= d
	b.mouth = maxf(0.0, b.mouth - d * 3.0)
	if b.mode == "dead":
		b.death_t += d
		b.y -= 10.0 * d
		if randf() < d * 14.0:
			var pos := Vector2(b.x + randf_range(-60, 60), b.y + randf_range(-60, 60))
			_burst(pos, C.col(["#b77dff", "#ff4f8b", "#ffd23f"].pick_random()), 16, 300, 4)
			_ring(pos, randf_range(40, 90), Color("#ffd27a"), 0.35)
			Sound.play("pop3")
			shake = 8.0
		if b.death_t > 1.8:
			_burst(Vector2(b.x, b.y), Color("#ffd23f"), 80, 520, 6)
			_ring(Vector2(b.x, b.y), 300, Color.WHITE, 0.6)
			flash = 0.6
			flash_col = Color.WHITE
			Sound.play("boom")
			Sound.buzz(80, 1.0)
			boss = null
		return
	var dd := d * sf
	if dd <= 0.0:
		return
	var fast := 1.5 if b.phase == 2 else 1.0
	var def := b.def
	match b.mode:
		"float":
			var span := LW * 0.5 - 130.0
			var tx := LW * 0.5 + sin(b.t * 0.55 * fast) * span
			b.x = lerpf(b.x, tx, minf(1.0, dd * 2.0))
			b.y = lerpf(b.y, 150.0 + sin(b.t * 1.7) * 24.0, minf(1.0, dd * 3.0))
			b.spit_t -= dd
			if b.spit_t <= 0.0:
				b.spit_t = def["spit2"] if b.phase == 2 else def["spit"]
				b.mouth = 1.0
				Sound.play("spit")
				var fan: bool = def["fan"] and b.phase == 2 and randf() < 0.35
				var dirs := [-1.0, 0.0, 1.0] if fan else [-1.0 if player.x < b.x else 1.0]
				for dir in dirs:
					var sizes: Array = def["sizes"]
					var s: int = sizes[1] if sizes.size() > 1 and randf() < 0.4 else sizes[0]
					var typ: String = (def["types2"] if b.phase == 2 else def["types"]).pick_random()
					var o := Orb.new(b.x, b.y + b.r * 0.6, s, typ, dir if dir != 0.0 else (1.0 if randf() < 0.5 else -1.0), -120.0)
					if dir == 0.0:
						o.vx *= 0.35
					orbs.append(o)
				_burst(Vector2(b.x, b.y + b.r * 0.6), C.col(C.OCOL_N[3]), 12, 200, 3)
			if b.phase == 2 and def["slam"]:
				b.slam_t -= dd
				if b.slam_t <= 0.0:
					b.mode = "wind"
					b.wt = 1.0
					_text(Vector2(b.x, b.y - 100), "!", Color("#ff4f8b"), 48, 0.9)
		"wind":
			b.wt -= dd
			b.x += sin(b.t * 60.0) * 2.0
			b.x = lerpf(b.x, player.x, minf(1.0, dd * 1.2))
			if b.wt <= 0.0:
				b.mode = "slam"
				b.vy = 0.0
		"slam":
			b.vy += 2600.0 * dd
			b.y += b.vy * dd
			if b.y + b.r >= C.FLOOR:
				b.y = C.FLOOR - b.r
				b.mode = "rise"
				b.wt = 0.7
				shake = 22.0
				Sound.play("slam")
				Sound.buzz(70, 1.0)
				_ring(Vector2(b.x, C.FLOOR), 220, Color("#b77dff"), 0.5)
				_burst(Vector2(b.x, C.FLOOR - 10), Color("#b77dff"), 30, 400, 4)
				for i in 10:
					_part(Vector2(b.x + randf_range(-80, 80), C.FLOOR), Vector2(randf_range(-200, 200), randf_range(-400, -150)), 1.0, Color("#4a2a7a"), randf_range(4, 8), "drop", 900)
		"rise":
			b.wt -= dd
			if b.wt <= 0.0:
				b.y = lerpf(b.y, 150.0, minf(1.0, dd * 2.5))
				if b.y < 160.0:
					b.mode = "float"
					b.slam_t = randf_range(6, 8)
	var p = player
	if not p.dead and not done:
		var nx := clampf(b.x, p.x - 12, p.x + 12)
		var ny := clampf(b.y, C.FLOOR - 58, C.FLOOR)
		if Vector2(b.x - nx, b.y - ny).length() < b.r * 0.85:
			_hurt(false)


# ---------------------------------------------------------------- level end
func _level_cleared() -> void:
	done = true
	done_t = 0.0
	slow_t = 1.2
	Sound.play("clear")
	Sound.buzz(40, 0.6)
	for i in 60:
		_part(Vector2(cam_x + randf_range(-view_w * 0.5, view_w * 0.5), -10), Vector2(randf_range(-60, 60), randf_range(50, 220)), randf_range(1.5, 2.8), C.col(CONFETTI.pick_random()), randf_range(3, 6), "conf", 220)
	_text(Vector2(cam_x, 200), "CLEAR!", Color("#ffd23f"), 54, 1.6)


func _report_clear() -> void:
	var time_bonus := int(ceil(maxf(0.0, time_left))) * 50
	var nohit_bonus := 2000 if hurt_count == 0 else 0
	var pop_pts := score
	score += time_bonus + nohit_bonus
	var stars := 1 + (1 if hurt_count == 0 else 0) + (1 if time_left >= t_total * 0.35 else 0)
	var coins := int(score / C.COIN_DIVISOR) + stars * C.COINS_PER_STAR + coins_got
	finished.emit({"kind": "clear", "season": season, "level": lidx, "score": score, "pops_pts": pop_pts,
		"time_bonus": time_bonus, "nohit_bonus": nohit_bonus, "stars": stars, "coins": coins,
		"best_combo": max_combo, "pops": pops, "boss": lv.has("boss")})


func _report_over() -> void:
	if mode == ENDLESS:
		var coins := int(score / (C.COIN_DIVISOR * 2)) + coins_got
		finished.emit({"kind": "endless_over", "wave": wave, "score": score, "coins": coins, "best_combo": max_combo, "pops": pops})
	else:
		finished.emit({"kind": "over", "season": season, "level": lidx, "score": score, "pops": pops, "best_combo": max_combo})


# ---------------------------------------------------------------- the computer player
func _ai() -> void:
	var p = player
	in_left = false
	in_right = false
	in_fire = false
	if p.dead or done:
		return
	var target_x := LW * 0.5
	var fire_ok := false
	var best := 1e9
	for o in orbs:
		if o.hidden():
			continue
		var dist: float = absf(o.x - p.x) + (C.FLOOR - o.y) * 0.3
		if dist < best:
			best = dist
			target_x = o.x
			fire_ok = absf(o.x - p.x) < o.r * 0.9 and _rope_top(p.x + p.face * 9) < o.y
	if boss and boss.mode != "dead" and (orbs.size() < 3 or best > 400):
		target_x = boss.x
		fire_ok = absf(boss.x - p.x) < boss.r * 0.7
	# keep away from orbs about to land on the hero
	for o in orbs:
		if o.hidden():
			continue
		if absf(o.x - p.x) < o.r + 26 and o.y > C.FLOOR - 120 and o.vy > 0:
			target_x = p.x + (60.0 if o.x < p.x else -60.0)
			fire_ok = false
			if randf() < 0.05:
				dash_q = true
	if target_x < p.x - 6:
		in_left = true
	elif target_x > p.x + 6:
		in_right = true
	in_fire = fire_ok or (mode == DEMO and randf() < 0.02)


# ---------------------------------------------------------------- particles and floating text
func _part(pos: Vector2, vel: Vector2, life: float, col: Color, size: float, kind: String = "dot", g: float = 600.0) -> void:
	if parts.size() < 700:
		parts.append({"p": pos, "v": vel, "life": life, "max": life, "c": col, "s": size, "k": kind, "g": g})


func _burst(pos: Vector2, col: Color, n: int, spd: float, size: float = 3.0, kind: String = "dot") -> void:
	for i in n:
		var a := randf() * TAU
		var s := randf_range(spd * 0.3, spd)
		_part(pos, Vector2(cos(a), sin(a)) * s, randf_range(0.35, 0.8), col, randf_range(size * 0.5, size), kind, 500)


func _ring(pos: Vector2, r: float, col: Color, life: float = 0.4) -> void:
	parts.append({"p": pos, "v": Vector2.ZERO, "life": life, "max": life, "c": col, "s": r, "k": "ring", "g": 0.0})


func _text(pos: Vector2, s: String, col: Color, size: int = 20, life: float = 0.9) -> void:
	texts.append({"p": pos, "s": s, "c": col, "size": size, "t": 0.0, "life": life})


func _update_parts(d: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		p["life"] -= d
		if p["life"] <= 0.0:
			parts.remove_at(i)
			continue
		var v: Vector2 = p["v"]
		v.y += p["g"] * d
		if p["k"] == "conf":
			v.x += sin(T * 6.0 + i) * 40.0 * d
		elif p["k"] == "smoke":
			v *= 0.96
		var pos: Vector2 = p["p"] + v * d
		if p["k"] == "drop" and pos.y > C.FLOOR:
			pos.y = C.FLOOR
			v.y *= -0.3
			v.x *= 0.6
		p["v"] = v
		p["p"] = pos
	for i in range(texts.size() - 1, -1, -1):
		texts[i]["t"] += d
		if texts[i]["t"] > texts[i]["life"]:
			texts.remove_at(i)
	for i in range(zaps.size() - 1, -1, -1):
		zaps[i]["t"] -= d
		if zaps[i]["t"] <= 0.0:
			zaps.remove_at(i)
	shake = maxf(0.0, shake - d * 42.0)
	flash = maxf(0.0, flash - d * 1.6)


# ---------------------------------------------------------------- drawing
func _paint_plats(ci: CanvasItem) -> void:
	var wd: Dictionary = C.WORLDS[art]
	var trim := C.col(wd["trim"])
	# arena walls beyond the level edges
	for side in [-1, 1]:
		var x0 := -600.0 if side < 0 else LW
		ci.draw_rect(Rect2(x0, -200, 600, 900), Color(0.02, 0.01, 0.06, 0.55))
		var edge := 0.0 if side < 0 else LW
		ci.draw_rect(Rect2(edge - 2, -200, 4, C.FLOOR + 200), Color(trim, 0.55))
		Pen.glow(ci, Vector2(edge, C.FLOOR - 40), 60, trim, 0.25)
	var c0 := C.col(wd["plat"][0])
	var c1 := C.col(wd["plat"][1])
	for p in plats:
		var x: float = p["x"]
		var y: float = p["y"]
		var w: float = p["w"]
		var h: float = p["h"]
		Pen.fill(ci, Pen.rr_pts(x + 4, y + 6, w, h, 6, 3), Color(0, 0, 0, 0.3))
		Pen.fill_v(ci, Pen.rr_pts(x, y, w, h, 6, 3), c0, c1, y, y + h)
		ci.draw_rect(Rect2(x + 4, y, w - 8, 3), Color(trim, 0.9))
		ci.draw_rect(Rect2(x + 6, y + h - 3, w - 12, 2), Color(trim, 0.35))
		var dx := x + 12.0
		while dx < x + w - 6:
			Pen.circle(ci, Vector2(dx, y + h * 0.5 + 1), 2, Color(1, 1, 1, 0.25))
			dx += 28.0
		if p["amp"] != 0.0:
			# arrows on moving platforms
			for s in [-1, 1]:
				var ax: float = x + w * 0.5 + s * (w * 0.5 - 14)
				Pen.fill(ci, PackedVector2Array([Vector2(ax + s * 5, y + h * 0.5), Vector2(ax - s * 2, y + 5), Vector2(ax - s * 2, y + h - 5)]), Color(trim, 0.7))


func _paint_back(ci: CanvasItem) -> void:
	# glows under everything
	var trim := C.col(C.WORLDS[art]["trim"])
	for p in plats:
		Pen.glow(ci, Vector2(p["x"] + p["w"] * 0.5, p["y"] + p["h"]), p["w"] * 0.6, trim, 0.18)
	for s in strikes:
		if s["warn"] > 0.0:
			var a := 0.4 + 0.4 * absf(sin(T * 18.0))
			ci.draw_rect(Rect2(s["x"] - 26, 0, 52, C.FLOOR), Color(0.7, 0.5, 1, 0.08 * a))
			Pen.glow(ci, Vector2(s["x"], C.FLOOR - 4), 48, Color("#b77dff"), a)
	for it in items:
		if it["life"] < 2.0 and int(T * 10) % 2 == 1:
			continue
		Pen.glow(ci, Vector2(it["x"], it["y"] + sin(it["t"] * 5.0) * 3), 30, C.col(C.ITEM_COLS.get(it["k"], "#ffffff")), 0.45)
	for o in orbs:
		var a: float = 0.12 + 0.88 * o.ghost_a() if o.t == "g" else 1.0
		var base := C.col(C.orb_col(o.t, o.s))
		Pen.glow(ci, Vector2(o.x, o.y), o.r * 1.7, base, (0.55 + 0.3 * sin(T * 10.0) if o.t == "v" else 0.3) * a)
		if o.t == "v":
			var pu := 0.5 + 0.5 * sin(T * 10.0)
			Pen.glow(ci, Vector2(o.x + o.r * 0.1, o.y - o.r * 1.4), 6 + pu * 5, Color("#ffd23f"), a)
	if boss:
		var rage := boss.phase == 2
		var wind := boss.mode == "wind"
		var a := 1.0 if boss.mode != "dead" else maxf(0.0, 1.0 - boss.death_t / 1.8)
		Pen.glow(ci, Vector2(boss.x, boss.y), boss.r * 2.2, Color("#ff3a6a") if rage else Color("#9a4dff"), (0.45 + (0.4 * absf(sin(boss.t * 20.0)) if wind else 0.0)) * a)
	var p = player
	if p and not p.dead:
		if p.weapon != p.base_weapon:
			Pen.glow(ci, Vector2(p.x, p.y - 28), 40, C.col(C.WEAPONS[p.weapon]["col"]), 0.25 + 0.1 * sin(T * 8.0))
		if p.shield:
			Pen.glow(ci, Vector2(p.x, p.y - 30), 52, Color("#6bffd0"), 0.35 * (0.6 + 0.4 * sin(T * 6.0)))


func _paint_main(ci: CanvasItem) -> void:
	for it in items:
		if it["life"] < 2.0 and int(T * 10) % 2 == 1:
			continue
		var by := sin(it["t"] * 5.0) * 3.0
		Pen.icon(ci, it["k"], Vector2(it["x"], it["y"] + by), 0.9 if it["k"] == "coin" else 1.05)
	for o in orbs:
		_draw_orb(ci, o)
	if boss:
		_draw_boss(ci, boss)
	_draw_player(ci)
	for p in parts:
		var k: String = p["k"]
		if k == "spark":
			continue
		var a := clampf(p["life"] / p["max"], 0.0, 1.0)
		var c: Color = p["c"]
		var pos: Vector2 = p["p"]
		match k:
			"ring":
				var rr: float = p["s"] * (1.0 - a * a)
				if rr > 0.5:
					ci.draw_arc(pos, rr, 0, TAU, clampi(int(rr * 0.5), 16, 96), Color(c, c.a * a), 3.0 * a + 1.0, true)
			"smoke":
				ci.draw_circle(pos, p["s"] * (2.0 - a), Color(c, c.a * a * 0.5), true, -1.0, true)
			"conf":
				ci.draw_set_transform(pos, p["life"] * 8.0, Vector2.ONE)
				ci.draw_rect(Rect2(-p["s"] * 0.5, -p["s"] * 0.25, p["s"], p["s"] * 0.5), Color(c, minf(1.0, a * 2.0)))
				ci.draw_set_transform(Vector2.ZERO)
			_:
				ci.draw_circle(pos, p["s"] * (0.4 + a * 0.6), Color(c, c.a * a), true, -1.0, true)


func _orb_texture(o: Orb) -> Texture2D:
	if o.t == "n":
		return orb_tex["n%d" % o.s]
	return orb_tex[o.t]


func _draw_orb(ci: CanvasItem, o: Orb) -> void:
	var r := o.r
	var sx := 1.0 + 0.24 * o.sq * cos(o.sq * 9.0)
	var sy := 1.0 - 0.24 * o.sq * cos(o.sq * 9.0)
	ci.draw_set_transform(Vector2(o.x, o.y + r * (1.0 - sy)), 0.0, Vector2(sx, sy))
	var alpha := 0.12 + 0.88 * o.ghost_a() if o.t == "g" else 1.0
	var h := r / 0.92
	ci.draw_texture_rect(_orb_texture(o), Rect2(-h, -h, h * 2.0, h * 2.0), false, Color(1, 1, 1, alpha))
	var ink := Color(0.08, 0.04, 0.16, 0.85 * alpha)
	var lw := maxf(1.5, r * 0.06)
	if o.t == "a" and o.hp < 2:
		ci.draw_polyline(PackedVector2Array([Vector2(-r * 0.6, -r * 0.7), Vector2(-r * 0.2, -r * 0.2), Vector2(-r * 0.4, r * 0.2)]), Color(1, 1, 1, 0.85), 2.0, true)
		ci.draw_polyline(PackedVector2Array([Vector2(-r * 0.2, -r * 0.2), Vector2(r * 0.3, -r * 0.1), Vector2(r * 0.6, r * 0.4)]), Color(1, 1, 1, 0.85), 2.0, true)
	if o.t == "t":
		for i in 3:
			var a := -1.57 + i * 2.094 + T * 0.8
			Pen.circle(ci, Vector2(cos(a), sin(a)) * r * 0.62, r * 0.1, Color(1, 1, 1, 0.75))
	if o.t == "v":
		var fuse := PackedVector2Array([Vector2(0, -r)])
		Pen.quad(fuse, Vector2(0, -r), Vector2(r * 0.2, -r * 1.25), Vector2(r * 0.1, -r * 1.4), 6)
		ci.draw_polyline(fuse, Color("#3a1a0a"), 2.5, true)
		Pen.circle(ci, Vector2(r * 0.1, -r * 1.4), 2.0, Color.WHITE)
	# face
	if r >= 14.0:
		var frozen := fx_freeze > 0.0
		var lx := 0.0
		var ly := 0.0
		if player:
			lx = clampf((player.x - o.x) / 300.0, -1.0, 1.0)
			ly = clampf((C.FLOOR - 40.0 - o.y) / 300.0, -1.0, 1.0)
		var er := r * 0.2
		var ey := -r * 0.08
		var blink := o.blink < 0.0 or frozen
		for s in [-1.0, 1.0]:
			var ex: float = s * r * 0.32
			if blink:
				ci.draw_line(Vector2(ex - er, ey), Vector2(ex + er, ey), ink, lw, true)
			else:
				Pen.ell(ci, Vector2(ex, ey), er, er * 1.15, Color(1, 1, 1, alpha))
				var pp := Vector2(ex + lx * er * 0.45, ey + ly * er * 0.45)
				Pen.circle(ci, pp, er * 0.55, Color(0.1, 0.04, 0.18, alpha))
				Pen.circle(ci, pp + Vector2(-er * 0.18, -er * 0.2), er * 0.18, Color(1, 1, 1, alpha))
			if o.t == "v" or o.t == "a":
				var y0: float = ey - er * 1.4 + (er * 0.4 if s < 0 else -er * 0.3)
				var y1: float = ey - er * 1.4 + (-er * 0.3 if s < 0 else er * 0.4)
				ci.draw_line(Vector2(ex - er * 1.1, y0), Vector2(ex + er * 1.1, y1), ink, lw, true)
		if o.t == "g":
			ci.draw_arc(Vector2(0, r * 0.35), r * 0.13, 0, TAU, 16, ink, lw, true)
		else:
			ci.draw_arc(Vector2(0, r * 0.22), r * 0.22, 0.25, 2.9, 12, ink, lw, true)
	else:
		Pen.circle(ci, Vector2(-r * 0.3, -r * 0.05), r * 0.14, Color(0.1, 0.04, 0.18, alpha))
		Pen.circle(ci, Vector2(r * 0.3, -r * 0.05), r * 0.14, Color(0.1, 0.04, 0.18, alpha))
	if fx_freeze > 0.0:
		Pen.circle(ci, Vector2.ZERO, r, Color(0.7, 0.94, 1, 0.35))
		for i in 3:
			var a := i * 1.05 + 0.3
			ci.draw_line(Vector2(cos(a), sin(a)) * r * 0.9, -Vector2(cos(a), sin(a)) * r * 0.9, Color(0.9, 1, 1, 0.8), 1.5, true)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_boss(ci: CanvasItem, b: Boss) -> void:
	var a := 1.0
	var rot := 0.0
	if b.mode == "dead":
		rot = sin(b.death_t * 30.0) * 0.1
		a = maxf(0.0, 1.0 - b.death_t / 1.8)
	var r := b.r
	var rage := b.phase == 2
	var wind := b.mode == "wind"
	var squish := 0.8 if (b.mode == "rise" and b.wt > 0.0) else 1.0
	var wob := 1.0 + 0.04 * sin(b.t * 4.0)
	ci.draw_set_transform(Vector2(b.x, b.y), rot, Vector2(wob, squish / wob))
	var h := r / 0.92
	var tint := Color(1, 0.72, 0.78, a) if rage else Color(1, 1, 1, a)
	if b.hit_t > 0.0:
		tint = Color(1.6, 1.6, 1.6, a)
	ci.draw_texture_rect(b.tex, Rect2(-h, -h, h * 2, h * 2), false, tint)
	_boss_acc(ci, b, a)
	# eyes
	var lx := clampf((player.x - b.x) / 400.0, -1.0, 1.0)
	var ly := clampf((C.FLOOR - b.y) / 400.0, -1.0, 1.0)
	for s in [-1.0, 1.0]:
		var ex: float = s * r * 0.33
		var ey := -r * 0.12
		Pen.ell(ci, Vector2(ex, ey), r * 0.2, r * 0.17, Color(1, 0.88, 0.91, a) if rage else Color(1, 1, 1, a))
		var pp := Vector2(ex + lx * 7.0, ey + ly * 6.0)
		Pen.circle(ci, pp, r * 0.09, Color(1, 0.1, 0.29, a) if rage else Color(0.16, 0.04, 0.25, a))
		var brow := PackedVector2Array([Vector2(ex - r * 0.26, ey - r * 0.2 + (-6.0 if s > 0 else 4.0)),
			Vector2(ex + r * 0.26, ey - r * 0.2 + (4.0 if s > 0 else -6.0)), Vector2(ex + r * 0.26, ey - r * 0.4), Vector2(ex - r * 0.26, ey - r * 0.4)])
		Pen.fill(ci, brow, Color(0.12, 0.02, 0.22, a))
	# mouth
	var mo := 0.12 + b.mouth * 0.25 + (0.2 if wind else 0.0)
	Pen.ell(ci, Vector2(0, r * 0.38), r * 0.42, r * mo, Color(0.08, 0, 0.12, a))
	for i in range(-3, 4):
		var tx := i * r * 0.11
		var ty := r * 0.38 - r * mo * 0.9
		Pen.fill(ci, PackedVector2Array([Vector2(tx - 5, ty), Vector2(tx + 5, ty), Vector2(tx, ty + 9)]), Color(1, 1, 1, a))
	ci.draw_set_transform(Vector2.ZERO)


func _boss_acc(ci: CanvasItem, b: Boss, a: float) -> void:
	var r := b.r
	match str(b.def["acc"]):
		"crown":
			var m := Transform2D(sin(b.t * 2.0) * 0.08, Vector2(0, -r * 0.92))
			var pts := PackedVector2Array([Vector2(-34, 8), Vector2(-38, -22), Vector2(-18, -6), Vector2(0, -32), Vector2(18, -6), Vector2(38, -22), Vector2(34, 8)])
			pts = m * pts
			Pen.fill_v(ci, pts, Color(1, 0.95, 0.63, a), Color(1, 0.71, 0.18, a), -r * 0.92 - 30, -r * 0.92 + 8)
			Pen.outline(ci, pts, Color(0.54, 0.35, 0.06, a), 2.0)
			for g in [[-22, -2, "#ff3fa4"], [0, -6, "#45f0ff"], [22, -2, "#8dff5a"]]:
				Pen.circle(ci, m * Vector2(g[0], g[1]), 4.5, C.col(g[2], a))
		"antenna":
			for s in [-1.0, 1.0]:
				var base := Vector2(s * r * 0.35, -r * 0.85)
				var tip := base + Vector2(s * 14 + sin(b.t * 3.0 + s) * 6, -34)
				var pts := PackedVector2Array([base])
				Pen.quad(pts, base, base + Vector2(s * 2, -20), tip)
				ci.draw_polyline(pts, Color(0.16, 0.05, 0.25, a), 4.0, true)
				Pen.circle(ci, tip, 7, Color(1, 0.25, 0.64, a))
				Pen.circle(ci, tip + Vector2(-2, -2), 2.5, Color(1, 1, 1, 0.8 * a))
		"horns":
			for s in [-1.0, 1.0]:
				var base := Vector2(s * r * 0.45, -r * 0.7)
				var pts := PackedVector2Array([base + Vector2(-s * 12, 6), base + Vector2(s * 12, 0)])
				Pen.quad(pts, base + Vector2(s * 12, 0), base + Vector2(s * 34, -26), base + Vector2(s * 18, -50), 8)
				Pen.quad(pts, base + Vector2(s * 18, -50), base + Vector2(s * 8, -24), base + Vector2(-s * 12, 6), 8)
				pts.remove_at(pts.size() - 1)
				Pen.fill_v(ci, pts, Color(1, 0.92, 0.7, a), Color(0.75, 0.15, 0.2, a), base.y - 50, base.y + 6)
		"spikes":
			for i in 5:
				var ang := -PI * 0.5 + (i - 2) * 0.42
				var dir := Vector2(cos(ang), sin(ang))
				var n := Vector2(-dir.y, dir.x)
				var bp := dir * r * 0.88
				var hgt := 34.0 + (12.0 if i == 2 else 0.0)
				var pts := PackedVector2Array([bp + n * 10, bp + dir * hgt, bp - n * 10])
				Pen.fill_h(ci, pts, Color(0.27, 0.94, 1, 0.95 * a), Color(0.05, 0.42, 0.53, 0.95 * a), bp.x - 10, bp.x + 10)
				ci.draw_line(bp, bp + dir * hgt, Color(1, 1, 1, 0.5 * a), 1.5, true)
		"halo":
			var hy := -r * 1.25 + sin(b.t * 2.0) * 4.0
			for i in 12:
				var ang := b.t * 0.6 + i * TAU / 12.0
				var p0 := Vector2(0, hy) + Vector2(cos(ang), sin(ang) * 0.3) * 40
				var p1 := Vector2(0, hy) + Vector2(cos(ang), sin(ang) * 0.3) * 54
				ci.draw_line(p0, p1, Color(1, 0.85, 0.4, 0.7 * a), 3.0, true)
			ci.draw_arc(Vector2(0, hy), 38, 0, TAU, 40, Color(1, 0.9, 0.5, a), 5.0, true)
		"icecrown":
			for i in 7:
				var x := (i - 3) * 14.0
				var hgt := 26.0 - absf(i - 3) * 5.0
				var by := -r * 0.88 + absf(i - 3) * 4.0
				Pen.fill_v(ci, PackedVector2Array([Vector2(x - 7, by), Vector2(x, by - hgt), Vector2(x + 7, by)]), Color(1, 1, 1, a), Color(0.5, 0.85, 1, a), by - hgt, by)
		"fins":
			for s in [-1.0, 1.0]:
				var bp := Vector2(s * r * 0.95, 0)
				var pts := PackedVector2Array([bp + Vector2(0, -22), bp + Vector2(s * 30, -34 + sin(b.t * 4.0) * 6), bp + Vector2(s * 22, 0), bp + Vector2(s * 30, 26 - sin(b.t * 4.0) * 6), bp + Vector2(0, 20)])
				Pen.fill(ci, pts, Color(0.16, 0.85, 0.63, 0.9 * a))
			Pen.fill(ci, PackedVector2Array([Vector2(-18, -r * 0.9), Vector2(6, -r * 1.35), Vector2(22, -r * 0.88)]), Color(0.16, 0.85, 0.63, 0.9 * a))


func _draw_player(ci: CanvasItem) -> void:
	var p = player
	if p == null:
		return
	for tr in p.trail:
		var ghost := {"x": tr["x"], "y": tr["y"], "face": tr["f"], "run": tr["run"], "vx": p.vx, "t": p.t,
			"shoot_t": 0.0, "hurt_t": 0.0, "dash_t": p.dash_t, "dead": false, "dy": 0.0, "weapon": p.weapon, "look": p.look}
		Hero.draw(ci, _Pose.new(ghost), tr["a"] * 0.6, true)
	if p.inv > 0.0 and not p.dead and int(T * 14.0) % 2 == 0:
		return
	Hero.draw_scarf(ci, p)
	Hero.draw(ci, p, 1.0, false, done, dead_t)


## A frozen copy of the hero, used for the dash after-images.
class _Pose:
	var x: float
	var y: float
	var face: int
	var run: float
	var vx: float
	var t: float
	var shoot_t: float
	var hurt_t: float
	var dash_t: float
	var dead: bool
	var dy: float
	var weapon: String
	var look: Dictionary

	func _init(d: Dictionary) -> void:
		x = d["x"]
		y = d["y"]
		face = d["face"]
		run = d["run"]
		vx = d["vx"]
		t = d["t"]
		shoot_t = d["shoot_t"]
		hurt_t = d["hurt_t"]
		dash_t = d["dash_t"]
		dead = d["dead"]
		dy = d["dy"]
		weapon = d["weapon"]
		look = d["look"]

	func bob() -> float:
		return 0.0


func _paint_front(ci: CanvasItem) -> void:
	for r in ropes:
		var col := Color("#ffd23f") if r["sticky"] else (Color("#b98cff") if r["thunder"] else Color("#45f0ff"))
		var x: float = r["x"]
		var tip: float = r["tip"]
		ci.draw_line(Vector2(x, C.FLOOR), Vector2(x, tip), Color(col, 0.25), 9.0, true)
		var pts := PackedVector2Array([Vector2(x, C.FLOOR - 20)])
		var y := C.FLOOR - 20.0
		while y > tip:
			pts.append(Vector2(x + sin(y * 0.15 + T * 30.0) * 3.0, y))
			y -= 8.0
		pts.append(Vector2(x, tip))
		ci.draw_polyline(pts, col, 2.5, true)
		ci.draw_line(Vector2(x, C.FLOOR - 20), Vector2(x, tip), Color.WHITE, 1.0, true)
		Pen.glow(ci, Vector2(x, tip), 18, col, 1.0)
		Pen.fill(ci, PackedVector2Array([Vector2(x, tip - 10), Vector2(x - 7, tip + 4), Vector2(x, tip), Vector2(x + 7, tip + 4)]), Color.WHITE)
		if r["sticky"] and r["stuck"] > 0.0:
			ci.draw_arc(Vector2(x, tip + 8), 7, 0, PI, 10, col, 2.0, true)
	for b in bolts:
		var pos := Vector2(b["x"], b["y"])
		if b["k"] == "kunai":
			var dir := Vector2(b["vx"], b["vy"]).normalized()
			var n := Vector2(-dir.y, dir.x)
			Pen.glow(ci, pos, 14, Color("#8dff5a"), 0.7)
			Pen.fill(ci, PackedVector2Array([pos + dir * 10, pos + n * 3, pos - dir * 4, pos - n * 3]), Color(0.85, 1, 0.8))
			ci.draw_line(pos - dir * 4, pos - dir * 22, Color(0.55, 1, 0.35, 0.5), 2.0, true)
		else:
			Pen.glow(ci, pos, 16, Color("#ff3fa4"), 0.9)
			ci.draw_line(pos, pos + Vector2(0, 18), Color("#ff9ad0"), 4.0, true)
			ci.draw_line(pos, pos + Vector2(0, 14), Color.WHITE, 1.6, true)
	for p in parts:
		if p["k"] != "spark":
			continue
		var a := clampf(p["life"] / p["max"], 0.0, 1.0)
		var c: Color = p["c"]
		var pos: Vector2 = p["p"]
		var v: Vector2 = p["v"]
		ci.draw_line(pos, pos - v * 0.04, Color(c, c.a * a), maxf(1.0, p["s"] * 0.7), true)
	for z in zaps:
		var pts := PackedVector2Array([z["a"]])
		var a: Vector2 = z["a"]
		var bb: Vector2 = z["b"]
		for i in range(1, 6):
			var k := i / 6.0
			pts.append(a.lerp(bb, k) + Vector2(randf_range(-10, 10), randf_range(-10, 10)))
		pts.append(bb)
		ci.draw_polyline(pts, Color(0.72, 0.55, 1, z["t"] * 3.0), 6.0, true)
		ci.draw_polyline(pts, Color(1, 1, 1, z["t"] * 4.0), 2.0, true)
	for s in strikes:
		if s["warn"] <= 0.0 and s["pts"].size() > 1:
			var k: float = s["hit"] / 0.3
			ci.draw_polyline(s["pts"], Color(0.63, 0.4, 1, k), 12.0, true)
			ci.draw_polyline(s["pts"], Color(0.95, 0.9, 1, k), 4.0, true)
			Pen.glow(ci, Vector2(s["x"], C.FLOOR), 90, Color("#b77dff"), k)
	var p = player
	if p and p.shield and not p.dead:
		var pu := 0.6 + 0.4 * sin(T * 6.0)
		var pts := PackedVector2Array()
		for i in 7:
			var ang := i / 6.0 * TAU + T
			pts.append(Vector2(p.x + cos(ang) * 38, p.y - 30 + sin(ang) * 42))
		ci.draw_polyline(pts, Color(0.42, 1, 0.82, 0.6 * pu), 2.0, true)
	if boss and boss.hit_t > 0.0:
		Pen.glow(ci, Vector2(boss.x, boss.y), boss.r * 1.4, Color.WHITE, 0.5)


func _paint_text(ci: CanvasItem) -> void:
	for t in texts:
		var tt: float = t["t"]
		var life: float = t["life"]
		var k := tt / life
		var sc := 0.5 + tt / 0.12 * 0.7 if tt < 0.12 else 1.2 - minf(0.2, (tt - 0.12) * 0.6)
		var a := 1.0 - maxf(0.0, k - 0.6) / 0.4
		var pos: Vector2 = t["p"] - Vector2(0, tt * 40.0)
		var col: Color = t["c"]
		Pen.text(ci, pos, t["s"], int(t["size"] * sc), Color(col, a), 0, 4, Color(0.04, 0.016, 0.12, 0.8 * a))


# ---------------------------------------------------------------- info for the HUD
func level_name() -> String:
	if mode == ENDLESS:
		return "Endless: wave %d" % wave
	if mode == PLAY:
		return "%d-%d  %s" % [season + 1, lidx + 1, lv.get("n", "")]
	return ""


## Orbs that are off screen, for the arrows at the screen edges.
func offscreen_orbs() -> Array:
	var out := []
	var x0 := cam_x - view_w * 0.5
	var x1 := cam_x + view_w * 0.5
	for o in orbs:
		if o.x + o.r < x0:
			out.append([-1, o.y, C.col(C.orb_col(o.t, o.s))])
		elif o.x - o.r > x1:
			out.append([1, o.y, C.col(C.orb_col(o.t, o.s))])
	if boss and boss.mode != "dead":
		if boss.x < x0:
			out.append([-1, boss.y, Color("#ff4f8b")])
		elif boss.x > x1:
			out.append([1, boss.y, Color("#ff4f8b")])
	return out
