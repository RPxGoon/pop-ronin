extends Control
## On-screen controls for phones: left and right pads, Fire and Dash.
## Several fingers work at once. Size, opacity and a left-handed layout
## come from the Options screen.

const Pen = preload("res://scripts/pen.gd")

var left := false
var right := false
var fire := false
var dash_hit := false        # true for one frame when Dash is tapped

var _fingers := {}           # finger index -> button name
var _rects := {}
var _flash := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Whether the pads should show on this device, from the Options choice.
static func wanted() -> bool:
	var mode := str(Save.opt("touch"))
	if mode == "on":
		return true
	if mode == "off":
		return false
	return DisplayServer.is_touchscreen_available()


func release_all() -> void:
	_fingers.clear()
	left = false
	right = false
	fire = false
	dash_hit = false


func take_dash() -> bool:
	var d := dash_hit
	dash_hit = false
	return d


func _layout() -> void:
	var s: float = float(Save.opt("ctrl_size"))
	var lefty: bool = bool(Save.opt("lefty"))
	var vs := size
	var pad := 92.0 * s
	var m := 26.0 + _safe()
	var by := vs.y - pad - 22.0
	var move_x0 := m
	var act_x1 := vs.x - m
	if lefty:
		move_x0 = vs.x - m - pad * 2.0 - 14.0
		act_x1 = m + pad * 2.0 + 14.0
	_rects["left"] = Rect2(move_x0, by, pad, pad)
	_rects["right"] = Rect2(move_x0 + pad + 14.0, by, pad, pad)
	var big := 108.0 * s
	var small := 78.0 * s
	_rects["fire"] = Rect2(act_x1 - big, vs.y - big - 22.0, big, big)
	_rects["dash"] = Rect2(act_x1 - big - small - 16.0, vs.y - small - 30.0, small, small)


func _safe() -> float:
	var sr := DisplayServer.get_display_safe_area()
	var ws := DisplayServer.window_get_size()
	if ws.x <= 0 or sr.size.x <= 0:
		return 0.0
	return maxf(float(sr.position.x), float(ws.x - sr.end.x)) * size.x / float(ws.x) * 0.6


func _hit(pos: Vector2) -> String:
	for k in ["left", "right", "fire", "dash"]:
		if _rects.has(k) and (_rects[k] as Rect2).grow(18).has_point(pos):
			return k
	# a thumb that misses a pad still moves: left half / right half of the move side
	if _rects.has("left"):
		var lr: Rect2 = _rects["left"]
		var rr: Rect2 = _rects["right"]
		var zone := Rect2(lr.position - Vector2(30, 60), Vector2(rr.end.x - lr.position.x + 60, size.y))
		if zone.has_point(pos):
			return "left" if pos.x < (lr.end.x + rr.position.x) * 0.5 else "right"
	return ""


func _input(e: InputEvent) -> void:
	if not visible:
		return
	_layout()
	if e is InputEventScreenTouch:
		if e.pressed:
			var k := _hit(e.position)
			if k != "":
				_fingers[e.index] = k
				if k == "dash":
					dash_hit = true
				_flash[k] = 1.0
				get_viewport().set_input_as_handled()
		else:
			_fingers.erase(e.index)
		_refresh()
	elif e is InputEventScreenDrag:
		if _fingers.has(e.index):
			var old: String = _fingers[e.index]
			if old == "left" or old == "right":
				var k := _hit(e.position)
				if k == "left" or k == "right":
					_fingers[e.index] = k
			_refresh()


func _refresh() -> void:
	left = false
	right = false
	fire = false
	for k in _fingers.values():
		match k:
			"left": left = true
			"right": right = true
			"fire": fire = true


func _process(dt: float) -> void:
	if not visible:
		return
	for k in _flash.keys():
		_flash[k] = maxf(0.0, _flash[k] - dt * 4.0)
	queue_redraw()


func _draw() -> void:
	_layout()
	var a: float = float(Save.opt("ctrl_alpha"))
	var held := {"left": left, "right": right, "fire": fire, "dash": false}
	for k in ["left", "right", "fire", "dash"]:
		var r: Rect2 = _rects[k]
		var c := r.get_center()
		var rad := r.size.x * 0.5
		var on: bool = held[k] or _flash.get(k, 0.0) > 0.0
		var col := Color("#45f0ff")
		if k == "fire":
			col = Color("#ff3fa4")
		elif k == "dash":
			col = Color("#ffd23f")
		Pen.glow(self, c, rad * 1.4, col, (0.5 if on else 0.15) * a)
		draw_circle(c, rad, Color(0.04, 0.02, 0.12, (0.55 if on else 0.35) * a), true, -1.0, true)
		draw_arc(c, rad - 2, 0, TAU, 48, Color(col, (1.0 if on else 0.7) * a), 3.0, true)
		var g := Color(1, 1, 1, (1.0 if on else 0.85) * a)
		match k:
			"left", "right":
				var s := -1.0 if k == "left" else 1.0
				var tri := PackedVector2Array([c + Vector2(s * rad * 0.42, 0), c + Vector2(-s * rad * 0.22, -rad * 0.36), c + Vector2(-s * rad * 0.22, rad * 0.36)])
				Pen.fill(self, tri, g)
			"fire":
				draw_line(c + Vector2(0, rad * 0.42), c + Vector2(0, -rad * 0.3), g, 5.0, true)
				Pen.fill(self, PackedVector2Array([c + Vector2(0, -rad * 0.5), c + Vector2(-rad * 0.2, -rad * 0.22), c + Vector2(rad * 0.2, -rad * 0.22)]), g)
				Pen.text(self, c + Vector2(0, rad * 0.62), "FIRE", int(rad * 0.22), g, 0, 0)
			"dash":
				for i in 2:
					var ox := (i - 0.5) * rad * 0.36
					draw_polyline(PackedVector2Array([c + Vector2(ox - rad * 0.14, -rad * 0.3), c + Vector2(ox + rad * 0.14, 0), c + Vector2(ox - rad * 0.14, rad * 0.3)]), g, 4.0, true)
				Pen.text(self, c + Vector2(0, rad * 0.62), "DASH", int(rad * 0.26), g, 0, 0)
