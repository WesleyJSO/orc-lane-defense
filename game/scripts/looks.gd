class_name Looks
extends RefCounted
## The six looks (themes) of the maps. A look only changes the picture: any look fits any layout.
## Sprite colours of trees, rocks and walls live in tools/art/bake.html (same ids).

## Level 1 is a night map; then the look changes on every level.
const ORDER := ["night", "day", "snow", "swamp", "desert", "lava"]
const EVENT := {"siege": "day", "hunt": "lava", "horde": "night"}

## high/high2 = high ground, floor/floor2 = road, cliff = wall of the road, base = castle ground.
## dark = night cover (colour + strength), fire = glow strength, pool = pools on the road,
## torches = torches along the road, banners = banners at the gates and the castle instead of torches
## (bright maps; Wesley, 2026-12-27), flame = glow strength of fires where it differs, rim = snow on the road edge, weather = moving particles.
const ALL := {
	"day": {"high": Color("626e60"), "high2": Color("586455"), "floor": Color("a3a59f"), "floor2": Color("94968f"),
		"cliff": Color("3b423c"), "base": Color("b4b9bd"), "dark": Color(0, 0, 0, 0), "fire": 0.35, "banners": true,
		"sun": Color(1.0, 0.94, 0.8, 0.2)},
	"night": {"high": Color("2b323e"), "high2": Color("242b36"), "floor": Color("667080"), "floor2": Color("586272"),
		"cliff": Color("171c25"), "base": Color("8a93a1"), "dark": Color(0.024, 0.04, 0.1, 0.6), "fire": 1.15,
		"torches": true, "weather": "fireflies"},
	"snow": {"high": Color("d3dde6"), "high2": Color("bccad6"), "floor": Color("8593a2"), "floor2": Color("768595"),
		"cliff": Color("4c5a68"), "base": Color("b3bec9"), "dark": Color(0.08, 0.13, 0.27, 0.08), "fire": 0.4, "flame": 0.16, "banners": true,
		"pool": Color("a9d3e6"), "rim": 1.0, "weather": "snow"},
	"swamp": {"high": Color("2f3f31"), "high2": Color("263427"), "floor": Color("6b7257"), "floor2": Color("5d644b"),
		"cliff": Color("182017"), "base": Color("8a917f"), "dark": Color(0.03, 0.086, 0.055, 0.34), "fire": 0.8,
		"pool": Color("7d9a45"), "weather": "fog"},
	"desert": {"high": Color("a18560"), "high2": Color("927752"), "floor": Color("cdb78f"), "floor2": Color("bda67d"),
		"cliff": Color("5e472f"), "base": Color("d0bd99"), "dark": Color(0, 0, 0, 0), "fire": 0.45, "banners": true,
		"sun": Color(1.0, 0.8, 0.5, 0.25), "weather": "dust"},
	"lava": {"high": Color("2b2425"), "high2": Color("211b1d"), "floor": Color("6b5f5d"), "floor2": Color("5b504f"),
		"cliff": Color("150f10"), "base": Color("8f8580"), "dark": Color(0.1, 0.03, 0.016, 0.42), "fire": 1.0,
		"pool": Color("ff7a22"), "weather": "embers"},
}


## Look of a level. Layouts repeat every 10 levels and looks every 6; the extra step every 30
## levels gives 60 levels (2 to 61) without the same map and look twice.
static func for_level(level: int) -> String:
	if level < 2:
		return ORDER[0]
	var n := level - 2
	return ORDER[(n + 1 + n / 30) % ORDER.size()]


static func for_event(type: String) -> String:
	return EVENT.get(type, "night")
