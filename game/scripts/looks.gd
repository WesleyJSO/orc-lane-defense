class_name Looks
extends RefCounted
## The nine places of the maps, and the light and weather of each map. A look is one string,
## "place-time-sky" ("campos-night-rain"); it only changes the picture. The drawings: shaders/places (ground),
## tools/art/places (things), Ground (light, weather). The three arenas of the events have one look each.

## Ten maps each, in the order Game.places draws; a new player starts in the first one.
const ORDER := ["campos", "floresta", "pantano", "deserto", "montanha", "ruinas", "cemiterio", "praia", "lava"]
const EVENT := {"siege": "siege-day-clear", "hunt": "hunt-day-clear", "horde": "horde-night-clear"}
## Weather that fits the place, by day and by night (Wesley, 2026-12-28).
const SKIES := {"campos": ["rain", "snow"], "floresta": ["rain", "leaves", "snow"], "pantano": ["rain", "fog"], "deserto": ["sand"],
	"montanha": ["snow", "fog", "rain"], "ruinas": ["rain", "fog"], "cemiterio": ["fog", "rain"], "praia": ["rain"], "lava": ["ash", "rain"]}
const NIGHT_PART := 0.5   # of the maps are played by night
const CLEAR_PART := 0.45  # of the maps have no weather

## base = stones of the castle, night = darkness of the night.
const ALL := {
	"campos": {"base": Color("b9bdba"), "night": 0.61},
	"floresta": {"base": Color("8f968c"), "night": 0.57},
	"pantano": {"base": Color("8f9587"), "night": 0.63},
	"deserto": {"base": Color("d8c6a2"), "night": 0.60},
	"montanha": {"base": Color("b2b7ba"), "night": 0.60},
	"ruinas": {"base": Color("bdb9ab"), "night": 0.60},
	"cemiterio": {"base": Color("9b979c"), "night": 0.55},
	"praia": {"base": Color("c9c3b2"), "night": 0.60},
	"lava": {"base": Color("9b9190"), "night": 0.55},
	"siege": {"base": Color("8d918d"), "night": 0.0},
	"hunt": {"base": Color("9b9190"), "night": 0.0},
	"horde": {"base": Color("35492f"), "night": 0.0},
}


## How far the darkness lifts from the road at least, 0 to 1, for the looks whose road was too dark between the lights
## (Wesley, 2026-12-29). Measured on all 90 maps: its darkest stretches come up to those of the maps that read well.
const ROAD_LIGHT := {
	"campos": {"rain": 0.22},
	"cemiterio": {"rain": 0.22},
	"floresta": {"clear": 0.34, "leaves": 0.31, "rain": 0.61, "snow": 0.15},
	"lava": {"ash": 0.30, "clear": 0.31, "rain": 0.60},
	"montanha": {"clear": 0.28, "rain": 0.36},
	"pantano": {"clear": 0.58, "fog": 0.19, "rain": 0.65},
	"praia": {"rain": 0.12},
	"ruinas": {"clear": 0.07, "rain": 0.29},
}


static func road_light(look: String) -> float:
	return float(ROAD_LIGHT.get(place(look), {}).get(sky(look), 0.0))


static func place(look: String) -> String:
	return look.get_slice("-", 0)


static func night(look: String) -> bool:
	return look.get_slice("-", 1) == "night"


static func sky(look: String) -> String:
	return look.get_slice("-", 2)


## A new order of the nine places: with `first` at the start (a new player), or never starting with `not_first`
## (after a Prestige: the place the player just left). Wesley, 2026-12-28.
static func draw_places(first := "", not_first := "") -> Array:
	var out: Array = ORDER.duplicate()
	out.shuffle()
	if first != "":
		out.erase(first)
		out.push_front(first)
	elif out[0] == not_first:
		out[0] = out[-1]
		out[-1] = not_first
	return out


## Every place once? Saves from before 0.20.5 have no order.
static func places_ok(p: Variant) -> bool:
	return typeof(p) == TYPE_ARRAY and p.size() == ORDER.size() and ORDER.all(func(id): return p.has(id))


## Look of map m for this order of places. Every map draws day or night, and apart from that its weather, among the
## ones of its place (Wesley, 2026-12-28); the same map keeps them when it is played again after a defeat.
static func for_map(order: Array, m: int) -> String:
	var id := BattleSim.place_of(order, m)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d" % [",".join(order), m])
	var time := "night" if rng.randf() < NIGHT_PART else "day"
	var sky: String = "clear" if rng.randf() < CLEAR_PART else SKIES[id][rng.randi() % SKIES[id].size()]
	return "%s-%s-%s" % [id, time, sky]


static func for_event(type: String) -> String:
	return EVENT.get(type, EVENT.siege)
