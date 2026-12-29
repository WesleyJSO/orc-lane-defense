extends SceneTree
## Headless logic tests. Run from /game:
##   godot --headless --script res://tests/run_tests.gd
## Exits with code 1 if any check fails.

var fails := 0
var checks := 0
var _last := 0


func _init() -> void:
	var B: Dictionary = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	test_balance(B)
	_time("test_balance")
	test_fx(B)
	_time("test_fx")
	test_terrain(B)
	_time("test_terrain")
	test_battle(B)
	_time("test_battle")
	test_powers(B)
	_time("test_powers")
	test_stars(B)
	_time("test_stars")
	test_tower_stars(B)
	_time("test_tower_stars")
	test_event_stars(B)
	_time("test_event_stars")
	test_hero_balance(B)
	_time("test_hero_balance")
	test_seek(B)
	_time("test_seek")
	test_other_road(B)
	_time("test_other_road")
	test_keeps_road(B)
	_time("test_keeps_road")
	test_heroes_rest(B)
	_time("test_heroes_rest")
	test_tower_by_road(B)
	_time("test_tower_by_road")
	test_map_end(B)
	_time("test_map_end")
	test_orcs(B)
	_time("test_orcs")
	test_no_jumps(B)
	_time("test_no_jumps")
	test_castle_chase(B)
	_time("test_castle_chase")
	test_castle_around_divider(B)
	_time("test_castle_around_divider")
	test_hunt(B)
	_time("test_hunt")
	test_layouts(B)
	_time("test_layouts")
	test_orc_jam(B)
	_time("test_orc_jam")
	test_road_torches(B)
	_time("test_road_torches")
	test_banner_spots(B)
	_time("test_banner_spots")
	test_looks(B)
	_time("test_looks")
	test_stages(B)
	_time("test_stages")
	test_melee(B)
	_time("test_melee")
	test_unlocks(B)
	_time("test_unlocks")
	test_events(B)
	_time("test_events")
	test_warlord_hunt(B)
	_time("test_warlord_hunt")
	test_i18n()
	_time("test_i18n")
	test_sage_and_weight(B)
	_time("test_sage_and_weight")
	test_tower_gap(B)
	_time("test_tower_gap")
	test_spawn_hidden(B)
	_time("test_spawn_hidden")
	test_level_gains(B)
	_time("test_level_gains")
	test_single_shot(B)
	_time("test_single_shot")
	test_live_ranking()
	_time("test_live_ranking")
	test_healer_alone(B)
	_time("test_healer_alone")
	test_camp(B)
	_time("test_camp")
	test_castle_scaling(B)
	_time("test_castle_scaling")
	test_real_speed(B)
	_time("test_real_speed")
	test_orc_zones(B)
	_time("test_orc_zones")
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## The slow tests, with their seconds.
func _time(what: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _last > 10000:
		print("TIME %s %d s" % [what, (now - _last) / 1000])
	_last = now


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		push_error("FAIL: " + what)
		print("FAIL: ", what)


## The battle runs at its real speed whatever the frame rate (15 fps = battery saver), also faster
## with the speed upgrades and while nobody looks; and what is shown never changes the battle.
func test_real_speed(B: Dictionary) -> void:
	for fps in [15, 24, 60, 120]:
		for speed in [1.0, 1.2, 2.0]:
			var s := BattleSim.new(B, 5)
			s.start_map(2)
			var steps := 0
			for i in fps * 4:
				steps += s.advance(1.0 / fps, speed, fps != 15)
			ok(absf(steps * BattleSim.STEP - 4.0 * speed) < 0.05, "real speed at %d fps x%.1f (%.2f s of %.2f)" % [fps, speed, steps * BattleSim.STEP, 4.0 * speed])
	var late := BattleSim.new(B, 5)
	late.start_map(2)
	ok(late.advance(5.0) <= 4, "a long stop is not caught up in one frame")
	# the same battle, one drawn at 120 fps and one never drawn: every unit ends at the same spot
	var a := BattleSim.new(B, 11)
	var b := BattleSim.new(B, 11)
	for s in [a, b]:
		s.unlocked_troops = ["militia", "archer"]
		s.start_map(2)
	var far := 0.0
	while a.spawned < 25:
		var x := {}
		for u in a.units:
			x[u.id] = Vector2(u.x, u.y)
		a.advance(BattleSim.STEP / 4.0)
		for u in a.units:
			if x.has(u.id):
				far = maxf(far, x[u.id].distance_to(Vector2(u.x, u.y)))
	a._real_places()
	while b.spawned < a.spawned:
		b.step(BattleSim.STEP)
	ok(a.units.size() == b.units.size() and range(a.units.size()).all(func(i): return absf(a.units[i].y - b.units[i].y) < 0.001 and absf(a.units[i].x - b.units[i].x) < 0.001), "drawing between the steps does not change the battle")
	ok(far < 0.12, "units move smoothly between steps (%.3f S at most in a quarter step)" % far)


func test_balance(B: Dictionary) -> void:
	ok(B.troops.size() == 10, "10 troops")
	ok(B.heroes.size() >= 3, "tier 1 heroes present")
	ok(B.towers.size() >= 3, "tier 1 towers present")


## The log for projectiles and deaths fills up, and never changes the battle.
func test_fx(B: Dictionary) -> void:
	var ends: Array = []
	for on in [false, true]:
		var s := BattleSim.new(B, 9)
		s.unlocked_troops = ["militia", "archer", "mage"]
		s.start_map(1)
		s.fx_on = on
		var seen := {}
		for i in 900:
			s.step(0.05)
			for e in s.fx:
				seen[e.k] = true
			s.fx.clear()
		ends.append([s.kills, s.units.size(), snappedf(s.gold_earned, 0.01)])
		ok((seen.has("shot") and seen.has("death")) == on, "shots and deaths are logged only for a view")
	ok(ends[0] == ends[1], "the log does not change the battle %s" % [ends])
	for id in BattleFx.SHOTS:
		ok((BattleFx.SHOTS[id][0] in ["bullet", "fireball"] or Art.meta().props.ids.has(BattleFx.SHOTS[id][0])) and BattleFx.IMPACT_TIME.has(BattleFx.SHOTS[id][4]), "projectile of " + id)


func test_terrain(B: Dictionary) -> void:
	var s := BattleSim.new(B, 1)
	for y in int(s.H):
		var r: Array = s.row(y)
		ok(r[1] - r[0] >= 8, "row %d walkable width >= 8" % y)
	ok(s.is_high(0.5, 20), "left edge is high ground")
	ok(not s.is_high(s.W / 2.0, 20), "lane centre is low ground")


func test_battle(B: Dictionary) -> void:
	# at the game's own step, over several battles: one battle hangs on luck (about 19 in 20 are won)
	var won := 0
	var s: BattleSim
	var gold := 0.0
	var peak := 0
	for sd in range(1, 11):
		s = BattleSim.new(B, sd)
		s.unlocked_troops = ["militia", "archer"]
		s.start_map(1)
		var t := 0.0
		while s.state == "running" and t < 900.0:
			s.step(BattleSim.STEP)
			gold += s.take_gold()
			peak = max(peak, s.units.size())
			t += BattleSim.STEP
		won += 1 if s.state == "cleared" else 0
		print("map 1: %s (%s) after %.0fs, kills %d / %d" % [s.state, s.end_reason, t, s.kills, s.kill_target])
	print("map 1: won %d/10, gold %.0f, peak units %d" % [won, gold, peak])
	ok(won >= 8, "a fresh army clears map 1")
	ok(gold > 0, "kills give gold")
	ok(peak > 40, "crowd builds up")
	for u in s.units:
		ok(not s.is_high(u.x, max(0.0, u.y)) or u.y < 0, "units stay on low ground")
		break


func _orc(s: BattleSim, x: float, y: float) -> Dictionary:
	var u: Dictionary = s._make_unit(B_orc(s), -1, x, y, 1.0)
	u.gold = 0.0
	s.units.append(u)
	return u


func B_orc(s: BattleSim) -> Dictionary:
	return s._orc_def("grunt")


func test_powers(B: Dictionary) -> void:
	ok(B.heroes.size() == 9, "9 heroes")
	ok(B.towers.size() == 9, "9 towers")
	var s := BattleSim.new(B, 3)
	s.state = "running"
	var a := _orc(s, 9, 10)
	var b := _orc(s, 10, 10)
	var c := _orc(s, 11, 10)
	s._build_grid()
	var hp: float = a.hp
	s._hit(a, 5.0, 0.0, 1, 2)
	ok(a.hp == hp - 5.0, "direct hit")
	ok(b.hp < hp and c.hp < hp, "chain jumps to two more orcs")
	# spike post: its spikes reach far and hit up to ten orcs around it
	var sp := BattleSim.new(B, 3)
	sp.state = "running"
	var ring: Array = []
	for i in 14:
		var at := Vector2.from_angle(i * TAU / 14.0) * (3.0 + 0.15 * i)
		ring.append(_orc(sp, 12.0 + at.x, 20.0 + at.y))
	var full: float = ring[0].hp
	sp.towers = [{"def": _def(B.towers, "spike"), "x": 12.0, "y": 20.0, "r": 1.0, "t": 0.0, "tg": null}]
	sp.fx_on = true
	sp._build_grid()
	sp._towers(0.1, 0.0)
	ok(ring.filter(func(o): return o.hp < full).size() == 10 and ring[0].hp < full and ring[13].hp == full, "spikes hit the ten closest orcs")
	ok(sp.fx.size() == 1 and sp.fx[0].hits.size() == 10, "spikes are logged for drawing")
	# frost tower slows orcs in range, war drum hastes troops, oracle shields
	var frost: Dictionary = {}
	for t in B.towers:
		if t.id == "frost":
			frost = t
	s.towers = [{"def": frost, "x": 9.0, "y": 12.0, "r": 1.2, "t": 0.0, "tg": null}]
	s._auras()
	ok(a.slow > 0.3, "frost slows nearby orcs")
	var oracle: Dictionary = {}
	for h in B.heroes:
		if h.id == "oracle":
			oracle = h
	var me: Dictionary = s._make_unit(s._troop_def("militia"), 1, 9, 14, 1.0)
	var o: Dictionary = s._make_unit(oracle, 1, 9.5, 14.5, 1.0)
	s.units.append_array([me, o])
	s._build_grid()
	s._auras()
	ok(me.shield > 0.2, "oracle shields nearby troops")
	var before: float = me.hp
	s._hit(me, 10.0, 0.0, -1)
	ok(me.hp > before - 10.0, "shield reduces damage")
	# attack-speed bonuses add up for troops (Wesley, 2026-12-25), up to haste_cap
	var drum_d: Dictionary = {}
	for t in B.towers:
		if t.id == "drum":
			drum_d = t
	var sage_d: Dictionary = {}
	for h in B.heroes:
		if h.id == "sage":
			sage_d = h
	var sg: Dictionary = s._make_unit(sage_d, 1, 9.2, 14.2, 1.0)
	s.units.append(sg)
	s.towers = [{"def": drum_d, "x": 9.0, "y": 13.0, "r": 1.2, "t": 0.0, "tg": null},
		{"def": drum_d, "x": 9.5, "y": 13.0, "r": 1.2, "t": 0.0, "tg": null}]
	s._build_grid()
	s._auras()
	ok(absf(me.haste - (2.0 * float(drum_d.haste) + float(sage_d.haste))) < 1e-4, "two drums and the Sage add up their attack speed")
	for i in 20:
		s.towers.append({"def": drum_d, "x": 9.0, "y": 13.5, "r": 1.2, "t": 0.0, "tg": null})
	s._auras()
	ok(absf(me.haste - BattleSim.haste_cap(B)) < 1e-4, "attack speed bonuses stop at haste_cap")
	me.shield = 0.3
	me.hp = me.maxhp * 0.5
	var marks: Dictionary = BuffLook.all(s)[str(me.def.id)]
	var live := BuffLook.applied({"damage": 10.0, "life": 50.0, "attackspeed": 2.0}, marks)
	ok(absf(live.attackspeed - 2.0 * (1.0 + me.haste)) < 1e-4 and live.damage == 10.0, "a card shows the attack speed the battle uses")
	ok(live.life == 50.0 and is_equal_approx(marks.life.guard, 0.3) and not marks.has("damage"), "less damage taken colours the life and keeps its number")
	me.hp = me.maxhp * 1.2
	ok(is_equal_approx(BuffLook.applied({"life": 50.0}, BuffLook.all(s)[str(me.def.id)]).life, 60.0), "the Oracle's extra life is in the number")


## Hero stars: caps, Sigil costs, owned bonus, and every star-5 ability fires in a battle.
func test_stars(B: Dictionary) -> void:
	ok(HeroPowers.level_cap(B, true, 0) == 10 and HeroPowers.level_cap(B, true, 1) == 18 and HeroPowers.level_cap(B, true, 5) == 50, "hero caps 10..50")
	ok([0, 1, 5].map(func(st): return HeroPowers.level_cap(B, false, st)) == [30, 34, 50], "tower caps 30..50")
	ok(HeroPowers.star_cost(B, 1, 0) == 5 and HeroPowers.star_cost(B, 2, 0) == 8 and HeroPowers.star_cost(B, 3, 4) == 160 and HeroPowers.star_cost(B, 1, 5) == -1, "star costs by tier")
	var total := 0
	for k in 5:
		total += HeroPowers.star_cost(B, 1, k)
	ok(total == 155, "a tier 1 hero to 5 stars costs 155 Sigils")
	ok(is_equal_approx(HeroPowers.owned_bonus(B, 0), 0.05) and is_equal_approx(HeroPowers.owned_bonus(B, 5), 0.5), "owned bonus +5%..+50%")
	var all: Array = B.heroes + [B.stars.warden]
	for h in all:
		var p: Dictionary = HeroPowers.spec(B, h.id)
		ok(p.has("p2") and p.has("p4"), "%s has star passives" % h.id)
		for stars in [0, 5]:
			var s := BattleSim.new(B, 11)
			s.unlocked_troops = ["militia", "archer", "swordsman"]
			s.troop_levels = {"militia": 20, "archer": 20, "swordsman": 20}
			s.heroes = [h]
			s.hero_stars = {h.id: stars}
			s.force_layout = BattleSim.LANE
			s.start_map(1)
			s.fx_on = true
			var drawn := {}  # abilities HeroFx gets to draw
			var hero: Dictionary = {}
			var banner := false
			var t := 0.0
			while s.state == "running" and t < 120.0:
				s.step(0.05)
				t += 0.05
				banner = banner or not s.banners.is_empty()
				for e in s.fx:
					if e.k == "power":
						drawn[e.hero] = true
				s.fx.clear()
				for u in s.units:
					if u.hero:
						hero = u
			var casts := int(hero.get("casts", 0)) if not hero.is_empty() else 0
			if stars == 0:
				ok(casts == 0, "%s has no ability at 0 stars" % h.id)
			else:
				ok(casts > 0, "%s uses its star ability (%d times)" % [h.id, casts])
				if h.id != "warden":
					ok(drawn.has(h.id), "%s's ability is drawn" % h.id)
				else:
					ok(banner, "the Warden plants banners")


## One tower with stars in the single lane against a crowd that does not move.
func _tower_fight(B: Dictionary, id: String, stars: int, secs: float, crowd := 14) -> Dictionary:
	var s := BattleSim.new(B, 21)
	s.unlocked_troops = []
	s.tower_defs = [_def(B.towers, id)]
	s.tower_stars = {id: stars}
	s.force_layout = BattleSim.LANE
	s.start_map(1)
	s.layout = {"clear": [[s.row(18)[0] - 2.0, 18.0]]}
	s.place_towers()
	s.layout = {}
	s.fx_on = true
	s.units.clear()
	var t: Dictionary = s.towers[0]
	for i in crowd:
		var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, clampf(t.x + (i % 5 - 2) * 0.9, 1.0, s.W - 1.0), t.y - 1.5 - 0.9 * (i / 5), 1.0)
		o.hp = 1e6
		o.maxhp = 1e6
		o.spd = 0.0
		o.gold = 0.0
		s.units.append(o)
	var friend: Dictionary = s._make_unit(_def(B.troops, "militia"), 1, t.x, t.y + 1.0, 1e5)
	friend.atk = 0.0   # only the tower hurts, or the friend decides the comparison
	s.units.append(friend)
	var orcs: Array = s.units.filter(func(u): return u.team < 0)
	var out := {"casts": 0, "zones": {}, "stun": 0.0, "push": false, "rally": 0.0, "events": [], "sim": s, "ice": 0.0}
	for i in int(secs / 0.05):
		s.step(0.05)
		for z in s.zones:
			out.zones[z.k] = maxi(int(out.zones.get(z.k, 0)), s.zones.filter(func(q): return q.k == z.k).size())
		for o in orcs:
			out.stun = maxf(out.stun, float(o.get("stun", 0.0)))
			out.ice = maxf(out.ice, float(o.get("ice", 0.0)))
			out.push = out.push or float(o.get("push_t", 0.0)) > 0.0
		out.rally = maxf(out.rally, float(friend.get("bd", 0.0)))
		for e in s.fx:
			if e.k == "power":
				out.events.append(e)
		s.fx.clear()
	out.lost = orcs.reduce(func(a, o): return a + 1e6 - float(o.hp), 0.0)
	return out


## Tower stars: passives, level cap, owned bonus, and what each ability does star by star.
func test_tower_stars(B: Dictionary) -> void:
	ok(is_equal_approx(HeroPowers.tower_owned(B, 0), 0.02) and is_equal_approx(HeroPowers.tower_owned(B, 5), 0.12), "tower owned bonus +2%..+12%")
	for d in B.towers:
		var p := HeroPowers.spec(B, d.id)
		ok(p.has("p2") and p.has("p4") and p.has("cd"), "%s has an ability and two passives" % d.id)
		var one: Dictionary = BattleSim.leveled(B, d, 1)
		ok(TowerPowers.starred(B, one, 1) == one, "%s: star 1 changes no number" % d.id)
		var two := TowerPowers.starred(B, one, 2)
		var four := TowerPowers.starred(B, one, 4)
		ok(two != one and four != two, "%s: stars 2 and 4 change its numbers" % d.id)
		ok(TowerPowers.starred(B, one, 2, true) != one, "%s: star 2 helps in the Hunt too" % d.id)
		var none := _tower_fight(B, d.id, 0, 20.0)
		ok(none.events.is_empty() and none.zones.is_empty(), "%s: no ability without stars" % d.id)
		var first := _tower_fight(B, d.id, 1, 20.0)
		ok(not first.events.is_empty() or not first.zones.is_empty(), "%s: star 1 brings the ability" % d.id)
		var full := _tower_fight(B, d.id, 5, 20.0)
		if d.atk > 0:
			ok(d.id == "frost" or first.lost > none.lost * 1.02, "%s: the ability hurts (%.0f -> %.0f)" % [d.id, none.lost, first.lost])
			ok(full.lost > first.lost, "%s: five stars hurt more (%.0f -> %.0f)" % [d.id, first.lost, full.lost])
		match String(d.id):
			"arrow":
				ok(first.events[0].hits.size() == mini(int(p.count), 14) and first.events[0].behind.is_empty(), "fan: one arrow for each orc")
				ok(full.events[0].behind.any(func(b): return b != null), "fan: goes through from star 3")
			"spike":
				ok(first.zones.spikes == 1 and full.zones.spikes >= 1, "spike floor under the orcs")
			"drum":
				ok(is_equal_approx(first.rally, float(p.buff)) and not first.push and full.push, "war call: +%d%% damage, a push from star 3" % int(p.buff * 100))
			"ballista":
				ok(first.stun == 0.0 and full.stun > 0.0, "spear pins from star 3")
			"catapult":
				ok(first.zones.rock == 1 and full.zones.rock == int(p.split5), "rock splits with star 5")
			"frost":
				ok(absf(first.ice - float(p.stun)) < 0.1, "blizzard freezes %.1f s" % first.ice)
			"cannon":
				ok(first.events[0].pts.size() == int(p.count) and full.events[0].pts.size() == int(p.count5) and not first.push and full.push, "bomb: small ones and a push")
			"fire":
				ok(first.zones.fire == 1, "wall of fire")
			"lightning":
				ok(first.stun == 0.0 and full.stun > 0.0, "electric wave paralyses from star 3")
	# a frozen orc that dies bursts and hurts the ones around
	var s: BattleSim = _tower_fight(B, "frost", 5, 0.1).sim
	var orcs: Array = s.units.filter(func(u): return u.team < 0)
	s.towers[0].pcd = 0.0
	s.step(0.05)
	orcs[1].hp = -1.0
	var was: float = orcs[2].hp
	s.fx.clear()
	s.step(0.05)
	ok(orcs[2].hp < was - 1e5 and s.fx.any(func(e): return e.k == "power" and e.tower == "shatter"), "a frozen orc bursts")
	# the bonus of owned towers
	var a := _tower_fight(B, "arrow", 0, 0.1)
	var before: float = a.sim.tower_hit(a.sim.towers[0], 0.0)
	a.sim.tower_owned = 0.5
	ok(is_equal_approx(a.sim.tower_hit(a.sim.towers[0], 0.0), before * 1.5), "owned towers make every tower stronger")


## Stars in the events: every ability is used in the three of them, with less strength, never in the dark.
func test_event_stars(B: Dictionary) -> void:
	for type in ["siege", "horde", "hunt"]:
		var cc: Dictionary = B.events.castle.duplicate(true)
		cc.merge(B.events[type], true)
		ok(cc.stars.ability < 1.0 and cc.stars.passive < 1.0, "%s: stars count less" % type)
		for i in 3:
			var used := {}
			var s := BattleSim.new(B, 6)
			s.tower_defs = B.towers.slice(i * 3, i * 3 + 3)
			s.tower_pads = [4, 5, 4]   # beside the road: the orcs of this fight never come down to the wall
			s.heroes = B.heroes.slice(i * 3, i * 3 + 3)
			for d in s.tower_defs:
				s.tower_levels[d.id] = 3
				s.tower_stars[d.id] = 5
			for d in s.heroes:
				s.hero_levels[d.id] = 3
				s.hero_stars[d.id] = 5
			s.start_castle(cc, 1 if type != "siege" else 20)   # enough orcs that they reach everyone
			ok(is_equal_approx(s.star_k("ability"), float(cc.stars.ability)), "%s: the event's factor" % type)
			s.fx_on = true
			var t := 0.0
			var dark := false
			while t < 120.0 and not used.has_all((s.tower_defs + s.heroes).map(func(d): return d.id)) and s.state == "running":
				s.gate_hp = s.gate_max
				for u in s.units:
					if u.team > 0 and t < 60.0:   # then they fall and the orcs reach the last towers
						u.hp = u.maxhp
				s.step(0.05)
				t += 0.05
				for e in s.fx:
					if e.k == "power":
						used[e.get("tower", e.get("hero"))] = true
						if type == "horde" and e.get("tower", "") in ["arrow", "lightning", "frost"]:
							dark = dark or e.hits.any(func(o): return o.hp > 0.0 and s._in_dark(o))
				for z in s.zones:
					used[{"spikes": "spike", "fire": "fire", "rock": "catapult"}[z.k]] = true
				s.fx.clear()
			for d in s.tower_defs + s.heroes:
				ok(used.has(d.id), "%s: %s uses its ability (%.0f s, level %d)" % [type, d.id, t, s.map_index])
			ok(not dark, "%s: no ability in the dark" % type)


## Heroes lean on the army: little life and attack of their own, a share of the troops' life and attack.
func test_hero_balance(B: Dictionary) -> void:
	var champ: Dictionary = _def(B.heroes, "champion")
	ok(float(champ.hp) < 200.0 and float(champ.get("hp_share", 0.0)) > 0.0 and float(champ.castle.hp) > 1000.0, "champion: small own life, army share; castle keeps its own numbers")
	var alone := BattleSim.new(B, 5)
	alone.unlocked_troops = []
	alone.heroes = [champ, _def(B.heroes, "warlord"), _def(B.heroes, "captain")]
	alone.hero_levels = {"champion": 10, "warlord": 10, "captain": 10}
	alone.start_map(10)
	var t := 0.0
	while alone.state == "running" and t < 240.0:
		alone.step(0.1)
		t += 0.1
	ok(alone.state != "cleared", "three heroes at level 10 cannot clear map 10 alone (%s, %d kills)" % [alone.state, alone.kills])
	var s := BattleSim.new(B, 5)
	s.unlocked_troops = ["militia", "archer", "swordsman"]
	s.troop_levels = {"militia": 10, "archer": 10, "swordsman": 10}
	s.heroes = [champ]
	s.start_map(2)
	var first := 0.0
	for i in 400:
		s.step(0.05)
		for u in s.units:
			if u.hero and first == 0.0:
				first = u.maxhp
	var later := 0.0
	for u in s.units:
		if u.hero:
			later = u.maxhp
	ok(later > first * 1.5, "hero life grows with the army (%.0f -> %.0f)" % [first, later])


## Troops go for orcs anywhere, even ones that got past them, before marching on.
func test_seek(B: Dictionary) -> void:
	var s := BattleSim.new(B, 6)
	s.unlocked_troops = []
	s.start_map(1)
	s.units.clear()
	var mid := s.W / 2.0
	var me: Dictionary = s._make_unit(s._troop_def("militia"), 1, s._lane_x({"x": mid, "r": 0.5}, 20.0), 20.0, 1.0)
	var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, s._lane_x({"x": mid, "r": 0.5}, 32.0), 32.0, 1.0)
	o.gold = 0.0
	o.spd = 0.0
	s.units.append_array([me, o])
	var d0: float = Vector2(o.x - me.x, o.y - me.y).length()
	for i in 60:
		s._build_grid()
		s._measure_routes()
		s._act(me, 0.05, 0.0)
		s._clamp(me)
	var d1: float = Vector2(o.x - me.x, o.y - me.y).length()
	ok(d1 < d0 - 1.0, "a troop walks back to an orc behind it (%.1f -> %.1f S)" % [d0, d1])


## An orc on the next road, level with a troop: it walks around to it, and does not turn back and forth.
func test_other_road(B: Dictionary) -> void:
	for dy in [-0.3, 0.0, 0.3, 1.5]:
		var s := BattleSim.new(B, 6)
		s.force_layout = _layout_at("deserto1")   # two roads side by side
		s.start_map(2)
		s.units.clear()
		var me: Dictionary = s._make_unit(s._troop_def("militia"), 1, 7.8, 24.0, 1.0)
		var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, 26.2, 24.0 + dy, 1.0)
		me.route = 0
		o.route = 1
		o.hp = 1e9
		s.units.append_array([me, o])
		var turns := 0
		var last := 0.0
		var t := 0.0
		while me.tg == null and me.y > 1.0 and t < 60.0:
			t += BattleSim.STEP
			me.px = me.x
			me.py = me.y
			s._path_due = true
			o.y = 24.0 + dy + 0.4 * sin(t * 3.0)   # it is pushed about in its crowd
			s._build_grid()
			s._measure_routes()
			s._act(me, BattleSim.STEP, 0.0)
			s._clamp(me)
			var vy: float = me.y - me.py
			if absf(vy) > 0.02:
				turns += 1 if vy * last < 0.0 else 0
				last = vy
		ok((me.tg != null if dy > 1.0 else me.tg != null or me.y <= 1.0) and turns <= 3, "a troop turns back for an orc that got past on the next road, or takes the gate (%.1f S lower: %.0f s, %d turns)" % [dy, t, turns])


## Where roads fork, a troop or hero stays on the road it chose until no orc is left there, however many
## closer ones walk on the other; only then it turns to them (Wesley, 2026-12-29).
func test_keeps_road(B: Dictionary) -> void:
	for id in ["militia", "archer", "captain"]:
		var s := BattleSim.new(B, 6)
		s.force_layout = _layout_at("deserto1")   # two roads side by side
		s.start_map(2)
		s.units.clear()
		var hero: bool = id == "captain"
		var me: Dictionary = s._make_unit(_def(B.heroes, id) if hero else s._troop_def(id), 1, 7.8, 28.0, 1.0)
		me.route = 0
		me.atk = 0.0
		me.hp = 1e9
		s.units.append(me)
		var mine: Dictionary = s._make_unit(s._orc_def("grunt"), -1, 7.8, 14.0, 1.0)
		mine.route = 0
		s.units.append(mine)
		for i in 6:
			var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, 25.0 + i % 3, 24.0 + 1.5 * i, 1.0)
			o.route = 1
			s.units.append(o)
		var walk := func(secs: float) -> int:
			var n := 0
			for i in int(secs / BattleSim.STEP):
				s._path_due = true
				s._build_grid()
				s._measure_routes()
				s._act(me, BattleSim.STEP, 0.0)
				s._clamp(me)
				n += 1 if me.route != 0 or me.x > 17.0 else 0
			return n
		ok(walk.call(15.0) == 0 and me.tg == mine, "%s: keeps its road while an orc is on it" % id)
		mine.hp = 0.0
		s.units.erase(mine)
		walk.call(40.0)
		ok(me.route == 1 and me.tg != null, "%s: road finished, it turns to the orcs that got past on the other" % id)


## Event heroes with nobody to fight stand still, also right after a new hero came.
func test_heroes_rest(B: Dictionary) -> void:
	var s := BattleSim.new(B, 4)
	s.heroes = [_def(B.heroes, "captain"), _def(B.heroes, "champion")]
	s.start_castle(B.events.castle, 1)
	s.spawn_timer = 1e9
	s.heroes = s.heroes + [_def(B.heroes, "chaplain")]
	s.castle_refresh()
	for i in 150:
		s.step(BattleSim.STEP)
	var moved := 0.0
	for i in 90:
		s.step(BattleSim.STEP)
		for u in s.units:
			moved += Vector2(u.vx, u.vy).length() * BattleSim.STEP
	ok(s.units.size() == 3 and moved < 0.05, "event heroes stand still at their places (%.2f S in 3 s)" % moved)


## Towers stand beside the road, and the ring of a drum or a Frost spire covers a good part of it.
func test_tower_by_road(B: Dictionary) -> void:
	var worst := 1e9
	var gap := 0.0
	for m in range(1, 91):
		for seed_v in 1:
			var s := BattleSim.new(B, 300 + seed_v)
			s.tower_defs = [_def(B.towers, "drum"), _def(B.towers, "frost"), _def(B.towers, "cannon")]
			s.start_map(m)
			for t in s.towers:
				var near := 99.0
				for y in int(B.lane.base_row):
					for x in int(s.W):
						if not s.is_high(x + 0.5, y + 0.5):
							near = minf(near, Vector2(x + 0.5 - t.x, y + 0.5 - t.y).length())
				gap = maxf(gap, near - float(t.r))
				if t.def.role == "s":
					worst = minf(worst, s._road_in(Vector2(t.x, t.y), float(t.def.range)) / (PI * pow(float(t.def.range), 2.0)))
	ok(gap < 2.4, "every tower stands beside the road (%.1f S from it at most)" % gap)
	ok(worst > 0.22, "auras cover the road (at least %.0f%% of the ring)" % (worst * 100.0))


## New troops and heroes come in below the screen edge on every layout, and can walk up.
func test_spawn_hidden(B: Dictionary) -> void:
	var edge := float(B.lane.h) - float(B.lane.hidden_rows)
	var worst := -99.0
	var climbed := true
	for m in range(1, 91):
		var s := BattleSim.new(B, 7)
		s.unlocked_troops = ["militia"]
		s.troop_levels = {"militia": 5}
		s.start_map(m)
		s._spawn_troop("militia")
		var u: Dictionary = s.units[-1]
		worst = maxf(worst, edge - float(u.y))
		var y0: float = u.y
		for i in 60:
			s.step(0.05)
		climbed = climbed and (u.hp <= 0.0 or float(u.y) < y0 - 1.0)
	ok(worst < 0.0, "troops start out of sight below the screen edge (worst %.1f S inside)" % worst)
	ok(climbed, "troops walk up into view on every map")


## Towers land at random but never right next to each other, on every map layout.
func test_tower_gap(B: Dictionary) -> void:
	var worst := 99.0
	for m in range(1, 91):
		for seed_v in 2:
			var s := BattleSim.new(B, 100 + seed_v)
			s.tower_defs = [_def(B.towers, "arrow"), _def(B.towers, "cannon"), _def(B.towers, "fire")]
			s.start_map(m)
			for i in s.towers.size():
				for j in range(i + 1, s.towers.size()):
					worst = minf(worst, Vector2(s.towers[i].x, s.towers[i].y).distance_to(Vector2(s.towers[j].x, s.towers[j].y)))
	ok(worst >= 6.0, "towers stand apart on every map (closest pair %.1f S)" % worst)


## The Sage throws bolts that hurt orcs, and a crowd of orcs can't shove a hero back.
func test_sage_and_weight(B: Dictionary) -> void:
	var s := BattleSim.new(B, 6)
	s.unlocked_troops = []
	s.start_map(1)
	s.units.clear()
	var mid := s.W / 2.0
	var sage: Dictionary = s._make_unit(B.heroes.filter(func(h): return h.id == "sage")[0], 1, mid, 20.0, 1.0)
	sage.hero = true
	var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, mid, 17.0, 1.0)
	o.spd = 0.0
	o.atk = 0.0
	s.units.append_array([sage, o])
	var hp0: float = o.hp
	for i in 80:
		s._build_grid()
		s._act(sage, 0.05, 10.0)
	ok(o.hp < hp0, "the Sage's bolts hurt orcs (%.1f -> %.1f)" % [hp0, o.hp])
	s.units.clear()
	var hero: Dictionary = s._make_unit(s._troop_def("militia"), 1, mid, 20.0, 1.0)
	hero.hero = true
	s.units.append(hero)
	for i in 8:
		var g: Dictionary = s._make_unit(s._orc_def("brute"), -1, mid + (i % 3 - 1) * 0.4, 19.4 - i * 0.1, 1.0)
		s.units.append(g)
	var y0: float = hero.y
	for i in 20:
		s._build_grid()
		s._separate()
	ok(absf(hero.y - y0) < 0.05, "a hero holds its ground against a crowd of orcs (moved %.2f S)" % absf(hero.y - y0))


## Every special orc does its own thing.
func test_orcs(B: Dictionary) -> void:
	ok(B.orcs.size() == 10, "10 kinds of orcs")
	var s := BattleSim.new(B, 6)
	s.start_map(1)
	s.units.clear()
	var x := s.W / 2.0
	var hurt := func(id: String, shot: bool, splash := 0.0) -> float:
		var o: Dictionary = s._make_unit(s._orc_def(id), -1, x, 20.0, 1.0)
		s.units = [o]
		s._build_grid()
		s._hit(o, 2.0, splash, 1, 0, shot)
		return o.maxhp - o.hp
	ok(hurt.call("shield_orc", true) < 1.0 and hurt.call("shield_orc", false) > 1.9 and hurt.call("shield_orc", true, 1.0) > 1.9, "the shield stops shots only")
	var foe: Dictionary = s._make_unit(_def(B.heroes, "captain"), 1, x, 21.0, 100.0)
	var bomb: Dictionary = s._make_unit(s._orc_def("bomber"), -1, x, 20.4, 1.0)
	s.units = [foe, bomb]
	s._build_grid()
	s._strike(bomb, foe, bomb.atk)
	ok(bomb.hp <= 0.0 and foe.hp < foe.maxhp, "a bomber dies with its bomb")
	var wolf: Dictionary = s._make_unit(s._orc_def("wolf_rider"), -1, x, 20.4, 1.0)
	var h0: float = foe.hp
	s._strike(wolf, foe, 1.0)
	var h1: float = foe.hp
	s._strike(wolf, foe, 1.0)
	ok(is_equal_approx(h0 - h1, 3.0) and is_equal_approx(h1 - foe.hp, 1.0), "a wolf rider's first hit is the strong one")
	var sham: Dictionary = s._make_unit(s._orc_def("shaman"), -1, x, 18.0, 1.0)
	var drum: Dictionary = s._make_unit(s._orc_def("drummer"), -1, x + 1.0, 18.0, 1.0)
	var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, x, 19.0, 1.0)
	o.hp *= 0.5
	sham.t = 0.0
	s.units = [foe, sham, drum, o]
	s._build_grid()
	s._auras()
	ok(o.haste > 0.0 and foe.haste == 0.0, "a drummer speeds up orcs only")
	s._support(sham, 0.1)
	ok(o.hp > o.maxhp * 0.5, "a shaman heals orcs")
	ok(float(o.get("healed", 0.0)) > 0.0, "healing is noted for the green circle")
	o.hp = o.maxhp * 1.2  # extra life from the Oracle
	o.healed = 0.0
	BattleSim.heal(o, 0.5)
	ok(is_equal_approx(o.hp, o.maxhp * 1.2) and o.healed == 0.0, "healing keeps extra life and shows nothing at full life")


## In the lane and the castle nobody jumps sideways: orcs walk around the corners.
func test_no_jumps(B: Dictionary) -> void:
	for castle in [false, true]:
		var s := BattleSim.new(B, 8)
		if castle:
			s.start_castle(B.events.castle, 1)
		else:
			s.force_layout = BattleSim.LANE
			s.start_map(1)
		var far := 0.0
		for def in B.orcs:
			for x in [1.2, s.W / 2.0, s.W - 1.2]:
				var o: Dictionary = s._make_unit(def, -1, x, 0.2, 1.0)
				var t := 0
				while o.y < 26.0 and t < 2000:
					o.px = o.x
					o.py = o.y
					if castle:
						s._castle_walk(o, 0.034)
					else:
						s._march(o, o.spd * 0.034)
					s._clamp(o)
					far = maxf(far, Vector2(o.x - o.px, o.y - o.py).length() - o.spd * 0.034)
					t += 1
				ok(t < 2000, "%s gets down the road from x %.1f (castle %s)" % [def.id, x, castle])
		# tile roads (the castle's three gates) nudge units off the corners a bit more than the single lane
		ok(far < (0.4 if not s.routes.is_empty() else 0.2), "nobody jumps (%.2f S, castle %s)" % [far, castle])


## In the castle a hero leaves the gate for an archer that is far out of its reach.
func test_castle_chase(B: Dictionary) -> void:
	for id in ["captain", "champion", "ranger"]:
		var s := BattleSim.new(B, 7)
		s.start_castle(B.events.castle, 1)
		s.units.clear()
		var h: Dictionary = s._make_unit(_def(B.heroes, id), 1, s.W / 2.0, float(B.events.castle.hero_row), 1.0)
		h.home_x = h.x
		h.hp = 1e6
		var o: Dictionary = s._make_unit(s._orc_def("orc_archer"), -1, s.W / 2.0, float(B.events.castle.hero_top) + 3.0, 1.0)
		o.spd = 0.0
		s.units.append_array([h, o])
		var t := 0.0
		while t < 60.0 and o.hp == o.maxhp:
			s._build_grid()
			s._castle_act(h, 0.05)
			s._clamp(h)
			t += 0.05
		ok(o.hp < o.maxhp, "%s goes for a far archer (%.0f s)" % [id, t])
		# but it doesn't climb to the orc gate: an orc above hero_top is left for later
		o.y = float(B.events.castle.hero_top) - 4.0
		o.hp = o.maxhp
		h.prey = null
		h.look = 0.0
		var hy: float = h.y
		for i in 100:
			s._build_grid()
			s._castle_act(h, 0.05)
			s._clamp(h)
		ok(h.y > float(B.events.castle.hero_top) - 1.0, "%s stays on the lower road (y %.1f, was %.1f)" % [id, h.y, hy])


## Castle: an arrow or a bullet stops at the first small orc; a sword still cuts through (Wesley, 2026-12-23).
func test_single_shot(B: Dictionary) -> void:
	var dead := {}
	for shot in [true, false]:
		var s := BattleSim.new(B, 7)
		s.start_castle(B.events.castle, 1)
		s.units.clear()
		var os: Array = []
		for i in 3:
			var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, s.W / 2.0 + i * 0.3, 20.0, 1.0)
			o.shield = 0.0
			os.append(o)
		s.units.append_array(os)
		s._build_grid()
		s._hit(os[0], float(os[0].hp) * 10.0, 0.0, 1, 0, shot)
		dead[shot] = os.filter(func(o): return o.hp <= 0).size()
	ok(dead[true] == 1 and dead[false] > 1, "castle: a shot kills one orc, a melee hit carries on (%s)" % dead)
	ok(float(B.events.castle.get("shot_haste", 1.0)) > 1.0, "castle single shots fire faster")
	# main game: an Archer with many diamond ranks still hits one orc (the area rank gives attack speed)
	var m := BattleSim.new(B, 7)
	m.troop_ranks = {"archer": 20, "mage": 20}
	m.start_map(1)
	m.units.clear()
	m._spawn_troop("archer")
	m._spawn_troop("mage")
	var ar: Dictionary = m.units[0]
	var mg: Dictionary = m.units[1]
	ok(float(ar.area) == 0.0 and float(mg.area) > 0.0 and float(ar.cd) < float(_def(B.troops, "archer").cd), "archer ranks: no area, faster shots; mage keeps its area (%.2f, %.2f)" % [ar.area, mg.area])
	var grp: Array = []
	for i in 3:
		var o: Dictionary = m._make_unit(m._orc_def("grunt"), -1, 10.0 + i * 0.3, 20.0, 1.0)
		o.shield = 0.0
		o.hp = 1e5
		o.maxhp = 1e5
		grp.append(o)
	m.units.append_array(grp)
	m._build_grid()
	m._hit(grp[0], 100.0, maxf(float(ar.def.get("splash", 0.0)), float(ar.area)), 1, 0, true)
	ok(grp[1].hp == grp[1].maxhp and grp[2].hp == grp[2].maxhp and grp[0].hp < grp[0].maxhp, "main game: an arrow hurts only the orc it hits")


## A castle with only a healer (Chaplain or Oracle) still kills orcs, slowly (Wesley, 2026-12-23).
## Wesley 2026-12-24: the gate gets life only from the Crest upgrade; +10 orcs every 10 levels.
func test_castle_scaling(B: Dictionary) -> void:
	var cc: Dictionary = B.events.castle.duplicate()
	cc.merge(B.events.siege, true)
	var s := BattleSim.new(B, 3)
	s.cc = cc
	s.tower_defs = []
	s.tower_pads = []
	s.heroes = []
	s.hero_levels = {}
	s.start_castle(cc, 1)
	var g1 := s.gate_max
	s.start_castle(cc, 40)
	ok(is_equal_approx(s.gate_max, g1), "castle: gate life does not grow with the level (%s / %s)" % [g1, s.gate_max])
	ok(s.kill_target_for(1) == 90 and s.kill_target_for(10) == 90 and s.kill_target_for(11) == 100 and s.kill_target_for(31) == 120, "castle: +10 orcs every 10 levels (%d %d %d)" % [s.kill_target_for(1), s.kill_target_for(11), s.kill_target_for(31)])
	cc["gate_bonus"] = 0.4
	s.start_castle(cc, 40)
	ok(s.gate_max > g1 * 1.3, "castle: the Crest gate upgrade still adds life")


func test_healer_alone(B: Dictionary) -> void:
	for id in ["chaplain", "oracle"]:
		var cc: Dictionary = B.events.castle.duplicate()
		cc.merge(B.events.siege, true)
		var s := BattleSim.new(B, 3)
		s.cc = cc
		s.tower_defs = []
		s.tower_pads = []
		s.heroes = [_def(B.heroes, id)]
		s.hero_levels = {id: 0}
		s.start_castle(cc, 1)
		var t := 0.0
		while s.state == "running" and t < 300.0:
			s.step(0.05)
			t += 0.05
		print("castle %s alone: %s, level %d, kills %d/%d after %.0f s" % [id, s.state, s.map_index, s.kills, s.kill_target, t])
		ok(s.kills > 0, "castle: a %s alone kills orcs" % id)


## Main game: orcs come out faster the further the army is, never more of them; events as before.
func test_orc_zones(B: Dictionary) -> void:
	var plain: Dictionary = B.duplicate(true)
	plain.map_orcs.zones = []
	# frozen troops in the middle of each zone, no fight: count the orcs that come out (map 2 has one
	# gate, map 5 two)
	var come := func(b: Dictionary, m: int, y: float, troops: int, secs: float) -> int:
		var s := BattleSim.new(b, 9)
		s.unlocked_troops = []
		s.start_map(m)
		for i in int(secs / BattleSim.STEP):
			s.units.clear()
			for k in troops:
				s.units.append(s._make_unit(s._troop_def("militia"), 1, s.W / 2.0, y, 1.0))
			s._spawn_orcs(BattleSim.STEP)
		return s.spawned
	for m in [2, 5]:
		var f := BattleSim.new(B, 9)
		f.start_map(m)
		var band := (f.H - float(f.field.get("hidden_rows", 0.0))) / 4.0
		var secs := 20.0
		var base: int = come.call(plain, m, band * 3.5, 3, secs)
		for z in 4:
			var want: float = base * (1.0 + [0.0, 0.1, 0.3, 0.6][z])
			var got: int = come.call(B, m, band * (3.5 - z), 3, secs)
			ok(absf(got - want) <= 1.0, "zones: map %d zone %d lets out %d orcs (%.1f expected)" % [m, z + 1, got, want])
			ok(come.call(plain, m, band * (3.5 - z), 3, secs) == base, "zones: without the zones the pace is the same everywhere")
		ok(come.call(B, m, band * 0.5, 2, secs) == base, "zones: two units ahead are not enough")
		ok(come.call(B, m, band * 0.5, 3, 300.0) == f.kill_target, "zones: map %d keeps its total of orcs" % m)
	ok(come.call(B, 1, 2.0, 3, 20.0) == come.call(plain, 1, 2.0, 3, 20.0), "zones: map 1 stays as it was")
	# pushed back: the pace goes back
	var s := BattleSim.new(B, 9)
	s.start_map(2)
	for k in 3:
		s.units.append(s._make_unit(s._troop_def("militia"), 1, s.W / 2.0, 2.0, 1.0))
	ok(is_equal_approx(s._zone_bonus(), 0.6), "zones: three units at the gates = zone 4")
	s.units[0].y = 40.0
	ok(is_equal_approx(s._zone_bonus(), 0.0), "zones: one falls back, so does the pace")
	# events: the same battle with and without the zones, orc by orc
	for type in ["siege", "horde"]:
		var runs: Array = []
		for b in [B, plain]:
			var cc: Dictionary = b.events.castle.duplicate(true)
			cc.merge(b.events[type], true)
			var e := BattleSim.new(b, 9)
			e.heroes = [_def(b.heroes, "captain"), _def(b.heroes, "ranger"), _def(b.heroes, "champion")]
			e.hero_levels = {"captain": 5, "ranger": 5, "champion": 5}
			e.start_castle(cc, 1)
			var log: Array = []
			for i in 40 * 30:
				e.step(BattleSim.STEP)
				log.append(e.spawned)
			runs.append(log)
			ok(e.spawned > 10 and e._orc_part == 0.0, "zones: no extra orcs in the %s" % type)
		ok(runs[0] == runs[1], "zones: the pace of the %s did not change" % type)


## Horde Night: light, torches, the bonfire that shrinks and grows back, the Great Flame, all sides.
func test_camp(B: Dictionary) -> void:
	var cc: Dictionary = B.events.castle.duplicate()
	cc.merge(B.events.horde, true)
	var c: Dictionary = cc.camp
	var mid := Vector2(float(c.x), float(c.y))
	var s := BattleSim.new(B, 5)
	s.start_castle(cc, 1)
	var orc := func(at: Vector2, id := "grunt") -> Dictionary:
		var o: Dictionary = s._make_unit(s._orc_def(id), -1, at.x, at.y, 1.0)
		s.units.append(o)
		return o
	# only lit orcs can be hit
	var near: Dictionary = orc.call(mid + Vector2(5.0, 0))
	var far: Dictionary = orc.call(mid + Vector2(-12.0, 0))
	near.tg = null
	s._build_grid()
	Camp._mark(s)
	ok(near.lit and not far.lit, "camp: the bonfire lights a small area at first")
	ok(s._find_target(mid.x - 10.0, mid.y, 1, 0.0, 6.0) == null, "camp: an orc in the dark can't be hit")
	s.camp.torches = [{"x": far.x, "y": far.y, "air": 0.0, "fly": 1.0, "left": 3.0}]
	Camp._mark(s)
	ok(s._find_target(mid.x - 10.0, mid.y, 1, 0.0, 6.0) != null, "camp: a torch makes it a target")
	# torches go by themselves to the orcs in the dark, one at first and more with levels
	s.camp.torches = []
	for i in 6:
		orc.call(Vector2(3.0, 5.0 + i * 4.5))
	Camp._mark(s)
	ok(Camp._throw(s) and s.camp.torches.size() == 1, "camp: one torch per throw at level 1")
	s.camp.torches = []
	s.tower_levels = {"fire_torches": 10}
	Camp._throw(s)
	ok(s.camp.torches.size() == 3, "camp: more torches with levels")
	_camp_dark(s, cc, mid, orc)
	# the light: less when hurt, back to the full reach after a few quiet seconds, more with levels
	s.units.clear()
	s.tower_levels = {}
	var full := Camp.light(s)
	Camp.hurt(s, s.gate_max * 0.5)
	ok(Camp.light(s) < full and Camp.light(s) >= float(c.light_min), "camp: a hit bonfire lights less")
	for i in 10:
		Camp.step(s, 0.1)
	ok(is_equal_approx(s.gate_hp, s.gate_max * 0.5), "camp: it does not grow back right after a hit")
	for i in 150:
		Camp.step(s, 0.1)
	ok(is_equal_approx(Camp.light(s), full), "camp: left alone it grows back to its full reach")
	s.tower_levels = {"fire_reach": 10}
	ok(Camp.light(s) > full + 1.0, "camp: reach levels light more")
	ok(Camp.maxed(cc, "fire_reach", 100) and Camp.maxed(cc, "fire_speed", 100) and not Camp.maxed(cc, "fire_torches", 500) and not Camp.maxed(cc, "fire_flame", 500), "camp: reach and speed end, More torches and the Great Flame never do")
	ok([0, 4, 5, 10, 20, 30, 40, 200].map(func(l): return int(Camp.value(cc, "fire_torches", l))) == [1, 1, 2, 3, 4, 5, 6, 6], "camp: another torch at levels 5, 10, 20, 30 and 40")
	# the Great Flame goes off by itself and burns what its ring passes, once
	s.tower_levels = {}
	for i in 8:
		var o: Dictionary = orc.call(mid + Vector2.from_angle(i * 0.7) * 5.0)
		o.hp = 1000.0
	s.camp.charge = 1.0
	for i in 40:
		Camp._great_flame(s, 0.05)
	ok(s.units.all(func(o): return is_equal_approx(o.hp, 1000.0 - float(c.flame_atk))) and s.camp.ring < 0.0 and s.camp.charge < 1.0, "camp: the Great Flame burns each orc once")
	# a real night: orcs from every side, it ends only when all are dead, then the next one starts
	var n := BattleSim.new(B, 9)
	n.tower_defs = [_def(B.towers, "arrow"), _def(B.towers, "spike"), _def(B.towers, "ballista")]
	n.tower_pads = [0, 3, 4]
	n.heroes = [_def(B.heroes, "captain")]
	n.tower_levels = {"arrow": 20, "spike": 20, "ballista": 20}
	n.hero_levels = {"captain": 20}
	n.start_castle(cc, 1)
	var sides := {}
	var t := 0.0
	var clean := true
	while n.map_index == 1 and n.state == "running" and t < 200.0:
		var alive := n.orcs_alive()
		n.step(0.05)
		t += 0.05
		for u in n.units:
			if u.team < 0:
				if u.y < 1.0: sides["top"] = true
				if u.y > n.H - 1.0: sides["bottom"] = true
				if u.x < 1.0: sides["left"] = true
				if u.x > n.W - 1.0: sides["right"] = true
				clean = clean and u.x >= -2.01 and u.x <= n.W + 2.01 and u.y >= -2.01 and u.y <= n.H + 2.01
		if n.map_index == 2:
			ok(n.orcs_alive() == 0 and alive > 0, "camp: a night ends when its last orc is dead")
	print("camp night 1: %.0f s, bonfire %.0f/%.0f" % [t, n.gate_hp, n.gate_max])
	ok(n.map_index == 2, "camp: good towers win night 1")
	ok(sides.size() == 4, "camp: orcs come from all four sides (%s)" % str(sides.keys()))
	ok(clean, "camp: nobody leaves the field")
	# nobody defends: the bonfire goes out
	var lost := BattleSim.new(B, 9)
	lost.start_castle(cc, 1)
	t = 0.0
	while lost.state == "running" and t < 300.0:
		lost.step(0.05)
		t += 0.05
	ok(lost.state == "failed", "camp: without defenders the bonfire goes out (%.0f s)" % t)


## The dark protects orcs from everything but a burn; heroes don't fight in it (Wesley, 2026-12-26).
func _camp_dark(s: BattleSim, cc: Dictionary, mid: Vector2, orc: Callable) -> void:
	s.tower_levels = {}
	s.units.clear()
	s.camp.torches = []
	var r: float = s.camp.light
	var a: Dictionary = orc.call(mid + Vector2(r - 0.2, 0))    # lit, the others next to it are not
	var b: Dictionary = orc.call(mid + Vector2(r + 0.6, 0))
	var c: Dictionary = orc.call(mid + Vector2(r + 0.6, 0.7))
	for o in [a, b, c]:
		o.hp = 100.0
		o.maxhp = 100.0
	s._build_grid()
	Camp._mark(s)
	ok(a.lit and not b.lit and not c.lit, "camp dark: one lit, two not")
	s._hit(a, 10.0, 3.0, 1)
	s._hit(a, 10.0, 0.0, 1, 3)
	s._carry(a, 50.0, 1)
	s._hit(b, 10.0, 0.0, 1)
	ok(is_equal_approx(a.hp, 80.0) and b.hp == 100.0 and c.hp == 100.0, "camp dark: no area, chain, carried or direct damage there")
	s.towers = [{"def": {"id": "x", "role": "s", "range": 5.0, "slow": 0.5, "atk": 0.0}, "x": a.x, "y": a.y, "tg": null}]
	s._auras()
	ok(a.slow > 0.0 and b.slow == 0.0, "camp dark: nothing slows an orc there")
	s.towers = []
	# a torch's light burns, and goes on for burn_s after the orc left it; torches don't add up
	s.camp.torches = [{"x": b.x + 3.6, "y": b.y, "air": 0.0, "fly": 1.0, "left": 9.0}, {"x": b.x + 3.6, "y": b.y, "air": 0.0, "fly": 1.0, "left": 9.0}]
	Camp._mark(s)
	ok(b.lit and b.burn > 0.0 and not a.has("burn"), "camp burn: a torch sets orcs on fire, the bonfire does not")
	for i in 20:
		Camp._mark(s)
		Camp._burn(s, 0.1)
	var one: float = 100.0 - b.hp
	ok(absf(one - 2.0 * float(cc.camp.burn)) < 0.15, "camp burn: %.2f in 2 s from two torches" % one)
	s.camp.torches = []
	for i in 60:
		Camp._mark(s)
		Camp._burn(s, 0.1)
	ok(not b.lit and absf(100.0 - b.hp - one - float(cc.camp.burn_s) * float(cc.camp.burn)) < 0.15, "camp burn: goes on %.0f s in the dark, then stops" % float(cc.camp.burn_s))
	ok(Camp.value(cc, "burn", 1) > float(cc.camp.burn) and is_equal_approx(Camp.value(cc, "burn", 25) * 20.0, Camp.value(cc, "fire_flame", 25)), "camp burn: grows with every level, 1/20 of the Great Flame")
	# a hero in the dark with an orc on it walks back to the light without a blow
	s.units.clear()
	s.heroes = [_def(s.B.heroes, "captain")]
	s._spawn_hero(s.heroes[0])
	var h: Dictionary = s.units[0]
	ok(Vector2(h.x, h.y).distance_to(mid) < 5.0 and Camp.lit(s, Vector2(h.x, h.y)), "camp: a hero waits near the fire, in the light")
	h.x = mid.x + r + 2.0
	h.y = mid.y
	h.maxhp = 1e9
	h.hp = 1e9
	var bad: Dictionary = orc.call(Vector2(h.x + 0.9, h.y))
	bad.hp = 1000.0
	bad.spd = 0.0
	var struck := false
	for i in 200:
		s._build_grid()
		Camp._mark(s)
		Camp.act(s, h, 0.05)
		struck = struck or h.tg != null
	ok(not struck and bad.hp == 1000.0 and Camp.lit(s, Vector2(h.x, h.y)), "camp: a hero in the dark goes back to the light and does not fight")
	bad.x = mid.x + r - 1.0
	for i in 200:
		s._build_grid()
		Camp._mark(s)
		Camp.act(s, h, 0.05)
	ok(bad.hp < 1000.0, "camp: it attacks the orc once that one is lit")
	s.heroes = []
	s.units.clear()


## Three-gate castle: a hero on the middle road reaches an archer shooting at it from a side road,
## around the divider (Wesley's 0.19.9 bug: the Captain stood under the divider's tip).
func test_castle_around_divider(B: Dictionary) -> void:
	var stuck := 0
	var tried := 0
	for side in [-1.0, 1.0]:
		for oy in [6.0, 9.0, 12.0, 14.0, 16.0]:
			for hp in [Vector2(9.0, 19.0), Vector2(9.0 + side * 1.6, 18.0), Vector2(9.0, 23.0)]:
				var s := BattleSim.new(B, 7)
				s.start_castle(B.events.castle, 1)
				s.units.clear()
				var r: Dictionary = s.routes[0 if side < 0 else 2]
				# the side road's x at height oy, on its line from the gate to the join
				var pts: Array = r.pts
				var ox: float = float(pts[0][0])
				for k in pts.size() - 1:
					var a: Array = pts[k]
					var b: Array = pts[k + 1]
					if oy >= float(a[1]) and oy <= float(b[1]) and float(b[1]) > float(a[1]):
						ox = lerpf(float(a[0]), float(b[0]), (oy - float(a[1])) / (float(b[1]) - float(a[1])))
				if s.is_high(ox, oy) or s.is_high(hp.x, hp.y):
					continue
				var h: Dictionary = s._make_unit(_def(B.heroes, "captain"), 1, hp.x, hp.y, 1.0)
				h.home_x = h.x
				h.hp = 1e6
				var o: Dictionary = s._make_unit(s._orc_def("orc_archer"), -1, ox, oy, 1.0)
				o.spd = 0.0
				o.tg = h   # it is shooting at the hero
				s.units.append_array([h, o])
				tried += 1
				var t := 0.0
				while t < 40.0 and o.hp == o.maxhp:
					s._build_grid()
					s._castle_act(h, 0.05)
					s._clamp(h)
					t += 0.05
				if o.hp == o.maxhp:
					stuck += 1
					print("  stuck: hero from (%.1f, %.1f) to archer at (%.1f, %.1f), ended at (%.1f, %.1f)" % [hp.x, hp.y, ox, oy, h.x, h.y])
	ok(tried >= 10 and stuck == 0, "castle hero reaches archers on the side roads, around the dividers (%d of %d stuck)" % [stuck, tried])


## Every level raises a tower's own thing (balance level_gains) up to its cap, and damage per
## hit, after its give-back, still never goes down from one level to the next, in both modes.
func test_level_gains(B: Dictionary) -> void:
	var c: Dictionary = B.events.castle
	var drops := []
	for d in B.towers:
		var prev_main := 0.0
		var prev_castle := 0.0
		for lv in 121:
			var ld := BattleSim.leveled(B, d, lv)
			var main_dmg := float(d.atk) * BattleSim.squad_mult(B, lv) * float(ld.dmg_k)
			var castle_dmg := float(d.atk) * BattleSim.castle_mult(c, lv) * float(ld.dmg_k)
			if float(d.atk) > 0.0 and (main_dmg < prev_main - 1e-6 or castle_dmg < prev_castle - 1e-6):
				drops.append("%s %d" % [d.id, lv])
			prev_main = main_dmg
			prev_castle = castle_dmg
	ok(drops.is_empty(), "a level never lowers tower damage per hit (%s)" % str(drops.slice(0, 5)))
	var arrow := _def(B.towers, "arrow")
	ok(float(BattleSim.leveled(B, arrow, 10).cd) < float(arrow.cd), "arrow levels attack faster")
	# Warlord Hunt: no range from levels, and nothing paid for it
	var balli: Dictionary = {}
	var drum_t: Dictionary = {}
	for d in B.towers:
		if d.id == "ballista":
			balli = d
		if d.id == "drum":
			drum_t = d
	var bh := BattleSim.leveled(B, balli, 20, true)
	ok(float(bh.range) == float(balli.range) and is_equal_approx(float(bh.dmg_k), float(bh.cd) / float(balli.cd)), "hunt: ballista keeps its range and pays damage only for its speed")
	ok(float(BattleSim.leveled(B, drum_t, 20, true).range) == float(drum_t.range) and BattleSim.leveled(B, drum_t, 50, true).maxed and not BattleSim.leveled(B, drum_t, 49, true).maxed, "hunt: drum grows only haste, Max at its cap")
	ok(is_equal_approx(float(BattleSim.leveled(B, arrow, 500).cd), float(arrow.cd) / 2.0), "arrow attack speed stops at its cap")
	ok(int(BattleSim.leveled(B, _def(B.towers, "spike"), 8).spikes) == int(_def(B.towers, "spike").spikes) + 2, "spike post gets more spikes")
	ok(float(BattleSim.leveled(B, _def(B.towers, "ballista"), 10).range) > float(_def(B.towers, "ballista").range), "ballista levels reach farther")
	ok(float(BattleSim.leveled(B, _def(B.towers, "catapult"), 10).splash) > 2.0, "catapult levels hit wider")
	ok(int(BattleSim.leveled(B, _def(B.towers, "lightning"), 20).chain) > 5, "lightning levels chain more orcs")
	var drum := _def(B.towers, "drum")
	var d1 := BattleSim.leveled(B, drum, 1)
	ok(float(d1.haste) > float(drum.haste) and float(d1.range) > float(drum.range), "War Drum level 1 already adds effect and reach")
	ok(not bool(BattleSim.leveled(B, drum, 49).maxed) and bool(BattleSim.leveled(B, drum, 50).maxed), "War Drum is Max at level 50")
	ok(not bool(BattleSim.leveled(B, arrow, 500).maxed), "towers that attack never hit Max (damage keeps growing)")
	ok(float(BattleSim.leveled(B, _def(B.towers, "frost"), 30).slow) > float(_def(B.towers, "frost").slow), "Ice Tower levels slow more")
	# numbers approved by Wesley, 2026-12-27
	var stuck := []
	for d in B.towers:
		var one := BattleSim.leveled(B, d, 1)
		if float(one.range) <= float(d.range) or (d.id != "drum" and float(one.cd) >= float(d.cd)):
			stuck.append(d.id)
	ok(stuck.is_empty(), "every tower gains range and every shooting tower speed from level 1 on (%s)" % str(stuck))
	var fr := _def(B.towers, "frost")
	ok(not BattleSim.leveled(B, fr, 500).maxed and is_equal_approx(1.0 / float(fr.cd), 1.0 / 1.8), "Ice Tower attacks 0.56 times a second and is never Max")
	var fs := BattleSim.new(B, 5)
	fs.start_map(1)
	fs.units.clear()
	for i in 4:
		var orc := fs._make_unit(_def(B.orcs, "grunt"), -1, 9.0 + i, 13.0, 100.0)
		fs.units.append(orc)
	fs.towers = [{"def": fr, "x": 9.0, "y": 12.0, "r": 1.2, "t": 0.0, "tg": null}]
	fs._build_grid()
	fs._towers(0.01, 0.0)
	ok(fs.units.filter(func(u): return u.hp < u.maxhp).size() == 3, "Ice Tower hits three orcs at a time")
	var sh := _def(B.heroes, "sharpshooter")
	ok(is_equal_approx(float(sh.cd) / float(BattleSim.leveled(B, sh, 30).cd), 1.3) and is_equal_approx(float(BattleSim.leveled(B, sh, 60).cd), float(sh.cd) / 1.3), "Sharpshooter: +1% speed per level, +30% at most")
	var rs := BattleSim.new(B, 1)
	ok(is_equal_approx(rs.orc_strength(39) / rs.orc_strength(38) * rs.crowd(39) / rs.crowd(38), float(B.scaling.map_strength) * float(B.scaling.late_strength)), "orc ramp stops at map 38")
	ok(float(BattleSim.leveled(B, _def(B.heroes, "chaplain"), 10).heal) > float(_def(B.heroes, "chaplain").heal), "Chaplain levels heal more")
	# in battle: a levelled drum hastes more, and a levelled arrow tower's shots come faster
	var s := BattleSim.new(B, 3)
	s.tower_defs = [arrow]
	s.tower_levels = {"arrow": 20}
	s.start_map(1)
	s.place_towers()
	ok(not s.towers.is_empty() and float(s.towers[0].def.cd) < float(arrow.cd), "battle towers use their level's numbers")
	s.tower_levels["arrow"] = 0
	s._level_towers()
	ok(is_equal_approx(float(s.towers[0].def.cd), float(arrow.cd)), "battle towers follow a level change")


## Orcs go for the closest troop or hero in sight, in the lane and in the castle.
func test_hunt(B: Dictionary) -> void:
	for castle in [false, true]:
		var s := BattleSim.new(B, 4)
		if castle:
			s.start_castle(B.events.castle, 1)
		else:
			s.start_map(1)
		s.units.clear()
		var mid := s.W / 2.0
		var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, mid - 2.0, 20.0, 1.0)
		var near: Dictionary = s._make_unit(_def(B.heroes, "captain"), 1, mid + 1.0, 21.0, 1.0)
		var far: Dictionary = s._make_unit(s._troop_def("militia"), 1, mid - 2.0, 24.8, 1.0)
		near.hero = true
		s.units.append_array([o, near, far])
		for u in [near, far]:
			u.spd = 0.0
			u.atk = 0.0
		var hp: float = near.hp
		o.look = 0.0
		for i in 60:
			s._build_grid()
			s._act(o, 0.05, 0.0)
		ok(near.hp < hp and far.hp == far.maxhp, "orc attacks the closest hero (castle %s)" % castle)


func test_map_end(B: Dictionary) -> void:
	var s := BattleSim.new(B, 5)
	ok(s.kill_target_for(1) == int(B.map_orcs.base), "map 1 kill target = base")
	ok(s.kill_target_for(10) > s.kill_target_for(1), "kill target grows within a level")
	ok(s.kill_target_for(11) > s.kill_target_for(1), "kill target grows per level")
	ok(s.kill_target_for(91) > 1000 and s.kill_target_for(191) > 3 * s.kill_target_for(91), "later levels have far more orcs")
	ok(s.orc_strength(91) > s.orc_strength(81), "orcs still get stronger every level")
	ok(s.spawn_interval_for(1) > s.spawn_interval_for(10), "orcs come denser on later maps")
	# reaching the kill target clears the map
	s.unlocked_troops = []
	s.start_map(1)
	s.kills = s.kill_target
	s.step(0.05)
	ok(s.state == "cleared" and s.end_reason == "kills", "kill target clears the map")
	# a troop at the top of the lane clears the map
	s.take_gold()
	s.take_win()
	s.force_layout = BattleSim.LANE
	s.start_map(1)
	var u: Dictionary = s._make_unit(s._troop_def("militia"), 1, s.W / 2.0, 0.2, 1.0)
	s.units.append(u)
	s.step(0.01)
	ok(s.state == "cleared" and s.end_reason == "top", "a troop reaching the top clears the map")
	# victory gold: the share of the level's gold, and all the orcs that were not defeated
	var share := float(B.win_bonus)
	var clear := float(B.map_clear_gold)
	var each := 0.0
	for def in B.orcs:   # map 1 has one kind of orc
		if def.weight > 0 and 1 >= def.from_map:
			each = float(def.gold)
	var w := s.take_win()
	var all := s.kill_target * each
	ok(absf(w[0] - all * (1.0 + share)) < 0.01 and absf(w[1] - w[0] - clear) < 0.01, "gates closed with every orc alive: all orcs pay, plus the bonus (%.1f of %.1f)" % [w[0], all])
	ok(s.take_win() == [0.0, 0.0], "victory gold is paid once")
	ok(absf(s.take_gold() - clear) < 0.01, "the bonus is not in the normal income")
	for m in [10, 37]:   # gold does not depend on how the map ends: defeated or left alive
		s.start_map(m)
		s.kills = s.kill_target - 1
		s.level_gold = 1000.0
		s.state = "cleared"
		s._map_won()
		var last := float(s._orc_def("warboss").gold) * s.orc_gold_mult(m) if m == 10 else 0.0
		w = s.take_win()
		ok(w[0] > 1000.0 * share and (m != 10 or absf(w[0] - last - (1000.0 + last) * share) < 0.01), "map %d: the last orc still pays (%.1f)" % [m, w[0]])
	s.take_gold()
	# escaped orcs cost base hp and are replaced
	s.start_map(1)
	var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, s.W / 2.0, s.H - 0.5, 1.0)
	o.gold = 0.0
	s.units.append(o)
	s.step(0.01)
	ok(s.base_hp == int(B.base_hp) - 1 and s.escaped == 1, "escaped orc hits the base")
	# Glory upgrades of the main lane, and the orcs that grow faster from map 36 on to balance them
	var gu := BattleSim.new(B, 5)
	var lf := int(B.scaling.late_from)
	var k0 := gu.orc_strength(lf) * gu.crowd(lf)
	var ramp := func(m: int) -> float: return pow(float(B.scaling.ramp), mini(m, int(B.scaling.ramp_to)) - 1)
	ok(is_equal_approx(k0, pow(float(B.scaling.map_strength), lf - 1) * float(B.scaling.strength) * ramp.call(lf)), "orcs up to map %d: growth and ramp only" % lf)
	ok(is_equal_approx(gu.orc_strength(lf + 10) * gu.crowd(lf + 10) / k0, pow(float(B.scaling.map_strength) * float(B.scaling.late_strength), 10) * ramp.call(lf + 10) / ramp.call(lf)), "orcs grow faster after map %d" % lf)
	var gr := gu.troop_rate(B.troops[0].id)
	gu.glory_up = {"rate": 0.5}
	ok(is_equal_approx(gu.troop_rate(B.troops[0].id), gr * 1.5), "Reinforcements raise units per second")
	# milestone: every 10 levels stats jump by a fixed percentage
	# internal level 9 is shown as "Lv 10": the jump comes when buying from shown 9 to 10
	var m9 := BattleSim.troop_mult_for(B, 8)
	var m10 := BattleSim.troop_mult_for(B, 9)
	ok(m10 / m9 > 1.3, "the jump comes on shown level 10 (9 -> 10)")
	ok(BattleSim.troop_mult_for(B, 10) / m10 < 1.1, "no jump from shown 10 to 11")
	ok(is_equal_approx(BattleSim.troop_mult_for(B, 0), 1.0), "level 0 = x1")


## Maps with several paths: every route can be walked both ways, orcs and troops use the gates,
## and new troops go where the enemy is stronger.
func test_looks(B: Dictionary) -> void:
	var s := BattleSim.new(B, 1)
	var seen := {}
	for m in range(1, 91):
		seen[str(s.layout_for(m).id)] = true
		ok(s.layout_for(m).place == Looks.place(Looks.for_map(s.places, m)), "map %d: path and look of the same place" % m)
	ok(seen.size() == 90, "90 maps without a repeat (%d)" % seen.size())
	ok(s.layout_for(91).place == "campos" and s.layout_for(1).place == "campos", "after the last place the same places again")
	ok(range(1, 11).map(func(m): return s.layout_for(m).id) != range(91, 101).map(func(m): return s.layout_for(m).id), "the ten maps of a place come in another order")
	var count := {}
	for i in 200:
		var order := Looks.draw_places("", "lava")
		ok(Looks.places_ok(order) and order[0] != "lava", "a drawn order has every place, and does not start where the player was")
		for m in [1, 17, 45, 88]:
			var look := Looks.for_map(order, m)
			ok(look == Looks.for_map(order, m), "a map keeps its weather")
			ok(Looks.sky(look) == "clear" or Looks.SKIES[Looks.place(look)].has(Looks.sky(look)), "weather that fits: " + look)
			count[Looks.sky(look)] = int(count.get(Looks.sky(look), 0)) + 1
			count.night = int(count.get("night", 0)) + int(Looks.night(look))
	ok(count.size() == 8 and count.night in range(320, 480), "every weather comes, and some nights %s" % count)
	ok(Looks.draw_places("campos")[0] == "campos" and not Looks.places_ok(["campos"]) and not Looks.places_ok(null), "a new player starts in the green fields")
	for id in Looks.ORDER:
		var d := Ground.scenery(id)
		ok(d.maps.size() == 10 and Looks.ALL.has(id), "scenery of " + id)
		for sky in ["clear"] + Looks.SKIES[id]:
			ok(Ground.sheet(id, sky) != null, "pictures of %s, %s" % [id, sky])
	for k in ["troops", "heroes", "towers", "orcs"]:
		for d in B[k]:
			ok(Art.has_unit(d.id), "sprite for " + d.id)
			ok(k != "towers" or Art.meta().towers.ids[d.id].at.size() == Art.HIT + 2, "moves of " + d.id)
			ok(k == "towers" or Art.body(d.id) > 0.3, "size of " + d.id)
			ok(k == "towers" or (Art.meta().poses.ids.has(d.id) and Art.meta().poses.ids[d.id].at.size() == _pictures(d.id)), "poses of " + d.id)


## Seven poses, then four for each of its own attack moves (three for the Captain's ability, and one at rest).
func _pictures(id: String) -> int:
	if not Melee.UNITS.has(id):
		return 7
	var last := 0
	for s in Melee.UNITS[id]:
		last = maxi(last, int(s[1]) + 4)
	return Melee.rest(id) + 1 if Melee.rest(id) == Melee.FIRST + last + (3 if id == "captain" else 0) else -1


## The picture of the blow itself is on the screen when the clock says hit, and moves take turns.
func test_melee(B: Dictionary) -> void:
	for d in B.troops + B.heroes:
		ok(Melee.has(d) == (d.role == "m"), "attack move of " + d.id)
	var foe := {"x": 0.0, "y": -1.0, "r": 0.5}
	var cap := _def(B.heroes, "captain")
	var u := {"def": cap, "cd": 0.8, "t": 0.05, "x": 0.0, "y": 0.0, "tg": foe}
	var a := Melee.now(u, 0.0, 1.0)
	ok(a.pose == Melee.FIRST + 1 and a.fx == "trail", "the sword comes forward before the hit")
	u.t = 0.8
	a = Melee.now(u, 0.0, 1.05)
	ok(a.pose == Melee.FIRST + 2 and a.step > 0.0, "the hit is seen at the hit")
	u.t = 0.4
	Melee.now(u, 0.0, 1.45)
	u.t = 0.01
	a = Melee.now(u, 0.0, 1.84)
	ok(a.pose == Melee.FIRST + 6 and a.fx == "poke", "the second blow is a thrust")
	u.tg = null
	ok(Melee.now(u, 0.0, 1.85).is_empty(), "nobody starts a blow without a target")
	for id in BattleFx.EVOLVED:
		ok(BattleFx.EVOLVED[id].size() == 6 and BattleFx.EVOLVED[id].all(func(p): return Art.meta().props.ids.has(p)), "evolved shots of " + id)


## Stages 1-5 of every troop, hero and tower: a sheet with seven poses and a card picture each.
func test_stages(B: Dictionary) -> void:
	for d in B.troops + B.heroes + [B.stars.warden]:
		var m: Dictionary = Art.meta().stages.get(d.id, {})
		ok(not m.is_empty() and m.at.size() == 5 and m.pics.size() == 5 and m.at.all(func(a): return a.size() == _pictures(d.id)), "stages of " + d.id)
		ok(ResourceLoader.exists("res://art/stages/%s.png" % d.id), "stage sheet of " + d.id)
	for d in B.towers:
		var m: Dictionary = Art.meta().stages.get(d.id, {})
		ok(not m.is_empty() and m.at.size() == 5 and m.pics.size() == 5 and m.at.all(func(a): return a.size() == Art.meta().towers.ids[d.id].at.size()), "stages of tower " + d.id)
		ok(ResourceLoader.exists("res://art/stages/%s.png" % d.id), "stage sheet of tower " + d.id)
	var old := Art.stage_fn
	Art.stage_fn = Callable()
	ok(Art.stage_of("archer") == 0, "without the game every unit has its first look")
	Art.stage_fn = func(_id): return 9
	ok(Art.stage_of("archer") == 5 and Art.stage_of("grunt") == 0, "at most the fifth stage, orcs have none")
	Art.stage_fn = old


func test_layouts(B: Dictionary) -> void:
	var all := BattleSim.layouts()
	ok(all.size() == 90, "90 layouts")
	var s := BattleSim.new(B, 5)
	for li in all.size():
		s.force_layout = li
		s.unlocked_troops = []
		s.heroes = []
		s.tower_defs = [_def(B.towers, "cannon"), _def(B.towers, "spike"), _def(B.towers, "fire")]
		var id: String = all[li].id
		ok(all[li].clear.size() >= 4, "%s: room for the towers" % id)
		s.start_map(1)
		ok(s.towers.size() == 3, "%s: 3 towers fit" % id)
		for t in s.towers:
			ok(s.is_high(t.x, t.y) and all[li].clear.any(func(c): return absf(c[0] - t.x) + absf(c[1] - t.y) < 0.01), "%s: tower on a clearing" % id)
		for r in s.routes.size():
			# a warboss walks down and a champion walks up, alone, at 2 S/s
			for team in [-1, 1]:
				var g: Array = s.layout.gates[int(s.routes[r].gate)]
				var u: Dictionary = s._make_unit(s._orc_def("warboss") if team < 0 else _def(B.heroes, "champion"), team, float(g[0]) if team < 0 else s.W / 2.0, -1.0 if team < 0 else s.H - 3.0, 1.0)
				u.route = r
				var steps := 0
				var inside := true
				while steps < 1200 and (u.y < s.H - 1.0 if team < 0 else u.y > 0.5):
					u.px = u.x
					u.py = u.y
					var v: Vector2 = s._flow[r][0 if team > 0 else 1][s._tile(u.x, u.y)]
					u.x += v.x * 0.1
					u.y += v.y * 0.1
					s._clamp(u)
					inside = inside and (u.y < 0.0 or u.y >= s.H or not s.is_high(u.x, u.y))
					steps += 1
				ok(steps < 1200 and inside, "%s route %d team %d walks through (%d steps)" % [id, r, team, steps])
				ok(team < 0 or absf(u.x - float(g[0])) < float(g[1]) / 2.0, "%s route %d ends at its own gate" % [id, r])
		# troops follow the enemy power
		s.units.clear()
		var strong := s.routes.size() - 1
		for k in 12:
			var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, s.W / 2.0, 5, 1.0)
			o.route = strong if k < 9 else 0
			s.units.append(o)
		s._measure_routes()
		var got: Array = []
		got.resize(s.routes.size())
		got.fill(0)
		for k in 40:
			var t: Dictionary = s._make_unit(s._troop_def("militia"), 1, s.W / 2.0, s.H - 3.0, 1.0)
			s._join_route(t)
			got[t.route] += 1
		ok(got[strong] > 20 and got[0] > 3, "%s: most troops go to the stronger side %s" % [id, got])
		# taking every gate clears the map
		s.start_map(1)
		for g in s.layout.gates.size():
			ok(s.state == "running", "%s: still running before the last gate" % id)
			var u: Dictionary = s._make_unit(s._troop_def("militia"), 1, float(s.layout.gates[g][0]), 0.4, 1.0)
			s.units.append(u)
			s._cleanup()
			ok(s.gates_taken[g], "%s: gate %d taken" % [id, g])
		ok(s.state == "cleared" and s.end_reason == "top", "%s: all gates taken clears the map" % id)
		# a full battle: nobody leaves the low ground, the map ends (one map in three: they take long)
		if li % 3 != 0:
			continue
		s.tower_defs = [_def(B.towers, "arrow")]
		s.heroes = [_def(B.heroes, "captain"), _def(B.heroes, "chaplain")]
		s.unlocked_troops = ["militia", "archer", "spearman"]
		s.troop_levels = {"militia": 6, "archer": 6, "spearman": 6}
		s.start_map(8)
		var tm := 0.0
		var bad := 0
		var t0 := Time.get_ticks_msec()
		var peak := 0
		while s.state == "running" and tm < 600.0:
			s.step(0.05)
			tm += 0.05
			peak = maxi(peak, s.units.size())
			for u in s.units:
				if u.y > 0.0 and u.y < s.H and s.is_high(u.x, u.y):
					bad += 1
		print("layout %-8s %s (%s) after %.0fs, kills %d/%d, base %d, gates %s, peak %d units, %.2f ms/step" % [id, s.state, s.end_reason, tm, s.kills, s.kill_target, int(s.base_hp), s.gates_taken, peak, (Time.get_ticks_msec() - t0) / (tm / 0.05)])
		ok(bad == 0, "%s: units stay on low ground (%d)" % [id, bad])
		ok(s.state != "running", "%s: the map ends" % id)
		s.troop_levels = {}


func test_unlocks(B: Dictionary) -> void:
	ok(B.start_troops.size() == 2, "army starts with 2 troops")
	ok(B.diamonds.troop_slots.size() == B.troops.size() - B.start_troops.size(), "a diamond slot price for every other troop")
	# max-out ceiling: all ranks + unlocks + slots ~ US$ 500 at the best pack rate
	var total := 0
	for r in int(B.gem_upgrade.max):
		total += BattleSim.rank_price(B, r) * B.troops.size()
	for h in B.heroes + B.towers:
		total += int(h.diamonds)
	for c in B.diamonds.troop_slots:
		total += int(c)
	var best_rate := 0.0
	for it in B.shop:
		if it.has("usd") and it.has("diamonds") and not it.get("once", false):
			best_rate = max(best_rate, float(it.diamonds) / float(it.usd))
	var usd := total / best_rate
	print("max-out: %d diamonds = US$ %.0f" % [total, usd])
	ok(usd > 400 and usd < 650, "max-out costs about US$ 500")
	ok(BattleSim.squad_level_price(B, 1, 0) >= 2 and BattleSim.squad_level_price(B, 3, 9) > BattleSim.squad_level_price(B, 3, 8), "reset upgrades get more expensive")
	ok(B.daily.size() == 7, "7 daily rewards")
	for h in B.heroes:
		ok(h.has("diamonds") and not h.has("unlock_map"), "hero %s unlocks with diamonds" % h.id)
	for t in B.towers:
		ok(t.has("diamonds") and not t.has("unlock_map"), "tower %s unlocks with diamonds" % t.id)
	ok(B.shop.size() >= 4, "shop has items")
	ok(int(B.boost.seconds) == 3600, "boost lasts 1 hour")


func test_events(B: Dictionary) -> void:
	var c: Dictionary = B.events
	var mon := float(c.legacy.until) + 3 * 86400.0   # Monday 2026-12-28, after the switch to 60 h events
	var h := 3600.0
	var r := EventSchedule.info_at(c, mon + 43200.0)
	ok(r.phase == "rest" and r.start == mon + 86400.0 + 10 * h, "Monday: rest day, next event on Tuesday 10:00 UTC")
	var a := EventSchedule.info_at(c, mon + 86400.0 + 10 * h + 100.0)
	ok(a.phase == "play" and a.play_end == mon + 3 * 86400.0 + 22 * h and a.play_end - a.start == 60 * h, "Tuesday event plays 60 h, to Thursday 22:00 UTC")
	var a2 := EventSchedule.info_at(c, mon + 3 * 86400.0 + 22.5 * h)
	ok(a2.phase == "results" and a2.id == a.id, "Thursday 22:30 UTC: results hour")
	var gap := EventSchedule.info_at(c, mon + 4 * 86400.0 + 5 * h)
	ok(gap.phase == "rest" and gap.start == mon + 4 * 86400.0 + 10 * h, "Friday morning rests until 10:00 UTC")
	var f := EventSchedule.info_at(c, mon + 4 * 86400.0 + 10 * h + 100.0)
	ok(f.phase == "play" and f.id != a.id and f.type != a.type and f.play_end == mon + 6 * 86400.0 + 22 * h, "Friday: the next event, another type, to Sunday 22:00 UTC")
	var nxt := EventSchedule.info_at(c, mon + 7 * 86400.0 + 100.0)
	ok(nxt.phase == "rest" and nxt.n == f.n + 1, "next Monday rests again")
	var seen := {}
	for k in 3:
		seen[EventSchedule.info_at(c, mon + 86400.0 + 10 * h + 100.0 + k * 3.5 * 86400.0).type] = true
	ok(seen.size() == 3, "3 event types rotate")
	# the event that started under the old 3-day schedule ends as it began, with the same ids
	var old := EventSchedule.info_at(c, float(c.legacy.until) - 1800.0)
	ok(old.phase == "results" and old.end == float(c.legacy.until) and old.start == float(c.legacy.until) - 3 * 86400.0, "old event keeps its 3 days")
	var first := EventSchedule.info_at(c, float(c.legacy.until) + 100.0)
	ok(first.phase == "rest" and first.n == old.n + 1 and first.start == float(c.legacy.until) + 10 * h, "first 60 h event: Friday 10:00 UTC, next id")
	# phone alerts: at the start, or in the morning where the start falls in the night
	var al: Array = EventSchedule.alerts(c, mon, -3 * h)   # Brasilia: 7h, on time
	ok(al.size() == int(c.alerts.ahead) and al[0].at == a.start and al[0].until == a.play_end and al[0].type == a.type and al[1].at == f.start, "Brasilia is alerted at the start of each event")
	ok(EventSchedule.alerts(c, mon, 9 * h)[0].at == a.start, "Tokyo (19h) is alerted at the start")
	ok(EventSchedule.alerts(c, mon, -5 * h)[0].at == a.start + 2 * h, "New York (5h) is alerted at 7h")
	ok(EventSchedule.alerts(c, mon, 13 * h)[0].at == a.start + 8 * h, "23h: the alert waits for 7h")
	ok(EventSchedule.alerts(c, a.start + 60.0, -3 * h)[0].at == f.start, "no alert for an event that already started")
	ok(EventSchedule.alerts(c, a.start + 60.0, -5 * h)[0].at == a.start + 2 * h, "an alert waiting for the morning is kept")
	var b := EventSchedule.sort_board({"a": {"n": "A", "s": 5, "t": 20}, "b": {"n": "B", "s": 9, "t": 30}, "c": {"n": "C", "s": 5, "t": 10}}, "a")
	ok(b[0].u == "b" and b[1].u == "c" and b[2].u == "a" and b[2].me, "ranking: score, then who got there first")
	# the castle: a fresh castle holds the first levels; strong towers and heroes go far
	var cas: Dictionary = c.castle
	for kind in ["siege", "hunt", "horde"]:
		var cc: Dictionary = cas.duplicate()
		cc.merge(c[kind], true)
		var s := BattleSim.new(B, 11)
		s.cc = cc
		s.tower_defs = [_def(B.towers, "arrow"), _def(B.towers, "spike"), _def(B.towers, "ballista")]
		s.tower_pads = [0, 1, 2]
		s.heroes = [_def(B.heroes, "captain"), _def(B.heroes, "chaplain")]
		s.tower_levels = {"arrow": 30, "spike": 30, "ballista": 30}
		s.hero_levels = {"captain": 30, "chaplain": 30}
		s.start_castle(cc, 1)
		var t := 0.0
		var gold := 0.0
		while s.state == "running" and t < 300.0:
			s.step(0.05)
			gold += s.take_gold()
			t += 0.05
		var high := 0
		var top := 99.0
		for u in s.units:
			if u.team < 0:
				top = minf(top, u.y)
				if u.y < float(cc.hero_top):
					high += 1
				if u.y < 1.0:
					var ti: int = s._tile(u.x, u.y)
					print("  top orc %s x %.2f y %.2f route %d low %d flow %s tg %s slow %.2f spd %.2f" % [u.def.id, u.x, u.y, u.route, s._low[ti] if not s.routes.is_empty() else -1, str(s._flow[u.route][1][ti]) if not s.routes.is_empty() else "-", str(u.tg != null), u.slow, u.spd])
		print("castle %s: %s, level %d after %.0fs, gate %.0f/%.0f, gold %.0f, kills %d/%d, spawned %d, orcs %d (%d above hero_top, top y %.1f)" % [kind, s.state, s.map_index, t, s.gate_hp, s.gate_max, gold, s.kills, s.kill_target, s.spawned, s.orcs_alive(), high, top])
		ok(s.map_index >= 4 and s.state == "running", "castle %s: strong defenders climb levels" % kind)
		ok(gold > 0.0, "castle %s gives event gold" % kind)
		ok(s.towers.size() == 3 and is_equal_approx(s.towers[0].x, float(cc.pads[0][0])), "towers stand on their wall pads")
	var weak := BattleSim.new(B, 3)
	var wc: Dictionary = cas.duplicate()
	weak.cc = wc
	weak.tower_defs = [_def(B.towers, "arrow")]
	weak.tower_pads = [0]
	weak.heroes = [_def(B.heroes, "captain")]
	weak.start_castle(wc, 30)
	var tw := 0.0
	while weak.state == "running" and tw < 600.0:
		weak.step(0.05)
		tw += 0.05
	ok(weak.state == "failed" and weak.gate_hp <= 0.0, "castle: Lv 0 defenders lose the gate at level 30")
	var fresh := BattleSim.new(B, 5)
	fresh.cc = wc
	# orcs x2 since 2026-12-24 (Wesley): a new castle needs its second tower (first kills pay for it)
	fresh.tower_defs = [_def(B.towers, "arrow"), _def(B.towers, "arrow")]
	fresh.tower_pads = [0, 1]
	fresh.heroes = [_def(B.heroes, "captain")]
	fresh.start_castle(wc, 1)
	var tf := 0.0
	while fresh.state == "running" and tf < 120.0:
		fresh.step(0.05)
		tf += 0.05
	print("castle fresh: %s, level %d after %.0fs, gate %.0f/%.0f, kills %d/%d" % [fresh.state, fresh.map_index, tf, fresh.gate_hp, fresh.gate_max, fresh.kills, fresh.kill_target])
	ok(fresh.map_index >= 2, "castle: a fresh castle with two towers clears level 1")
	ok(BattleSim.castle_mult(cas, 9) > BattleSim.castle_mult(cas, 8) * 1.5, "castle stats jump on shown levels 10, 20... (9 -> 10)")
	# levelling one tower up: only that one fires at once, the others keep their timers (Wesley, 2026-12-25)
	var tt := BattleSim.new(B, 5)
	tt.cc = wc
	tt.tower_defs = [_def(B.towers, "arrow"), _def(B.towers, "cannon")]
	tt.tower_pads = [0, 1]
	tt.start_castle(wc, 1)
	for t in tt.towers:
		t.t = 0.7
	tt.tower_levels["arrow"] = 3
	tt.castle_refresh("arrow")
	var kept := {}
	for t in tt.towers:
		kept[str(t.def.id)] = float(t.t)
	ok(is_equal_approx(kept.get("cannon", -1.0), 0.7) and is_equal_approx(kept.get("arrow", -1.0), 0.0), "castle: an upgrade fires only the upgraded tower (%s)" % str(kept))
	tt.castle_refresh()
	ok(is_equal_approx(float(tt.towers[1].t), 0.7), "castle: a hero or hunt upgrade fires no tower")


## Night maps: a few torches beside the road on every layout, all on the high ground.
## Warlord Hunt: bosses by turns, armour, the big blow and dodging, the clock, upgrades, gold.
## No hero standing: stomps slow the towers, only the clock ends the hunt. The boss picks heroes at random.
func _test_hunt_alone(B: Dictionary, cc: Dictionary) -> void:
	var h: Dictionary = cc.hunt
	var make := func(heroes: Array, level: int) -> BattleSim:
		var s := BattleSim.new(B, 11)
		s.fx_on = true
		s.tower_defs = [_def(B.towers, "arrow")]
		s.tower_pads = [0]
		s.tower_levels = {"arrow": 0}
		s.heroes = heroes.map(func(id): return _def(B.heroes, id))
		for id in heroes:
			s.hero_levels[id] = 0
		s.start_castle(cc.duplicate(), level)
		while int(s.hunt.phase) != HuntBattle.FIGHT:
			s.step(0.05)
		return s
	# all three slots bought and everybody down: the hunt goes on until the clock runs out
	var s: BattleSim = make.call(["captain", "ranger", "champion"], 30)
	for u in s.units:
		if u.team > 0:
			u.hp = 0.0
	var stomps: Array = []
	var early := 0
	var back := -1.0
	var most := 0.0
	var gaps := 0
	var t := 0.0
	s.fx.clear()
	while s.state == "running" and t < 60.0:
		s.step(0.05)
		t += 0.05
		var slow: bool = float(s.hunt.crust) > 0.0
		most = maxf(most, float(s.hunt.crust))
		if back < 0.0 and not slow and not stomps.is_empty() and HuntBattle._heroes(s).is_empty():
			gaps += 1
		for e in s.fx:
			if e.k == "part" and e.part == "stomp":
				stomps.append(t)
		s.fx.clear()
		var up := not HuntBattle._heroes(s).is_empty()
		if back < 0.0 and up:
			back = t
			early = stomps.size()
		if up and slow and t > back + 0.06:
			most = INF
		if back > 0.0:   # from here on nobody can fall
			for u in s.units:
				if u.team > 0:
					u.hp = u.maxhp
	ok(s.end_reason == "time" and t > float(h.clock) - 1.0, "hunt: three fallen heroes do not lose it, the clock does (%s, %.0f s)" % [s.end_reason, t])
	ok(back > 0.0 and absf(back - float(h.respawn)) < 0.2, "hunt: the fallen come back after %.1f s" % back)
	ok(early == 2 and absf(stomps[1] - stomps[0] - float(h.stomp_every)) < 0.11, "hunt: he stomps every 5 s, only with no hero standing %s" % [stomps])
	ok(most <= float(h.crust_s) and gaps == 0, "hunt: the crust never adds up and ends when a hero is back (%.2f)" % most)
	# nobody at all: the towers shoot at half speed under the crust
	var fast: BattleSim = make.call(["captain"], 30)
	var lone: BattleSim = make.call([], 30)
	fast.hunt.boss.atk = 0.0
	var n := [0, 0]
	t = 0.0
	while t < 40.0:
		t += 0.05
		for i in 2:
			var b: BattleSim = [fast, lone][i]
			b.step(0.05)
			for u in b.units:
				if u.team > 0:
					u.hp = u.maxhp
			if t > 5.0:
				n[i] += b.fx.filter(func(e): return e.k == "shot" and e.def.id == "arrow").size()
			b.fx.clear()
	var ratio := float(n[1]) / maxf(1.0, n[0])
	ok(absf(ratio - (1.0 - float(h.stomp_slow))) < 0.06, "hunt: the crust makes the towers %.0f%% as fast (%d / %d)" % [ratio * 100.0, n[1], n[0]])
	# hits and big blows go to heroes drawn at random
	s = make.call(["captain", "ranger", "champion"], 30)
	s.hunt.boss.atk = 0.0
	var hits := {}
	var last := 0.0
	t = 0.0
	while t < 40.0:
		last = float(s.hunt.boss.t)
		s.step(0.05)
		t += 0.05
		if s.hunt.boss.tg != null and float(s.hunt.boss.t) > last:
			var id: String = s.hunt.boss.tg.def.id
			hits[id] = int(hits.get(id, 0)) + 1
		for u in s.units:
			if u.team > 0:
				u.hp = u.maxhp
	ok(hits.size() == 3 and hits.values().min() >= 2, "hunt: the boss hits every hero in turn by chance %s" % [hits])


func test_warlord_hunt(B: Dictionary) -> void:
	var cc: Dictionary = B.events.castle.duplicate()
	cc.merge(B.events.hunt, true)
	var h: Dictionary = cc.hunt
	var make := func(ups: Dictionary, lv: int, level: int, seed_: int) -> BattleSim:
		var s := BattleSim.new(B, seed_)
		var c := cc.duplicate()
		c["hunt_ups"] = ups
		s.cc = c
		s.tower_defs = [_def(B.towers, "arrow"), _def(B.towers, "frost")]
		s.tower_pads = [5, 0]
		s.heroes = [_def(B.heroes, "captain"), _def(B.heroes, "ranger"), _def(B.heroes, "oracle")]
		for d in s.heroes + s.tower_defs:
			s.hero_levels[d.id] = lv
			s.tower_levels[d.id] = lv
		s.start_castle(c, level)
		return s
	var s: BattleSim = make.call({}, 45, 1, 4)
	ok(s.is_hunt() and s.orcs_alive() == 1 and s.hunt.parts.size() == 3, "hunt: one boss with three pieces of armour")
	ok(is_equal_approx(s.towers[0].x, float(cc.pads[5][0])) and is_equal_approx(s.towers[0].y, float(cc.pads[5][1])), "hunt: towers stand on the picked lava rocks")
	var seen := {}
	var out := 0
	var t := 0.0
	while s.state == "running" and s.map_index < 7 and t < 600.0:
		s.step(0.05)
		t += 0.05
		seen[int(s.hunt.kind)] = true
		for u in s.units:
			if Vector2(u.x, u.y).distance_to(HuntBattle.center(s)) > float(h.floor_r) + 0.01:
				out += 1
	print("hunt: %s, level %d after %.0f s" % [s.state, s.map_index, t])
	ok(s.map_index == 7 and seen.size() == 5, "hunt: strong hunters beat every kind of boss")
	ok(out == 0, "hunt: nobody leaves the crater floor (%d)" % out)
	var g := s.take_gold()
	ok(g > float(h.gold) * 6.0 * 0.98, "hunt: a beaten boss pays all its gold (%.0f)" % g)
	var prize: float = s.take_win()[0]
	ok(absf(prize - (g - s.level_gold) * float(B.win_bonus)) < g * 0.001, "hunt: each win adds the bonus (%.0f)" % prize)
	# the clock: weak hunters lose the hunt, but the damage paid
	var weak: BattleSim = make.call({}, 0, 25, 5)
	t = 0.0
	while weak.state == "running" and t < 100.0:
		weak.step(0.05)
		t += 0.05
	ok(weak.state == "failed" and weak.map_index == 25 and t <= float(h.clock) + 2.0, "hunt: too weak, lost after %.0f s (%s)" % [t, weak.end_reason])
	ok(weak.take_gold() > 0.0 and weak.progress() > 0.0 and weak.progress() < 1.0, "hunt: a lost hunt pays for its damage")
	# the big blow: chance 0 always hits, chance 1 never
	for sure in [false, true]:
		var c2 := cc.duplicate()
		c2.hunt = h.duplicate()
		c2.hunt.upgrades = [{"id": "break", "base": 0.0, "step": 0.0, "cost": 1, "growth": 1.1}, {"id": "dodge", "base": 1.0 if sure else 0.0, "step": 0.0, "cost": 1, "growth": 1.1}, {"id": "time", "base": 0, "step": 0, "cost": 1, "growth": 1.1}]
		c2.hunt.cd = 999.0
		var d := BattleSim.new(B, 6)
		d.fx_on = true
		d.heroes = [_def(B.heroes, "captain")]
		d.hero_levels = {"captain": 0}
		d.start_castle(c2, 16)
		d.hunt.boss.t = 999.0
		var dodged := 0
		t = 0.0
		var hurt := 0.0
		while d.state == "running" and t < 20.0:
			d.step(0.05)
			t += 0.05
			for e in d.fx:
				if e.k == "dodge":
					dodged += 1
			d.fx.clear()
			for u in d.units:
				if u.team > 0:
					hurt = maxf(hurt, float(u.maxhp) - float(u.hp))
			if not d._hero_dead.is_empty():
				hurt = 1e9
		ok((dodged > 0 and hurt <= 0.0) if sure else (dodged == 0 and hurt > 0.0), "hunt: dodge chance %s (dodged %d, hurt %.0f)" % ["1" if sure else "0", dodged, hurt])
	_test_hunt_alone(B, cc)
	# the lane of the ball leaves the sides free, the fire of the fists only the ground close to him
	var lane := [{"k": "lane", "x": 9.0, "y": 10.0, "r": 7.0, "a": PI / 2.0, "half": 1.3}]
	ok(HuntBattle.inside(lane, Vector2(9.5, 14), 0.5) and not HuntBattle.inside(lane, Vector2(11.5, 14), 0.5) and not HuntBattle.inside(lane, Vector2(9, 8), 0.5), "hunt: the lane is straight ahead")
	var fire := [{"k": "ring", "x": 9.0, "y": 10.0, "r0": 3.1, "r": 7.9}]
	ok(HuntBattle.inside(fire, Vector2(9, 14), 0.5) and not HuntBattle.inside(fire, Vector2(9, 12.2), 0.5), "hunt: next to him the fire does not reach")
	# upgrades: faster breaking, a cap on the dodge, more time on the running clock
	ok(HuntBattle.up_value(h, "break", 10) > HuntBattle.up_value(h, "break", 0), "hunt: break grows")
	ok(is_equal_approx(HuntBattle.up_value(h, "dodge", 999), 0.7) and HuntBattle.up_cost(h, "dodge", 999) < 0.0 and HuntBattle.up_cost(h, "break", 500) > 0.0, "hunt: the dodge has a cap, breaking has none")
	var tm: BattleSim = make.call({}, 0, 10, 7)
	tm.cc["hunt_ups"] = {"time": 3}
	tm.castle_refresh()
	ok(is_equal_approx(float(tm.hunt.clock_max), float(h.clock) + 3.0 * float(HuntBattle.up_def(h, "time").step)) and is_equal_approx(float(tm.hunt.clock), float(tm.hunt.clock_max)), "hunt: more time counts at once")


## The pushed room changes: event texts cut anywhere, and what each change does to the rows.
func test_live_ranking() -> void:
	var got: Array = []
	var sse := SseStream.new()
	sse.event.connect(func(k, d): got.append([k, d]))
	var text := "event: put\ndata: {\"path\":\"/\",\"data\":{\"a\":{\"n\":\"Zoë\",\"s\":5}}}\n\nevent: keep-alive\ndata: null\n\nevent: patch\r\ndata: {\"path\":\"/a\",\"data\":{\"s\":7}}\r\n\r\n"
	var raw := text.to_utf8_buffer()
	for i in raw.size():
		sse.feed(raw.slice(i, i + 1))
	ok(got.size() == 3 and got[0][0] == "put" and got[0][1].data.a.n == "Zoë" and got[1] == ["keep-alive", null] and got[2][0] == "patch", "live events are read byte by byte")
	var u := SseStream.split_url("https://x.io/ev/1.json?auth=a:b")
	ok(u.host == "x.io" and u.port == 443 and u.tls and u.path == "/ev/1.json?auth=a:b" and SseStream.split_url("http://h:81/p").port == 81, "live url parts")
	var rows := EventSchedule.apply_change({"old": {"s": 1}}, "put", "/", {"a": {"n": "A", "s": 5}, "b": {"n": "B", "s": 9}})
	ok(rows.keys() == ["a", "b"], "a put of the room replaces it")
	rows = EventSchedule.apply_change(rows, "patch", "/a", {"s": 12})
	ok(rows.a.n == "A" and int(rows.a.s) == 12, "a patch of a row merges")
	rows = EventSchedule.apply_change(rows, "put", "/b/s", 20)
	ok(rows.b.n == "B" and int(rows.b.s) == 20, "a put of one field")
	rows = EventSchedule.apply_change(rows, "patch", "/", {"c": {"n": "C", "s": 1}})
	ok(rows.size() == 3, "a patch of the room adds a row")
	rows = EventSchedule.apply_change(rows, "put", "/a", null)
	ok(not rows.has("a") and EventSchedule.apply_change(rows, "put", "/", null).is_empty(), "null deletes")


func test_road_torches(B: Dictionary) -> void:
	for li in BattleSim.layouts().size():
		var s := BattleSim.new(B, 3)
		s.force_layout = li
		s.start_map(12)
		var spots := Ground.road_torches(s, float(s.field.base_row) + 0.4)
		var id: String = s.layout.get("id", "lane")
		ok(spots.size() >= 3 and spots.size() <= 10, "%s: a few road torches (%d)" % [id, spots.size()])
		ok(spots.all(func(p): return s.is_high(p.x, p.y)), "%s: road torches stay off the road" % id)


## Banners of the bright maps: at every gate and the castle, off the road and never one over another.
func test_banner_spots(B: Dictionary) -> void:
	for li in BattleSim.layouts().size():
		for taken in 4:   # none, the first, all but the first, all
			var s := BattleSim.new(B, 3)
			s.force_layout = li
			s.start_map(12)
			var gates: Array = []
			for g in s.layout.gates:
				gates.append([float(g[0]), float(g[1]), taken == 3 or (taken == 1) == gates.is_empty() and taken > 0])
			_check_banners(s, gates, "%s/%d" % [s.layout.get("id", "lane"), taken])
	var s := BattleSim.new(B, 3)
	var cc: Dictionary = B.events.castle.duplicate(true)
	cc.merge(B.events.siege, true)
	s.start_castle(cc, 1)
	var gates: Array = s.layout.gates.map(func(g): return [float(g[0]), float(g[1]), false])
	_check_banners(s, gates, "siege")


func _check_banners(s: BattleSim, gates: Array, id: String) -> void:
	var wall: float = float(s.cc.gate_y if s.mode == "castle" else s.field.base_row) + 0.4
	var spots := Ground.banner_spots(s, gates, wall)
	ok(spots.size() >= gates.size() + 3, "%s: banners at the gates and the castle (%d)" % [id, spots.size()])
	ok(spots.filter(func(b): return absf(b[1] - wall) < 0.01 and b[3]).size() == 2, "%s: two banners at the castle" % id)
	for g in gates:
		ok(spots.any(func(b): return b[1] < wall - 1.0 and b[3] == g[2] and absf(b[0] - g[0]) < g[1] / 2.0 + 6.0), "%s: a gate shows whose it is" % id)
	for i in spots.size():
		var a := Rect2(Ground.BANNER_BOX.position + Vector2(spots[i][0], spots[i][1]), Ground.BANNER_BOX.size)
		ok(not Ground._on_road(s, a), "%s: banner %d stands off the road" % [id, i])
		for j in i:
			ok(not a.intersects(Rect2(Ground.BANNER_BOX.position + Vector2(spots[j][0], spots[j][1]), a.size)), "%s: banners apart" % id)


func _layout_at(id: String) -> int:
	for i in BattleSim.layouts().size():
		if BattleSim.layouts()[i].id == id:
			return i
	return -1


## A queue of orcs where roads meet: part of them takes the other road, and never all of them.
func test_orc_jam(B: Dictionary) -> void:
	var s := BattleSim.new(B, 3)
	s.force_layout = _layout_at("campos1")
	s.start_map(20)
	s.units.clear()
	var at := Vector2.INF
	for i in s._fork.size():   # a tile above the first crossing, on both roads
		if s._fork[i] == 1 and s._on[0][i] == 1 and s._on[1][i] == 1 and i / int(s.W) >= 4:
			at = Vector2(i % int(s.W) + 0.5, i / int(s.W) + 0.5)
			break
	for k in 20:
		var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, at.x, at.y, 1.0)
		o.route = 0
		s.units.append(o)
	s._measure_routes()
	for o in s.units:
		for i in 10:
			o.vx = 0.0
			o.vy = float(o.spd)
			s._leave_jam(o, 0.1)
	ok(s.units.all(func(o): return o.route == 0), "orcs that walk stay on their road")
	for i in 30:
		for o in s.units:
			o.vy = 0.0
			s._leave_jam(o, 0.1)
	var moved := s.units.filter(func(o): return o.route == 1).size()
	ok(moved >= 6 and moved <= 12, "part of a jammed queue takes the other road (%d of 20)" % moved)


func _def(arr: Array, id: String) -> Dictionary:
	for d in arr:
		if d.id == id:
			return d
	return {}


func test_i18n() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n.json"))
	d.erase("_comment")
	ok(d.size() > 50, "i18n has texts")
	var missing := 0
	for k in d:
		for l in ["pt", "es", "ja", "ko", "zh_TW"]:
			if str(d[k].get(l, "")) == "":
				missing += 1
				print("missing %s: %s" % [l, k])
	ok(missing == 0, "every text translated in 5 languages")
	for l in ["ja", "ko", "zh_TW"]:
		ok(FileAccess.file_exists("res://fonts/cjk_%s.otf" % l), "CJK font for " + l)
