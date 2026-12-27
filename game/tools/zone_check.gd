extends SceneTree
## Temporary: how often a new player wins map 1. args: zones(0/1) buys(0/1) first_seed count
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var B: Dictionary = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	if a[0] == "0":
		B.map_orcs.zones = []
	var won := 0
	var n := int(a[3])
	var base := 0.0
	for sd in range(int(a[2]), int(a[2]) + n):
		var s := BattleSim.new(B, sd)
		var lv := {}
		var gold := 20.0
		s.unlocked_troops = B.start_troops.duplicate()
		s.troop_levels = lv
		s.start_map(1)
		var t := 0.0
		var next := 5.0
		while s.state == "running" and t < 900.0:
			s.step(BattleSim.STEP)
			t += BattleSim.STEP
			gold += s.take_gold()
			if a[1] == "1" and t >= next:
				next += 5.0
				var go := true
				while go:
					go = false
					var best := ""
					var bc := 1e300
					for d in B.troops:
						if s.unlocked_troops.has(d.id):
							var c: float = float(d.cost) * pow(B.upgrade.cost_growth, int(lv.get(d.id, 0)))
							if c < bc:
								bc = c
								best = d.id
					if gold >= bc:
						gold -= bc
						lv[best] = int(lv.get(best, 0)) + 1
						go = true
		if s.state == "cleared":
			won += 1
			base += s.base_hp
	print("CHECK zones=%s buys=%s seeds %s+%d: won %d, base left %.0f, troops %s" % [a[0], a[1], a[2], n, won, base / maxf(1.0, won), B.start_troops])
	quit()
