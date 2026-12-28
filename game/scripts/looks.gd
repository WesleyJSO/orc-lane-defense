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

## base = stones of the castle, high = ground while the picture is being made, night = darkness of the night.
const ALL := {
	"campos": {"base": Color("b9bdba"), "high": Color("7f9c5d"), "night": 0.61},
	"floresta": {"base": Color("8f968c"), "high": Color("35492f"), "night": 0.57},
	"pantano": {"base": Color("8f9587"), "high": Color("3f6863"), "night": 0.63},
	"deserto": {"base": Color("d8c6a2"), "high": Color("d2ae74"), "night": 0.60},
	"montanha": {"base": Color("b2b7ba"), "high": Color("8b8f92"), "night": 0.60},
	"ruinas": {"base": Color("bdb9ab"), "high": Color("76844f"), "night": 0.60},
	"cemiterio": {"base": Color("9b979c"), "high": Color("5d5763"), "night": 0.55},
	"praia": {"base": Color("c9c3b2"), "high": Color("ecdcb0"), "night": 0.60},
	"lava": {"base": Color("9b9190"), "high": Color("4b4344"), "night": 0.55},
	"siege": {"base": Color("8d918d"), "high": Color("7f9c5d"), "night": 0.0},
	"hunt": {"base": Color("9b9190"), "high": Color("4b4344"), "night": 0.0},
	"horde": {"base": Color("35492f"), "high": Color("35492f"), "night": 0.0},
}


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
