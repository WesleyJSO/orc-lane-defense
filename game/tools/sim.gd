extends SceneTree
## Balance sim: plays maps in order with a greedy policy.
##   godot --headless --script res://tools/sim.gd -- [maps]
## Gold: cheapest troop upgrade. Diamonds: cheapest of next army slot / next hero.
## Prints time per map, how it ended (kills or top), gold and diamonds; rerun after balance.json changes.

var B: Dictionary
var gold := 20.0
var gems := 0
var levels := {}
var owned: Array = []
var heroes: Array = []
var rng := RandomNumberGenerator.new()


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	rng.seed = 42
	gems = int(B.diamonds.start)
	owned = B.start_troops.duplicate()
	var maps := 30
	var fails := 0
	var tops := 0
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		maps = int(args[0])
	# optional overrides for tuning sweeps: key=value (top-level or map_orcs.*)
	for a in args.slice(1):
		var kv: PackedStringArray = a.split("=")
		if kv.size() != 2:
			continue
		if kv[0].begins_with("map_orcs."):
			B.map_orcs[kv[0].trim_prefix("map_orcs.")] = float(kv[1])
		else:
			B[kv[0]] = float(kv[1])
		print("override ", a)
	var total := 0.0
	var m := 1
	var best := 1
	var tries := 0
	while m <= maps and tries < 400:
		tries += 1
		_spend_gems()
		var s := BattleSim.new(B, 1000 + tries)
		s.troop_levels = levels
		s.unlocked_troops = owned
		s.heroes = heroes.slice(0, 3)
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
		print("map %3d  %-7s %-5s %5.0fs  total %5.1f min  gold %s  gems %d  troops %d  heroes %d" % [m, s.state, s.end_reason, t, total / 60.0, _fmt(gold), gems, owned.size(), heroes.size()])
		if s.state == "cleared":
			if s.end_reason == "top":
				tops += 1
			m += 1
			if m > best:
				best = m
				gems += int(B.diamonds.first_clear)
				if (m - 1) % 10 == 0:
					gems += int(B.diamonds.level_up)
		else:
			fails += 1
		_spend(m)
	print("SUMMARY %s maps %d  time %.1f min  fails %d  top %d" % [" ".join(args), maps, total / 60.0, fails, tops])
	print("fails: %d   cleared by reaching the top: %d   troops: %s   heroes: %d" % [fails, tops, owned, heroes.size()])
	print("levels: ", levels)
	quit()


func _spend_gems() -> void:
	while true:
		var slot_cost := -1
		var i: int = owned.size() - B.start_troops.size()
		if i < B.diamonds.troop_slots.size() and owned.size() < B.troops.size():
			slot_cost = int(B.diamonds.troop_slots[i])
		var hero: Dictionary = {}
		for h in B.heroes:
			if not heroes.has(h):
				hero = h
				break
		var hero_cost: int = int(hero.diamonds) if not hero.is_empty() else -1
		if slot_cost >= 0 and gems >= slot_cost and (hero_cost < 0 or slot_cost <= hero_cost):
			gems -= slot_cost
			var pool: Array = []
			for t in B.troops:
				if not owned.has(t.id):
					pool.append(t.id)
			owned.append(pool[rng.randi() % pool.size()])
		elif hero_cost >= 0 and gems >= hero_cost:
			gems -= hero_cost
			heroes.append(hero)
		else:
			return


func _spend(_m: int) -> void:
	while true:
		var best: Dictionary = {}
		var bc := 1e300
		for t in B.troops:
			if owned.has(t.id):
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
