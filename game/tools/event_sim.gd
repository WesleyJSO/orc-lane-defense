extends SceneTree
## Castle event balance sim: a greedy player in one event type, for some minutes of castle time.
##   godot --headless --script res://tools/event_sim.gd -- [type] [minutes] [spend ...]
## spend: the event offer (gold and Crests per Prestige times 1 = free, 2, 3 or 5).
## EV_SKIP = hours of time skips used in all: a third at 1/4, 1/2 and 3/4 of the time.
## EV_SEED = another set of random picks and battles (7 by default); one seed says little, use 6 or more.
## EV_STARS = stars of every hero and tower (0 by default). EV_POWER = damage of every tower and hero (and
## life of the heroes) times this, to compare: a full 5-star team must stay at 1.35 or less.
## EV_PICKS = heroes and towers to take, by id with commas (the others of their tier stay out).
## Never a healer as the first hero: the game offers 1 of 3 and a castle with only the Chaplain stays
## near level 13 (6 of 6 seeds, 2026-12-27).
## Every 5 s it builds the next pad / hero when that costs less than 4 levels, else buys the
## cheapest level; it Rebuilds when the run has not reached a new level for 8 minutes, and spends
## Keystones on the cheapest upgrade. Same formulas as scripts/events.gd. Prints the level over time.

const DT := BattleSim.STEP  # the game's own step (0.1 s until 0.19.37: don't compare with older numbers)

var B: Dictionary
var C: Dictionary


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	var args := OS.get_cmdline_user_args()
	var type := args[0] if args.size() > 0 else "siege"
	var minutes := float(args[1]) if args.size() > 1 else 60.0
	var spends: Array = []
	for a in args.slice(2):
		spends.append(float(a))
	if spends.is_empty():
		spends = [1.0, 2.0, 3.0, 5.0]
	for sp in spends:
		var r := _play(type, minutes, sp)
		print("EVENT %s %.0f min spend x%.1f: best level %d (%s), rebuilds %d (first %s), falls %s, keystones %d, pads %d, heroes %d, gold/h %s, speed x%s hp x%s shot x%s, skip %s h, 2h skip pays %s, hunt ups %s, cfg %s, picks %s" % [type, minutes, sp, r.best / 100, r.marks, r.rebuilds, r.first, r.falls, r.ks_total, r.pads, r.heroes, String.num(r.gold_h, 0), OS.get_environment("EV_SPEED"), OS.get_environment("EV_HP"), OS.get_environment("EV_SHOT"), OS.get_environment("EV_SKIP"), r.pay, r.hups, OS.get_environment("EV_CFG"), r.picks])
	quit(0)


func _def(arr: Array, id: String) -> Dictionary:
	for d in arr:
		if d.id == id:
			return d
	return {}


func _cost(id: String, lv: int) -> float:
	if id.begins_with("fire_"):
		return Camp.cost(C, id, lv)
	var d := _def(B.towers, id)
	if d.is_empty():
		d = _def(B.heroes, id)
	return float(C.tier_cost[int(d.tier) - 1]) * pow(float(C.cost_growth), lv)


func _up_cost(u: Dictionary, lv: int) -> int:
	return -1 if u.has("max") and lv >= int(u.max) else int(ceil(float(u.cost) * pow(float(u.growth), lv)))


func _play(type: String, minutes: float, spend: float) -> Dictionary:
	C = B.events.castle.duplicate()
	C.merge(B.events[type], true)
	# what-if runs: EV_SPEED / EV_HP multiply orc walk speed and life (drummers idea, 2026-12-23)
	if OS.get_environment("EV_SPEED") != "":
		C["orc_speed"] = float(OS.get_environment("EV_SPEED"))
	if OS.get_environment("EV_HP") != "":
		C["orc_hp"] = float(OS.get_environment("EV_HP"))
	if OS.get_environment("EV_SHOT") != "":
		C["shot_haste"] = float(OS.get_environment("EV_SHOT"))
	# EV_HUNT = JSON merged into the hunt's own block, EV_CFG = into the event's block
	if OS.get_environment("EV_HUNT") != "" and C.has("hunt"):
		C.hunt = C.hunt.duplicate()
		C.hunt.merge(JSON.parse_string(OS.get_environment("EV_HUNT")), true)
	if OS.get_environment("EV_CFG") != "":
		C.merge(JSON.parse_string(OS.get_environment("EV_CFG")), true)
	var pads: Array = []
	var heroes: Array = []
	var fire: Array = C.get("camp", {}).get("ups", []).map(func(u): return str(u.id))  # Horde Night
	var levels := {}
	var ups := {}
	var hups := {}            # Warlord Hunt: levels of its three upgrades
	var gold := float(C.start_gold)
	var ks := 0
	var ks_total := 0
	var gmult := spend
	var skip_h := float(OS.get_environment("EV_SKIP")) if OS.get_environment("EV_SKIP") != "" else 0.0
	var skips := 0
	var min_gold := 0.0       # gold of the last minute, and the best minute so far
	var min_t := 0.0
	var best_min := 0.0
	var pay: Array = []       # what a 2 h time skip pays when the castle first reaches these levels
	var rebuilds := 0
	var first_reb := ""   # level and minute of the first forced Prestige
	var falls := 0
	var stuck_t := 0.0
	var best := 100
	var top := 1
	var marks: Array = []
	var next_mark := 30.0
	var gold_total := 0.0
	var rng := RandomNumberGenerator.new()
	var sd := int(OS.get_environment("EV_SEED")) if OS.get_environment("EV_SEED") != "" else 7
	rng.seed = sd
	var s := BattleSim.new(B, sd * 6)
	var star_n := int(OS.get_environment("EV_STARS"))
	var power := float(OS.get_environment("EV_POWER")) if OS.get_environment("EV_POWER") != "" else 1.0
	var stars := {}
	for d in B.heroes + B.towers:
		stars[d.id] = star_n
	var setup := func(level: int, restart: bool) -> void:
		var cc := C.duplicate()
		cc["gate_bonus"] = 0.2 * int(ups.get("gate", 0))
		if cc.has("hunt"):   # like Events._setup
			cc["hunt_ups"] = hups
			cc.hunt = C.hunt.duplicate()
			cc.hunt.clock = float(C.hunt.clock) * (1.0 + float(C.hunt.gate_time) * int(ups.get("gate", 0)))
		s.cc = cc
		s.tower_defs = pads.map(func(id): return _def(B.towers, id))
		s.tower_pads = range(pads.size())
		s.heroes = heroes.map(func(id): return _def(B.heroes, id))
		s.tower_levels = levels
		s.hero_levels = levels
		s.tower_bonus = (1.0 + 0.1 * int(ups.get("walls", 0))) * power - 1.0
		s.hero_bonus = (1.0 + 0.1 * int(ups.get("heroes", 0))) * power - 1.0
		if star_n > 0:
			s.hero_stars = stars
			s.set("tower_stars", stars)
		s.gold_mult = gmult * (1.0 + 0.15 * int(ups.get("chest", 0)))
		if restart:
			s.start_castle(cc, level)
		else:
			s.castle_refresh()
	setup.call(1, true)
	var t := 0.0
	var shop_t := 0.0
	while t < minutes * 60.0:
		s.step(DT)
		var got := s.take_gold()
		var win := s.take_win()   # not in min_gold: time skips do not pay by it
		var prize := float(win[0])
		gold += got + prize
		gold_total += got + prize
		min_gold += got
		min_t += DT
		if min_t >= 60.0:
			best_min = maxf(best_min, min_gold)
			for l in [5, 10, 15, 20, 30]:
				if top >= l and pay.size() < [5, 10, 15, 20, 30].find(l) + 1:
					pay.append("L%d(%dm)=%s" % [l, int(t / 60.0), String.num(best_min * 120.0, 0)])
			min_gold = 0.0
			min_t = 0.0
		if skip_h > 0.0 and skips < 3 and t >= minutes * 15.0 * (skips + 1):
			skips += 1
			gold += best_min * 20.0 * skip_h
		t += DT
		if s.state == "failed":
			falls += 1
			s.start_castle(s.cc, s.map_index)
		if s.map_index > top:
			top = s.map_index
			stuck_t = 0.0
		stuck_t += DT
		best = maxi(best, s.map_index * 100 + int(floor(s.progress() * 99.0)))
		if t >= next_mark * 60.0:
			marks.append("%dm:L%d" % [int(next_mark), best / 100])
			next_mark *= 2.0
		shop_t += DT
		if shop_t < 5.0:
			continue
		shop_t = 0.0
		var changed := false
		# Rebuild when stuck: no new level for 8 minutes
		if stuck_t >= 480.0 and top >= int(C.rebuild_min):
			var g := int(int(float(C.rebuild_flat) + float(C.rebuild_base) * pow(top - int(C.rebuild_min), float(C.rebuild_pow))) * spend)
			ks += g
			ks_total += g
			rebuilds += 1
			if first_reb == "":
				first_reb = "L%d@%dm" % [top, int(t / 60.0)]
			stuck_t = 0.0
			top = 1
			gold = float(C.start_gold)
			var hs := maxi(0, 5 * int(ups.get("start", 0)) - 1)
			for id in fire:
				levels[id] = 0
			for id in pads + heroes:
				levels[id] = hs
			hups.clear()
			# spend Keystones on the cheapest upgrades
			var bought := true
			while bought:
				bought = false
				var best_u: Dictionary = {}
				var best_c := 1 << 30
				for u in C.upgrades:
					var c := _up_cost(u, int(ups.get(u.id, 0)))
					if c >= 0 and c < best_c and (u.id != "start" or rebuilds >= 2) and u.id != "away":
						best_c = c
						best_u = u
				if not best_u.is_empty() and ks >= best_c:
					ks -= best_c
					ups[best_u.id] = int(ups.get(best_u.id, 0)) + 1
					bought = true
			setup.call(1, true)
			continue
		var cheapest := ""
		var cheap_c := INF
		for id in pads + heroes:
			var c := _cost(id, int(levels.get(id, 0)))
			if c < cheap_c:
				cheap_c = c
				cheapest = id
		for kind in ["tower", "hero"]:
			var costs: Array = C.pad_costs if kind == "tower" else C.hero_costs
			var have: Array = pads if kind == "tower" else heroes
			if have.size() < costs.size() and float(costs[have.size()]) <= gold and float(costs[have.size()]) < cheap_c * 4.0:
				var tier := int((C.pad_tiers if kind == "tower" else C.hero_tiers)[have.size()])
				var pool: Array = []
				for d in (B.towers if kind == "tower" else B.heroes):
					if int(d.tier) == tier and not pads.has(d.id) and not heroes.has(d.id) and d.get("atk", 0) > 0 and (not have.is_empty() or not d.has("heal")):
						pool.append(d.id)
				var picks := OS.get_environment("EV_PICKS").split(",", false)
				var wanted := pool.filter(func(id): return picks.has(str(id)))
				if not wanted.is_empty():
					pool = wanted
				if not pool.is_empty():
					gold -= float(costs[have.size()])
					var pick: String = pool[rng.randi() % pool.size()]
					have.append(pick)
					levels[pick] = maxi(0, 5 * int(ups.get("start", 0)) - 1)
					changed = true
		while true:
			cheapest = ""
			cheap_c = INF
			for id in pads + heroes + fire:
				if id.begins_with("fire_") and Camp.maxed(C, id, int(levels.get(id, 0))):
					continue
				var lid := _def(B.towers, id)
				if not lid.is_empty() and bool(BattleSim.leveled(B, lid, int(levels.get(id, 0)), type == "hunt").maxed):
					continue  # drum / frost at their cap: the game shows Max
				var c := _cost(id, int(levels.get(id, 0)))
				if c < cheap_c:
					cheap_c = c
					cheapest = id
			for u in C.get("hunt", {}).get("upgrades", []):
				var uc := HuntBattle.up_cost(C.hunt, u.id, int(hups.get(u.id, 0)))
				if uc >= 0.0 and uc < cheap_c:
					cheap_c = uc
					cheapest = "hunt:" + str(u.id)
			if cheapest == "" or cheap_c > gold:
				break
			gold -= cheap_c
			if cheapest.begins_with("hunt:"):
				var hid := cheapest.trim_prefix("hunt:")
				hups[hid] = int(hups.get(hid, 0)) + 1
				changed = true
				continue
			levels[cheapest] = int(levels.get(cheapest, 0)) + 1
			changed = true
		if changed:
			setup.call(s.map_index, false)
	marks.append("end:L%d" % (best / 100))
	return {"best": best, "marks": " ".join(marks), "rebuilds": rebuilds, "first": first_reb, "falls": str(falls), "hups": hups, "picks": ",".join((pads + heroes).map(func(id): return "%s %d" % [id, int(levels.get(id, 0))])), "ks_total": ks_total, "pads": pads.size(), "heroes": heroes.size(), "pay": " ".join(pay), "gold_h": gold_total / (minutes / 60.0)}
