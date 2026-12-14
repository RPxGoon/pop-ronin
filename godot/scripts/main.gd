extends Node
## Ties everything together: the game, the HUD, the touch pads, the menus and
## the screen effects. Run with `-- --bot` to have the computer play every level
## as an automatic test (it prints a report and quits).

const C = preload("res://scripts/config.gd")
const Game = preload("res://scripts/game.gd")
const Hud = preload("res://scripts/hud.gd")
const Touch = preload("res://scripts/touch.gd")
const Ui = preload("res://scripts/ui.gd")

var game: Node2D
var hud: Control
var touch: Control
var ui: CanvasLayer
var post: ColorRect
var in_game := false
var paused := false
var last_level := Vector2i(0, 0)
var bot_mode := false
var _bot_done := false
var _bot_result := {}


func _ready() -> void:
	_setup_input()
	bot_mode = "--bot" in OS.get_cmdline_user_args()
	game = Game.new()
	add_child(game)
	game.finished.connect(_on_finished)

	var post_layer := CanvasLayer.new()
	post_layer.layer = 3
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/post.gdshader")
	post.material = mat
	post_layer.add_child(post)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = Hud.new()
	hud.game = game
	hud.visible = false
	hud.pause_pressed.connect(pause)
	hud_layer.add_child(hud)

	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 6
	add_child(touch_layer)
	touch = Touch.new()
	touch.visible = false
	touch_layer.add_child(touch)

	ui = Ui.new()
	ui.main = self
	add_child(ui)

	if bot_mode:
		_run_bot()
	else:
		ui.show_title()


## Keyboard and gamepad controls. Change the keys here.
func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"fire": [KEY_SPACE, KEY_W, KEY_UP, KEY_J],
		"dash": [KEY_SHIFT, KEY_S, KEY_DOWN, KEY_K],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	var pads := {
		"move_left": [JOY_BUTTON_DPAD_LEFT],
		"move_right": [JOY_BUTTON_DPAD_RIGHT],
		"fire": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER],
		"dash": [JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER],
		"pause": [JOY_BUTTON_START],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.35)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		for b in pads[action]:
			var j := InputEventJoypadButton.new()
			j.button_index = b
			InputMap.action_add_event(action, j)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var m := InputEventJoypadMotion.new()
		m.axis = JOY_AXIS_LEFT_X
		m.axis_value = pair[1]
		InputMap.action_add_event(pair[0], m)


func _process(_dt: float) -> void:
	var mat: ShaderMaterial = post.material
	mat.set_shader_parameter("flash", game.flash)
	mat.set_shader_parameter("flash_col", game.flash_col)
	mat.set_shader_parameter("aberration", clampf(game.shake / 16.0, 0.0, 1.0) * (1.0 if game.player and game.player.hurt_t > 0.0 else 0.25))
	if not in_game or paused or game.bot:
		return
	var left: bool = Input.is_action_pressed("move_left") or touch.left
	var right: bool = Input.is_action_pressed("move_right") or touch.right
	game.in_left = left
	game.in_right = right
	game.in_fire = Input.is_action_pressed("fire") or touch.fire
	if Input.is_action_just_pressed("dash") or touch.take_dash():
		game.dash_q = true
	if Input.is_action_just_pressed("pause"):
		pause()


func _notification(what: int) -> void:
	# Pause when the phone leaves the app (a call, the home swipe).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if in_game and not paused and not game.done and not game.dead:
			pause()


# ---------------------------------------------------------------- flow, called by the menus
func to_menu() -> void:
	in_game = false
	hud.visible = false
	touch.visible = false
	paused = false
	game.running = true
	if game.mode != 0:
		game.start_demo()


func preview_world(art: int) -> void:
	if game.mode == 0 and game.art != art:
		game.start_demo(art)


func play_level(s: int, i: int) -> void:
	last_level = Vector2i(s, i)
	ui.fade(func():
		ui.clear()
		game.start_level(s, i)
		_enter_game())


func play_endless() -> void:
	last_level = Vector2i(-1, -1)
	ui.fade(func():
		ui.clear()
		game.start_endless()
		_enter_game())


func _enter_game() -> void:
	in_game = true
	paused = false
	hud.visible = true
	hud.reset()
	touch.visible = Touch.wanted()
	touch.release_all()
	Save.add_stat("plays", 1)


func pause() -> void:
	if not in_game or paused or game.done or game.dead:
		return
	paused = true
	game.running = false
	touch.release_all()
	Sound.play("ui_back")
	ui.show_pause()


func resume() -> void:
	ui.clear()
	paused = false
	game.running = true
	touch.release_all()


func restart() -> void:
	if last_level.x < 0:
		play_endless()
	else:
		play_level(last_level.x, last_level.y)


func quit_to_map() -> void:
	ui.fade(func():
		in_game = false
		paused = false
		if last_level.x >= 0:
			ui.show_levels(last_level.x)
			to_menu()
			game.start_demo(C.SEASONS[last_level.x]["art"])
		else:
			ui.show_seasons())


# ---------------------------------------------------------------- results
func _on_finished(r: Dictionary) -> void:
	if bot_mode:
		_bot_result = r
		_bot_done = true
		_record(r)
		return
	in_game = false
	touch.visible = false
	touch.release_all()
	var kind: String = r["kind"]
	if kind == "clear":
		var rec := _record(r)
		var final_win: bool = r["season"] == C.SEASONS.size() - 1 and r["boss"] and rec.get("first_final", false)
		ui.show_clear(r, rec, final_win)
	elif kind == "endless_over":
		var before := int(Save.data["stats"].get("endless_wave", 0))
		_record(r)
		ui.show_endless_over(r, r["wave"] > before)
	else:
		_record(r)
		ui.show_over(r)
	hud.visible = false


func _record(r: Dictionary) -> Dictionary:
	Save.add_stat("pops", int(r.get("pops", 0)))
	Save.add_stat("best_combo", int(r.get("best_combo", 0)), true)
	var rec := {}
	match str(r["kind"]):
		"clear":
			var s: int = r["season"]
			var i: int = r["level"]
			r["new_best"] = r["score"] > Save.best(s, i)
			var final_before := Save.season_done(C.SEASONS.size() - 1)
			if r["boss"]:
				Save.add_stat("bosses", 1)
			rec = Save.record_level(s, i, r["stars"], r["score"], r["coins"])
			rec["first_final"] = not final_before and Save.season_done(C.SEASONS.size() - 1)
		"endless_over":
			Save.add_stat("endless_wave", int(r["wave"]), true)
			Save.add_stat("endless_score", int(r["score"]), true)
			Save.data["coins"] = Save.coins() + int(r["coins"])
			Save.write()
	return rec


# ---------------------------------------------------------------- automatic test
## The computer plays every level in god mode, then a few endless waves,
## prints how each went and quits. Exit code 0 means every level was cleared.
func _run_bot() -> void:
	var args := OS.get_cmdline_user_args()
	var shots := "--shots" in args
	var menus_only := "--menus" in args
	Save.reset()
	game.bot = true
	game.god = true
	var failed := 0
	var t0 := Time.get_ticks_msec()
	for s in C.SEASONS.size():
		for i in C.SEASONS[s]["levels"].size():
			if menus_only or (shots and not (i == 3 or i == 4)):
				continue
			_bot_done = false
			game.start_level(s, i)
			hud.visible = true
			hud.reset()
			in_game = true
			var frames := 0
			while not _bot_done and frames < 60 * 600:
				await get_tree().process_frame
				frames += 1
				if shots and frames == 60 * 7:
					await _shot("level_%d_%d" % [s, i])
					await _frames(3)
					break
			if shots:
				continue
			var lv: Dictionary = C.level(s, i)
			if _bot_done and _bot_result.get("kind") == "clear":
				print("BOT clear %d-%d %-18s %5.1fs  score %7d  stars %d  combo %d" % [s + 1, i + 1, lv["n"], frames / 60.0, _bot_result["score"], _bot_result["stars"], _bot_result["best_combo"]])
			else:
				failed += 1
				print("BOT FAIL  %d-%d %s after %.1fs (orbs left %d)" % [s + 1, i + 1, lv["n"], frames / 60.0, game.orbs.size()])
	# endless
	if menus_only:
		shots = true
	_bot_done = false
	game.god = true
	game.start_endless()
	var ef := 0
	while game.wave < (6 if not shots else 0) and ef < 60 * 400:
		await get_tree().process_frame
		ef += 1
	print("BOT endless reached wave %d in %.1fs" % [game.wave, ef / 60.0])
	if game.wave < 6 and not shots:
		failed += 1
	# menus
	game.bot = false
	game.god = false
	in_game = false
	hud.visible = false
	ui.show_title()
	await _frames(60)
	if shots:
		await _shot("menu_title")
	ui.show_seasons()
	await _frames(60)
	if shots:
		await _shot("menu_seasons")
	ui.show_levels(2)
	await _frames(60)
	if shots:
		await _shot("menu_levels")
	ui.show_dojo()
	await _frames(60)
	if shots:
		await _shot("menu_dojo")
	ui.show_options("title")
	await _frames(60)
	if shots:
		await _shot("menu_options")
	ui.show_clear({"season": 0, "level": 1, "score": 12345, "pops_pts": 9000, "time_bonus": 1345, "nohit_bonus": 2000,
		"stars": 3, "coins": 120, "boss": false, "new_best": true}, {}, false)
	await _frames(100)
	if shots:
		await _shot("menu_clear")
	print("BOT done in %.1fs real time, %d failed" % [(Time.get_ticks_msec() - t0) / 1000.0, failed])
	Save.reset()
	get_tree().quit(1 if failed > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		DirAccess.make_dir_recursive_absolute("user://shots")
		img.save_png("user://shots/%s.png" % name)
		print("BOT shot ", ProjectSettings.globalize_path("user://shots/%s.png" % name))
