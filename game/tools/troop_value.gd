extends SceneTree
## What each troop is worth for the same gold (main lane, no heroes or towers).
##   godot --headless --script res://tools/troop_value.gd -- <troop> [value|tune|solo] [seed]
## A melee troop fights in front of Archers, a ranged one behind Militia. Every troop of the pair is
## levelled until its next level costs the same gold. The value is the strongest orcs the pair still
## beats, against what Militia + Archer beat with that gold (1.00 = worth the same).
## tune: scales the troop's damage and life until that value is 1. solo: an army of only that troop, with
## the gold of both, against the pair.

const DT := 0.08
const MAX_T := 240.0
## [Militia level that sets the price, map]: early to late first run, spread over the +50% jumps
const POINTS := [[14, 5], [22, 9], [31, 14], [38, 19], [45, 24]]

var B: Dictionary
var run_seed := 1


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	var args := OS.get_cmdline_user_args()
	var id := args[0]
	var what := args[1] if args.size() > 1 else "value"
	run_seed = int(args[2]) if args.size() > 2 else 1
	var d := _def(id)
	var pair := [id, "archer"] if d.role == "m" else ["militia", id]
	var goal := _limits(["militia", "archer"], 1.0)
	if what == "solo":
		_out(id, "solo", _ratio(_limits([id], 2.0), goal), 1.0)
	elif what == "value":
		_out(id, "value", _ratio(_limits(pair, 1.0), goal), 1.0)
	else:
		var hp := float(d.hp)
		var atk := float(d.atk)
		var k := 1.0
		for i in 5:
			d.hp = hp * k
			d.atk = atk * k
			var r := _ratio(_limits(pair, 1.0), goal)
			_out(id, "tune%d" % i, r, k)
			if absf(r[0] - 1.0) < 0.04:
				break
			k *= pow(1.0 / r[0], 1.4)   # half of the pair is the other troop
	quit(0)


func _out(id: String, what: String, r: Array, k: float) -> void:
	var d := _def(id)
	print("VALUE %s %s %.2f  points %s  x%.3f hp %.1f atk %.2f cost %d" % [id, what, r[0], r[1], k, d.hp, d.atk, int(d.cost)])


func _def(id: String) -> Dictionary:
	return B.troops.filter(func(t): return t.id == id)[0]


## [geometric mean, each point] of a over b
func _ratio(a: Array, b: Array) -> Array:
	var s := 0.0
	var each: Array = []
	for i in a.size():
		var q := float(a[i]) / float(b[i])
		s += log(q)
		each.append("%.2f" % q)
	return [exp(s / a.size()), " ".join(each)]


func _limits(ids: Array, gold_x: float) -> Array:
	var out: Array = []
	for p in POINTS:
		var price := 10.0 * pow(float(B.upgrade.cost_growth), p[0]) * gold_x
		var lv := {}
		for id in ids:
			lv[id] = maxi(0, int(round(log(price / float(_def(id).cost)) / log(float(B.upgrade.cost_growth)))))
		out.append(_limit(ids, lv, p[1]))
	return out


## Orc strength (times the map's own) that this army just beats.
func _limit(ids: Array, lv: Dictionary, m: int) -> float:
	var lo := 0.05
	var hi := 60.0
	while hi / lo > 1.12:
		var mid := sqrt(lo * hi)
		if _wins(ids, lv, m, mid):
			lo = mid
		else:
			hi = mid
	return sqrt(lo * hi)


func _wins(ids: Array, lv: Dictionary, m: int, strength: float) -> bool:
	B.scaling.strength = strength
	var s := BattleSim.new(B, run_seed * 100 + m)
	s.troop_levels = lv
	s.unlocked_troops = ids
	s.start_map(m)
	var t := 0.0
	while s.state == "running" and t < MAX_T:
		s.step(DT)
		t += DT
	return s.state == "cleared"
