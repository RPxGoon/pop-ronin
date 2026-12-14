extends Control
## The in-game heads-up display: score, lives, timer, weapon, combo, boss health,
## the ready/go call, tips and arrows pointing at orbs that are off screen.

const C = preload("res://scripts/config.gd")
const Pen = preload("res://scripts/pen.gd")

signal pause_pressed

var game: Node2D
var shown_score := 0.0
var tip_t := 0.0
var fps_t := 0.0
var fps_txt := ""
var pause_rect := Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func reset() -> void:
	shown_score = 0.0
	tip_t = 5.5


func _process(dt: float) -> void:
	if not visible or game == null:
		return
	shown_score = move_toward(shown_score, game.score, maxf(40.0, absf(game.score - shown_score) * 8.0) * dt)
	if game.ready_t <= 0.0:
		tip_t -= dt
	fps_t -= dt
	if fps_t <= 0.0:
		fps_t = 0.5
		fps_txt = "%d FPS" % Engine.get_frames_per_second()
	queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	var pos := Vector2(-1, -1)
	if e is InputEventScreenTouch and e.pressed:
		pos = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position
	if pos.x >= 0.0 and pause_rect.grow(10).has_point(pos):
		pause_pressed.emit()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if game == null:
		return
	var vs := size
	var safe := _safe_margin()
	var lx := 22.0 + safe
	var rx := vs.x - 22.0 - safe
	var dark := Color(0.04, 0.016, 0.12, 0.8)

	# --- lives and score, top left
	var panel_w := 230.0
	_panel(Rect2(lx - 10, 12, panel_w, 66))
	for i in mini(game.lives, 6):
		Pen.fox_icon(self, Vector2(lx + 14 + i * 26, 34), C.col("#ff8a3d"))
	if game.lives > 6:
		Pen.text(self, Vector2(lx + 14 + 6 * 26 + 6, 34), "+%d" % (game.lives - 6), 16, Color.WHITE, -1, 3, dark)
	Pen.text(self, Vector2(lx + 2, 62), C.fmt(shown_score), 22, Color("#ffd23f"), -1, 4, dark)
	# dash pip
	var dp: float = clampf(1.0 - game.player.dash_cd / C.DASH_COOLDOWN, 0.0, 1.0)
	var dc := Vector2(lx + panel_w - 34, 45)
	draw_arc(dc, 14, 0, TAU, 32, Color(1, 1, 1, 0.15), 4, true)
	draw_arc(dc, 14, -PI * 0.5, -PI * 0.5 + TAU * dp, 32, Color("#45f0ff") if dp >= 1.0 else Color(0.27, 0.94, 1, 0.5), 4, true)
	Pen.text(self, dc, "D", 12, Color.WHITE if dp >= 1.0 else Color(1, 1, 1, 0.4), 0)

	# --- level name and timer, top centre
	var cx := vs.x * 0.5
	var name_s: String = game.level_name()
	Pen.text(self, Vector2(cx, 26), name_s, 16, Color(1, 1, 1, 0.85), 0, 4, dark, false)
	var bw := minf(360.0, vs.x * 0.32)
	var k: float = clampf(game.time_left / maxf(1.0, game.t_total), 0.0, 1.0)
	var low: bool = game.time_left < 10.0
	var bar_c := Color("#ff4f8b") if low else Color("#45f0ff").lerp(Color("#ffd23f"), 1.0 - k)
	_bar(Rect2(cx - bw * 0.5, 42, bw, 12), k, bar_c, low and int(game.T * 4.0) % 2 == 0)
	Pen.text(self, Vector2(cx, 68), "%d" % ceili(maxf(0.0, game.time_left)), 18, Color("#ff4f8b") if low else Color.WHITE, 0, 4, dark)

	# --- boss health
	var b = game.boss
	if b:
		var hb := minf(520.0, vs.x * 0.45)
		var r := Rect2(cx - hb * 0.5, 92, hb, 16)
		var bk: float = b.hp / b.max_hp
		_bar(r, bk, Color("#ff3a6a") if b.phase == 2 else Color("#b77dff"), b.hit_t > 0.0)
		Pen.text(self, Vector2(cx, 122), str(b.def["name"]).to_upper(), 15, Color("#ffd6e4"), 0, 4, dark)

	# --- weapon chip and pause, top right
	pause_rect = Rect2(rx - 44, 16, 44, 44)
	_panel(pause_rect)
	draw_rect(Rect2(pause_rect.position + Vector2(14, 12), Vector2(5, 20)), Color.WHITE)
	draw_rect(Rect2(pause_rect.position + Vector2(25, 12), Vector2(5, 20)), Color.WHITE)
	var p = game.player
	var w: String = p.weapon
	var wcol := C.col(C.WEAPONS[w]["col"])
	var chip := Rect2(rx - 44 - 12 - 176, 16, 176, 44)
	_panel(chip, wcol)
	Pen.icon(self, w, chip.position + Vector2(24, 22), 0.8)
	Pen.text(self, chip.position + Vector2(46, 16), C.WEAPONS[w]["name"], 14, Color.WHITE, -1, 3, dark)
	if w != p.base_weapon:
		var wk: float = clampf(p.weapon_t / C.WEAPONS[w]["time"], 0.0, 1.0)
		_bar(Rect2(chip.position + Vector2(46, 28), Vector2(116, 6)), wk, wcol, false)
	else:
		Pen.text(self, chip.position + Vector2(46, 32), "starting weapon", 11, Color(1, 1, 1, 0.5), -1, 0, dark, false)
	var sy := 72.0
	if p.shield:
		Pen.icon(self, "shield", Vector2(rx - 20, sy + 18), 0.7)
		sy += 40
	if game.fx_freeze > 0.0:
		Pen.icon(self, "freeze", Vector2(rx - 20, sy + 18), 0.7)
		sy += 40
	if game.fx_warp > 0.0:
		Pen.icon(self, "warp", Vector2(rx - 20, sy + 18), 0.7)
		sy += 40
	# coins collected this level
	if game.coins_got > 0:
		Pen.icon(self, "coin", Vector2(chip.position.x + 14, 78), 0.5)
		Pen.text(self, Vector2(chip.position.x + 28, 78), "+%d" % game.coins_got, 14, Color("#ffd23f"), -1, 3, dark)

	# --- combo
	if game.combo >= 2:
		var mult := mini(8, 1 + int((game.combo - 1) / 3))
		var pulse := 1.0 + 0.1 * maxf(0.0, game.combo_t - C.COMBO_TIME + 0.25) * 4.0
		var cy := 150.0 if b else 108.0
		Pen.text(self, Vector2(cx, cy), "%d COMBO" % game.combo, int(24 * pulse), Color("#ff3fa4"), 0, 5, dark)
		if mult > 1:
			Pen.text(self, Vector2(cx, cy + 26), "x%d POINTS" % mult, 15, Color("#ffd23f"), 0, 4, dark)
		draw_rect(Rect2(cx - 50, cy + 40, 100 * clampf(game.combo_t / C.COMBO_TIME, 0, 1), 3), Color(1, 0.25, 0.64, 0.8))

	# --- arrows to orbs off screen
	for a in game.offscreen_orbs():
		var ay: float = clampf((a[1] - game.cam_y) + vs.y * 0.5, 140.0, vs.y - 140.0)
		var ax: float = 14.0 + safe if a[0] < 0 else vs.x - 14.0 - safe
		var s: float = a[0]
		var pulse2 := 0.7 + 0.3 * sin(game.T * 8.0)
		var tri := PackedVector2Array([Vector2(ax - s * 2, ay), Vector2(ax - s * 22, ay - 13), Vector2(ax - s * 22, ay + 13)])
		Pen.glow(self, Vector2(ax - s * 12, ay), 26, a[2], 0.5 * pulse2)
		Pen.fill(self, tri, Color(a[2], pulse2))
		Pen.outline(self, tri, dark, 2)

	# --- ready / go
	if game.ready_t > 0.0 and game.mode != 0:
		var rt: float = game.ready_t
		var word := "READY" if rt > 0.75 else "GO!"
		var ph: float = fmod(rt, 0.75) / 0.75
		var sc := 1.0 + (1.0 - ph) * 0.0 + ph * 0.25
		var col := Color("#45f0ff") if rt > 0.75 else Color("#ffd23f")
		Pen.text(self, Vector2(cx, vs.y * 0.42), word, int(64 * sc), col, 0, 8, dark)
	# --- tip
	var tk: String = game.tip_key
	if tk != "" and tip_t > 0.0 and game.mode == 1 and C.TIPS.has(tk):
		var a2 := clampf(tip_t, 0.0, 1.0)
		var lines: Array = C.TIPS[tk]
		var ty := vs.y * 0.6
		var tw := 0.0
		for l in lines:
			tw = maxf(tw, Pen.text_width(l, 17, false))
		_panel(Rect2(cx - tw * 0.5 - 22, ty - 22, tw + 44, 26.0 * lines.size() + 18), Color("#45f0ff"), a2)
		for i in lines.size():
			Pen.text(self, Vector2(cx, ty + i * 26), lines[i], 17, Color(1, 1, 1, a2), 0, 0, dark, false)
	if bool(Save.opt("fps")):
		Pen.text(self, Vector2(lx, vs.y - 16), fps_txt, 12, Color(1, 1, 1, 0.6), -1, 3, dark, false)


func _safe_margin() -> float:
	# Keep clear of the iPhone notch / Dynamic Island in landscape.
	var sr := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	if ws.x <= 0 or sr.size.x <= 0:
		return 0.0
	var left := float(sr.position.x)
	var right := float(ws.x - sr.end.x)
	return maxf(left, right) * size.x / float(ws.x) * 0.8


func _panel(r: Rect2, edge: Color = Color("#7a5cff"), a: float = 1.0) -> void:
	Pen.fill(self, Pen.rr_pts(r.position.x, r.position.y, r.size.x, r.size.y, 12), Color(0.04, 0.02, 0.12, 0.62 * a))
	Pen.outline(self, Pen.rr_pts(r.position.x, r.position.y, r.size.x, r.size.y, 12), Color(edge, 0.55 * a), 2.0)


func _bar(r: Rect2, k: float, col: Color, blink: bool) -> void:
	var rad := r.size.y * 0.5
	Pen.fill(self, Pen.rr_pts(r.position.x, r.position.y, r.size.x, r.size.y, rad), Color(0, 0, 0, 0.55))
	if k > 0.0:
		var w := maxf(r.size.y, r.size.x * k)
		Pen.fill_v(self, Pen.rr_pts(r.position.x, r.position.y, w, r.size.y, rad), col.lightened(0.35) if not blink else Color.WHITE, col, r.position.y, r.end.y)
	Pen.outline(self, Pen.rr_pts(r.position.x, r.position.y, r.size.x, r.size.y, rad), Color(1, 1, 1, 0.3), 1.5)
