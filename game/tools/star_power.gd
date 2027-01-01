extends SceneTree
## How much stronger the stars make an event team, measured directly: the orc strength at which the team
## just wins a level, with stars against without. 1.35 = the team wins against orcs 35% stronger in life
## and attack. Steadier than the levels of event_sim.gd, which move in steps.
##   godot --headless --script res://tools/star_power.gd -- [siege|horde|hunt] [seed] [versions ...]
## versions: s5 = every hero and tower with 5 stars; s5x0.3 or s5x0.3_0.2_0.4 = with other
## events.castle.stars (ability, passive, blow); p1.35 = damage and hero life x1.35, to check the method.
## The Siege and the Horde also turn on the life of the gate, which stars do not raise: there, compare s5
## with p1.35 instead of with 1.35. Use 12 seeds or more.
## Two random teams per seed: all 6 towers and 3 heroes, and 2 towers and 1 hero.

const LEVEL := 40           # the level fought; its strength is what the search changes
const UNITS := 30           # level of every tower and hero
const TIMEOUT := 420.0      # s: a fight without an end counts as lost
const FIGHTS := 5           # per step (1 in the Hunt, where luck hardly counts): the team must win most

var B: Dictionary
var C: Dictionary


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	var args := OS.get_cmdline_user_args()
	var type := args[0]
	var sd := int(args[1])
	C = B.events.castle.duplicate(true)
	C.merge(B.events[type], true)
	for full in [true, false]:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var towers := _pick(rng, B.towers, C.pad_tiers.slice(0, 6 if full else 2))
		var heroes := _pick(rng, B.heroes, C.hero_tiers.slice(0, 3 if full else 1))
		var base := _limit(towers, heroes, "s0", sd, -8.0, 2.0, 9)
		print("LIMIT %s seed %d %s x%.3f" % [type, sd, "full" if full else "small", pow(2.0, base)])   # to compare two versions of the game
		for v in args.slice(2):
			print("POWER %s seed %d %s %s x%.3f  %s" % [type, sd, "full" if full else "small", v, pow(2.0, _limit(towers, heroes, v, sd, base - 1.0, base + 1.6, 7) - base),
				" ".join((towers + heroes).map(func(d): return d.id))])
	quit()


## One unit per spot, of the spot's tier; the first of each kind never only helps.
func _pick(rng: RandomNumberGenerator, all: Array, tiers: Array) -> Array:
	var out: Array = []
	for t in tiers:
		var pool := all.filter(func(d): return int(d.tier) == int(t) and not out.has(d) and (not out.is_empty() or (d.atk > 0 and not d.has("heal"))))
		out.append(pool[rng.randi() % pool.size()])
	return out


## log2 of the orc strength the team can just beat.
func _limit(towers: Array, heroes: Array, version: String, sd: int, lo: float, hi: float, steps: int) -> float:
	var n := 1 if C.has("hunt") else FIGHTS
	for i in steps:
		var mid := (lo + hi) * 0.5
		var won := 0
		for k in n:
			won += 1 if _wins(towers, heroes, version, mid, sd * 100 + k) else 0
			if won * 2 > n or (k + 1 - won) * 2 > n:
				break
		if won * 2 > n:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


func _wins(towers: Array, heroes: Array, version: String, power: float, sd: int) -> bool:
	var cc := C.duplicate(true)
	cc.strength_growth = float(C.strength_growth) * pow(2.0, power / (LEVEL - 1))
	var stars := 0
	var bonus := 0.0
	if version.begins_with("p"):
		bonus = float(version.substr(1)) - 1.0
	else:
		var parts := version.substr(1).split("x")
		stars = int(parts[0])
		if parts.size() > 1:
			var k := parts[1].split("_")
			cc.stars.ability = float(k[0])
			cc.stars.passive = float(k[mini(1, k.size() - 1)])
			if k.size() > 2:
				cc.stars.blow = float(k[2])
	var s := BattleSim.new(B, sd)
	s.tower_defs = towers
	s.tower_pads = range(towers.size())
	s.heroes = heroes
	var levels := {}
	for d in towers + heroes:
		levels[d.id] = UNITS
		if stars > 0:
			s.hero_stars[d.id] = stars
			s.tower_stars[d.id] = stars
	s.tower_levels = levels
	s.hero_levels = levels
	s.tower_bonus = bonus
	s.hero_bonus = bonus
	if cc.has("hunt"):
		cc["hunt_ups"] = {}
	s.start_castle(cc, LEVEL)
	var t := 0.0
	while t < TIMEOUT and s.state == "running" and s.map_index == LEVEL:
		s.step(BattleSim.STEP)
		t += BattleSim.STEP
	return s.map_index > LEVEL
