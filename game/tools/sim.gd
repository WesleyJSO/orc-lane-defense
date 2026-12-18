extends SceneTree
## Balance sim: plays maps in order with a greedy upgrade policy.
##   godot --headless --script res://tools/sim.gd -- [maps]
## Prints time per map, gold earned and upgrades bought; rerun after balance.json changes.

var B: Dictionary
var gold := 20.0
var levels := {}
var heroes: Array = []


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	var maps := 30
	var fails := 0
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		maps = int(args[0])
	var total := 0.0
	var m := 1
	var tries := 0
	while m <= maps and tries < 400:
		tries += 1
		var s := BattleSim.new(B, 1000 + tries)
		s.troop_levels = levels
		s.unlocked_troops = []
		for t in B.troops:
			if m >= int(t.unlock_map):
				s.unlocked_troops.append(t.id)
		s.heroes = heroes
		s.start_map(m)
		var t := 0.0
		while s.state == "running" and t < 1200.0:
			s.step(0.05)
			t += 0.05
			gold += s.take_gold()
			if int(t * 20) % 100 == 0:
				_spend(m)
		gold += s.take_gold()
		total += t
		print("map %3d  %-7s %5.0fs  total %5.1f min  gold %s" % [m, s.state, t, total / 60.0, _fmt(gold)])
		if s.state == "cleared":
			m += 1
		else:
			fails += 1
		_spend(m)
	print("fails: %d   heroes: %d" % [fails, heroes.size()])
	print("levels: ", levels)
	quit()


func _spend(m: int) -> void:
	# buy heroes when unlocked, then always the cheapest troop upgrade
	for h in B.heroes:
		if m >= int(h.unlock_map) and not heroes.has(h) and gold >= float(h.cost):
			gold -= float(h.cost)
			heroes.append(h)
	while true:
		var best: Dictionary = {}
		var bc := 1e300
		for t in B.troops:
			if m >= int(t.unlock_map):
				var c: float = float(t.cost) * pow(B.upgrade.cost_growth, int(levels.get(t.id, 0)))
				if c < bc:
					bc = c
					best = t
		if best.is_empty() or gold < bc:
			return
		gold -= bc
		levels[best.id] = int(levels.get(best.id, 0)) + 1


func _fmt(v: float) -> String:
	var u := ["", "K", "M", "B", "T"]
	var i := 0
	while v >= 1000.0 and i < 4:
		v /= 1000.0
		i += 1
	return "%.1f%s" % [v, u[i]]
