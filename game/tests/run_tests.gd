extends SceneTree
## Headless logic tests. Run from /game:
##   godot --headless --script res://tests/run_tests.gd
## Exits with code 1 if any check fails.

var fails := 0
var checks := 0


func _init() -> void:
	var B: Dictionary = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	test_balance(B)
	test_terrain(B)
	test_battle(B)
	test_powers(B)
	test_map_end(B)
	test_unlocks(B)
	test_events(B)
	test_i18n()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		push_error("FAIL: " + what)
		print("FAIL: ", what)


func test_balance(B: Dictionary) -> void:
	ok(B.troops.size() == 10, "10 troops")
	ok(B.heroes.size() >= 3, "tier 1 heroes present")
	ok(B.towers.size() >= 3, "tier 1 towers present")


func test_terrain(B: Dictionary) -> void:
	var s := BattleSim.new(B, 1)
	for y in int(s.H):
		var r: Array = s.row(y)
		ok(r[1] - r[0] >= 8, "row %d walkable width >= 8" % y)
	ok(s.is_high(0.5, 20), "left edge is high ground")
	ok(not s.is_high(9, 20), "lane centre is low ground")
	ok(s.tower_fits(1.5, 22, 0.9), "small tower fits on high ground")
	ok(not s.tower_fits(9, 20, 0.9), "tower does not fit on the path")


func test_battle(B: Dictionary) -> void:
	var s := BattleSim.new(B, 7)
	s.unlocked_troops = ["militia", "archer"]
	s.start_map(1)
	var t := 0.0
	var gold := 0.0
	var peak := 0
	while s.state == "running" and t < 900.0:
		s.step(0.05)
		gold += s.take_gold()
		peak = max(peak, s.units.size())
		t += 0.05
	print("map 1: %s (%s) after %.0fs, gold %.0f, kills %d / %d, peak units %d" % [s.state, s.end_reason, t, gold, s.kills, s.kill_target, peak])
	ok(s.state == "cleared", "a fresh army clears map 1")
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


func test_map_end(B: Dictionary) -> void:
	var s := BattleSim.new(B, 5)
	ok(s.kill_target_for(1) == int(B.map_orcs.base), "map 1 kill target = base")
	ok(s.kill_target_for(10) > s.kill_target_for(1), "kill target grows within a level")
	ok(s.kill_target_for(11) > s.kill_target_for(1), "kill target grows per level")
	ok(s.spawn_interval_for(1) > s.spawn_interval_for(10), "orcs come denser on later maps")
	# reaching the kill target clears the map
	s.unlocked_troops = []
	s.start_map(1)
	s.kills = s.kill_target
	s.step(0.05)
	ok(s.state == "cleared" and s.end_reason == "kills", "kill target clears the map")
	# a troop at the top of the lane clears the map
	s.start_map(1)
	var u: Dictionary = s._make_unit(s._troop_def("militia"), 1, 9, 0.2, 1.0)
	s.units.append(u)
	s.step(0.01)
	ok(s.state == "cleared" and s.end_reason == "top", "a troop reaching the top clears the map")
	# escaped orcs cost base hp and are replaced
	s.start_map(1)
	var o: Dictionary = s._make_unit(s._orc_def("grunt"), -1, 9, s.H - 0.5, 1.0)
	o.gold = 0.0
	s.units.append(o)
	s.step(0.01)
	ok(s.base_hp == int(B.base_hp) - 1 and s.escaped == 1, "escaped orc hits the base")
	# milestone: every 10 levels stats jump by a fixed percentage
	var m9 := BattleSim.troop_mult_for(B, 9)
	var m10 := BattleSim.troop_mult_for(B, 10)
	ok(m10 / m9 > 1.3, "level 10 jump is big")
	ok(is_equal_approx(BattleSim.troop_mult_for(B, 0), 1.0), "level 0 = x1")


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
	# unix day 4 (1970-01-05) was a Monday
	var mon := 4 * 86400.0 + 52 * 7 * 86400.0 * 56   # a Monday (2025-10-27)
	var r := EventSchedule.info_at(c, mon + 43200.0)
	ok(r.phase == "rest" and r.start == mon + 86400.0, "Monday: rest day, next event on Tuesday 00:00 UTC")
	var a := EventSchedule.info_at(c, mon + 86400.0 + 100.0)
	ok(a.phase == "play" and a.play_end == mon + 4 * 86400.0 - 3600.0, "Tuesday event runs to Thursday 23:00 UTC")
	var a2 := EventSchedule.info_at(c, mon + 4 * 86400.0 - 1800.0)
	ok(a2.phase == "results" and a2.id == a.id, "Thursday 23:30 UTC: results hour")
	var f := EventSchedule.info_at(c, mon + 4 * 86400.0 + 100.0)
	ok(f.phase == "play" and f.id != a.id and f.type != a.type, "Friday: the next event, another type")
	var nxt := EventSchedule.info_at(c, mon + 7 * 86400.0 + 100.0)
	ok(nxt.phase == "rest" and nxt.n == f.n + 1, "next Monday rests again")
	var seen := {}
	for k in 3:
		seen[EventSchedule.info_at(c, mon + 86400.0 + 100.0 + k * 3.5 * 86400.0).type] = true
	ok(seen.size() == 3, "3 event types rotate")
	var b := EventSchedule.sort_board({"a": {"n": "A", "s": 5, "t": 20}, "b": {"n": "B", "s": 9, "t": 30}, "c": {"n": "C", "s": 5, "t": 10}}, "a")
	ok(b[0].u == "b" and b[1].u == "c" and b[2].u == "a" and b[2].me, "ranking: score, then who got there first")
	# battles in the three modes
	for mode in ["siege", "hunt", "run"]:
		var s := BattleSim.new(B, 11)
		s.unlocked_troops = ["militia", "archer", "swordsman"]
		s.troop_levels = {"militia": 25, "archer": 25, "swordsman": 25}
		s.start_event(mode, c[mode])
		var t := 0.0
		var gold := 0.0
		while s.state == "running" and t < 240.0:
			s.step(0.05)
			gold += s.take_gold()
			t += 0.05
		print("event %s: %s after %.0fs, score %d, wave %d, felled %d, wagons %d, supplies %.0f" % [mode, s.state, t, s.score, s.wave, s.felled, s.delivered, gold])
		ok(gold > 0.0, "%s gives Supplies" % mode)
		match mode:
			"siege":
				ok(s.score >= 1, "siege: waves cleared")
			"hunt":
				ok(s.state == "cleared" and t <= float(c.hunt.seconds) + 0.1, "hunt ends on time")
				ok(s.felled >= 1, "hunt: a strong army fells a warlord")
			"run":
				ok(s.delivered >= 1, "run: a wagon reaches the top")
	var weak := BattleSim.new(B, 3)
	weak.unlocked_troops = ["militia"]
	weak.start_event("siege", c.siege)
	var tw := 0.0
	while weak.state == "running" and tw < 900.0:
		weak.step(0.05)
		tw += 0.05
	ok(weak.state == "failed" and weak.camp_hp <= 0, "siege: a weak army loses the camp")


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
