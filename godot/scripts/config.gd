extends RefCounted
## Every number and list that shapes the game lives in this file:
## physics, orb sizes, seasons, levels, bosses, power-ups and the Dojo shop.
## Change values here to tune the game. Other scripts read from it.

# ---------------------------------------------------------------- playfield
const W := 960.0          # width of a normal level, in world units
const H := 540.0          # height of the world
const FLOOR := 492.0      # y position of the floor
const G := 980.0          # gravity for orbs

# Orb sizes 0 (tiny) to 4 (huge): radius, bounce height, sideways speed, points.
const R := [11.0, 18.0, 27.0, 38.0, 52.0]
const BH := [95.0, 155.0, 225.0, 295.0, 345.0]
const VX := [150.0, 140.0, 130.0, 120.0, 112.0]
const POP_PTS := [220, 160, 110, 80, 60]

# Orb types: n normal, a armored (two hits), t triple split,
# v volatile (explodes and pops its neighbours), g ghost (fades in and out).
const OCOL_N := ["#ffd23f", "#3ddc97", "#2ec4ff", "#a26bff", "#ff4f8b"]
const OCOL := {"a": "#8ea6c4", "t": "#38f2c8", "v": "#ff6a2b", "g": "#d9d2ff"}

# ---------------------------------------------------------------- hero
const PLAYER_SPEED := 275.0
const DASH_SPEED := 760.0
const DASH_TIME := 0.2
const DASH_COOLDOWN := 1.0
const HURT_INVULN := 2.3
const START_LIVES := 5
const ROPE_SPEED := 1050.0
const ANCHOR_STICK := 2.6
const COMBO_TIME := 1.7

# ---------------------------------------------------------------- weapons
# Every weapon can be the starting weapon (bought in the Dojo).
# Power-up pickups swap in a weapon for "time" seconds, then you go back to yours.
const WEAPONS := {
	"hook":    {"name": "Hook",          "col": "#45f0ff", "time": 0.0,  "desc": "One fast hook straight up."},
	"twin":    {"name": "Twin Hook",     "col": "#45f0ff", "time": 22.0, "desc": "Two hooks in the air at once."},
	"anchor":  {"name": "Anchor Hook",   "col": "#ffd23f", "time": 22.0, "desc": "Sticks to the ceiling for a few seconds."},
	"kunai":   {"name": "Kunai Fan",     "col": "#8dff5a", "time": 16.0, "desc": "Throws three blades in a spread."},
	"thunder": {"name": "Thunder Hook",  "col": "#b98cff", "time": 18.0, "desc": "Hits arc to a second orb nearby."},
	"laser":   {"name": "Pulse Laser",   "col": "#ff3fa4", "time": 12.0, "desc": "Rapid twin bolts. Hold to fire."},
}

# ---------------------------------------------------------------- power-ups
# [name, weight]. 13% of pops drop a power-up, another 23% drop a coin.
const POWERUPS := [["twin", 16], ["anchor", 14], ["laser", 10], ["kunai", 8], ["thunder", 8],
	["shield", 14], ["warp", 10], ["freeze", 9], ["nova", 5], ["clock", 10], ["life", 4]]
const POWERUP_CHANCE := 0.13
const COIN_CHANCE := 0.23
const ITEM_NAMES := {"twin": "Twin Hook", "anchor": "Anchor Hook", "laser": "Pulse Laser", "kunai": "Kunai Fan",
	"thunder": "Thunder Hook", "shield": "Shield", "warp": "Time Warp", "freeze": "Freeze", "nova": "Nova Blast",
	"clock": "+15 seconds", "life": "Extra life", "coin": "+250"}
const ITEM_COLS := {"twin": "#45f0ff", "anchor": "#ffd23f", "laser": "#ff3fa4", "kunai": "#8dff5a", "thunder": "#b98cff",
	"shield": "#6bffd0", "warp": "#b98cff", "freeze": "#9ff4ff", "nova": "#ffb02e", "clock": "#8dff5a",
	"life": "#ff5a7a", "coin": "#ffd23f", "hook": "#45f0ff"}

# ---------------------------------------------------------------- worlds (art sets)
# "art" is the number of the picture set in art/worlds (w0 ... w7).
const WORLDS := [
	{"name": "Neon Skyline",   "music": "neon",    "edge": "#07021a", "trim": "#ff3fa4", "plat": ["#33195e", "#140a2a"]},
	{"name": "Crystal Hollow", "music": "crystal", "edge": "#02110f", "trim": "#45f0ff", "plat": ["#1a5560", "#0a2328"]},
	{"name": "Sunfall Temple", "music": "sunfall", "edge": "#1a0b12", "trim": "#ffc44d", "plat": ["#9a5634", "#4a2218"]},
	{"name": "Abyss Lab",      "music": "abyss",   "edge": "#00101e", "trim": "#3dffc8", "plat": ["#22607a", "#0b2738"]},
	{"name": "Ember Forge",    "music": "ember",   "edge": "#0f0303", "trim": "#ff6a1f", "plat": ["#46180f", "#1a0806"]},
	{"name": "Storm Throne",   "music": "storm",   "edge": "#06040f", "trim": "#b77dff", "plat": ["#34225e", "#120b26"]},
	{"name": "Sakura Shrine",  "music": "sakura",  "edge": "#12040c", "trim": "#ff8ac4", "plat": ["#5a2440", "#24101c"]},
	{"name": "Frost Peak",     "music": "frost",   "edge": "#040a16", "trim": "#9ff4ff", "plat": ["#4a6a8a", "#1c2c40"]},
]

# ---------------------------------------------------------------- bosses
# One boss ends every season. hp = hits with a hook. spit = seconds between spits
# (spit2 once enraged at half health). slam = jumps on you when enraged.
# fan = sometimes spits three orbs at once when enraged.
const BOSSES := [
	{"name": "Glitch Jelly",   "hp": 14, "r": 54, "spit": 3.8, "spit2": 3.0, "sizes": [1],    "types": ["n"],           "types2": ["n", "g"],                "slam": false, "fan": false, "acc": "antenna"},
	{"name": "Petal Oni",      "hp": 20, "r": 58, "spit": 3.6, "spit2": 2.8, "sizes": [1],    "types": ["n", "g"],      "types2": ["n", "g", "g"],           "slam": false, "fan": false, "acc": "horns"},
	{"name": "Prism Maw",      "hp": 26, "r": 62, "spit": 3.4, "spit2": 2.6, "sizes": [1, 2], "types": ["n", "a"],      "types2": ["a", "t", "n"],           "slam": true,  "fan": false, "acc": "spikes"},
	{"name": "Sun Idol",       "hp": 32, "r": 64, "spit": 3.3, "spit2": 2.4, "sizes": [1, 2], "types": ["n", "t"],      "types2": ["v", "t", "n"],           "slam": true,  "fan": false, "acc": "halo"},
	{"name": "Frost Wyrm",     "hp": 38, "r": 66, "spit": 3.2, "spit2": 2.3, "sizes": [1, 2], "types": ["n", "a", "g"], "types2": ["a", "g", "v"],           "slam": true,  "fan": false, "acc": "icecrown"},
	{"name": "Deep Warden",    "hp": 44, "r": 66, "spit": 3.2, "spit2": 2.2, "sizes": [1, 2], "types": ["g", "n", "a"], "types2": ["g", "v", "t", "a"],      "slam": true,  "fan": true,  "acc": "fins"},
	{"name": "Cinder Tyrant",  "hp": 50, "r": 68, "spit": 3.1, "spit2": 2.1, "sizes": [1, 2], "types": ["v", "n", "a"], "types2": ["v", "v", "t", "a"],      "slam": true,  "fan": true,  "acc": "horns"},
	{"name": "The Gloom King", "hp": 60, "r": 70, "spit": 3.1, "spit2": 2.0, "sizes": [1, 2], "types": ["n", "n", "a"], "types2": ["n", "v", "a", "g", "t"], "slam": true,  "fan": true,  "acc": "crown"},
]

# ---------------------------------------------------------------- seasons and levels
# Level fields:
#   n     name               t     seconds on the clock
#   o     orbs: [x, size 0-4, type, direction]
#   p     platforms: [x, y, width, height] or [x, y, w, h, sway distance, sway seconds]
#   wide  level width when it scrolls sideways (normal levels are 960)
#   drop  power-up guaranteed from the first pop
#   tip   short hint shown at the start (see TIPS)
#   boss  boss number from BOSSES
#   ice   slippery floor        storm  lightning strikes the ground
# Difficulty ramps through each season and from season to season.
const SEASONS := [
	{"name": "Neon Skyline", "art": 0, "blurb": "Rooftops, rain and a glitchy jelly.", "levels": [
		{"n": "First Pop", "t": 90, "o": [[480, 1, "n", 1]], "tip": "move"},
		{"n": "Rooftop Rookie", "t": 80, "o": [[480, 2, "n", 1]], "tip": "dash"},
		{"n": "Neon Drizzle", "t": 90, "o": [[260, 2, "n", 1], [700, 2, "n", -1]], "drop": "twin", "tip": "power"},
		{"n": "Billboard Run", "t": 110, "wide": 1440, "o": [[300, 3, "n", 1], [1150, 2, "n", -1]], "tip": "wide"},
		{"n": "Glitch Jelly", "t": 160, "boss": 0, "o": [[200, 1, "n", 1], [760, 1, "n", -1]], "tip": "boss"},
	]},
	{"name": "Sakura Shrine", "art": 6, "blurb": "Petals, lanterns and restless spirits.", "levels": [
		{"n": "Petal Path", "t": 100, "o": [[260, 3, "n", 1], [700, 1, "n", -1]]},
		{"n": "Lantern Steps", "t": 110, "o": [[220, 3, "n", 1], [740, 2, "n", -1]], "p": [[380, 300, 200, 22]], "drop": "anchor", "tip": "plat"},
		{"n": "Spirit Bells", "t": 100, "o": [[480, 2, "g", 1], [180, 2, "n", 1], [780, 1, "g", -1]], "tip": "ghost"},
		{"n": "Torii Trail", "t": 140, "wide": 1680, "o": [[260, 3, "n", 1], [860, 2, "g", -1], [1400, 3, "n", -1]], "p": [[700, 290, 180, 22], [1200, 260, 160, 22]]},
		{"n": "Petal Oni", "t": 170, "boss": 1, "o": [[200, 2, "n", 1], [760, 1, "g", -1]]},
	]},
	{"name": "Crystal Hollow", "art": 1, "blurb": "Glowing caves full of armored orbs.", "levels": [
		{"n": "Glimmer Hollow", "t": 100, "o": [[230, 3, "n", 1], [730, 2, "a", -1]], "p": [[400, 290, 160, 22]], "tip": "armor"},
		{"n": "Shard Maze", "t": 110, "o": [[200, 3, "t", 1], [760, 2, "a", -1]], "p": [[150, 250, 150, 22], [660, 250, 150, 22]], "drop": "anchor", "tip": "triple"},
		{"n": "Echo Cavern", "t": 115, "o": [[480, 4, "n", 1]], "drop": "twin"},
		{"n": "Geode Galleria", "t": 170, "wide": 1920, "o": [[260, 3, "a", 1], [900, 3, "t", -1], [1600, 3, "n", 1]], "p": [[560, 260, 160, 22], [1240, 240, 180, 22]]},
		{"n": "Prism Maw", "t": 180, "boss": 2, "o": [[200, 2, "n", 1], [760, 2, "a", -1]]},
	]},
	{"name": "Sunfall Temple", "art": 2, "blurb": "Golden ruins and orbs that go boom.", "levels": [
		{"n": "Sunfall Steps", "t": 110, "o": [[480, 4, "n", 1], [160, 1, "g", 1], [800, 1, "g", -1]]},
		{"n": "Vine Choir", "t": 115, "o": [[250, 3, "t", 1], [710, 3, "t", -1], [480, 2, "v", 1]], "p": [[400, 240, 160, 22]], "drop": "shield", "tip": "volatile"},
		{"n": "Golden Fuse", "t": 110, "o": [[180, 3, "v", 1], [480, 2, "n", -1], [780, 3, "v", -1]], "p": [[400, 260, 160, 22, 120, 6.0]], "tip": "moving"},
		{"n": "Temple Run", "t": 180, "wide": 1920, "o": [[260, 4, "n", 1], [960, 3, "v", -1], [1500, 3, "t", 1], [1750, 2, "g", -1]], "p": [[620, 250, 170, 22, 90, 5.0], [1280, 240, 170, 22]]},
		{"n": "Sun Idol", "t": 190, "boss": 3, "o": [[180, 2, "v", 1], [780, 2, "n", -1]]},
	]},
	{"name": "Frost Peak", "art": 7, "blurb": "Icy ground. Plan your stops.", "levels": [
		{"n": "Thin Ice", "t": 110, "ice": true, "o": [[300, 3, "n", 1], [660, 3, "n", -1]], "tip": "ice"},
		{"n": "Snow Globe", "t": 125, "ice": true, "o": [[480, 4, "a", 1], [160, 2, "g", 1]], "drop": "freeze"},
		{"n": "Avalanche", "t": 115, "ice": true, "o": [[100, 1, "n", 1], [220, 1, "g", -1], [340, 1, "n", 1], [460, 2, "a", -1], [580, 1, "n", 1], [700, 1, "t", -1], [820, 1, "n", 1], [900, 1, "g", -1]]},
		{"n": "Glacier Pass", "t": 190, "wide": 1920, "ice": true, "o": [[240, 4, "t", 1], [900, 3, "a", -1], [1500, 4, "n", 1]], "p": [[540, 250, 160, 22], [1300, 250, 160, 22, 100, 5.5]]},
		{"n": "Frost Wyrm", "t": 200, "boss": 4, "ice": true, "o": [[200, 2, "a", 1], [760, 2, "g", -1]]},
	]},
	{"name": "Abyss Lab", "art": 3, "blurb": "Deep sea science gone wrong.", "levels": [
		{"n": "Pressure Drop", "t": 105, "o": [[480, 3, "v", 1], [120, 1, "n", 1], [220, 1, "n", -1], [740, 1, "n", 1], [840, 1, "n", -1], [330, 1, "g", 1], [630, 1, "g", -1]], "drop": "laser"},
		{"n": "Jelly Lab", "t": 125, "o": [[230, 3, "a", 1], [740, 3, "g", -1]], "p": [[80, 280, 140, 22], [740, 280, 140, 22], [410, 200, 140, 22]]},
		{"n": "Bubble Chamber", "t": 130, "o": [[200, 4, "g", 1], [760, 3, "v", -1], [480, 2, "t", 1]], "p": [[300, 260, 140, 22, 140, 7.0], [560, 200, 140, 22, -140, 7.0]]},
		{"n": "Trench Line", "t": 200, "wide": 1920, "o": [[200, 3, "v", 1], [640, 3, "a", -1], [1100, 4, "g", 1], [1600, 3, "t", -1]], "p": [[400, 240, 150, 22], [1400, 240, 150, 22, 110, 6.0]]},
		{"n": "Deep Warden", "t": 210, "boss": 5, "o": [[200, 2, "g", 1], [760, 2, "v", -1]]},
	]},
	{"name": "Ember Forge", "art": 4, "blurb": "Volcanoes, chains and molten orbs.", "levels": [
		{"n": "Forge Run", "t": 140, "o": [[480, 4, "t", -1], [150, 2, "v", 1], [810, 2, "v", -1], [480, 1, "a", 1]]},
		{"n": "Ember Rain", "t": 150, "o": [[260, 4, "n", 1], [700, 4, "a", -1]], "p": [[430, 250, 100, 22]], "drop": "freeze"},
		{"n": "Magma Twins", "t": 150, "o": [[240, 4, "v", 1], [720, 4, "v", -1]], "p": [[400, 230, 160, 22]]},
		{"n": "Smelter Line", "t": 210, "wide": 1920, "o": [[260, 4, "a", 1], [800, 3, "v", -1], [1250, 4, "t", 1], [1700, 3, "g", -1]], "p": [[540, 240, 150, 22, 100, 5.0], [1080, 220, 160, 22], [1500, 250, 150, 22, -100, 5.0]]},
		{"n": "Cinder Tyrant", "t": 220, "boss": 6, "o": [[200, 3, "n", 1], [760, 2, "v", -1]]},
	]},
	{"name": "Storm Throne", "art": 5, "blurb": "Lightning strikes. The Gloom King waits.", "levels": [
		{"n": "Thunder Gauntlet", "t": 170, "storm": true, "o": [[180, 3, "a", 1], [380, 3, "g", -1], [580, 3, "v", 1], [780, 3, "t", -1]], "p": [[90, 230, 130, 22], [740, 230, 130, 22]], "tip": "storm"},
		{"n": "Static Choir", "t": 170, "storm": true, "o": [[160, 3, "t", 1], [480, 4, "g", -1], [800, 3, "a", -1]], "p": [[380, 220, 200, 22, 140, 6.0]]},
		{"n": "Eye of the Storm", "t": 180, "storm": true, "o": [[120, 2, "v", 1], [260, 2, "a", -1], [400, 2, "t", 1], [560, 2, "g", -1], [700, 2, "v", 1], [840, 2, "a", -1]]},
		{"n": "Skybridge", "t": 230, "wide": 1920, "storm": true, "o": [[220, 4, "a", 1], [760, 4, "t", -1], [1300, 4, "v", 1], [1720, 3, "g", -1]], "p": [[480, 230, 160, 22, 120, 6.0], [1040, 210, 170, 22], [1520, 240, 160, 22, -120, 6.0]]},
		{"n": "The Gloom King", "t": 260, "boss": 7, "storm": true, "o": [[160, 2, "n", 1], [800, 2, "n", -1]]},
	]},
]

const TIPS := {
	"move": ["Move left and right, then fire a hook straight up.", "Every hit splits an orb. Pop them all!"],
	"dash": ["Dash makes you untouchable for a moment.", "Use it to slip under a bouncing orb."],
	"power": ["Popped orbs drop power-ups and coins.", "Walk over them to grab them."],
	"wide": ["This level is wider than the screen.", "Run sideways to find every orb. Arrows show where they are."],
	"boss": ["Boss fight! Hit the boss with your hook.", "It spits orbs, so keep the floor clear."],
	"plat": ["Hooks stop at platforms.", "Orbs bounce off them too."],
	"ghost": ["Ghost orbs fade in and out.", "You can only hit them while they are solid."],
	"armor": ["Armored orbs take two hits.", "The first hit cracks the shell."],
	"triple": ["Triple orbs split into three.", ""],
	"volatile": ["Orange orbs explode when popped.", "The blast pops everything close by."],
	"moving": ["Some platforms slide back and forth.", ""],
	"ice": ["The ground is icy here.", "You slide, so start stopping early."],
	"storm": ["Lightning strikes where the ground glows.", "Step away! It pops orbs too."],
}

# Endless mode unlocks once the first season is cleared.
const ENDLESS_UNLOCK_SEASON := 0

# ---------------------------------------------------------------- coins and stars
# Coins earned for a cleared level = level points / COIN_DIVISOR + stars * COINS_PER_STAR.
const COIN_DIVISOR := 120
const COINS_PER_STAR := 5
const COIN_PICKUP := 3        # coins from each coin you grab

# ---------------------------------------------------------------- Dojo shop
# price 0 = owned from the start. "req" items unlock by an achievement instead of coins.
# Fur colors: [fur, belly, inner ear]. Coat: [top, bottom, glow, belt]. Scarf: [main, shade].
const SHOP := {
	"fur": [
		{"id": "ember",  "name": "Ember Fox",  "price": 0,   "c": ["#ff8a3d", "#fff3e6", "#ff5aa0"]},
		{"id": "arctic", "name": "Arctic Fox", "price": 200, "c": ["#eef2ff", "#ffffff", "#9fd8ff"]},
		{"id": "sunset", "name": "Sunset Fox", "price": 250, "c": ["#ff5a5a", "#ffe0c0", "#ffd23f"]},
		{"id": "shadow", "name": "Shadow Fox", "price": 300, "c": ["#4a3a66", "#b8a8d8", "#ff3fa4"]},
		{"id": "spirit", "name": "Spirit Fox", "price": 500, "c": ["#5ad8ff", "#e8fbff", "#b98cff"]},
		{"id": "golden", "name": "Golden Fox", "price": 0,   "c": ["#ffcf4a", "#fff6d6", "#ff8a3d"], "req": "stars100"},
	],
	"coat": [
		{"id": "ronin",    "name": "Neon Ronin",     "price": 0,   "c": ["#2d3c80", "#17204a", "#45f0ff", "#ff2e88"]},
		{"id": "crimson",  "name": "Crimson Shogun", "price": 250, "c": ["#8a1a2e", "#3a0812", "#ffd23f", "#ffd23f"]},
		{"id": "jade",     "name": "Jade Monk",      "price": 300, "c": ["#1f6a52", "#0a2a20", "#8dff5a", "#ffd23f"]},
		{"id": "ghost",    "name": "Ghost Gi",       "price": 400, "c": ["#e8ecff", "#9aa4c8", "#45f0ff", "#ff3fa4"]},
		{"id": "midnight", "name": "Midnight Ninja", "price": 450, "c": ["#22222e", "#08080c", "#ff3fa4", "#b98cff"]},
		{"id": "kimono",   "name": "Sakura Kimono",  "price": 500, "c": ["#ff8ac4", "#a8406e", "#fff2a8", "#ffffff"]},
		{"id": "legend",   "name": "Legend Armor",   "price": 0,   "c": ["#ffd76a", "#a86a10", "#ffffff", "#ff3fa4"], "req": "season8"},
	],
	"scarf": [
		{"id": "magenta", "name": "Magenta", "price": 0,   "c": ["#ff2e88", "#a3125a"]},
		{"id": "cyan",    "name": "Cyan",    "price": 120, "c": ["#45f0ff", "#1287a8"]},
		{"id": "lime",    "name": "Lime",    "price": 150, "c": ["#8dff5a", "#3a9a1a"]},
		{"id": "violet",  "name": "Violet",  "price": 160, "c": ["#b98cff", "#5a2aa8"]},
		{"id": "gold",    "name": "Gold",    "price": 180, "c": ["#ffd23f", "#a8780a"]},
		{"id": "flame",   "name": "Flame",   "price": 350, "c": ["#ff6a1f", "#a8200a"], "fx": "flame"},
		{"id": "rainbow", "name": "Rainbow", "price": 600, "c": ["#ff3fa4", "#a3125a"], "fx": "rainbow"},
	],
	"hat": [
		{"id": "none",     "name": "No Hat",    "price": 0},
		{"id": "headband", "name": "Headband",  "price": 150},
		{"id": "kasa",     "name": "Straw Kasa", "price": 300},
		{"id": "oni",      "name": "Oni Horns", "price": 450},
		{"id": "kabuto",   "name": "Kabuto",    "price": 600},
		{"id": "halo",     "name": "Halo",      "price": 0, "req": "endless10"},
		{"id": "crown",    "name": "Crown",     "price": 0, "req": "season8"},
	],
	"weapon": [
		{"id": "hook",    "name": "Hook",         "price": 0},
		{"id": "twin",    "name": "Twin Hook",    "price": 300},
		{"id": "anchor",  "name": "Anchor Hook",  "price": 450},
		{"id": "kunai",   "name": "Kunai Fan",    "price": 700},
		{"id": "thunder", "name": "Thunder Hook", "price": 950},
		{"id": "laser",   "name": "Pulse Laser",  "price": 1400},
	],
}
const SHOP_TABS := ["fur", "coat", "scarf", "hat", "weapon"]
const SHOP_TAB_NAMES := {"fur": "Fur", "coat": "Coat", "scarf": "Scarf", "hat": "Hat", "weapon": "Weapon"}
const REQ_TEXT := {"stars100": "Earn 100 stars", "season8": "Beat the Gloom King", "endless10": "Reach wave 10 in Endless"}


# ---------------------------------------------------------------- helpers
static var _cols := {}

static func col(hex: String, a: float = 1.0) -> Color:
	var c: Color
	if _cols.has(hex):
		c = _cols[hex]
	else:
		c = Color.html(hex)
		_cols[hex] = c
	if a < 1.0:
		c.a *= a
	return c


static func orb_col(o_type: String, size: int) -> String:
	return OCOL_N[size] if o_type == "n" else OCOL[o_type]


static func bounce_v(s: int) -> float:
	return sqrt(2.0 * G * BH[s])


static func level(season: int, idx: int) -> Dictionary:
	return SEASONS[season]["levels"][idx]


static func shop_item(cat: String, id: String) -> Dictionary:
	for it in SHOP[cat]:
		if it["id"] == id:
			return it
	return SHOP[cat][0]


static func fmt(n: float) -> String:
	var s := str(int(floor(n)))
	var neg := s.begins_with("-")
	if neg:
		s = s.substr(1)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out
