class_name HuntBattle
extends RefCounted
## Warlord Hunt (event type "hunt", switched on by the cfg block cc.hunt): one boss at a time in a
## round lava crater, against a clock. No walls, no gate, no taps: heroes break the boss's armour
## and dodge its big blow on their own; the player decides through levels and three hunt upgrades
## (break, dodge, time), bought with event gold (approved by Wesley, 2026-12-24).
## Pure logic like BattleSim, which hands start_castle, castle_refresh and step over to this file.
## With no hero standing the boss stomps: lava hardens on the towers and slows them until one is back.
## Only the clock ends a hunt; fallen heroes always come back (Wesley, 2026-12-27).
## State in sim.hunt: {boss, kind, clock, clock_max, parts, order, focus, blow, blow_t, enter, dying, floor_r,
## aim (the hero he goes for), stomp_t (until his feet land), crust (time left on the towers)}

const PARTS := ["helm", "shoulder", "weapon"]
const ENTER := 0        # sim.hunt.phase: the boss walks in, fights, falls
const FIGHT := 1
const FALL := 2


# ---------- the three hunt upgrades ----------

static func up_def(h: Dictionary, id: String) -> Dictionary:
	for u in h.upgrades:
		if u.id == id:
			return u
	return {}


## What upgrade `id` gives at level lv: break = times faster, dodge = chance, time = extra seconds.
static func up_value(h: Dictionary, id: String, lv: int) -> float:
	var u := up_def(h, id)
	var v := float(u.base) + float(u.step) * lv
	return minf(v, float(u.cap)) if u.has("cap") else v


## Event gold for the next level; -1 = at its cap (only the dodge chance and the time have one).
static func up_cost(h: Dictionary, id: String, lv: int) -> float:
	var u := up_def(h, id)
	if u.has("cap") and up_value(h, id, lv) >= float(u.cap) - 1e-6:
		return -1.0
	return float(u.cost) * pow(float(u.growth), lv)


static func _up(s: BattleSim, id: String) -> float:
	return up_value(s.cc.hunt, id, int(s.cc.get("hunt_ups", {}).get(id, 0)))


# ---------- a hunt ----------

## A new boss for the current level; heroes and towers are already in place.
static func start(s: BattleSim) -> void:
	var h: Dictionary = s.cc.hunt
	s.kill_target = 1
	s.kills = 0
	s.units = s.units.filter(func(u): return u.team > 0)
	s.zones.clear()
	s.froze = false
	s.revived = false
	var kind := (s.map_index - 1) % int(h.bosses.size())
	var b: Dictionary = h.bosses[kind]
	var power := pow(float(s.cc.strength_growth), s.map_index - 1)
	var def := {"id": "boss%d" % kind, "role": "m", "r": float(h.r), "hp": float(h.hp), "atk": float(h.atk),
		"cd": float(h.cd), "speed": 0.0, "range": float(h.reach)}
	var c := center(s)
	var u := s._make_unit(def, -1, c.x, c.y - float(h.up) - float(h.enter_from), power)
	u.boss = kind
	u.face = PI          # facing the bottom of the crater; 0 = up
	u.gold = 0.0
	s.units.append(u)
	var parts := {}
	for p in PARTS:
		var hp: float = float(u.maxhp) * float(h.part_hp)
		parts[p] = {"hp": hp, "max": hp}
	var clock := clock_for(s)
	s.hunt = {"boss": u, "kind": kind, "phase": ENTER, "t": float(h.enter_s), "clock": clock, "clock_max": clock,
		"parts": parts, "order": b.order, "focus": str(b.order[0]), "blow": {}, "blow_t": float(h.blow_every) * 0.6,
		"stun": 0.0, "land": 0.0, "fury": false, "floor_r": float(h.floor_r), "seen_hp": float(u.hp),
		"aim": null, "stomp_t": float(h.stomp_first), "crust": 0.0}


static func clock_for(s: BattleSim) -> float:
	return float(s.cc.hunt.clock) + _up(s, "time")


## Levels or upgrades bought during the hunt: more time counts at once.
static func refresh(s: BattleSim) -> void:
	var clock := clock_for(s)
	if s.hunt.is_empty() or clock <= float(s.hunt.clock_max):
		return
	s.hunt.clock += clock - float(s.hunt.clock_max)
	s.hunt.clock_max = clock


static func center(s: BattleSim) -> Vector2:
	return Vector2(float(s.cc.hunt.center[0]), float(s.cc.hunt.center[1]))


## 0..1 share of the boss's life taken: the score's % of the level.
static func progress(s: BattleSim) -> float:
	if s.hunt.is_empty():
		return 0.0
	return clampf(1.0 - float(s.hunt.boss.hp) / maxf(1.0, float(s.hunt.boss.maxhp)), 0.0, 1.0)


static func broken(s: BattleSim, part: String) -> bool:
	return float(s.hunt.parts[part].hp) <= 0.0


static func step(s: BattleSim, dt: float) -> void:
	var h: Dictionary = s.cc.hunt
	var st: Dictionary = s.hunt
	for id in s._hero_dead.keys():
		s._hero_dead[id] -= dt
		if s._hero_dead[id] <= 0:
			s._hero_dead.erase(id)
			for d in s.heroes:
				if d.id == id:
					s._spawn_hero(d)
	for u in s.units:
		u.px = u.x
		u.py = u.y
	s._build_grid()
	s._level_towers()
	_auras(s)
	var b: Dictionary = st.boss
	match int(st.phase):
		ENTER:
			st.t -= dt
			var c := center(s)
			b.y = move_toward(float(b.y), c.y - float(h.up), float(h.enter_from) / float(h.enter_s) * dt)
			if st.t <= 0.0:
				st.phase = FIGHT
		FALL:
			st.t -= dt
			if st.t <= 0.0:
				_level_up(s)
				return
		FIGHT:
			st.clock = maxf(0.0, float(st.clock) - dt)
			HeroPowers.step(s, dt, s.event_army())
			_boss(s, dt)
			_towers(s, dt)
	for u in s.units.duplicate():
		if u.team > 0:
			_hero(s, u, dt)
		elif not u.has("boss"):
			_goblin(s, u, dt)
	if int(st.phase) == FIGHT:
		_wounds(s)
	else:
		b.hp = b.maxhp if int(st.phase) == ENTER else 0.0
	for u in s.units:
		if not u.has("boss"):
			_keep_in(s, u)
		if dt > 0.0 and u.has("px"):   # not the goblins that came in this step
			u.vx = (u.x - u.px) / dt
			u.vy = (u.y - u.py) / dt
	_cleanup(s)


## What hit the boss in this step also hits the piece the heroes go for; a broken shoulder makes
## every hit count more. Gold comes with the damage, so a lost hunt still pays.
static func _wounds(s: BattleSim) -> void:
	var h: Dictionary = s.cc.hunt
	var st: Dictionary = s.hunt
	var b: Dictionary = st.boss
	var dealt: float = float(st.seen_hp) - float(b.hp)
	if dealt > 0.0:
		if broken(s, "shoulder"):
			b.hp -= dealt * (float(h.shoulder_x) - 1.0)
		var full := float(h.gold) * pow(float(s.cc.gold_growth), s.map_index - 1) * float(s.cc.get("gold_mult", 1.0)) * s.gold_mult
		var share := (float(st.seen_hp) - maxf(0.0, float(b.hp))) / float(b.maxhp)
		_pay(s, full * float(h.gold_damage) * share)
		if st.focus != "":
			var p: Dictionary = st.parts[st.focus]
			p.hp -= dealt * _up(s, "break")
			if p.hp <= 0.0:
				p.hp = 0.0
				_pay(s, full * float(h.gold_part))
				_note(s, {"k": "part", "part": st.focus, "x": b.x, "y": b.y, "r": b.r})
				if st.focus == "helm":
					st.stun = float(h.stun_s)
					_drop_blow(s)
					st.blow_t = maxf(float(st.blow_t), float(h.stun_s) + 1.0)
				st.focus = ""
				for id in st.order:
					if not broken(s, id):
						st.focus = str(id)
						break
		if b.hp <= 0.0:
			b.hp = 0.0
			s.kills = 1
			_pay(s, full * (1.0 - float(h.gold_damage) - 3.0 * float(h.gold_part)))
			st.phase = FALL
			st.t = float(h.fall_s)
			st.crust = 0.0
			_drop_blow(s)
			for u in s.units:   # his goblins run out of fight with him
				if u.team < 0 and not u.has("boss"):
					u.hp = 0.0
			_note(s, {"k": "part", "part": "boss", "x": b.x, "y": b.y, "r": b.r})
	st.seen_hp = b.hp
	if not st.fury and b.hp > 0.0 and b.hp < float(b.maxhp) * float(h.fury_at):
		st.fury = true
		_note(s, {"k": "part", "part": "fury", "x": b.x, "y": b.y, "r": b.r})


static func _pay(s: BattleSim, gold: float) -> void:
	s.gold_earned += gold
	s.level_gold += gold


## For the pictures only (HuntView, BattleFx).
static func _note(s: BattleSim, e: Dictionary) -> void:
	if s.fx_on:
		s._log(e)


static func _drop_blow(s: BattleSim) -> void:
	s.hunt.blow = {}
	for u in s.units:
		u.dodge = null


static func _level_up(s: BattleSim) -> void:
	s.won(0.0, 0.0)
	s.map_index += 1
	start(s)


## No walls or roads here: helpers reach the whole crater, frost makes the boss slower.
static func _auras(s: BattleSim) -> void:
	for u in s.units:
		u.haste = 0.0
		u.slow = 0.0
		u.shield = 0.0
	var sources: Array = s.units.filter(func(u): return u.team > 0 and u.def.role == "s")
	sources.append_array(s.towers)
	for src in sources:
		for u in s.units:
			if u.team > 0:
				u.haste = minf(u.haste + float(src.def.get("haste", 0.0)) * float(src.get("hastem", 1.0)), BattleSim.haste_cap(s.B))   # bonuses add up
				u.shield = maxf(u.shield, float(src.def.get("shield", 0.0)))
			else:
				u.slow = maxf(u.slow, float(src.def.get("slow", 0.0)))


# ---------- the boss ----------

static func _heroes(s: BattleSim) -> Array:
	return s.units.filter(func(u): return u.team > 0 and u.hp > 0)


static func _boss(s: BattleSim, dt: float) -> void:
	var h: Dictionary = s.cc.hunt
	var st: Dictionary = s.hunt
	var b: Dictionary = st.boss
	b.tg = null
	if st.fury:   # the lava rises: less floor
		st.floor_r = move_toward(float(st.floor_r), float(h.floor_fury), dt * 1.2)
	var heroes := _heroes(s)
	if not heroes.is_empty():
		st.crust = 0.0
	elif float(st.crust) > 0.0:   # it holds while he is in the air, so that the next stomp renews it without a gap
		st.crust = maxf(0.001 if jumping(s) else 0.0, float(st.crust) - dt)
	if float(st.stun) > 0.0:
		st.stun -= dt
		st.stomp_t = float(h.stomp_first)
		return
	var pace: float = dt * (1.0 - float(b.slow)) * (float(h.fury_x) if st.fury else 1.0)
	if not st.blow.is_empty():
		st.blow.t -= dt      # the warning always lasts the same
		if st.blow.t <= 0.0:
			_land(s)
		return
	if float(st.land) > 0.0:   # his weapon is still on the ground
		st.land -= dt
		return
	if _stomp(s, dt, heroes.is_empty()):
		return
	var tg := _aim(s, heroes)
	b.face = lerp_angle(float(b.face), _face(b, tg), minf(1.0, dt * 3.0))
	st.blow_t -= pace
	if st.blow_t <= 0.0:
		_raise(s, tg)
		return
	if _gap(b, tg) <= float(b.range):
		b.tg = tg
		b.t -= pace
		if b.t <= 0.0:
			b.t = BattleSim._wait(b.cd, b.t)
			tg.hp -= float(b.atk) * (1.0 - float(tg.shield))
			st.aim = null
			if s.fx_on:
				s._log({"k": "power", "x": tg.x, "y": tg.y, "r": 0.9})


## The hero for his next hit, normal or big: drawn at random from those in reach, kept until he hits.
static func _aim(s: BattleSim, heroes: Array) -> Dictionary:
	var b: Dictionary = s.hunt.boss
	var near: Array = heroes.filter(func(u): return _gap(b, u) <= float(b.range))
	for u in near:
		if is_same(u, s.hunt.aim):
			return u
	if not near.is_empty():
		s.hunt.aim = near[s._rng.randi() % near.size()]
		return s.hunt.aim
	var tg: Dictionary = heroes[0]   # nobody in reach yet: he looks at the closest
	for u in heroes:
		if _gap(b, u) < _gap(b, tg):
			tg = u
	return tg


## Nobody stands in front of him: he jumps, and the lava he throws up hardens on the towers. The next
## stomp lands when the crust is over, so it renews and never adds up. True = he is busy with it.
static func _stomp(s: BattleSim, dt: float, alone: bool) -> bool:
	var h: Dictionary = s.cc.hunt
	var st: Dictionary = s.hunt
	if not alone and not jumping(s):
		st.stomp_t = float(h.stomp_first)
		return false
	if s.towers.is_empty() and not jumping(s):   # nothing to slow down
		return true
	st.stomp_t -= dt
	if st.stomp_t <= 0.0:
		st.stomp_t += float(h.stomp_every)
		if alone:
			st.crust = float(h.crust_s)
		_note(s, {"k": "part", "part": "stomp", "x": st.boss.x, "y": st.boss.y, "r": st.boss.r})
	return true


## In the air right now (the warning of a stomp)?
static func jumping(s: BattleSim) -> bool:
	return float(s.hunt.stomp_t) < float(s.cc.hunt.jump_s)


static func _gap(a: Dictionary, o: Dictionary) -> float:
	return Vector2(a.x - o.x, a.y - o.y).length() - float(a.r) - float(o.r)


static func _face(a: Dictionary, o: Dictionary) -> float:
	return Vector2.UP.angle_to(Vector2(o.x - a.x, o.y - a.y))


## The boss raises its weapon: red areas on the ground, and each hero in them tries to get out.
static func _raise(s: BattleSim, tg: Dictionary) -> void:
	var h: Dictionary = s.cc.hunt
	var st: Dictionary = s.hunt
	var b: Dictionary = st.boss
	b.face = _face(b, tg)
	var k: float = float(h.weapon_x) if broken(s, "weapon") else 1.0
	var way := Vector2.UP.rotated(float(b.face))
	var at := Vector2(b.x, b.y)
	var areas: Array = []
	match int(st.kind):
		0:   # hammer: one big circle where it comes down, on the hero it looks at
			areas.append({"k": "circle", "x": tg.x, "y": tg.y, "r": 3.2 * k})
		1:   # two axes: a cut to each side, the middle stays free
			for d in [-1.0, 1.0]:
				areas.append({"k": "cone", "x": b.x, "y": b.y, "r": 5.8 * (0.5 + 0.5 * k), "a": way.angle() + d * 0.95, "half": 0.6 * k})
		3:   # ball and chain: one long lane straight ahead, the sides stay free
			areas.append({"k": "lane", "x": b.x, "y": b.y, "r": 7.6 * (0.5 + 0.5 * k), "a": way.angle(), "half": 1.35 * k})
		4:   # stone fists: fire over the whole floor, only close to him it is safe
			areas.append({"k": "ring", "x": b.x, "y": b.y, "r0": 3.1, "r": 7.9 * k})
		_:   # staff: a blast under every hero, and goblins that get in the way
			for u in _heroes(s):
				areas.append({"k": "circle", "x": u.x, "y": u.y, "r": 1.7 * k})
			var goblin := s._orc_def("goblin").duplicate()
			var alive := s.orcs_alive() - 1
			for i in mini(int(h.goblins), int(h.goblins_max) - alive):
				var p := at + Vector2.from_angle(s._rng.randf() * TAU) * (float(b.r) + 1.0)
				var g := s._make_unit(goblin, -1, p.x, p.y, 1.0)
				g.maxhp = float(b.maxhp) * float(h.goblin_hp)
				g.hp = g.maxhp
				g.atk = float(b.atk) * float(h.goblin_atk)
				g.gold = 0.0
				s.units.append(g)
	st.blow = {"t": float(h.warn_s), "time": float(h.warn_s), "areas": areas}
	for u in _heroes(s):
		u.dodge = null
		if inside(areas, Vector2(u.x, u.y), float(u.r)) and s._rng.randf() < _up(s, "dodge"):
			u.dodge = _safe_spot(s, u, areas)


## Is a body of radius r at p touched by one of the areas?
static func inside(areas: Array, p: Vector2, r: float) -> bool:
	for a in areas:
		var d := p - Vector2(a.x, a.y)
		if a.k == "circle":
			if d.length() < float(a.r) + r * 0.5:
				return true
		elif a.k == "ring":
			if d.length() + r * 0.5 > float(a.r0) and d.length() - r * 0.5 < float(a.r):
				return true
		elif a.k == "lane":
			var q := d.rotated(-float(a.a))
			if q.x > 0.0 and q.x < float(a.r) + r * 0.5 and absf(q.y) < float(a.half) + r * 0.5:
				return true
		elif d.length() < float(a.r) + r * 0.5 and absf(angle_difference(d.angle(), float(a.a))) < float(a.half) + r * 0.5 / maxf(0.5, d.length()):
			return true
	return false


## The closest spot on the floor out of every area (null = none).
static func _safe_spot(s: BattleSim, u: Dictionary, areas: Array) -> Variant:
	var c := center(s)
	var b: Dictionary = s.hunt.boss
	for ring in range(1, 15):
		for i in 16:
			var p := Vector2(u.x, u.y) + Vector2.from_angle(i * TAU / 16.0) * ring * 0.5
			if p.distance_to(c) > float(s.hunt.floor_r) - float(u.r) or p.distance_to(Vector2(b.x, b.y)) < float(b.r) + float(u.r):
				continue
			if not inside(areas, p, float(u.r) + 0.3):
				return p
	return null


static func _land(s: BattleSim) -> void:
	var h: Dictionary = s.cc.hunt
	var st: Dictionary = s.hunt
	var b: Dictionary = st.boss
	for u in _heroes(s):
		var out: bool = u.get("dodge") != null
		if out:   # whoever made it out is safe, even when the way was a bit too long
			_note(s, {"k": "dodge", "u": u, "x": u.x, "y": u.y})
		elif inside(st.blow.areas, Vector2(u.x, u.y), float(u.r)):
			var dmg: float = float(b.atk) * float(h.blow_x) * (1.0 - float(u.shield))
			u.hp -= dmg
			_note(s, {"k": "struck", "u": u, "dmg": dmg})
	if s.fx_on:
		for a in st.blow.areas:
			if a.k == "circle":
				s._log({"k": "power", "x": a.x, "y": a.y, "r": a.r})
			elif a.k == "cone":
				var m := Vector2(a.x, a.y) + Vector2.from_angle(float(a.a)) * float(a.r) * 0.6
				s._log({"k": "power", "x": m.x, "y": m.y, "r": float(a.r) * 0.45})
	_drop_blow(s)
	st.aim = null
	st.blow_t = float(h.blow_every)
	st.land = float(h.land_s)
	_note(s, {"k": "part", "part": "blow", "x": b.x, "y": b.y, "r": b.r})


# ---------- heroes, goblins, towers ----------

## Heroes stand around the front of the boss, fighters close and shooters farther out.
static func _hero(s: BattleSim, u: Dictionary, dt: float) -> void:
	var st: Dictionary = s.hunt
	var b: Dictionary = st.boss
	u.tg = null
	var pace: float = dt * float(s.cc.hunt.hero_speed)
	if dashing(s, u):   # a leap at the last moment, so that it reads as a dodge; in time from any spot
		var to: Vector2 = u.dodge
		var at := Vector2(u.x, u.y)
		at = at.move_toward(to, at.distance_to(to) * minf(1.0, dt / maxf(dt, float(st.blow.t) - 0.1)))
		u.x = at.x
		u.y = at.y
		return
	if u.def.role == "s":
		s._support(u, dt)
		if int(st.phase) != FIGHT:
			u.tg = null
	var i := 0
	for k in s.heroes.size():
		if s.heroes[k].id == u.def.id:
			i = k
	var angle: float = PI / 2.0 + [0.0, 0.95, -0.95][i % 3]
	var far: float = float(b.r) + float(u.r) + (minf(float(u.range), 0.6) if u.def.role == "m" else 1.7)
	var spot := Vector2(b.x, b.y) + Vector2.from_angle(angle) * far
	var tg: Dictionary = b
	for e in s.units:   # a goblin at its feet comes first
		if e.team < 0 and not e.has("boss") and e.hp > 0 and _gap(u, e) < 0.8:
			tg = e
	if Vector2(u.x - spot.x, u.y - spot.y).length() > 0.25 and is_same(tg, b):
		s._walk_to(u, spot.x, spot.y, pace)
	if u.def.role == "s" or int(st.phase) != FIGHT:
		return
	if _gap(u, tg) > maxf(float(u.range), 0.9):
		return
	u.tg = tg
	u.t -= dt * (1.0 + float(u.haste))
	if u.t <= 0.0:
		u.t = BattleSim._wait(u.cd, u.t)
		s.blow_of(u, tg)


## Is this hero leaping out of the red ground right now?
static func dashing(s: BattleSim, u: Dictionary) -> bool:
	return u.get("dodge") != null and not s.hunt.blow.is_empty() and float(s.hunt.blow.t) <= float(s.cc.hunt.dodge_s)


static func _goblin(s: BattleSim, u: Dictionary, dt: float) -> void:
	var heroes := _heroes(s)
	u.tg = null
	if heroes.is_empty() or float(u.get("stun", 0.0)) > 0.0:
		return
	var tg: Dictionary = heroes[0]
	for o in heroes:
		if _gap(u, o) < _gap(u, tg):
			tg = o
	if _gap(u, tg) > float(u.range):
		s._walk_to(u, tg.x, tg.y, dt * (1.0 - float(u.slow)))
		return
	u.tg = tg
	u.t -= dt * (1.0 - float(u.slow))
	if u.t <= 0.0:
		u.t = BattleSim._wait(u.cd, u.t)
		tg.hp -= float(u.atk) * (1.0 - float(tg.shield))


## Damage of one attack of a tower on the boss, all of its spikes or shards together.
static func tower_hit(s: BattleSim, t: Dictionary) -> float:
	return s.tower_hit(t, 0.0) * float(s.cc.hunt.boss_x.get(t.def.id, 1.0)) * float(t.def.get("spikes", 1))


## Every tower reaches the boss. boss_x evens out what is made for crowds (areas, spikes, chains).
static func _towers(s: BattleSim, dt: float) -> void:
	var h: Dictionary = s.cc.hunt
	var b: Dictionary = s.hunt.boss
	if float(s.hunt.crust) > 0.0:
		dt *= 1.0 - float(h.stomp_slow)
	TowerPowers.step(s, dt, 0.0)
	for t in s.towers:
		var def: Dictionary = t.def
		if def.role == "s" and def.atk <= 0:
			continue
		t.tg = b
		t.t -= dt * (1.0 + float(t.get("haste", 0.0)))
		if t.t > 0.0:
			continue
		t.t = BattleSim._wait(float(def.cd) / s._shot_haste(def), t.t)
		var dmg := tower_hit(s, t)
		if def.has("spikes"):
			if s.fx_on:
				s._log({"k": "shot", "def": def, "team": 1, "x": t.x, "y": t.y, "tg": b, "dmg": dmg, "splash": 0.0, "hits": [b, b, b] if def.role == "s" else [b]})   # a frost tower throws all its ice at him
		else:
			s._log_shot(t, 1, b, dmg)
		s._hit(b, dmg, float(def.get("splash", 0.0)), 1, int(def.get("chain", 0)), true)


## Nobody leaves the floor or walks into the boss.
static func _keep_in(s: BattleSim, u: Dictionary) -> void:
	var c := center(s)
	var p := Vector2(u.x, u.y)
	var b: Dictionary = s.hunt.boss
	var bp := Vector2(b.x, b.y)
	var near := float(b.r) + float(u.r) * 0.8
	if p.distance_to(bp) < near:
		p = bp + (p - bp).normalized() * near if p != bp else bp + Vector2(0, near)
	var most := float(s.hunt.floor_r) - float(u.r)
	if p.distance_to(c) > most:
		p = c + (p - c).normalized() * most
	u.x = p.x
	u.y = p.y


static func _cleanup(s: BattleSim) -> void:
	var keep: Array = []
	for u in s.units:
		if u.has("boss") or u.hp > 0:
			keep.append(u)
			continue
		if s.fx_on:
			s._log({"k": "death", "u": u})
		if u.hero:
			s._hero_dead[u.def.id] = HeroPowers.respawn_time(s, u, float(s.cc.hunt.respawn))
	s.units = keep
	if int(s.hunt.phase) != FIGHT:
		return
	if float(s.hunt.clock) <= 0.0:
		s.end_reason = "time"
		s.state = "failed"
