extends BattleSim
## What-if for the balance sim only (tools/sim.gd zones=1:1.1:1.3:1.6), not used by the game.
## The visible field is cut in four equal bands, 1 at the player's wall and 4 at the orc gates.
## Orcs come out zone_mult[band] times as fast, by the band where the front of the army is;
## the total of the map stays the same.

const FRONT := 3  # this many units past the line move the army to the next band

var zone_mult: Array = [1.0, 1.0, 1.0, 1.0]
var zone_time := [0.0, 0.0, 0.0, 0.0]
var peak_orcs := 0
var _due := 0.0


func zone() -> int:
	var ys: Array = []
	for u in units:
		if u.team > 0:
			ys.append(float(u.y))
	if ys.size() < FRONT:
		return 0
	ys.sort()
	var seen: float = H - float(field.get("hidden_rows", 0.0))
	return clampi(3 - int(ys[FRONT - 1] / (seen / 4.0)), 0, 3)


## Same rules as BattleSim._spawn_orcs, but counts parts of an orc so that small changes of pace
## are not lost in the sim's coarse time step.
func _spawn_orcs(dt: float) -> void:
	var z := zone()
	zone_time[z] += dt
	peak_orcs = maxi(peak_orcs, orcs_alive())
	spawn_timer -= dt
	if spawn_timer > 0.0:
		return
	_due += dt * float(zone_mult[z]) / spawn_interval_for(map_index)
	var cap := mini(int(B.map_orcs.max_alive_top), int(float(B.map_orcs.max_alive) * crowd(map_index)))
	while _due >= 1.0:
		if spawned - escaped >= kill_target or orcs_alive() >= cap:
			_due = 1.0
			return
		_due -= 1.0
		_spawn_orc()
		spawned += 1
