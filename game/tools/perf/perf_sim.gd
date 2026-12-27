extends BattleSim
## BattleSim with a stopwatch on every part of a step, and candidate speed-ups behind switches (opt).
## Only for measuring (tools/perf/perf.gd); the game does not use it.

var opt := {}            # look = targets looked up 10x/s, sep = fast crowd pushing, cells = fast grid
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
	if opt.get("sep", false):
		_separate_all()
	else:
		for u in units:
			_separate(u)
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


func _find_target(x: float, y: float, team: int, reach_extra: float, rng_: float) -> Variant:
	if not opt.get("near", false):
		return super(x, y, team, reach_extra, rng_)
	# the same answer without building a list of everyone near
	var best: Variant = null
	var bd := 1e9
	var reach := rng_ + reach_extra
	var rad := reach + 1.5
	var i1 := int(floor((x + rad) / CELL))
	var j1 := int(floor((y + rad) / CELL))
	var j0 := int(floor((y - rad) / CELL))
	var g: Dictionary = _foes_of_minus if team < 0 else _foes_of_plus
	for i in range(int(floor((x - rad) / CELL)), i1 + 1):
		for j in range(j0, j1 + 1):
			var c: Variant = g.get(Vector2i(i, j))
			if c == null:
				continue
			for o in c:
				if o.hp <= 0:
					continue
				var dx: float = o.x - x
				var dy: float = o.y - y
				var d: float = sqrt(dx * dx + dy * dy) - o.r
				if d <= reach and d < bd:
					bd = d
					best = o
	return best


var _foes_of_plus := {}
var _foes_of_minus := {}


func _build_grid() -> void:
	super()
	if not opt.get("near", false):
		return
	_foes_of_plus.clear()
	_foes_of_minus.clear()
	for u in units:
		var k := Vector2i(int(floor(u.x / CELL)), int(floor(u.y / CELL)))
		var g: Dictionary = _foes_of_plus if u.team < 0 else _foes_of_minus
		if g.has(k):
			g[k].append(u)
		else:
			g[k] = [u]


func _act(u: Dictionary, dt: float, army: float) -> void:
	if not opt.get("look", false) or u.def.role == "s" or u.get("stun", 0.0) > 0.0:
		super(u, dt, army)
		return
	# keep the target for up to 0.1 s while it lives and stays in reach; else look again
	var tg: Variant = u.tg
	u.see = float(u.get("see", _rng.randf() * 0.1)) - dt
	if u.see > 0.0 and tg == null and not u.get("saw", true):
		pass   # nobody in reach a moment ago: walk on
	elif u.see > 0.0 and tg != null and tg.hp > 0 and Vector2(tg.x - u.x, tg.y - u.y).length() - tg.r <= u.range + u.r:
		pass
	else:
		u.see = 0.1
		tg = _find_target(u.x, u.y, u.team, u.r, u.range)
	u.saw = tg != null
	u.tg = tg
	if tg != null:
		u.t -= dt * (1.0 + u.haste)
		if u.t <= 0:
			u.t = u.cd
			var dmg: float = u.atk * (1.0 + float(u.get("dmgb", 0.0)))
			if u.hero:
				dmg += u.share * army
				var hs: Array = HeroPowers.shot(self, u, tg, dmg)
				tg = hs[0]
				dmg = hs[1]
			_strike(u, tg, dmg)
	elif not (_seek(u, dt) if u.team > 0 else _hunt(u, dt)):
		_advance(u, dt)


## Crowd pushing on flat number lists: the same pushes, in nearly the same order, without
## touching the unit dictionaries for every neighbour.
func _separate_all() -> void:
	var n := units.size()
	var x := PackedFloat32Array()
	var y := PackedFloat32Array()
	var r := PackedFloat32Array()
	var m := PackedFloat32Array()
	var side := PackedInt32Array()   # team * 2 + hero
	x.resize(n)
	y.resize(n)
	r.resize(n)
	m.resize(n)
	side.resize(n)
	var cw := int(W / CELL) + 3
	var ch := int((H + 6.0) / CELL) + 3
	var cells: Array[PackedInt32Array] = []
	cells.resize(cw * ch)
	var cell_of := PackedInt32Array()
	cell_of.resize(n)
	for i in n:
		var u: Dictionary = units[i]
		x[i] = u.x
		y[i] = u.y
		r[i] = u.r
		m[i] = _mass(u)
		side[i] = (2 if u.team > 0 else 0) + (1 if u.hero else 0)
		var c := clampi(int((u.y + 4.0) / CELL), 0, ch - 1) * cw + clampi(int((u.x + 2.0) / CELL), 0, cw - 1)
		cell_of[i] = c
		cells[c].append(i)
	for i in n:
		var c := cell_of[i]
		var cx := c % cw
		var cy := c / cw
		var xi := x[i]
		var yi := y[i]
		var ri := r[i]
		var si := side[i]
		for jy in range(maxi(cy - 1, 0), mini(cy + 2, ch)):
			for jx in range(maxi(cx - 1, 0), mini(cx + 2, cw)):
				for o in cells[jy * cw + jx]:
					if o == i:
						continue
					var dx := x[o] - xi
					var dy := y[o] - yi
					var so := side[o]
					var same := (si ^ so) < 2
					var full := ri + r[o]
					if same:
						full *= 0.7
					var d2 := dx * dx + dy * dy
					if d2 >= full * full:
						continue
					var d := maxf(0.01, sqrt(d2))
					var me := m[i]
					var mo := m[o]
					if same and si != so:
						if si & 1:
							me = 1e6
						else:
							mo = 1e6
					var k := (0.5 if same else 1.0) * (full - d) / (me + mo) / d
					xi -= dx * k * mo
					yi -= dy * k * mo
					x[o] += dx * k * me
					y[o] += dy * k * me
		x[i] = xi
		y[i] = yi
	for i in n:
		var u: Dictionary = units[i]
		u.x = x[i]
		u.y = y[i]
