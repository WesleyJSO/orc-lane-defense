extends SceneTree
## Balance sim: plays maps with a greedy player, including resets.
##   godot --headless --script res://tools/sim.gd -- [target_map] [key=value overrides]
## Gold: cheapest troop level. Diamonds: next army slot, then heroes/towers (3 each), then the
## cheapest troop rank. Reset when a map fails twice in a row or takes over RESET_SLOW seconds
## (and gives points); points level the cheapest selected hero/tower.
## Prints each map and a summary of when each 10th map was first reached.
## Player types (extra args):
##   pay=USD      spends USD on diamonds before playing (starter pack first, then chests: 1200 / $9.99)
##   hours=N      game hours to play (default 2.5);  seed=N  another run of the same player
##   up=atk,hp    only these Glory upgrades on sale (ids of balance prestige.upgrades; up=none for none);  up_growth=1.3
##   stars=N      every tower bought has N stars (0 by default; Sigils come from events, not from this sim)
##   boosted=1    gold x2 always on, counted only in the diamonds of each map won
##   old_gems=5   the diamonds of maps before 0.20.2 (N for each new best map)
##   free_gems=N  diamonds per played hour from daily rewards and missions (default 0)
## e.g. free player with dailies: -- 60 free_gems=25 ; paying player: -- 60 pay=20 free_gems=25

const RESET_SLOW := 150.0
const DT := BattleSim.STEP  # the game's own step: at 0.08 s armies came out weaker (47.8 against 49.5 maps, 2026-12-27)

var B: Dictionary
var gold := 20.0
var gems := 0
var points := 0
var levels := {}
var ranks := {}
var owned: Array = []
var heroes: Array = []
var towers: Array = []
var squad_lv := {}
var rng := RandomNumberGenerator.new()
var pay := 0.0
var free_gems := 0.0
var boosted := false       # gold x2 always on, only for the diamonds of each map won
var old_gems := 0          # the rule before 0.20.2: this many for each new best map, nothing for others
var max_hours := 2.5
var run_seed := 42
var stars := 0             # of every tower
var up_growth := 0.0       # 0 = the growth of each upgrade in balance.json
var steps := {}          # step.speed=0.03: another step for one upgrade
var up_on: PackedStringArray = ["all"]
var up_lv := {}

func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	rng.seed = 42
	var target := 50
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		target = int(args[0])
	for a in args.slice(1):
		var kv: PackedStringArray = a.split("=")
		if kv.size() != 2:
			continue
		if kv[0] == "pay":
			pay = float(kv[1])
			continue
		if kv[0] == "free_gems":
			free_gems = float(kv[1])
			continue
		if kv[0] == "boosted":
			boosted = kv[1] == "1"
			continue
		if kv[0] == "old_gems":
			old_gems = int(kv[1])
			continue
		if kv[0].begins_with("step."):
			steps[kv[0].trim_prefix("step.")] = float(kv[1])
			continue
		match kv[0]:
			"hours":
				max_hours = float(kv[1])
				continue
			"seed":
				run_seed = int(kv[1])
				continue
			"stars":
				stars = int(kv[1])
				continue
			"up":
				up_on = kv[1].split(",")
				continue
			"up_growth":
				up_growth = float(kv[1])
				continue
		var path := kv[0].split(".")
		var d: Dictionary = B
		for i in path.size() - 1:
			d = d[path[i]]
		d[path[path.size() - 1]] = float(kv[1])
		print("override ", a)
	rng.seed = run_seed
	seed(run_seed)
	gems = int(B.diamonds.start) + _bought_gems(pay)
	if pay > 0:
		print("paying player: $%.2f -> %d diamonds" % [pay, gems - int(B.diamonds.start)])
	var free_acc := 0.0
	owned = B.start_troops.duplicate()
	var total := 0.0
	var m := 1
	var best := 1
	var fails_row := 0
	var fails := 0
	var resets := 0
	var reached := {}
	var tries := 0
	var wins := 0
	var win_count := 0
	var map_gems: Array = []   # diamonds from maps in each played hour
	var peak := 0      # most units on the lane at once
	while m <= target and total < max_hours * 3600.0 and tries < 3000:
		tries += 1
		_spend_gems()
		var s := BattleSim.new(B, run_seed * 1000 + tries)
		s.troop_levels = levels
		s.troop_ranks = ranks
		s.unlocked_troops = owned
		s.heroes = heroes
		s.hero_levels = squad_lv
		s.tower_levels = squad_lv
		s.tower_defs = towers
		for d in towers:   # like Game.tower_owned_bonus
			s.tower_stars[d.id] = stars
			s.tower_owned += HeroPowers.tower_owned(B, stars)
		var tl := 0
		for d in heroes + towers:
			tl += int(squad_lv.get(d.id, 0))
		s.army_bonus = BattleSim.army_bonus_for(B, tl)
		s.glory_up = {"atk": _up("atk"), "hp": _up("hp"), "rate": _up("rate"), "heroes": _up("heroes"), "walls": _up("walls")}
		s.start_map(m)
		var t := 0.0
		while s.state == "running" and t < 900.0:
			s.step(DT)
			t += DT
			peak = maxi(peak, s.units.size())
			gold += s.take_gold() * (1.0 + _up("gold"))
			if fmod(t, 5.0) < DT:
				_spend_gold()
		gold += s.take_gold() * (1.0 + _up("gold"))
		t /= 1.0 + _up("speed")   # a faster game: the same battle in less real time
		total += t
		free_acc += free_gems * t / 3600.0
		gems += int(free_acc)
		free_acc -= int(free_acc)
		print("map %3d  %-8s %-7s %-5s %4.0fs  total %5.1f min  gold %s  gems %d  pts %d  resets %d" % [m, s.layout.get("id", "lane"), s.state, s.end_reason, t, total / 60.0, _fmt(gold), gems, points, resets])
		var slow := t > RESET_SLOW
		if s.state == "cleared":
			var win := s.take_win()
			gold += float(win[0]) * (1.0 + _up("gold"))
			fails_row = 0
			m += 1
			wins += 1
			var got := 0
			if old_gems == 0:
				win_count += int(B.diamonds.win_boost) if boosted else 1
				while win_count >= int(B.diamonds.wins_every):
					win_count -= int(B.diamonds.wins_every)
					got += int(B.diamonds.wins_pay)
			if m > best:
				best = m
				got += old_gems
				if (m - 1) % 10 == 0:
					got += int(B.diamonds.level_up)
					reached[m - 1] = total / 60.0
			gems += got
			var hour := int(total / 3600.0)
			while map_gems.size() <= hour:
				map_gems.append(0)
			map_gems[hour] += got
		else:
			fails += 1
			fails_row += 1
		_spend_gold()
		var gain := _reset_gain(m)
		if gain > 0 and (fails_row >= 2 or slow):
			points += gain
			resets += 1
			print("RESET at map %d: +%d points (total %d)" % [m, gain, points])
			m = 1
			gold = 20.0
			levels = {}
			fails_row = 0
			# New Campaign: re-pick every slot from 3 random troops
			var n := owned.size()
			owned = []
			for k in n:
				var pool: Array = []
				for td in B.troops:
					if not owned.has(td.id):
						pool.append(td.id)
				pool.shuffle()
				owned.append(pool[0])
			_spend_points()
			for id in owned:
				levels[id] = int(_up("start"))
	var keys := reached.keys()
	keys.sort()
	var parts: Array = []
	for k in keys:
		parts.append("map %d @ %.0f min" % [k, reached[k]])
	print("SUMMARY %s paid $%.0f  best map %d  played %.1f h  resets %d  fails %d  |  %s" % [" ".join(args), pay, best - 1, total / 3600.0, resets, fails, ", ".join(parts)])
	print("ranks: ", ranks, "  squad levels: ", squad_lv, "  troops: ", owned, "  upgrades: ", up_lv, "  peak: ", peak, "  wins: ", wins, "  map diamonds per hour: ", map_gems)
	quit()


## Diamonds a player gets for `usd`: the starter pack once, then the best-value pack.
func _bought_gems(usd: float) -> int:
	var g := 0
	var best: Dictionary = {}
	for it in B.shop:
		if it.get("id") == "starter" and usd >= float(it.usd):
			usd -= float(it.usd)
			g += int(it.diamonds)
		elif it.has("usd") and it.has("diamonds") and not it.get("once", false):
			if best.is_empty() or float(it.diamonds) / float(it.usd) > float(best.diamonds) / float(best.usd):
				best = it
	if not best.is_empty():
		g += int(usd / float(best.usd) * float(best.diamonds))
	return g


func _reset_gain(m: int) -> int:
	var p: Dictionary = B.prestige
	if m < int(p.min_map):
		return 0
	return int(pow(m - 1, float(p.points_pow)) / float(p.points_div))


func _spend_points() -> void:
	while true:
		var best: Dictionary = {}
		var bc := 1 << 30
		for d in heroes + towers:
			var hero: bool = B.heroes.has(d)
			if int(squad_lv.get(d.id, 0)) >= HeroPowers.level_cap(B, hero, 0 if hero else stars):
				continue  # heroes have no stars in the sim: they stop at the 0-star cap
			var c: int = BattleSim.squad_level_price(B, int(d.tier), int(squad_lv.get(d.id, 0)))
			if c < bc:
				bc = c
				best = d
		var up := ""
		for id in B.prestige.upgrades.map(func(u): return str(u.id)):
			if not up_on.has("all") and not up_on.has(id):
				continue
			var c := _up_price(id)
			if c >= 0 and c < bc:
				bc = c
				up = id
		if (best.is_empty() and up == "") or points < bc:
			return
		points -= bc
		if up != "":
			up_lv[up] = int(up_lv.get(up, 0)) + 1
			continue
		squad_lv[best.id] = int(squad_lv.get(best.id, 0)) + 1


func _up_def(id: String) -> Dictionary:
	return B.prestige.upgrades.filter(func(u): return u.id == id)[0]


func _up(id: String) -> float:
	var n := int(up_lv.get(id, 0))
	var step := float(steps.get(id, _up_def(id).step))
	return 0.0 if n == 0 else (step if steps.has(id) else float(_up_def(id).get("first", step))) + step * (n - 1)


## Glory for the next level of an upgrade, -1 at the top.
func _up_price(id: String) -> int:
	var u := _up_def(id)
	var n := int(up_lv.get(id, 0))
	if n >= int(u.get("max", 999)):
		return -1
	return int(ceil(float(u.cost) * pow(up_growth if up_growth > 0.0 else float(u.growth), n) - 0.000001))


func _spend_gems() -> void:
	while true:
		var opts: Array = []  # [cost, kind, id]
		var i: int = owned.size() - B.start_troops.size()
		if i < B.diamonds.troop_slots.size() and owned.size() < B.troops.size():
			opts.append([int(B.diamonds.troop_slots[i]), "slot", ""])
		if heroes.size() < 3:
			opts.append([int(B.heroes[heroes.size()].diamonds), "hero", ""])
		if towers.size() < 3:
			opts.append([int(B.towers[towers.size()].diamonds), "tower", ""])
		if opts.is_empty():
			for id in owned:
				var r := int(ranks.get(id, 0))
				if r < int(B.gem_upgrade.max):
					opts.append([BattleSim.rank_price(B, r), "rank", id])
		if opts.is_empty():
			return
		opts.sort_custom(func(a, b): return a[0] < b[0])
		var o: Array = opts[0]
		if gems < o[0]:
			return
		gems -= o[0]
		match o[1]:
			"slot":
				var pool: Array = []
				for t in B.troops:
					if not owned.has(t.id):
						pool.append(t.id)
				owned.append(pool[rng.randi() % pool.size()])
			"hero":
				heroes.append(B.heroes[heroes.size()])
			"tower":
				towers.append(B.towers[towers.size()])
			"rank":
				ranks[o[2]] = int(ranks.get(o[2], 0)) + 1


func _spend_gold() -> void:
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
	var u := ["", "K", "M", "B", "T", "aa", "ab"]
	var i := 0
	while v >= 1000.0 and i < 6:
		v /= 1000.0
		i += 1
	return "%.1f%s" % [v, u[i]]
