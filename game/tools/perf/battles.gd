extends SceneTree
## The speed-ups must not change how battles end: the same maps with and without them.
##   godot --headless --path game --script res://tools/perf/battles.gd -- <map> <opts: none|all> <steps/s>

const Sim := preload("res://tools/perf/perf_sim.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var m := int(a[0])
	var B: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var dt := 1.0 / float(a[2])
	var won := 0
	var time := 0.0
	var kills := 0
	var peak := 0
	for sd in 6:
		var s = Sim.new(B, 100 + sd)
		s.opt = {"look": true, "near": true, "sep": true} if a[1] == "all" else {}
		s.unlocked_troops = ["militia", "archer", "swordsman", "shield", "mage"]
		for id in s.unlocked_troops:
			s.troop_levels[id] = m
		s.start_map(m)
		var t := 0.0
		while s.state == "running" and t < 240.0:
			s.step(dt)
			s.take_gold()
			t += dt
			peak = maxi(peak, s.units.size())
		time += t
		kills += s.kills
		won += 1 if s.state == "cleared" else 0
	print("PERF battles map %d %-5s %s steps/s: won %d/6  mean time %.1f s  kills %d  most units %d" % [m, a[1], a[2], won, time / 6.0, kills, peak])
	quit()
