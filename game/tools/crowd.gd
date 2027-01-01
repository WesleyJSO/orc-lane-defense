extends SceneTree
## How much units of one side stand on top of each other: the distance to the closest neighbour, in % of
## the drawn width (0 = same spot, 100 = side by side without touching), and how much of the road they use.
##   godot --headless --script res://tools/crowd.gd

func _init() -> void:
	var B: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var sizes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_sizes.json"))
	var got := {}
	var spread: Array = []
	var ms := 0.0
	var steps := 0
	var units := 0
	for m in range(11, 23):
		for lv in [4, 9]:
			var s := BattleSim.new(B, 70 + m)
			s.unlocked_troops = ["militia", "archer", "spearman", "swordsman"]
			for id in s.unlocked_troops:
				s.troop_levels[id] = lv
			s.heroes = B.heroes.filter(func(d): return d.id in ["captain", "ranger"])
			s.tower_defs = B.towers.filter(func(d): return d.id in ["arrow", "drum", "spike"])
			s.start_map(m)
			var n := 0
			var t0 := Time.get_ticks_usec()
			var used := 0
			while s.state == "running" and n < 3600:
				s.step(BattleSim.STEP)
				n += 1
				units += s.units.size()
				if n % 15 == 0:
					var t1 := Time.get_ticks_usec()
					_look(s, sizes, got, spread)
					used += Time.get_ticks_usec() - t1
			ms += (Time.get_ticks_usec() - t0 - used) / 1000.0
			steps += n
	for k in got:
		var a: Array = got[k]
		var mean: float = a.reduce(func(x, y): return x + y, 0.0) / a.size()
		print("CROWD %-12s n %6d  mean distance %3.0f%% of the drawn width | under 50%%: %2.0f%% of units | under 25%%: %2.0f%%" % [k, a.size(), mean, _share(a, 50.0), _share(a, 25.0)])
	print("CROWD queue width %.0f%% of the road (n %d) | %.2f ms per step with %d units, %.1f us per unit" % [100.0 * spread.reduce(func(x, y): return x + y, 0.0) / maxi(1, spread.size()), spread.size(), ms / steps, units / steps, 1000.0 * ms / units])
	quit()


func _share(a: Array, lim: float) -> float:
	return 100.0 * a.filter(func(d): return d < lim).size() / a.size()


func _look(s: BattleSim, sizes: Dictionary, got: Dictionary, spread: Array) -> void:
	var bands := {}
	for u in s.units:
		if u.hero or u.y < 0.0:
			continue
		var best := 1e9
		var mine: float = float(sizes.pct.get(u.def.id, 100)) * float(sizes.base) / 100.0
		for o in s.units:
			if o.team == u.team and not o.hero and not is_same(o, u):
				var d: float = Vector2(o.x - u.x, o.y - u.y).length() / (mine + float(sizes.pct.get(o.def.id, 100)) * float(sizes.base) / 100.0) * 100.0
				best = minf(best, d)
		var k := ("orc" if u.team < 0 else "troop") + (" fights" if u.tg != null else " walks")
		if not got.has(k):
			got[k] = []
		if best < 400.0:   # somebody near at all
			got[k].append(best)
		if u.tg == null:
			var b := "%d %d %d" % [u.team, u.route, int(u.y / 2.0)]
			if not bands.has(b):
				bands[b] = []
			bands[b].append(u)
	for b in bands:
		var l: Array = bands[b]
		if l.size() < 5:
			continue
		var lo := 1e9
		var hi := -1e9
		for u in l:
			lo = minf(lo, u.x)
			hi = maxf(hi, u.x)
		var x := (lo + hi) / 2.0
		var y: float = l[0].y
		var a := x
		var z := x
		while a > 0.0 and not s.is_high(a, y):
			a -= 0.5
		while z < s.W and not s.is_high(z, y):
			z += 0.5
		if z - a > 2.0:
			spread.append(minf(1.0, (hi - lo + 0.8) / (z - a)))
