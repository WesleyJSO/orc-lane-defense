extends SceneTree
## Event balance sim: a greedy player in one event type, for some minutes of play.
##   godot --headless --script res://tools/event_sim.gd -- [type] [minutes] [supply_mult ...]
## Buys the cheapest event level, a new slot when it costs less than 3 levels, and Regroups when
## a run fails and Regroup gives Banners (spent on +damage, then +Supplies).
## Prints the score reached for each Supplies multiplier (1 = free, 1.5 = Event Pass, 3+ = spending).

const DT := 0.08

var B: Dictionary


func _init() -> void:
	B = JSON.parse_string(FileAccess.open("res://data/balance.json", FileAccess.READ).get_as_text())
	var args := OS.get_cmdline_user_args()
	var type := args[0] if args.size() > 0 else "siege"
	var minutes := float(args[1]) if args.size() > 1 else 30.0
	var mults: Array = []
	for a in args.slice(2):
		mults.append(float(a))
	if mults.is_empty():
		mults = [1.0, 1.5, 3.0]
	for m in mults:
		var r := _play(type, minutes, m)
		print("EVENT %s %.0f min x%.1f supplies: score %d, levels %d, slots %d, regroups %d, banners %d" % [type, minutes, m, r.score, r.levels, r.slots, r.regroups, r.banners])
	quit(0)


func _play(type: String, minutes: float, mult: float) -> Dictionary:
	var c: Dictionary = B.events
	var supplies := float(c.start_supplies)
	var slots: Array = ["militia"]
	var levels := {}
	var banners := 0
	var dmg := 0
	var sup := 0
	var regroups := 0
	var score := 0
	var total := 0
	var boss_level := 1
	var boss_hp := -1.0
	var t := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hunts := 0
	while t < minutes * 60.0:
		if type == "hunt" and hunts >= int(c.hunt.free_per_day) * 3:
			break  # 3 days of free hunts
		var s := BattleSim.new(B, 100 + int(t))
		s.troop_levels = levels
		s.unlocked_troops = slots
		s.army_bonus = float(c.perks[0].step) * dmg
		s.boss_hp_left = boss_hp
		s.start_event(type, c[type], boss_level)
		s.gold_mult = mult * (1.0 + float(c.perks[1].step) * sup)
		hunts += 1
		var run_t := 0.0
		while s.state == "running" and t < minutes * 60.0 and run_t < 1800.0:
			s.step(DT)
			t += DT
			run_t += DT
			supplies += s.take_gold()
			# spend
			for k in 20:
				var best := ""
				var bc := 1e30
				for id in slots:
					var cost := float(_troop(id).cost) * pow(float(B.upgrade.cost_growth), int(levels.get(id, 0)))
					if cost < bc:
						bc = cost
						best = id
				var sc := int(c.slot_costs[slots.size()]) if slots.size() < c.slot_costs.size() - 1 else -1
				if sc >= 0 and sc < bc * 3.0 and supplies >= sc:
					supplies -= sc
					var pool: Array = []
					for tr_ in B.troops:
						if not slots.has(tr_.id):
							pool.append(tr_.id)
					slots.append(pool[rng.randi() % pool.size()])
				elif supplies >= bc:
					supplies -= bc
					levels[best] = int(levels.get(best, 0)) + 1
				else:
					break
		match type:
			"siege":
				score = maxi(score, s.score)
			"hunt":
				total += s.felled
				boss_level = s.boss_level
				boss_hp = s.boss_hp_left
				score = total
			"run":
				total += s.delivered
				score = maxi(score, total * 100)
		# Regroup when allowed and worth at least 3 Banners
		var lv := 0
		for id in levels:
			lv += int(levels[id])
		var g := int(pow(lv / float(c.regroup_div), float(c.regroup_pow)))
		if score >= int(c.regroup_min[type]) and g >= 3 and type == "siege":
			banners += g
			levels = {}
			regroups += 1
			while true:
				var pc := int(c.perks[0].cost) * (dmg + 1)
				var qc := int(c.perks[1].cost) * (sup + 1)
				if dmg <= sup and banners >= pc and dmg < int(c.perks[0].max):
					banners -= pc
					dmg += 1
				elif banners >= qc and sup < int(c.perks[1].max):
					banners -= qc
					sup += 1
				else:
					break
	var tl := 0
	for id in levels:
		tl += int(levels[id])
	return {"score": score, "levels": tl, "slots": slots.size(), "regroups": regroups, "banners": banners}


func _troop(id: String) -> Dictionary:
	for t in B.troops:
		if t.id == id:
			return t
	return B.troops[0]
