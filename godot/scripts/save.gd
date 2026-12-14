extends Node
## Saved progress and settings (autoload "Save").
## Everything is kept in one JSON file: user://save.json
## On Linux that is ~/.local/share/godot/app_userdata/Pop Ronin/save.json

const C = preload("res://scripts/config.gd")
const PATH := "user://save.json"

signal changed

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func defaults() -> Dictionary:
	return {
		"version": 2,
		"coins": 0,
		"stars": {},     # "season-level": 0..3
		"best": {},      # "season-level": best points
		"cleared": {},   # "season-level": true
		"owned": ["fur:ember", "coat:ronin", "scarf:magenta", "hat:none", "weapon:hook"],
		"equip": {"fur": "ember", "coat": "ronin", "scarf": "magenta", "hat": "none", "weapon": "hook"},
		"opt": {"sfx": 0.9, "music": 0.7, "haptics": true, "shake": true, "ctrl_size": 1.0,
			"ctrl_alpha": 0.6, "lefty": false, "fps": false, "touch": "auto"},
		"stats": {"pops": 0, "bosses": 0, "best_combo": 0, "endless_wave": 0, "endless_score": 0, "plays": 0},
		"seen_season": 0,
	}


func load_data() -> void:
	data = defaults()
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for k in parsed:
		if data.has(k) and typeof(data[k]) == TYPE_DICTIONARY and typeof(parsed[k]) == TYPE_DICTIONARY and k in ["equip", "opt", "stats"]:
			for k2 in parsed[k]:
				data[k][k2] = parsed[k][k2]
		else:
			data[k] = parsed[k]


func write() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
	changed.emit()


func reset() -> void:
	data = defaults()
	write()


# ---------------------------------------------------------------- progress
static func key(season: int, idx: int) -> String:
	return "%d-%d" % [season, idx]


func is_cleared(season: int, idx: int) -> bool:
	return data["cleared"].has(key(season, idx))


func stars(season: int, idx: int) -> int:
	return int(data["stars"].get(key(season, idx), 0))


func best(season: int, idx: int) -> int:
	return int(data["best"].get(key(season, idx), 0))


func season_done(season: int) -> bool:
	for i in C.SEASONS[season]["levels"].size():
		if not is_cleared(season, i):
			return false
	return true


func season_unlocked(season: int) -> bool:
	return season == 0 or season_done(season - 1)


func level_unlocked(season: int, idx: int) -> bool:
	return season_unlocked(season) and (idx == 0 or is_cleared(season, idx - 1))


func season_stars(season: int) -> int:
	var n := 0
	for i in C.SEASONS[season]["levels"].size():
		n += stars(season, i)
	return n


func total_stars() -> int:
	var n := 0
	for s in C.SEASONS.size():
		n += season_stars(s)
	return n


func endless_unlocked() -> bool:
	return season_done(C.ENDLESS_UNLOCK_SEASON)


## Stores a cleared level. Returns what was newly unlocked so menus can show it.
func record_level(season: int, idx: int, got_stars: int, pts: int, coins: int) -> Dictionary:
	var k := key(season, idx)
	var was_done := season_done(season)
	var before := unlocked_rewards()
	data["cleared"][k] = true
	data["stars"][k] = max(stars(season, idx), got_stars)
	data["best"][k] = max(best(season, idx), pts)
	data["coins"] = int(data["coins"]) + coins
	var out := {"new_season": -1, "rewards": []}
	if not was_done and season_done(season) and season + 1 < C.SEASONS.size():
		out["new_season"] = season + 1
	for r in unlocked_rewards():
		if not (r in before):
			out["rewards"].append(r)
	write()
	return out


func add_stat(k: String, v: int, use_max: bool = false) -> void:
	var cur := int(data["stats"].get(k, 0))
	data["stats"][k] = max(cur, v) if use_max else cur + v


# ---------------------------------------------------------------- Dojo
func coins() -> int:
	return int(data["coins"])


func req_met(req: String) -> bool:
	match req:
		"stars100":
			return total_stars() >= 100
		"season8":
			return season_done(C.SEASONS.size() - 1)
		"endless10":
			return int(data["stats"].get("endless_wave", 0)) >= 10
	return false


## Names of achievement items that are unlocked right now, like "hat:crown".
func unlocked_rewards() -> Array:
	var out := []
	for cat in C.SHOP:
		for it in C.SHOP[cat]:
			if it.has("req") and req_met(it["req"]):
				out.append("%s:%s" % [cat, it["id"]])
	return out


func owns(cat: String, id: String) -> bool:
	var it := C.shop_item(cat, id)
	if it.has("req"):
		return req_met(it["req"])
	return ("%s:%s" % [cat, id]) in data["owned"]


func buy(cat: String, id: String) -> bool:
	var it := C.shop_item(cat, id)
	if owns(cat, id) or it.has("req") or coins() < int(it["price"]):
		return false
	data["coins"] = coins() - int(it["price"])
	data["owned"].append("%s:%s" % [cat, id])
	write()
	return true


func equipped(cat: String) -> String:
	return str(data["equip"].get(cat, C.SHOP[cat][0]["id"]))


func equip(cat: String, id: String) -> void:
	if owns(cat, id):
		data["equip"][cat] = id
		write()


## The hero's current look, as used by the hero drawing code.
func look() -> Dictionary:
	var l := {}
	for cat in ["fur", "coat", "scarf", "hat", "weapon"]:
		l[cat] = equipped(cat)
	return l


# ---------------------------------------------------------------- options
func opt(k: String):
	return data["opt"].get(k, defaults()["opt"].get(k))


func set_opt(k: String, v) -> void:
	data["opt"][k] = v
	write()
