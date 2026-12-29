extends SceneTree
## How hard are the paths? The same army on the same map number, on every layout:
##   godot --headless --script res://tools/path_sim.gd -- <map> <troop level> <battles> [part/parts] [only these: campos1,lava3 or all] [orc strength, as map_orcs.front]
## Per layout: battles won, how long they took, castle life left. Balanced = no layout far from the others.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var m := int(a[0])
	var B: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var pick := func(k: String, ids: Array) -> Array: return B[k].filter(func(d): return d.id in ids)
	var all: Array = B.layouts if B.has("layouts") else BattleSim.new(B, 1).layouts()
	var part := (a[3] if a.size() > 3 else "0/1").split("/")
	var only := a[4].split(",") if a.size() > 4 and a[4] != "all" else PackedStringArray()
	if a.size() > 5:
		B.map_orcs.front = float(a[5])
	for li in range(int(part[0]), all.size(), int(part[1])):
		if not only.is_empty() and not all[li].id in only:
			continue
		var won := 0
		var time := 0.0
		var life := 0.0
		var kills := 0.0
		for k in int(a[2]):
			var s := BattleSim.new(B, 900 + k)
			s.force_layout = li
			s.unlocked_troops = ["militia", "archer", "spearman", "swordsman"]
			for id in s.unlocked_troops:
				s.troop_levels[id] = int(a[1])
			s.heroes = pick.call("heroes", ["captain", "ranger"])
			s.tower_defs = pick.call("towers", ["arrow", "drum", "spike"])
			s.start_map(m)
			var t := 0.0
			while s.state == "running" and t < 400.0:
				s.step(BattleSim.STEP)
				t += BattleSim.STEP
			won += int(s.state == "cleared")
			time += t
			life += maxf(0.0, s.base_hp / float(B.base_hp))
			kills += float(s.kills) / s.kill_target
		var n := float(a[2])
		print("PATH %-12s won %3.0f%%  %4.0f s  castle %3.0f%%  orcs %3.0f%%" % [all[li].id, won / n * 100.0, time / n, life / n * 100.0, kills / n * 100.0])
	quit()
