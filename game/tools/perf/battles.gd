extends SceneTree
## The speed-ups must not change how battles end: the same maps with and without them.
##   godot --headless --path game --script res://tools/perf/battles.gd -- <map> <any name> <steps/s>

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
	var us := {}   # units on the lane / 50 -> [microseconds, steps]
	for sd in range(int(a[3]), int(a[3]) + int(a[4])):
		var s = Sim.new(B, 100 + sd)
		s.unlocked_troops = ["militia", "archer", "swordsman", "shield", "mage"] if m > 3 else ["militia", "archer"]
		for id in s.unlocked_troops:
			s.troop_levels[id] = m if m > 3 else (m - 1) * 3
		s.start_map(m)
		var t := 0.0
		while s.state == "running" and t < 240.0:
			var b: int = s.units.size() / 50
			var t0 := Time.get_ticks_usec()
			s.step(dt)
			if not us.has(b):
				us[b] = [0, 0]
			us[b][0] += Time.get_ticks_usec() - t0
			us[b][1] += 1
			s.take_gold()
			t += dt
			peak = maxi(peak, s.units.size())
		time += t
		kills += s.kills
		won += 1 if s.state == "cleared" else 0
	print("PERF battles map %d %-5s %s steps/s: won %d/%d  mean time %.1f s  kills %d  most units %d" % [m, a[1], a[2], won, int(a[4]), time / float(a[4]), kills, peak])
	var bs := us.keys()
	bs.sort()
	print("PERF step map %d %-5s %s steps/s: " % [m, a[1], a[2]], ", ".join(bs.map(func(b): return "%d-%d units %.2f ms (x%d)" % [b * 50, b * 50 + 49, us[b][0] / 1000.0 / us[b][1], us[b][1]])))
	quit()
