extends BattleSim
## BattleSim with a stopwatch on every part of a step.
## Only for measuring (tools/perf/perf.gd); the game does not use it.

var hold := false        # nobody dies and nobody new comes: the crowd stays the same while measuring
var ms := {}             # part -> total ms
var steps := 0
var _t0 := 0


func _lap(k: String) -> void:
	var t := Time.get_ticks_usec()
	ms[k] = float(ms.get(k, 0.0)) + (t - _t0) / 1000.0
	_t0 = Time.get_ticks_usec()


## Same order as BattleSim.step on the main lane.
func step(dt: float) -> void:
	if state != "running":
		return
	steps += 1
	_real_places()
	_t0 = Time.get_ticks_usec()
	if not hold:
		_spawn_orcs(dt)
		var troops := units.size() - orcs_alive()
		for id in unlocked_troops:
			_spawn_acc[id] = float(_spawn_acc.get(id, 0.0)) + troop_rate(id) * dt
			while _spawn_acc[id] >= 1.0:
				_spawn_acc[id] -= 1.0
				if troops < int(B.max_troops):
					_spawn_troop(id)
					troops += 1
	for u in units:
		u.px = u.x
		u.py = u.y
	_lap("spawn")
	_build_grid()
	_lap("grid")
	_measure_routes()
	var army := army_attack()
	_army_atk = army
	_level_towers()
	_lap("sums")
	_auras()
	_lap("auras")
	_hero_life()
	HeroPowers.step(self, dt, army)
	_lap("heroes")
	_towers(dt, army)
	_lap("towers")
	for u in units:
		_act(u, dt, army)
	_lap("act (targets, walking)")
	_separate()
	_lap("separate (crowd pushing)")
	for u in units:
		_clamp(u)
		if dt > 0 and u.has("px"):
			u.vx = (u.x - u.px) / dt
			u.vy = (u.y - u.py) / dt
	_lap("clamp (walls)")
	if hold:
		for u in units:
			u.hp = u.maxhp * 0.7
			if u.team > 0 and u.y < 2.0:
				u.y = 2.0
			elif u.team < 0 and u.y > H - 6.0:
				u.y = H - 6.0
	_cleanup()
	_lap("cleanup")
