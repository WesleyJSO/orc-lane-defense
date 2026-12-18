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
	print("map 1: %s after %.0fs, gold %.0f, kills %d, peak units %d" % [s.state, t, gold, s.kills, peak])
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
