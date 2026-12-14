extends CanvasLayer
## All the menus: title, season and level select, the Dojo (outfits and weapons),
## options, pause and the result screens. main.gd owns the game; this file only
## builds screens and calls back into main for anything that changes the game.

const C = preload("res://scripts/config.gd")
const Pen = preload("res://scripts/pen.gd")
const K = preload("res://scripts/ui_kit.gd")
const Hero = preload("res://scripts/hero_draw.gd")
const Player = preload("res://scripts/player.gd")
const Layer = preload("res://scripts/layer.gd")

var main: Node
var root: Control
var screen: Control
var screen_name := ""
var fader: ColorRect
var toast_box: VBoxContainer
var season_pick := 0
var options_back := "title"
var _reset_armed := false
var _thumbs := {}
var _first_focus: Control


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	toast_box = K.vbox(8)
	toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_box.position.y = 14
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)
	fader = ColorRect.new()
	fader.color = Color(0.02, 0.0, 0.06, 0.0)
	fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fader)
	for s in C.SEASONS.size():
		_thumbs[s] = load("res://art/worlds/w%d_thumb.jpg" % C.SEASONS[s]["art"])


func _unhandled_input(e: InputEvent) -> void:
	if screen == null or not e.is_action_pressed("ui_cancel"):
		return
	match screen_name:
		"seasons", "dojo": show_title()
		"levels": show_seasons()
		"options": _options_done()
		"pause": main.resume()
		_: return
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- plumbing
func fade(then: Callable, time: float = 0.22) -> void:
	fader.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fader, "color:a", 1.0, time)
	tw.tween_callback(then)
	tw.tween_property(fader, "color:a", 0.0, time)
	tw.tween_callback(func(): fader.mouse_filter = Control.MOUSE_FILTER_IGNORE)


func clear() -> void:
	if screen:
		screen.queue_free()
	screen = null
	screen_name = ""


func _new_screen(sname: String, dim: float = 0.0) -> Control:
	clear()
	screen_name = sname
	var s := Control.new()
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_STOP if dim > 0.0 else Control.MOUSE_FILTER_IGNORE
	if dim > 0.0:
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.0, 0.07, dim)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		s.add_child(bg)
	root.add_child(s)
	screen = s
	s.modulate.a = 0.0
	create_tween().tween_property(s, "modulate:a", 1.0, 0.18)
	_first_focus = null
	return s


func _center(s: Control, child: Control) -> void:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(child)
	s.add_child(cc)


func _focus(c: Control) -> void:
	if _first_focus == null:
		_first_focus = c


func _grab_focus() -> void:
	# Keyboard and gamepad players get a highlighted button. Phones don't need one.
	if _first_focus and not DisplayServer.is_touchscreen_available():
		_first_focus.call_deferred("grab_focus")


func toast(text: String, col: Color = K.GOLD) -> void:
	var p := K.panel(col)
	p.add_child(K.label(text, 18, Color.WHITE, true))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(p)
	toast_box.position.x = -toast_box.size.x * 0.5
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)
	Sound.play("unlock", 0.7)


func _coins_badge() -> Control:
	return K.painted(_paint_coins, Vector2(220, 40), true)


func _paint_coins(ci: Control) -> void:
	var txt := C.fmt(Save.coins())
	var w := Pen.text_width(txt, 20) + 52
	var r := Rect2(ci.size.x - w, 0, w, 40)
	Pen.fill(ci, Pen.rr_pts(r.position.x, r.position.y, r.size.x, r.size.y, 20), Color(0.05, 0.02, 0.13, 0.8))
	Pen.outline(ci, Pen.rr_pts(r.position.x, r.position.y, r.size.x, r.size.y, 20), Color(K.GOLD, 0.6), 2)
	Pen.icon(ci, "coin", Vector2(r.position.x + 22, 20), 0.85)
	Pen.text(ci, Vector2(r.position.x + 40, 20), txt, 20, K.GOLD, -1, 4)


func _corner(s: Control, c: Control, preset: int, offset: Vector2) -> void:
	c.set_anchors_and_offsets_preset(preset)
	c.position += offset
	s.add_child(c)


# ---------------------------------------------------------------- title
func show_title() -> void:
	var s := _new_screen("title")
	var v := K.vbox(10)
	var logo := K.painted(_paint_logo, Vector2(640, 200), true)
	v.add_child(logo)
	var play := K.button("PLAY", "main", 34, 300)
	play.pressed.connect(show_seasons)
	v.add_child(play)
	_focus(play)
	var row := K.hbox(14)
	var dojo := K.button("DOJO", "gold", 22, 143)
	dojo.pressed.connect(show_dojo)
	var opts := K.button("OPTIONS", "alt", 22, 143)
	opts.pressed.connect(func(): show_options("title"))
	row.add_child(dojo)
	row.add_child(opts)
	v.add_child(row)
	# Phones (and browsers, where a page can't close its own tab) leave via the
	# home gesture / tab, so EXIT only shows on desktop builds.
	if OS.get_name() != "iOS" and OS.get_name() != "Android" and not OS.has_feature("web"):
		var ex := K.button("EXIT", "dim", 18, 300)
		ex.pressed.connect(func(): get_tree().quit())
		v.add_child(ex)
	_center(s, v)
	var badge := _coins_badge()
	_corner(s, badge, Control.PRESET_TOP_RIGHT, Vector2(-240, 16))
	var stars := K.label("%d / %d stars" % [Save.total_stars(), C.SEASONS.size() * 15], 16, Color(1, 1, 1, 0.7), true)
	_corner(s, stars, Control.PRESET_BOTTOM_LEFT, Vector2(24, -40))
	var ver := K.label("v%s" % ProjectSettings.get_setting("application/config/version", "2.0"), 13, Color(1, 1, 1, 0.4))
	_corner(s, ver, Control.PRESET_BOTTOM_RIGHT, Vector2(-60, -34))
	_grab_focus()
	main.to_menu()


func _paint_logo(ci: Control) -> void:
	var t: float = ci.t
	var c := Vector2(ci.size.x * 0.5, ci.size.y * 0.5 + sin(t * 1.6) * 4.0)
	Pen.glow(ci, c + Vector2(0, -4), 300, Color("#7a3cff"), 0.35)
	Pen.text(ci, c + Vector2(4, -40 + 5), "POP", 84, Color("#ff3fa4"), 0, 0)
	Pen.text(ci, c + Vector2(0, -40), "POP", 84, Color.WHITE, 0, 10, K.INK)
	Pen.text(ci, c + Vector2(5, 46 + 5), "RONIN", 84, Color("#45f0ff"), 0, 0)
	Pen.text(ci, c + Vector2(0, 46), "RONIN", 84, Color("#ffe9ff"), 0, 10, K.INK)
	# the slice line across the logo
	var k := fmod(t * 0.45, 1.0)
	if k < 0.25:
		var a := 1.0 - k * 4.0
		var x0 := c.x - 300 + k * 4.0 * 600.0
		ci.draw_line(Vector2(x0 - 120, c.y + 20), Vector2(x0, c.y - 10), Color(1, 1, 1, 0.8 * a), 3.0, true)
	for i in 3:
		var a2 := t * (0.7 + i * 0.3) + i * 2.0
		var p := c + Vector2(cos(a2) * (250 + i * 18), sin(a2 * 1.3) * 70)
		var r := 10.0 + i * 4.0
		Pen.glow(ci, p, r * 2.2, C.col(["#ffd23f", "#8dff5a", "#ff3fa4"][i]), 0.4)
		Pen.circle(ci, p, r, C.col(["#ffd23f", "#8dff5a", "#ff3fa4"][i]))
		Pen.circle(ci, p + Vector2(-r * 0.3, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.7))


# ---------------------------------------------------------------- seasons
func show_seasons() -> void:
	var s := _new_screen("seasons", 0.35)
	var v := K.vbox(12)
	var head := K.hbox(20)
	head.add_child(K.label("CHOOSE A SEASON", 30, Color.WHITE, true))
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for i in C.SEASONS.size():
		var card := _season_card(i)
		grid.add_child(card)
		if i == 0:
			_focus(card)
	v.add_child(grid)
	var row := K.hbox(14)
	var back := K.button("BACK", "dim", 20, 160)
	back.pressed.connect(show_title)
	row.add_child(back)
	var endless := K.button("ENDLESS", "gold" if Save.endless_unlocked() else "dim", 20, 220)
	endless.pressed.connect(func():
		if Save.endless_unlocked():
			main.play_endless()
		else:
			Sound.play("denied")
			toast("Clear %s to unlock Endless" % C.SEASONS[C.ENDLESS_UNLOCK_SEASON]["name"], K.PINK))
	row.add_child(endless)
	v.add_child(row)
	_center(s, v)
	_corner(s, _coins_badge(), Control.PRESET_TOP_RIGHT, Vector2(-240, 16))
	_grab_focus()
	main.to_menu()


func _season_card(i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(204, 150)
	var open := Save.season_unlocked(i)
	var edge := C.col(C.WORLDS[C.SEASONS[i]["art"]]["trim"])
	b.add_theme_stylebox_override("normal", K.box(Color(0, 0, 0, 0), Color(edge, 0.7) if open else Color(1, 1, 1, 0.2), 16, 3))
	b.add_theme_stylebox_override("hover", K.box(Color(1, 1, 1, 0.06), edge.lightened(0.3), 16, 4, 0.6))
	b.add_theme_stylebox_override("pressed", K.box(Color(1, 1, 1, 0.12), Color.WHITE, 16, 4, 0.8))
	b.add_theme_stylebox_override("focus", K.box(Color(0, 0, 0, 0), Color.WHITE, 16, 3))
	var art := K.painted(func(ci: Control): _paint_season_card(ci, i, open), Vector2(204, 150), true)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(art)
	b.pressed.connect(func():
		Sound.play("ui_click")
		if open:
			show_levels(i)
		else:
			Sound.play("denied")
			toast("Clear every level of %s first" % C.SEASONS[i - 1]["name"], K.PINK))
	return b


func _paint_season_card(ci: Control, i: int, open: bool) -> void:
	var r := Rect2(Vector2(4, 4), ci.size - Vector2(8, 8))
	var tex: Texture2D = _thumbs[i]
	var mod := Color.WHITE if open else Color(0.35, 0.3, 0.45)
	ci.draw_texture_rect(tex, r, false, mod)
	# bottom fade for the text
	var pts := PackedVector2Array([r.position + Vector2(0, r.size.y * 0.45), Vector2(r.end.x, r.position.y + r.size.y * 0.45), r.end, Vector2(r.position.x, r.end.y)])
	Pen.fill_v(ci, pts, Color(0.03, 0.01, 0.1, 0.0), Color(0.03, 0.01, 0.1, 0.92), r.position.y + r.size.y * 0.45, r.end.y)
	Pen.text(ci, Vector2(14, 20), "%d" % (i + 1), 22, Color.WHITE, -1, 5)
	Pen.text(ci, Vector2(r.get_center().x, r.end.y - 44), str(C.SEASONS[i]["name"]).to_upper(), 16, Color.WHITE, 0, 4)
	if open:
		var n := Save.season_stars(i)
		K.stars(ci, Vector2(r.get_center().x - 22, r.end.y - 18), 1, 9, 1)
		Pen.text(ci, Vector2(r.get_center().x - 8, r.end.y - 18), "%d / 15" % n, 14, K.GOLD, -1, 3)
		if Save.season_done(i):
			Pen.text(ci, Vector2(r.end.x - 10, 20), "DONE", 12, Color("#8dff5a"), 1, 4)
	else:
		K.lock_icon(ci, r.get_center() + Vector2(0, -14), 1.3)
		Pen.text(ci, Vector2(r.get_center().x, r.end.y - 18), "LOCKED", 13, Color(1, 1, 1, 0.6), 0, 3)


# ---------------------------------------------------------------- levels
func show_levels(si: int) -> void:
	season_pick = si
	var s := _new_screen("levels", 0.4)
	var v := K.vbox(14)
	var sd: Dictionary = C.SEASONS[si]
	v.add_child(K.label("SEASON %d   %s" % [si + 1, str(sd["name"]).to_upper()], 30, Color.WHITE, true))
	v.add_child(K.label(sd["blurb"], 18, Color(1, 1, 1, 0.75)))
	var row := K.hbox(12)
	for i in sd["levels"].size():
		var b := _level_card(si, i)
		row.add_child(b)
		if Save.level_unlocked(si, i) and not Save.is_cleared(si, i):
			_focus(b)
	v.add_child(row)
	var back := K.button("SEASONS", "dim", 20, 200)
	back.pressed.connect(show_seasons)
	v.add_child(back)
	if _first_focus == null:
		_focus(row.get_child(0))
	_center(s, v)
	_corner(s, _coins_badge(), Control.PRESET_TOP_RIGHT, Vector2(-240, 16))
	main.preview_world(sd["art"])
	_grab_focus()


func _level_card(si: int, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(166, 220)
	var open := Save.level_unlocked(si, i)
	var lv: Dictionary = C.level(si, i)
	var boss := lv.has("boss")
	var edge := K.PINK if boss else K.CYAN
	b.add_theme_stylebox_override("normal", K.box(Color(0.05, 0.02, 0.13, 0.85), Color(edge, 0.7) if open else Color(1, 1, 1, 0.15), 18, 3, 0.3 if open else 0.0))
	b.add_theme_stylebox_override("hover", K.box(Color(edge.darkened(0.6), 0.9), edge.lightened(0.3), 18, 3, 0.6))
	b.add_theme_stylebox_override("pressed", K.box(Color(edge.darkened(0.3), 0.95), Color.WHITE, 18, 3, 0.8))
	b.add_theme_stylebox_override("focus", K.box(Color(0, 0, 0, 0), Color.WHITE, 18, 3))
	var art := K.painted(func(ci: Control): _paint_level_card(ci, si, i, open), Vector2(166, 220), true)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(art)
	b.pressed.connect(func():
		Sound.play("ui_click")
		if open:
			main.play_level(si, i)
		else:
			Sound.play("denied")
			toast("Clear level %d-%d first" % [si + 1, i], K.PINK))
	return b


func _paint_level_card(ci: Control, si: int, i: int, open: bool) -> void:
	var lv: Dictionary = C.level(si, i)
	var cx := ci.size.x * 0.5
	var t: float = ci.t
	var boss := lv.has("boss")
	if not open:
		K.lock_icon(ci, Vector2(cx, 70), 1.5)
		Pen.text(ci, Vector2(cx, 130), "%d-%d" % [si + 1, i + 1], 22, Color(1, 1, 1, 0.35), 0, 4)
		Pen.text(ci, Vector2(cx, 165), "LOCKED", 13, Color(1, 1, 1, 0.45), 0, 3)
		return
	if boss:
		var bt: Texture2D = load("res://art/orbs/boss_%d.png" % int(lv["boss"]))
		var bob := sin(t * 2.0) * 4.0
		Pen.glow(ci, Vector2(cx, 66 + bob), 70, K.PINK, 0.4)
		ci.draw_texture_rect(bt, Rect2(cx - 44, 22 + bob, 88, 88), false)
		Pen.text(ci, Vector2(cx, 120), "BOSS", 14, K.PINK, 0, 4)
	else:
		Pen.text(ci, Vector2(cx, 62), "%d-%d" % [si + 1, i + 1], 40, Color.WHITE, 0, 6)
		var tags := []
		if lv.has("wide"):
			tags.append("WIDE")
		if lv.get("ice", false):
			tags.append("ICE")
		if lv.get("storm", false):
			tags.append("STORM")
		if lv.has("p"):
			tags.append("LEDGES")
		Pen.text(ci, Vector2(cx, 102), "  ".join(tags), 11, K.CYAN, 0, 3)
	Pen.text(ci, Vector2(cx, 144), str(lv["n"]), 15, Color.WHITE, 0, 3, K.INK, false)
	K.stars(ci, Vector2(cx, 174), Save.stars(si, i), 11)
	var best := Save.best(si, i)
	if best > 0:
		Pen.text(ci, Vector2(cx, 200), "Best %s" % C.fmt(best), 12, Color(1, 1, 1, 0.6), 0, 3, K.INK, false)
	elif Save.is_cleared(si, i) == false:
		Pen.text(ci, Vector2(cx, 200), "NEW", 13, K.GOLD, 0, 3)


# ---------------------------------------------------------------- dojo
var _dojo_tab := "fur"
var _dojo_sel := ""
var _dojo_hero
var _dojo_list: GridContainer
var _dojo_info: Label
var _dojo_btn: Button
var _dojo_tabs := {}


func show_dojo() -> void:
	var s := _new_screen("dojo", 0.55)
	var h := K.hbox(24)
	# hero preview
	var left := K.vbox(8)
	left.add_child(K.label("DOJO", 34, Color.WHITE, true))
	var stage := K.painted(_paint_stage, Vector2(300, 330), true)
	var hero_layer: Node2D = Layer.create(stage, _paint_dojo_hero)
	hero_layer.position = Vector2(150, 302)
	hero_layer.scale = Vector2(2.1, 2.1)
	_dojo_hero = Player.new(0.0, 0.0, Save.look())
	left.add_child(stage)
	h.add_child(left)
	# shop side
	var right := K.vbox(10)
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	var tabs := K.hbox(8)
	_dojo_tabs.clear()
	for cat in C.SHOP_TABS:
		var tb := K.button(C.SHOP_TAB_NAMES[cat].to_upper(), "alt", 15, 96)
		tb.pressed.connect(func(): _dojo_open(cat))
		tabs.add_child(tb)
		_dojo_tabs[cat] = tb
		_focus(tb)
	right.add_child(tabs)
	_dojo_list = GridContainer.new()
	_dojo_list.columns = 3
	_dojo_list.add_theme_constant_override("h_separation", 10)
	_dojo_list.add_theme_constant_override("v_separation", 10)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(540, 232)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(_dojo_list)
	right.add_child(sc)
	_dojo_info = K.label("", 16, Color(1, 1, 1, 0.85))
	_dojo_info.custom_minimum_size = Vector2(540, 44)
	_dojo_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_dojo_info)
	var act := K.hbox(12)
	_dojo_btn = K.button("EQUIP", "main", 20, 220)
	_dojo_btn.pressed.connect(_dojo_action)
	act.add_child(_dojo_btn)
	var back := K.button("BACK", "dim", 20, 150)
	back.pressed.connect(show_title)
	act.add_child(back)
	right.add_child(act)
	h.add_child(right)
	_center(s, h)
	_corner(s, _coins_badge(), Control.PRESET_TOP_RIGHT, Vector2(-240, 16))
	_dojo_open("fur")
	_grab_focus()


func _paint_stage(ci: Control) -> void:
	var c := Vector2(ci.size.x * 0.5, 300)
	Pen.glow(ci, c + Vector2(0, -120), 190, Color("#7a3cff"), 0.4)
	Pen.ell(ci, c + Vector2(0, 6), 120, 22, Color(0.3, 0.2, 0.6, 0.5))
	var ring := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		ring.append(c + Vector2(cos(a) * 120.0, 6.0 + sin(a) * 22.0))
	ci.draw_polyline(ring, Color(K.CYAN, 0.5), 2.0, true)
	if _dojo_hero:
		_dojo_hero.t += 0.0
		var w: String = _dojo_hero.weapon
		Pen.text(ci, Vector2(c.x, 24), "START: %s" % str(C.WEAPONS[w]["name"]).to_upper(), 14, C.col(C.WEAPONS[w]["col"]), 0, 4)


func _paint_dojo_hero(ci: Node2D) -> void:
	var p = _dojo_hero
	if p == null:
		return
	var dt := ci.get_process_delta_time()
	p.t += dt
	p.face = 1 if sin(p.t * 0.35) > -0.6 else -1
	p.shoot_t = 0.2 if fmod(p.t, 3.0) < 0.2 else 0.0
	p.update_scarf(dt)
	Hero.draw_scarf(ci, p)
	Hero.draw(ci, p, 1.0, false, false, 0.0, 0.0)
	ci.queue_redraw()


func _dojo_open(cat: String) -> void:
	_dojo_tab = cat
	_dojo_sel = Save.equipped(cat)
	for k in _dojo_tabs:
		var tb: Button = _dojo_tabs[k]
		tb.modulate = Color.WHITE if k == cat else Color(1, 1, 1, 0.55)
	for c in _dojo_list.get_children():
		c.queue_free()
	for it in C.SHOP[cat]:
		var id: String = it["id"]
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 70)
		b.add_theme_stylebox_override("normal", K.box(Color(0.06, 0.03, 0.16, 0.85), Color(1, 1, 1, 0.2), 12, 2))
		b.add_theme_stylebox_override("hover", K.box(Color(0.1, 0.05, 0.25, 0.9), K.CYAN, 12, 2))
		b.add_theme_stylebox_override("pressed", K.box(Color(0.15, 0.08, 0.3, 0.95), Color.WHITE, 12, 2))
		b.add_theme_stylebox_override("focus", K.box(Color(0, 0, 0, 0), Color.WHITE, 12, 2))
		var art := K.painted(func(ci: Control): _paint_item(ci, cat, it), Vector2(170, 70), true)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(art)
		b.pressed.connect(func():
			Sound.play("ui_click")
			_dojo_sel = id
			_dojo_refresh())
		_dojo_list.add_child(b)
	_dojo_refresh()


func _paint_item(ci: Control, cat: String, it: Dictionary) -> void:
	var id: String = it["id"]
	var sel := id == _dojo_sel
	var owned := Save.owns(cat, id)
	var on := Save.equipped(cat) == id
	if sel:
		Pen.outline(ci, Pen.rr_pts(2, 2, ci.size.x - 4, ci.size.y - 4, 11), K.GOLD, 3)
	var sw := Vector2(32, ci.size.y * 0.5)
	if cat == "weapon":
		Pen.icon(ci, id, sw, 1.0)
	elif it.has("c"):
		var cols: Array = it["c"]
		for i in mini(3, cols.size()):
			Pen.circle(ci, sw + Vector2((i - 1) * 9, 0), 10, C.col(cols[i]))
			ci.draw_arc(sw + Vector2((i - 1) * 9, 0), 10, 0, TAU, 20, K.INK, 1.5, true)
	else:
		Pen.fox_icon(ci, sw + Vector2(0, 4), C.col("#ff8a3d"))
	Pen.text(ci, Vector2(58, 24), str(it["name"]), 15, Color.WHITE, -1, 3, K.INK, false)
	var status := ""
	var scol := Color(1, 1, 1, 0.6)
	if on:
		status = "EQUIPPED"
		scol = Color("#8dff5a")
	elif owned:
		status = "OWNED"
		scol = K.CYAN
	elif it.has("req"):
		status = "LOCKED"
		scol = K.PINK
	else:
		status = C.fmt(it["price"])
		scol = K.GOLD
		Pen.icon(ci, "coin", Vector2(66, 48), 0.55)
		Pen.text(ci, Vector2(78, 48), status, 14, scol, -1, 3)
		return
	Pen.text(ci, Vector2(58, 48), status, 12, scol, -1, 3)


func _dojo_refresh() -> void:
	var cat := _dojo_tab
	var it := C.shop_item(cat, _dojo_sel)
	var look := Save.look()
	look[cat] = _dojo_sel
	_dojo_hero.look = look
	if cat == "weapon":
		_dojo_hero.weapon = _dojo_sel
		_dojo_hero.base_weapon = _dojo_sel
	else:
		_dojo_hero.weapon = str(look["weapon"])
	var owned := Save.owns(cat, _dojo_sel)
	var info := str(it["name"])
	if cat == "weapon":
		info += ": " + str(C.WEAPONS[_dojo_sel]["desc"]) + " Equip it to start every level with it."
	if it.has("req") and not owned:
		info += ". Unlock: " + str(C.REQ_TEXT[it["req"]]) + "."
	_dojo_info.text = info
	if Save.equipped(cat) == _dojo_sel:
		_dojo_btn.text = "EQUIPPED"
		_dojo_btn.disabled = true
	elif owned:
		_dojo_btn.text = "EQUIP"
		_dojo_btn.disabled = false
	elif it.has("req"):
		_dojo_btn.text = "LOCKED"
		_dojo_btn.disabled = true
	else:
		_dojo_btn.text = "BUY  %s" % C.fmt(it["price"])
		_dojo_btn.disabled = Save.coins() < int(it["price"])


func _dojo_action() -> void:
	var cat := _dojo_tab
	if Save.owns(cat, _dojo_sel):
		Save.equip(cat, _dojo_sel)
		Sound.play("power", 0.7)
	elif Save.buy(cat, _dojo_sel):
		Save.equip(cat, _dojo_sel)
		Sound.play("buy")
		toast("Unlocked %s!" % C.shop_item(cat, _dojo_sel)["name"])
	else:
		Sound.play("denied")
	_dojo_refresh()


# ---------------------------------------------------------------- options
func show_options(back_to: String) -> void:
	options_back = back_to
	_reset_armed = false
	var s := _new_screen("options", 0.6)
	var pnl := K.panel(K.CYAN)
	var v := K.vbox(6)
	v.add_child(K.label("OPTIONS", 28, Color.WHITE, true))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := K.vbox(6)
	rows.alignment = BoxContainer.ALIGNMENT_BEGIN
	rows.custom_minimum_size.x = 540
	rows.add_child(_opt_step("Sound effects", "sfx", [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0], func(x): return "%d%%" % roundi(x * 100)))
	rows.add_child(_opt_step("Music", "music", [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0], func(x): return "%d%%" % roundi(x * 100)))
	rows.add_child(_opt_toggle("Vibration", "haptics"))
	rows.add_child(_opt_toggle("Screen shake", "shake"))
	rows.add_child(_opt_step("Touch controls", "touch", ["auto", "on", "off"], func(x): return str(x).to_upper()))
	rows.add_child(_opt_step("Button size", "ctrl_size", [0.8, 1.0, 1.2, 1.4], func(x): return {0.8: "SMALL", 1.0: "MEDIUM", 1.2: "LARGE", 1.4: "HUGE"}.get(x, str(x))))
	rows.add_child(_opt_step("Button opacity", "ctrl_alpha", [0.3, 0.45, 0.6, 0.8, 1.0], func(x): return "%d%%" % roundi(x * 100)))
	rows.add_child(_opt_toggle("Left-handed buttons", "lefty"))
	rows.add_child(_opt_toggle("Show FPS", "fps"))
	var reset := K.button("RESET PROGRESS", "dim", 15, 260)
	reset.pressed.connect(func():
		if _reset_armed:
			Save.reset()
			Sound.refresh_volume()
			toast("Progress reset", K.PINK)
			reset.text = "RESET PROGRESS"
			_reset_armed = false
		else:
			_reset_armed = true
			reset.text = "TAP AGAIN TO ERASE ALL"
			Sound.play("denied"))
	var rr := K.hbox()
	rr.add_child(reset)
	rows.add_child(rr)
	sc.add_child(rows)
	v.add_child(sc)
	var back := K.button("DONE", "main", 20, 200)
	back.pressed.connect(_options_done)
	v.add_child(back)
	_focus(back)
	pnl.add_child(v)
	_center(s, pnl)
	_grab_focus()


func _options_done() -> void:
	if options_back == "pause":
		show_pause()
	else:
		show_title()


func _opt_row(text: String) -> HBoxContainer:
	var h := K.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var l := K.label(text, 18, Color.WHITE, false, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(260, 40)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func _opt_step(text: String, key: String, values: Array, show: Callable) -> Control:
	var h := _opt_row(text)
	var val := K.label("", 18, K.GOLD, true)
	val.custom_minimum_size = Vector2(130, 40)
	var idx := 0
	var cur = Save.opt(key)
	for i in values.size():
		if typeof(values[i]) == typeof(cur) and values[i] == cur:
			idx = i
		elif typeof(values[i]) == TYPE_FLOAT and typeof(cur) in [TYPE_FLOAT, TYPE_INT] and absf(values[i] - float(cur)) < 0.01:
			idx = i
	var state := {"i": idx}
	val.text = show.call(values[idx])
	var change := func(d: int):
		state["i"] = clampi(state["i"] + d, 0, values.size() - 1)
		Save.set_opt(key, values[state["i"]])
		val.text = show.call(values[state["i"]])
		Sound.refresh_volume()
		Sound.play("tick")
	var minus := K.button("<", "alt", 18, 46)
	minus.pressed.connect(func(): change.call(-1))
	var plus := K.button(">", "alt", 18, 46)
	plus.pressed.connect(func(): change.call(1))
	h.add_child(minus)
	h.add_child(val)
	h.add_child(plus)
	return h


func _opt_toggle(text: String, key: String) -> Control:
	var h := _opt_row(text)
	var b := K.button("", "alt", 16, 120)
	var upd := func():
		var on := bool(Save.opt(key))
		b.text = "ON" if on else "OFF"
		b.modulate = Color.WHITE if on else Color(1, 1, 1, 0.55)
	upd.call()
	b.pressed.connect(func():
		Save.set_opt(key, not bool(Save.opt(key)))
		upd.call()
		if key == "haptics":
			Sound.buzz(30, 0.6))
	h.add_child(b)
	return h


# ---------------------------------------------------------------- pause
func show_pause() -> void:
	var s := _new_screen("pause", 0.6)
	var pnl := K.panel(K.CYAN)
	var v := K.vbox(12)
	v.add_child(K.label("PAUSED", 36, Color.WHITE, true))
	v.add_child(K.label(main.game.level_name(), 16, Color(1, 1, 1, 0.7)))
	var res := K.button("RESUME", "main", 24, 280)
	res.pressed.connect(func(): main.resume())
	v.add_child(res)
	_focus(res)
	var rs := K.button("RESTART", "alt", 20, 280)
	rs.pressed.connect(func(): main.restart())
	v.add_child(rs)
	var op := K.button("OPTIONS", "alt", 20, 280)
	op.pressed.connect(func(): show_options("pause"))
	v.add_child(op)
	var q := K.button("QUIT TO MAP", "dim", 20, 280)
	q.pressed.connect(func(): main.quit_to_map())
	v.add_child(q)
	pnl.add_child(v)
	_center(s, pnl)
	_grab_focus()


# ---------------------------------------------------------------- results
func show_clear(r: Dictionary, rec: Dictionary, final_win: bool) -> void:
	var s := _new_screen("clear", 0.55)
	var pnl := K.panel(K.GOLD)
	var v := K.vbox(8)
	var si: int = r["season"]
	var li: int = r["level"]
	var head := "LEVEL CLEAR!"
	if final_win:
		head = "YOU BEAT THE GLOOM KING!"
	elif r["boss"]:
		head = "BOSS DEFEATED!"
	v.add_child(K.label(head, 34 if not final_win else 28, K.GOLD, true))
	v.add_child(K.label("%d-%d  %s" % [si + 1, li + 1, C.level(si, li)["n"]], 16, Color(1, 1, 1, 0.7)))
	var stars_n: int = r["stars"]
	var st := K.painted(_paint_result_stars.bind(stars_n), Vector2(240, 60), true)
	v.add_child(st)
	for i in stars_n:
		get_tree().create_timer(0.45 * (i + 1)).timeout.connect(func(): Sound.play("star", 0.9, 1.0 + i * 0.12))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	var rows := [["Pop points", C.fmt(r["pops_pts"])], ["Time bonus", C.fmt(r["time_bonus"])],
		["No-hit bonus", C.fmt(r["nohit_bonus"]) if r["nohit_bonus"] > 0 else "-"], ["Total", C.fmt(r["score"])]]
	for row in rows:
		grid.add_child(K.label(row[0], 17, Color(1, 1, 1, 0.75), false, HORIZONTAL_ALIGNMENT_LEFT))
		grid.add_child(K.label(row[1], 17, Color.WHITE if row[0] != "Total" else K.GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(grid)
	var extra := K.hbox(18)
	extra.add_child(K.label("+%d coins" % r["coins"], 18, K.GOLD, true))
	if r.get("new_best", false):
		extra.add_child(K.label("NEW BEST", 18, Color("#8dff5a"), true))
	v.add_child(extra)
	var row2 := K.hbox(12)
	var has_next: bool = li + 1 < C.SEASONS[si]["levels"].size()
	var next_s := si
	var next_l := li + 1
	if not has_next and si + 1 < C.SEASONS.size():
		has_next = true
		next_s = si + 1
		next_l = 0
	if has_next:
		var nb := K.button("NEXT", "main", 22, 170)
		nb.pressed.connect(func(): main.play_level(next_s, next_l))
		row2.add_child(nb)
		_focus(nb)
	var rp := K.button("REPLAY", "alt", 20, 150)
	rp.pressed.connect(func(): main.play_level(si, li))
	row2.add_child(rp)
	_focus(rp)
	var mp := K.button("MAP", "dim", 20, 120)
	mp.pressed.connect(func(): main.quit_to_map())
	row2.add_child(mp)
	v.add_child(row2)
	pnl.add_child(v)
	_center(s, pnl)
	_grab_focus()
	if rec.get("new_season", -1) >= 0:
		get_tree().create_timer(1.6).timeout.connect(func(): toast("Season unlocked: %s" % C.SEASONS[rec["new_season"]]["name"], K.CYAN))
	if si == C.ENDLESS_UNLOCK_SEASON and rec.get("new_season", -1) >= 0:
		get_tree().create_timer(3.4).timeout.connect(func(): toast("Endless mode unlocked!", K.GOLD))
	var delay := 2.4
	for rw in rec.get("rewards", []):
		var parts: PackedStringArray = str(rw).split(":")
		var it := C.shop_item(parts[0], parts[1])
		get_tree().create_timer(delay).timeout.connect(func(): toast("Dojo reward: %s" % it["name"], K.GOLD))
		delay += 1.6


func _paint_result_stars(ci: Control, n: int) -> void:
	var shown := mini(n, int(ci.t / 0.45))
	K.stars(ci, Vector2(ci.size.x * 0.5, ci.size.y * 0.5), shown, 24, 3, 14)


func show_over(r: Dictionary) -> void:
	var s := _new_screen("over", 0.6)
	var pnl := K.panel(K.PINK)
	var v := K.vbox(12)
	v.add_child(K.label("OUT OF LIVES", 36, K.PINK, true))
	v.add_child(K.label("%d-%d  %s" % [r["season"] + 1, r["level"] + 1, C.level(r["season"], r["level"])["n"]], 16, Color(1, 1, 1, 0.7)))
	v.add_child(K.label("Score %s" % C.fmt(r["score"]), 22, Color.WHITE, true))
	v.add_child(K.label(_hint(), 16, Color(1, 1, 1, 0.75)))
	var row := K.hbox(12)
	var rt := K.button("TRY AGAIN", "main", 22, 220)
	rt.pressed.connect(func(): main.play_level(r["season"], r["level"]))
	row.add_child(rt)
	_focus(rt)
	var mp := K.button("MAP", "dim", 20, 130)
	mp.pressed.connect(func(): main.quit_to_map())
	row.add_child(mp)
	v.add_child(row)
	pnl.add_child(v)
	_center(s, pnl)
	_grab_focus()


func show_endless_over(r: Dictionary, best_wave: bool) -> void:
	var s := _new_screen("endless_over", 0.6)
	var pnl := K.panel(K.GOLD)
	var v := K.vbox(12)
	v.add_child(K.label("ENDLESS OVER", 34, K.GOLD, true))
	v.add_child(K.label("You reached wave %d" % r["wave"], 22, Color.WHITE, true))
	if best_wave:
		v.add_child(K.label("NEW RECORD!", 18, Color("#8dff5a"), true))
	else:
		v.add_child(K.label("Record: wave %d" % int(Save.data["stats"].get("endless_wave", 0)), 16, Color(1, 1, 1, 0.7)))
	v.add_child(K.label("Score %s    +%d coins" % [C.fmt(r["score"]), r["coins"]], 18, Color.WHITE))
	var row := K.hbox(12)
	var rt := K.button("AGAIN", "main", 22, 200)
	rt.pressed.connect(func(): main.play_endless())
	row.add_child(rt)
	_focus(rt)
	var mp := K.button("MENU", "dim", 20, 130)
	mp.pressed.connect(func(): main.quit_to_map())
	row.add_child(mp)
	v.add_child(row)
	pnl.add_child(v)
	_center(s, pnl)
	_grab_focus()


func _hint() -> String:
	var hints := ["Dash through an orb's bounce to get past it.", "Pop big orbs high up so the pieces fall slower.",
		"Power-ups drop from popped orbs. Grab them before they fade.", "A clock power-up gives 15 more seconds.",
		"Armored orbs take two hits.", "Ghost orbs can't hurt you while they're see-through.",
		"Buy a better starting weapon in the Dojo.", "Freeze stops every orb for a few seconds."]
	return hints.pick_random()
