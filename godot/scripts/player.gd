extends RefCounted
## The hero's state: position, dash, weapon, timers and the flowing scarf.
## Movement rules live in game.gd; drawing lives in hero_draw.gd.

const C = preload("res://scripts/config.gd")

var x := 480.0
var y := C.FLOOR
var vx := 0.0
var face := 1
var run := 0.0
var t := 0.0               # animation clock
var shoot_t := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dinv := 0.0            # untouchable time from dashing
var inv := 0.0             # untouchable time after getting hit
var hurt_t := 0.0
var fire_cd := 0.0
var shield := false
var base_weapon := "hook"  # the starting weapon picked in the Dojo
var weapon := "hook"       # what you hold right now (a power-up can swap it in)
var weapon_t := 0.0
var trail: Array = []
var trail_t := 0.0
var dead := false
var dy := 0.0
var look := {}
var scarf := PackedVector2Array()
var scarf_prev := PackedVector2Array()


func _init(px: float = 480.0, py: float = C.FLOOR, hero_look: Dictionary = {}) -> void:
	x = px
	y = py
	look = hero_look
	base_weapon = str(look.get("weapon", "hook"))
	weapon = base_weapon
	for i in 7:
		scarf.append(Vector2(x, y - 48))
		scarf_prev.append(Vector2(x, y - 48))


func bob() -> float:
	if absf(vx) > 30.0:
		return -absf(sin(run * 2.0)) * 3.0
	return sin(t * 2.4) * 1.2


func untouchable() -> bool:
	return inv > 0.0 or dinv > 0.0


## The verlet-rope scarf, ported from the first version.
func update_scarf(d: float) -> void:
	var b := bob()
	var f := minf(2.0, d * 60.0)
	var anchor := Vector2(x - face * 4, y - 49 + b)
	scarf[0] = anchor
	for i in range(1, scarf.size()):
		var q := scarf[i]
		var v := (q - scarf_prev[i]) * 0.9
		scarf_prev[i] = q
		q += v + Vector2((-vx * 0.004 - face * 0.22 + sin(t * 7.0 + i * 0.9) * 0.3) * f,
			(0.45 + cos(t * 6.0 + i * 0.7) * 0.18) * f)
		scarf[i] = q
	for it in 3:
		for i in range(1, scarf.size()):
			var a := scarf[i - 1]
			var bb := scarf[i]
			var dv := bb - a
			var dd := maxf(0.001, dv.length())
			var df := (dd - 5.8) / dd
			if i == 1:
				scarf[i] = bb - dv * df
			else:
				scarf[i - 1] = a + dv * df * 0.5
				scarf[i] = bb - dv * df * 0.5
	scarf[0] = anchor
