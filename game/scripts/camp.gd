class_name Camp
extends RefCounted
## Horde Night (balance events.horde.camp): an open field at night with a bonfire in the middle.
## Orcs come from every side. The bonfire is what you defend (BattleSim.gate_hp) and also the light:
## only orcs that are lit can be hit, by anything; a hero in the dark walks back to the light. Orcs at the fire shrink the light; after a few
## seconds without a hit it grows back to its full reach. Torches are thrown by themselves where most
## orcs stand in the dark; who gets into their light burns for a while, also after going back into the dark
## (the only harm there). Kills charge the Great Flame, a ring of fire that goes off by itself.
## A night ends when all of its orcs are dead. Nothing here needs a tap: the player buys upgrades
## (cc.camp.ups) with event gold. The rules are pure, like BattleSim; EventView and Ground draw them.

const LOOK := 0.4          # s between two looks for somebody to go for
const TRIES := 20          # spots compared for each torch
const BURN_EVERY := 0.5    # s between two bites of a burn


## State of a fresh camp, kept in BattleSim.camp ({} = no camp).
static func fresh(cc: Dictionary) -> Dictionary:
	return {"light": float(cc.camp.reach), "quiet": 99.0, "torches": [], "torch_t": float(cc.camp.torch_first),
		"charge": 0.0, "ring": -1.0, "hit": {}, "k0": 0, "hot": 0.0, "hot_t": 0.0}


static func centre(s: BattleSim) -> Vector2:
	return Vector2(float(s.cc.camp.x), float(s.cc.camp.y))


# ---------- upgrades ----------

static func up(cc: Dictionary, id: String) -> Dictionary:
	for u in cc.camp.ups:
		if str(u.id) == id:
			return u
	return {}


## What an upgrade gives at level lv: reach (S), torches per throw, seconds between throws, damage.
## "burn" is the other gift of fire_torches: damage per second in a torch's light.
static func value(cc: Dictionary, id: String, lv: int) -> float:
	var c: Dictionary = cc.camp
	match id:
		"fire_reach":
			return minf(float(c.reach_max), float(c.reach) + float(c.reach_step) * lv)
		"fire_torches":
			var n := 1
			for at in c.torch_at:
				if lv >= int(at):
					n += 1
			return n
		"burn":
			return float(c.burn) * BattleSim.castle_mult(cc, lv)
		"fire_speed":
			return maxf(float(c.torch_min), float(c.torch_every) / (1.0 + float(c.torch_step) * lv))
		"fire_flame":
			return float(c.flame_atk) * BattleSim.castle_mult(cc, lv)
	return 0.0


static func maxed(cc: Dictionary, id: String, lv: int) -> bool:
	return id != "fire_torches" and is_equal_approx(value(cc, id, lv), value(cc, id, lv + 1))


static func cost(cc: Dictionary, id: String, lv: int) -> float:
	var u := up(cc, id)
	return float(u.cost) * pow(float(u.growth), lv)


static func _now(s: BattleSim, id: String) -> float:
	return value(s.cc, id, int(s.tower_levels.get("fire_torches" if id == "burn" else id, 0)))


# ---------- light ----------

## How far the bonfire lights now: its full reach, less while it is hurt.
static func light(s: BattleSim) -> float:
	var c: Dictionary = s.cc.camp
	var life := clampf(s.gate_hp / maxf(1.0, s.gate_max), 0.0, 1.0)
	var r := maxf(float(c.light_min), _now(s, "fire_reach") * lerpf(float(c.light_low), 1.0, life))
	# after the Great Flame the camp stays bright for a while, so more orcs can be hit (Wesley, 2026-12-24);
	# the last second fades back
	var glow := float(s.camp.get("glow", 0.0))
	if float(s.camp.ring) > 0.0:
		r = maxf(r, float(s.camp.ring))
	if glow > 0.0:
		r = maxf(r, lerpf(r, float(c.flame_r), clampf(glow, 0.0, 1.0)))
	return r


## An orc hits the bonfire.
static func hurt(s: BattleSim, dmg: float) -> void:
	s.gate_hp -= dmg
	s.camp.quiet = 0.0


static func step(s: BattleSim, dt: float) -> void:
	var c: Dictionary = s.cc.camp
	var m: Dictionary = s.camp
	m.quiet += dt
	if float(m.get("glow", 0.0)) > 0.0:
		m.glow = float(m.glow) - dt
	if m.quiet >= float(c.regen_wait):
		s.gate_hp = minf(s.gate_max, s.gate_hp + s.gate_max * float(c.regen) * dt)
	m.light = light(s)
	m.hot_t -= dt
	if m.hot_t <= 0.0:  # a bigger group comes from one side, another one every hot_s
		m.hot_t = float(c.hot_s)
		m.hot = s._rng.randf() * TAU
	for t in m.torches:
		if t.air > 0.0:
			t.air -= dt
		else:
			t.left -= dt
	m.torches = m.torches.filter(func(t): return t.left > 0.0)
	_mark(s)
	_burn(s, dt)
	m.torch_t -= dt
	if m.torch_t <= 0.0:
		m.torch_t = _now(s, "fire_speed") if _throw(s) else 0.5
	_great_flame(s, dt)


## Is p lit by the bonfire, the Great Flame's ring or a torch on the ground? Nothing else gives light
## (Wesley, 2026-12-26). torch_only: by a torch.
static func lit(s: BattleSim, p: Vector2, torch_only := false) -> bool:
	if not torch_only and p.distance_squared_to(centre(s)) <= float(s.camp.light) * float(s.camp.light):
		return true
	var r := float(s.cc.camp.torch_r)
	for t in s.camp.torches:
		if t.air <= 0.0 and p.distance_squared_to(Vector2(t.x, t.y)) <= r * r:
			return true
	return false


## Which orcs are lit, and which ones a torch sets on fire (torches don't add up).
static func _mark(s: BattleSim) -> void:
	for o in s.units:
		if o.team > 0:
			continue
		var p := Vector2(o.x, o.y)
		if lit(s, p, true):
			o.lit = true
			o.burn = float(s.cc.camp.burn_s)
		else:
			o.lit = lit(s, p)


## Burning orcs lose life every BURN_EVERY s, in the dark too, until burn_s after the torch's light.
static func _burn(s: BattleSim, dt: float) -> void:
	var dmg := _now(s, "burn") * (1.0 + s.tower_bonus) * BURN_EVERY
	for o in s.units:
		if o.team > 0 or float(o.get("burn", 0.0)) <= 0.0:
			continue
		o.burn = float(o.burn) - dt
		o.burn_t = float(o.get("burn_t", BURN_EVERY)) - dt
		if o.burn_t <= 0.0:
			o.burn_t += BURN_EVERY
			o.hp -= dmg * (1.0 - o.shield)


## Throws the torches of one round, each where it lights most orcs. False when no orc is in the dark.
static func _throw(s: BattleSim) -> bool:
	var r := float(s.cc.camp.torch_r)
	var from := centre(s)
	var dark: Array = []
	for o in s.units:
		if o.team > 0 or o.get("lit", false) or o.x < 0.5 or o.y < 0.5 or o.x > s.W - 0.5 or o.y > s.H - 0.5:
			continue
		var p := Vector2(o.x, o.y)
		if not s.camp.torches.any(func(t): return p.distance_to(Vector2(t.x, t.y)) < r):
			dark.append(p)
	if dark.is_empty():
		return false
	for i in int(_now(s, "fire_torches")):
		if dark.is_empty():
			break
		var best: Vector2 = dark[0]
		var most := 0
		for k in mini(TRIES, dark.size()):
			var p: Vector2 = dark[s._rng.randi() % dark.size()]
			var n := 0
			for q in dark:
				if p.distance_squared_to(q) < r * r:
					n += 1
			if n > most:
				most = n
				best = p
		var fly := clampf(from.distance_to(best) / float(s.cc.camp.torch_fly), 0.2, 1.2)
		s.camp.torches.append({"x": best.x, "y": best.y, "air": fly, "fly": fly, "left": float(s.cc.camp.torch_s)})
		dark = dark.filter(func(q): return q.distance_to(best) >= r)
	return true


## Kills charge it; full, and with orcs in its reach, a ring of fire runs out from the bonfire and
## burns each orc it passes once.
static func _great_flame(s: BattleSim, dt: float) -> void:
	var c: Dictionary = s.cc.camp
	var m: Dictionary = s.camp
	var got: int = s.kills - int(m.k0) if s.kills >= int(m.k0) else s.kills
	m.k0 = s.kills
	var mid := centre(s)
	if m.ring < 0.0:
		m.charge = minf(1.0, m.charge + got / float(c.flame_kills))
		if m.charge < 1.0:
			return
		var near := 0
		for o in s.units:
			if o.team < 0 and mid.distance_to(Vector2(o.x, o.y)) < float(c.flame_r):
				near += 1
		if near < int(c.flame_min):
			return
		m.ring = 0.0
		m.charge = 0.0
		m.hit = {}
	m.ring += float(c.flame_speed) * dt
	var dmg := _now(s, "fire_flame") * (1.0 + s.tower_bonus)
	for o in s.units:
		if o.team < 0 and not m.hit.has(o.id) and mid.distance_to(Vector2(o.x, o.y)) <= m.ring:
			m.hit[o.id] = true
			o.hp -= dmg * (1.0 - o.shield)
	if m.ring >= float(c.flame_r):
		m.ring = -1.0
		m.glow = float(c.get("flame_glow_s", 0.0))


# ---------- units ----------

## Where the next orc comes in: just outside the field, on any side, more often on the hot one.
static func spawn_point(s: BattleSim) -> Vector2:
	var a := s._rng.randf() * TAU
	if s._rng.randf() < float(s.cc.camp.hot_share):
		a = float(s.camp.hot) + s._rng.randf_range(-0.5, 0.5)
	var d := Vector2.from_angle(a)
	var from := centre(s)
	var tx := 1e9 if absf(d.x) < 0.001 else ((s.W - from.x) if d.x > 0.0 else from.x) / absf(d.x)
	var ty := 1e9 if absf(d.y) < 0.001 else ((s.H - from.y) if d.y > 0.0 else from.y) / absf(d.y)
	return from + d * (minf(tx, ty) + 0.6 + s._rng.randf())


static func act(s: BattleSim, u: Dictionary, dt: float) -> void:
	if float(u.get("stun", 0.0)) > 0.0:
		return
	if u.team > 0:
		_hero(s, u, dt)
	else:
		_orc(s, u, dt)


static func _orc(s: BattleSim, u: Dictionary, dt: float) -> void:
	var c: Dictionary = s.cc.camp
	var mid := centre(s)
	var far := mid.distance_to(Vector2(u.x, u.y)) - float(c.fire_r) - float(u.r)
	var pace: float = dt * (1.0 - float(u.slow))
	if u.def.role == "s":  # shaman and drummer stay behind the others
		s._support(u, dt)
		if far > 3.0:
			s._walk_to(u, mid.x, mid.y, pace)
		return
	var tg: Variant = s._foe(u, dt)
	u.tg = tg
	if tg != null:
		u.t -= dt * (1.0 + u.haste)
		if u.t <= 0.0:
			u.t = BattleSim._wait(u.cd, u.t)
			s._strike(u, tg, u.atk)
		return
	u.look = float(u.get("look", s._rng.randf() * LOOK)) - dt
	if u.look <= 0.0:
		u.look = LOOK
		u.prey = s._find_target(u.x, u.y, u.team, u.r, float(c.orc_sight))
	var prey: Variant = u.get("prey")
	if prey != null and prey.hp > 0:
		s._walk_to(u, prey.x, prey.y, pace)
		return
	# archers come into the light to shoot the fire, so whoever hurts it can be hit back
	if far > clampf(float(s.camp.light) - float(c.fire_r) - 1.0, 0.4, maxf(0.4, float(u.range))):
		s._walk_to(u, mid.x, mid.y, pace)
		return
	u.t -= dt * (1.0 + u.haste)
	if u.t <= 0.0:
		u.t = BattleSim._wait(u.cd, u.t)
		hurt(s, u.atk)
		s._log_shot(u, u.team, {"id": -1, "x": mid.x, "y": mid.y, "r": 0.0, "hp": 0.0})
		if u.def.get("explode", false):
			u.hp = 0.0


## Where hero number i waits: one side of the triangle around the fire. When the light is smaller
## than that, closer to the fire, so nobody waits in the dark.
static func home(s: BattleSim, i: int) -> Vector2:
	var list: Array = s.cc.camp.homes
	var h: Array = list[posmod(i, list.size())]
	var mid := centre(s)
	return mid + (Vector2(float(h[0]), float(h[1])) - mid).limit_length(maxf(float(s.camp.light) - 0.5, 0.0))


## Can hero u walk to orc o, up to `reach` from it, without a step in the dark?
static func _bright_way(s: BattleSim, u: Dictionary, o: Dictionary, reach: float) -> bool:
	var from := Vector2(u.x, u.y)
	var d := Vector2(o.x, o.y) - from
	var go := maxf(0.0, d.length() - reach)
	var n := int(ceil(go))
	for k in n:
		if not lit(s, from + d.normalized() * go * (k + 1) / n):
			return false
	return true


## Heroes go for the closest lit orc near the camp that they can reach in the light, and back to their
## place when there is none. In the dark a hero never fights: back to the light first (Wesley, 2026-12-26).
static func _hero(s: BattleSim, u: Dictionary, dt: float) -> void:
	var place := home(s, int(u.get("home_i", 0)))
	if not lit(s, Vector2(u.x, u.y)):
		u.tg = null
		u.prey = null
		s._walk_to(u, place.x, place.y, dt)
		return
	if u.def.role == "s":
		s._support(u, dt)
	else:
		var tg: Variant = s._find_target(u.x, u.y, u.team, u.r, u.range)
		u.tg = tg
		if tg != null:
			u.t -= dt * (1.0 + u.haste)
			if u.t <= 0.0:
				u.t = BattleSim._wait(u.cd, u.t)
				s.blow_of(u, tg)
			return
	u.look = float(u.get("look", 0.0)) - dt
	var o: Variant = u.get("prey")
	if u.look <= 0.0 or o == null or o.hp <= 0:
		u.look = LOOK
		o = null
		var mid := centre(s)
		var bd := 1e9
		var arm := float(u.range) * 0.7 if u.def.role == "s" else float(u.range) + float(u.r)
		for e in s.units:
			if e.team < 0 and e.hp > 0 and e.get("lit", false) and mid.distance_to(Vector2(e.x, e.y)) < float(s.cc.camp.hero_leash):
				var d := Vector2(e.x - u.x, e.y - u.y).length_squared()
				if d < bd and _bright_way(s, u, e, arm):
					bd = d
					o = e
		u.prey = o
	if s._turns(u, o, place.x, place.y, dt):
		return
	if o == null:
		s._walk_to(u, place.x, place.y, dt)
	elif u.def.role != "s" or Vector2(o.x - u.x, o.y - u.y).length() > float(u.range) * 0.7:
		s._walk_to(u, o.x, o.y, dt)


## Nobody stands in the fire, and orcs walk around the towers. Pushed a bit sideways too, so an orc
## that walks straight at a tower slips past it.
static func clamp_unit(s: BattleSim, u: Dictionary) -> void:
	var blocks: Array = [[centre(s), float(s.cc.camp.fire_r)]]
	if u.team < 0:
		for t in s.towers:
			blocks.append([Vector2(t.x, t.y), float(t.r)])
	for b in blocks:
		var d: Vector2 = Vector2(u.x, u.y) - b[0]
		var need: float = b[1] + float(u.r)
		var l := d.length()
		if l >= need:
			continue
		d = d / l if l > 0.01 else Vector2.RIGHT
		var side := d.orthogonal() * (1.0 if int(u.id) % 2 == 0 else -1.0)
		var out: Vector2 = d * minf(need - l, 0.2) + side * 0.03
		u.x += out.x
		u.y += out.y
	u.x = clampf(u.x, -2.0, s.W + 2.0)
	u.y = clampf(u.y, -2.0, s.H + 2.0)
