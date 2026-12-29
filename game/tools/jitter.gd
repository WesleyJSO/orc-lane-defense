extends SceneTree
## Finds units that tremble: they turn around again and again within a second and get nowhere.
##   godot --headless --script res://tools/jitter.gd -- [main|siege|horde|all] [seeds]
##   ... -- forks <seeds> <part/parts>: two maps with forks of each place. Besides the trembling:
## sides = times a unit stood on another road than before; zigzags = times it turned and walked over 1.5 S the other way.
## One line per battle: seconds that troops, heroes and orcs tremble / tremble hard, of all, apart for units that fight
## (an enemy in reach) and units on the move, then seconds of non-stop fighting in which a unit was pushed
## over 0.3 S / over 1 S, and the worst spots with an example.

const WINDOW := 30       # steps (1 s)
const TURNS := 4         # turns back within a window ...
const STRONG := 8        # turns back of the ones that catch the eye
const FAR := 0.8         # ... that end less than this many S away: trembling
const MIN_V := 0.4       # S per s: slower is standing still

var B: Dictionary


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	var args := OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "all"
	var seeds := int(args[1]) if args.size() > 1 else 2
	if what == "forks":
		_forks(seeds, args[2] if args.size() > 2 else "0/1")
		quit()
		return
	for sd in range(1, seeds + 1):
		if what in ["main", "all"]:
			for m in range(11, 22):   # the ten layouts, and level 1's single lane last
				for lv in [6, 14]:
					_main(1 if m == 21 else m, lv, sd)
		for type in ["siege", "horde"]:
			if what in [type, "all"]:
				for power in [0.01, 0.15, 0.6]:
					_event(type, power, sd)
	quit()


func _forks(seeds: int, part: String) -> void:
	var per := {}
	var pick: Array = []
	var all := BattleSim.layouts()
	for i in all.size():
		var n := int(per.get(all[i].get("place", ""), 0))
		if all[i].routes.size() > 1 and n < 2:
			per[all[i].get("place", "")] = n + 1
			pick.append(i)
	var p := part.split("/")
	for k in range(int(p[0]), pick.size(), int(p[1])):
		for lv in [6, 14]:
			for sd in range(1, seeds + 1):
				_main(16, lv, sd, pick[k])


func _main(m: int, lv: int, sd: int, li := -1) -> void:
	var s := BattleSim.new(B, sd * 100 + m)
	if li >= 0:
		s.force_layout = li
	s.unlocked_troops = ["militia", "archer", "spearman", "swordsman"].filter(func(id): return B.troops.any(func(t): return t.id == id))
	for id in s.unlocked_troops:
		s.troop_levels[id] = lv
	s.heroes = ["captain", "ranger", "chaplain"].map(func(id): return _def(B.heroes, id))
	s.tower_defs = ["arrow", "drum", "ballista"].map(func(id): return _def(B.towers, id))
	for d in s.heroes + s.tower_defs:
		s.hero_levels[d.id] = lv
		s.tower_levels[d.id] = lv
	s.start_map(m)
	_watch(s, "map%d_%s lv%d" % [m, s.layout.get("id", "lane"), lv], sd)


## power: how strong the orcs are against a team that would otherwise be about even.
func _event(type: String, power: float, sd: int) -> void:
	var cc: Dictionary = B.events.castle.duplicate(true)
	cc.merge(B.events[type], true)
	cc.strength = float(cc.strength) * power
	var s := BattleSim.new(B, sd)
	s.tower_defs = ["arrow", "drum", "ballista", "catapult"].map(func(id): return _def(B.towers, id))
	s.tower_pads = range(4)
	s.heroes = ["captain", "sharpshooter", "champion"].map(func(id): return _def(B.heroes, id))
	for d in s.heroes + s.tower_defs:
		s.hero_levels[d.id] = 20
		s.tower_levels[d.id] = 20
	s.start_castle(cc, 20)
	_watch(s, "%s x%.2f" % [type, power], sd)


func _def(all: Array, id: String) -> Dictionary:
	return all.filter(func(d): return str(d.id) == id)[0]


func _watch(s: BattleSim, title: String, sd: int) -> void:
	var seen := {}     # unit id -> {n, turns, x, y, vx, vy, fight}
	var bad := {}      # kind -> windows that tremble
	var slid := {"troop": [], "orc": []}
	var hard := {}     # kind -> windows that tremble hard
	var all := {}
	var where := {}    # kind and tile -> windows
	var sample := {}
	var ways := {}     # unit id -> {road, sides, y, dir, zig}
	var t := 0.0
	while s.state == "running" and t < 150.0:
		s.step(BattleSim.STEP)
		t += BattleSim.STEP
		for u in s.units:
			var w: Dictionary = seen.get(u.id, {})
			if w.is_empty():
				w = {"n": 0, "turns": 0, "x": u.x, "y": u.y, "vx": 0.0, "vy": 0.0, "fight": 0, "path": 0.0}
				seen[u.id] = w
			_way(s, u, ways)
			var vx: float = u.get("vx", 0.0)
			var vy: float = u.get("vy", 0.0)
			if vx * vx + vy * vy > MIN_V * MIN_V:
				if vx * float(w.vx) + vy * float(w.vy) < 0.0:
					w.turns += 1
				w.vx = vx
				w.vy = vy
			w.n += 1
			w.path += sqrt(vx * vx + vy * vy) * BattleSim.STEP
			if u.get("tg") != null:
				w.fight += 1
			if int(w.n) < WINDOW:
				continue
			var kind := ("orc" if u.team < 0 else ("hero" if u.hero else "troop")) + ("+" if int(w.fight) > WINDOW / 4 else "")
			all[kind] = int(all.get(kind, 0)) + 1
			if int(w.turns) >= TURNS and Vector2(u.x - float(w.x), u.y - float(w.y)).length() < FAR:
				bad[kind] = int(bad.get(kind, 0)) + 1
				if int(w.turns) >= STRONG:
					hard[kind] = int(hard.get(kind, 0)) + 1
				if not kind.ends_with("+"):
					var spot := "%s@%d,%d" % [kind, int(u.x / 2.0) * 2, int(u.y / 2.0) * 2]
					where[spot] = int(where.get(spot, 0)) + 1
					var o: Variant = u.get("prey")
					sample[spot] = "%s r%d turns%d prey %s" % [u.def.id, u.route if u.has("route") else -1, w.turns, "-" if o == null else "%.1f,%.1f r%s from %.1f,%.1f" % [o.x, o.y, o.get("route", -1), u.x, u.y]]
			if int(w.fight) == WINDOW and not u.hero:   # fought the whole second: how far was it pushed?
				var side := "troop" if u.team > 0 else "orc"
				slid[side].append(float(w.path))
			w.path = 0.0
			w.n = 0
			w.turns = 0
			w.fight = 0
			w.x = u.x
			w.y = u.y
	var parts: Array = []
	for k in ["troop", "troop+", "hero", "hero+", "orc", "orc+"]:
		if all.has(k):
			parts.append("%s %d/%d of %d" % [k, int(bad.get(k, 0)), int(hard.get(k, 0)), all[k]])
	for k in slid:
		if slid[k].size() > 0:
			parts.append("%s slide %d/%d of %d" % [k, slid[k].filter(func(p): return p > 0.3).size(), slid[k].filter(func(p): return p > 1.0).size(), slid[k].size()])
	if s.routes.size() > 1:
		for k in ["troop", "hero", "orc"]:
			var w: Array = ways.values().filter(func(e): return e.kind == k)
			var sum := func(f: String) -> int: return w.reduce(func(a, e): return a + int(e[f]), 0)
			parts.append("WAY %s n %d sides %d zigzags %d restless %d picks %d" % [k, w.size(), sum.call("sides"), sum.call("zig"), w.filter(func(e): return e.zig >= 3).size(), sum.call("picks")])
	var top := where.keys()
	top.sort_custom(func(a, b): return where[a] > where[b])
	print("JITTER %s s%d %s %.0fs k%d | %s | %s" % [title, sd, s.state, t, s.kills, ", ".join(parts),
		"; ".join(top.slice(0, 2).map(func(k): return "%s x%d (%s)" % [k, where[k], sample[k]]))])


func _way(s: BattleSim, u: Dictionary, ways: Dictionary) -> void:
	if s.routes.size() < 2 or u.y < 0.0:
		return
	var w: Dictionary = ways.get(u.id, {})
	if w.is_empty():
		w = {"route": u.route, "picks": 0, "kind": "orc" if u.team < 0 else ("hero" if u.hero else "troop"), "road": -1, "sides": 0, "dir": 0, "y": u.y, "zig": 0}
		ways[u.id] = w
	w.picks += 1 if u.route != w.route else 0
	w.route = u.route
	var road: Array = s.get("_beside") if s.get("_beside") else s._on
	var on := -1
	var n := 0
	for r in s.routes.size():
		if road[r][s._tile(u.x, u.y)] == 1:
			n += 1
			on = r
	if n == 1 and on != int(w.road):
		w.sides += 1 if int(w.road) >= 0 else 0
		w.road = on
	# w.y: the farthest point it reached in the direction it walks
	var d: float = u.y - float(w.y)
	if int(w.dir) == 0:
		if absf(d) > 1.5:
			w.dir = signf(d)
			w.y = u.y
	elif d * float(w.dir) > 0.0:
		w.y = u.y
	elif absf(d) > 1.5:
		w.zig += 1
		w.dir = -w.dir
		w.y = u.y
