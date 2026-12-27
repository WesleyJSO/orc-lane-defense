class_name TowerPowers
extends RefCounted
## Tower stars (balance.stars, the same rows and Hero Sigils as the heroes): star 1 an ability that the
## tower uses by itself, 2 and 4 passives, 3 and 5 make the ability better (approved by Wesley,
## 2026-12-27). Pure logic for BattleSim and HuntBattle; TowerFx draws what is logged here.
## What lasts lies in sim.zones: spike floors ("spikes"), walls of fire ("fire") and rolling rocks ("rock").
## Orcs in the dark of the Horde Night are not hit. In the Warlord Hunt every ability is one blow on the
## boss (events.castle.stars blow), because he can't be frozen, stunned or pushed.

const PUSH_TIME := 0.25    # s a pushed orc slides back
const ROCK_AIR := 0.35     # s the rock flies before it rolls


# ---------- passives ----------

## Stars a tower has in this battle.
static func stars_of(sim: BattleSim, id: String) -> int:
	return clampi(int(sim.tower_stars.get(id, 0)), 0, HeroPowers.MAX_STARS)


## The passive of star 2 or 4 ({} below it). In the Hunt some towers get something else than range.
static func passive(B: Dictionary, id: String, star: int, hunt: bool) -> Dictionary:
	var p := HeroPowers.spec(B, id)
	if p.is_empty():
		return {}
	return p.hunt2 if star == 2 and hunt and p.has("hunt2") else p["p%d" % star]


## A tower's numbers (BattleSim.leveled) with its star passives in them; k = how much they count (events).
static func starred(B: Dictionary, leveled: Dictionary, stars: int, hunt := false, k := 1.0) -> Dictionary:
	if stars < 2 or HeroPowers.spec(B, str(leveled.id)).is_empty():
		return leveled
	var d := leveled.duplicate()
	for star in [2, 4]:
		if stars < star:
			break
		var e := passive(B, str(d.id), star, hunt)
		var v := float(e.v) * k
		match String(e.k):
			"atk":
				d.dmg_k = float(d.dmg_k) * (1.0 + v)
			"atk_speed":
				d.cd = float(d.cd) / (1.0 + v)
			"range", "splash", "haste":
				d[e.k] = float(d.get(e.k, 0.0)) * (1.0 + v)
			"spikes", "chain":
				d[e.k] = int(d.get(e.k, 0)) + int(round(v))
			"cdr":
				d.cdr = v
	return d


# ---------- every step ----------

## After the auras and the light, before anyone attacks. In the Hunt dt is slower under the lava crust.
static func step(sim: BattleSim, dt: float, army: float) -> void:
	var event := sim.mode == "castle"
	for t in sim.towers:
		if event:
			_buffs(sim, t, dt)
		var st := int(t.get("stars", 0))
		if st < 1:
			continue
		var p := HeroPowers.spec(sim.B, t.def.id)
		if float(t.get("again", 0.0)) > 0.0:   # star 5: the same once more
			t.again -= dt
			if t.again <= 0.0:
				_cast(sim, t, p, st, army, true)
		t.pcd = float(t.get("pcd", float(p.cd) * 0.5)) - dt
		if t.pcd > 0.0:
			continue
		if _cast(sim, t, p, st, army, false):
			t.pcd = float(p.cd) * (1.0 - float(t.def.get("cdr", 0.0)))
			if st >= 5 and p.has("again5") and not sim.is_hunt():
				t.again = float(p.again5)
		else:
			t.pcd = 0.5   # nobody to use it on yet
	_zones(sim, dt)
	_slide(sim, dt)


## What heroes give the towers in the events, where there are no troops: attack speed and damage.
static func _buffs(sim: BattleSim, t: Dictionary, dt: float) -> void:
	t.haste = float(t.get("always", 0.0))
	t.always = 0.0
	t.dmgb = 0.0
	if float(t.get("bh_t", 0.0)) > 0.0:
		t.bh_t -= dt
		t.haste = minf(float(t.haste) + float(t.bh), BattleSim.haste_cap(sim.B))
	if float(t.get("bd_t", 0.0)) > 0.0:
		t.bd_t -= dt
		t.dmgb = maxf(float(t.dmgb), float(t.bd))


## Extra damage for a unit or an event tower during `time` s; a stronger one that still runs stays.
static func rally(o: Dictionary, more: float, time: float) -> void:
	if float(o.get("bd_t", 0.0)) <= 0.0 or float(o.bd) <= more:
		o.bd = more
		o.bd_t = time


## After every attack of the step: frozen orcs take more damage (star 3 of the frost tower) and burst
## when they die (star 5). Orcs that die here pull their neighbours along in the same step.
static func after(sim: BattleSim) -> void:
	for o in sim.units:
		if not o.has("frail"):
			continue
		if float(o.get("ice", 0.0)) <= 0.0:
			o.erase("frail")
			continue
		var lost: float = float(o.frail.hp) - float(o.hp)
		if lost > 0.0:
			o.hp -= lost * float(o.frail.more)
		o.frail.hp = o.hp
		if o.hp <= 0.0 and float(o.frail.burst) > 0.0:
			var rad := float(o.frail.r)
			var near := HeroPowers._orcs_near(sim, o.x, o.y, rad)
			for e in near:
				e.hp -= float(o.maxhp) * float(o.frail.burst) * (1.0 - float(e.shield))
			_fx(sim, "shatter", o, 1, rad, {"hits": near})


# ---------- abilities ----------

static func _hits_in(sim: BattleSim, t: Dictionary, reach: float) -> Array:
	return HeroPowers._orcs_near(sim, t.x, t.y, reach).filter(func(o): return o.y > -0.5 or not sim.camp.is_empty())


static func _cast(sim: BattleSim, t: Dictionary, p: Dictionary, st: int, army: float, again: bool) -> bool:
	var id := String(t.def.id)
	if id == "drum":
		return _drum(sim, t, p, st)
	if sim.is_hunt():
		return _blow(sim, t, p, st)
	var k := sim.star_k("ability")
	var reach := float(t.def.range)
	var hit := sim.tower_hit(t, army) * k
	var near := _hits_in(sim, t, reach)
	if near.is_empty():
		return false
	var at := Vector2(t.x, t.y)
	match id:
		"arrow":
			near.sort_custom(func(a, b): return at.distance_squared_to(Vector2(a.x, a.y)) < at.distance_squared_to(Vector2(b.x, b.y)))
			var hits := near.slice(0, int(p.count))
			var behind: Array = []
			for o in hits:
				if st >= 3:
					var b: Variant = _behind(sim, at, o, float(p.pierce3))
					behind.append(b)
					if b != null:
						sim._hit(b, hit * float(p.mult), 0.0, 1, 0, true)
				sim._hit(o, hit * float(p.mult), 0.0, 1, 0, true)
			_fx(sim, "arrow", t, st, reach, {"hits": hits, "behind": behind})
		"spike":
			var spots := _groups(sim, near, int(p.count5) if st >= 5 else 1, float(p.radius))
			for q in spots:
				sim.zones.append({"k": "spikes", "x": q.x, "y": q.y, "r": float(p.radius), "t": float(p.t), "life": float(p.t), "tick": 0.0, "every": float(p.tick),
					"dmg": hit * float(p.mult), "slow": float(p.slow3) * k if st >= 3 else 0.0, "from": at})
		"ballista":
			var used: Array = []
			for i in (int(p.count5) if st >= 5 else 1):
				var line := _line(sim, at, near, p, used)
				if line.is_empty():
					break
				used.append(line.dir)
				for o in line.hits:
					sim._hit(o, hit * float(p.mult), 0.0, 1, 0, true)
					if st >= 3:
						_stun(o, float(p.stun3) * k)
				_fx(sim, "ballista", t, st, float(p.reach), {"dir": line.dir, "hits": line.hits, "far": line.far})
		"catapult":
			_throw_rock(sim, t, p, st, near, hit * float(p.mult), k)
		"frost":
			for o in near:
				_stun(o, float(p.stun) * k)
				o.ice = maxf(float(o.get("ice", 0.0)), float(p.stun) * k)
				if st >= 3:
					o.frail = {"hp": o.hp, "more": float(p.frail3) * k, "burst": float(p.burst5) * k if st >= 5 else 0.0, "r": float(p.burst_r)}
			_fx(sim, "frost", t, st, reach, {"hits": near})
		"cannon":
			var c: Vector2 = _groups(sim, near, 1, float(p.radius))[0]
			var wide := 1.0 + (float(p.p2.v) * sim.star_k("passive") if st >= 2 else 0.0)
			var rad := float(p.radius) * wide
			var big := HeroPowers._orcs_near(sim, c.x, c.y, rad)
			for o in big:
				o.hp -= hit * float(p.mult) * (1.0 - float(o.shield))
				if st >= 3:
					_push(sim, o, c, float(p.push3) * k)
			var n := int(p.count5) if st >= 5 else int(p.count)
			var spots: Array = []
			var groups: Array = []
			for i in n:   # one ring of small ones around it, two with star 5
				var far := 2.9 if i < 6 else 4.4
				var q: Vector2 = c + Vector2.from_angle((i % 6) * TAU / 6.0 + (0.4 if i < 6 else 0.92)) * far * Vector2(1.0, 0.95)
				var got := HeroPowers._orcs_near(sim, q.x, q.y, float(p.small_r) * wide)
				for o in got:
					o.hp -= hit * float(p.small) * (1.0 - float(o.shield))
				spots.append(q)
				groups.append(got)
			_fx(sim, "cannon", t, st, rad, {"at": c, "hits": big, "pts": spots, "groups": groups, "small": float(p.small_r) * wide})
		"fire":
			var c: Vector2 = _groups(sim, near, 1, 2.0)[0]
			var life := float(p.t5) if st >= 5 else float(p.t)
			var wall := _across(sim, c)
			sim.zones.append({"k": "fire", "x": c.x, "y": c.y, "a": wall[0], "b": wall[1], "r": float(p.radius) * (1.0 + (float(p.p2.v) * sim.star_k("passive") if st >= 2 else 0.0)),
				"t": life, "life": life, "tick": 0.0, "every": float(p.tick), "dmg": hit * float(p.mult), "burn": float(p.burn3) if st >= 3 else 0.0, "from": at})
		"lightning":
			for o in near:
				o.hp -= hit * float(p.mult) * (1.0 - float(o.shield))
				if st >= 3:
					_stun(o, float(p.stun3) * k)
			_fx(sim, "lightning", t, st, reach, {"hits": near})
	return true


## War call: more damage for the troops in reach (star 5: everywhere), in the events for heroes and towers.
static func _drum(sim: BattleSim, t: Dictionary, p: Dictionary, st: int) -> bool:
	var k := sim.star_k("ability")
	var event := sim.mode == "castle"
	var all := st >= 5 or sim.is_hunt()
	if sim.orcs_alive() == 0:
		return false
	var reach := float(t.def.range)
	var at := Vector2(t.x, t.y)
	var mine: Array = sim.units.filter(func(u): return u.team > 0 and u.hp > 0 and (all or at.distance_to(Vector2(u.x, u.y)) <= reach))
	var walls: Array = []
	if event:
		walls = sim.towers.filter(func(o): return o.def.atk > 0 and (all or at.distance_to(Vector2(o.x, o.y)) <= reach))
	if mine.is_empty() and walls.is_empty():
		return false
	for o in mine + walls:
		rally(o, float(p.buff) * k, float(p.t))
	if st >= 3:
		if sim.is_hunt():   # nobody pushes the boss: it hurts him instead
			var best := 0.0
			for o in sim.towers:
				if o.def.atk > 0:
					best = maxf(best, HuntBattle.tower_hit(sim, o))
			sim.hunt.boss.hp -= best * float(sim.cc.stars.push_s) * k
		else:
			for o in HeroPowers._orcs_near(sim, t.x, t.y, float(p.push_r)):
				_push(sim, o, at, float(p.push3) * k)
	_fx(sim, "drum", t, st, maxf(sim.W, sim.H) if all else reach, {"hits": mine})
	return true


## The Hunt: one blow on the boss, a share of what the tower does to him between two abilities.
static func _blow(sim: BattleSim, t: Dictionary, p: Dictionary, st: int) -> bool:
	var c: Dictionary = sim.cc.stars
	var rate := sim._shot_haste(t.def) / float(t.def.cd)
	var dmg := HuntBattle.tower_hit(sim, t) * rate * float(p.cd) * sim.star_k("ability")
	dmg *= float(c.blow) * (1.0 + (float(c.blow3) if st >= 3 else 0.0) + (float(c.blow5) if st >= 5 else 0.0))
	var b: Dictionary = sim.hunt.boss
	var id := String(t.def.id)
	if id == "spike" or id == "fire":   # these burn and sting for a while
		var life := float(p.t5) if st >= 5 and p.has("t5") else float(p.t)
		var z := {"k": "spikes" if id == "spike" else "fire", "x": b.x, "y": b.y, "r": float(b.r) if id == "spike" else 0.8, "t": life, "life": life, "tick": 0.0,
			"every": float(p.tick), "dmg": dmg * float(p.tick) / life, "slow": 0.0, "burn": 0.0, "from": Vector2(t.x, t.y), "boss": true}
		if id == "fire":
			z.a = Vector2(b.x - b.r * 1.3, b.y + b.r * 0.5)
			z.b = Vector2(b.x + b.r * 1.3, b.y + b.r * 0.5)
		sim.zones.append(z)
		return true
	b.hp -= dmg
	var at := Vector2(t.x, t.y)
	var to := Vector2(b.x, b.y)
	_fx(sim, id, t, st, at.distance_to(to) + 2.0, {"hits": [b], "behind": [], "dir": (to - at).normalized(), "far": at.distance_to(to), "at": to, "pts": [], "groups": [], "small": 0.0, "boss": b})
	return true


# ---------- who and where ----------

static func _stun(o: Dictionary, sec: float) -> void:
	o.stun = maxf(float(o.get("stun", 0.0)), sec)


## An orc slides away from p, back to where it came from.
static func _push(sim: BattleSim, o: Dictionary, p: Vector2, far: float) -> void:
	var way := (Vector2(o.x, o.y) - p).normalized()
	if sim.camp.is_empty():
		way = (way * 0.6 + Vector2.UP).normalized()
	else:
		way = (Vector2(o.x, o.y) - Camp.centre(sim)).normalized()
	o.push = way * far / PUSH_TIME
	o.push_t = PUSH_TIME


static func _slide(sim: BattleSim, dt: float) -> void:
	for o in sim.units:
		if float(o.get("push_t", 0.0)) > 0.0:
			o.push_t -= dt
			o.x += o.push.x * dt
			o.y += o.push.y * dt


## The closest orc behind o, seen from `from`, up to `far` S further; null when there is none.
static func _behind(sim: BattleSim, from: Vector2, o: Dictionary, far: float) -> Variant:
	var p := Vector2(o.x, o.y)
	var way := (p - from).normalized()
	var best: Variant = null
	var bd := far
	for e in HeroPowers._orcs_near(sim, p.x + way.x * far * 0.5, p.y + way.y * far * 0.5, far * 0.5 + 0.5):
		if e.id == o.id:
			continue
		var d := Vector2(e.x, e.y) - p
		var ahead := d.dot(way)
		if ahead > 0.1 and ahead < bd and absf(d.dot(way.orthogonal())) < float(e.r) + 0.3:
			bd = ahead
			best = e
	return best


## The spots with the most orcs around them, at least two radii apart.
static func _groups(sim: BattleSim, orcs: Array, n: int, rad: float) -> Array:
	var out: Array = []
	for i in n:
		var best := Vector2.INF
		var bn := 0
		for o in orcs:
			var p := Vector2(o.x, o.y)
			if out.any(func(q): return p.distance_to(q) < rad * 2.0):
				continue
			var m := HeroPowers._orcs_near(sim, p.x, p.y, rad).size()
			if m > bn:
				bn = m
				best = p
		if bn == 0:
			break
		out.append(best)
	return out


## The direction in which one spear hits most orcs: {dir, hits, far}; not close to one in `used`.
static func _line(sim: BattleSim, at: Vector2, near: Array, p: Dictionary, used: Array) -> Dictionary:
	var best := {}
	var reach := float(p.reach)
	var all := _hits_in(sim, {"x": at.x, "y": at.y}, reach)
	var most := 0
	for i in range(0, near.size(), maxi(1, near.size() / 24)):   # enough directions, however many orcs
		var dir := (Vector2(near[i].x, near[i].y) - at).normalized()
		if used.any(func(q): return absf(dir.angle_to(q)) < 0.25):
			continue
		var hits := all.filter(func(o):
			var d := Vector2(o.x, o.y) - at
			return d.dot(dir) > 0.0 and absf(d.dot(dir.orthogonal())) < float(p.width) + float(o.r))
		if hits.size() > most:
			most = hits.size()
			best = {"dir": dir, "hits": hits, "far": reach}
	return best


## The two ends of a wall of fire through c: across the road, or across the way to the bonfire.
static func _across(sim: BattleSim, c: Vector2) -> Array:
	if not sim.camp.is_empty():
		var side := (c - Camp.centre(sim)).normalized().orthogonal() * 3.5
		return [c - side, c + side]
	var a := c.x
	var b := c.x
	while a > c.x - 6.0 and not sim.is_high(a - 0.5, c.y):
		a -= 0.5
	while b < c.x + 6.0 and not sim.is_high(b + 0.5, c.y):
		b += 0.5
	return [Vector2(a, c.y), Vector2(b, c.y)]


# ---------- what lasts ----------

## The rock lands on the road before the orc closest to the player and rolls up against the others.
static func _throw_rock(sim: BattleSim, t: Dictionary, p: Dictionary, st: int, near: Array, dmg: float, k: float) -> void:
	var first: Dictionary = near[0]
	var from := Vector2(t.x, t.y)
	for o in near:
		if (o.y > first.y) if sim.camp.is_empty() else (from.distance_to(Vector2(o.x, o.y)) < from.distance_to(Vector2(first.x, first.y))):
			first = o
	var rad := float(p.radius) * (1.0 + (float(p.p2.v) * sim.star_k("passive") if st >= 2 else 0.0))
	var z := {"k": "rock", "x": first.x, "y": first.y, "r": rad, "team": 1, "route": int(first.get("route", 0)), "spd": float(p.speed), "slow": 0.0, "air": ROCK_AIR,
		"left": float(p.reach), "dmg": dmg, "stun": float(p.stun3) * k if st >= 3 else 0.0, "split": int(p.split5) if st >= 5 else 0, "split_reach": float(p.split_reach),
		"hit": {}, "dir": Vector2.UP, "from": from, "t": 1.0, "life": 1.0, "rolled": 0.0}
	if not sim.camp.is_empty():
		z.dir = (Vector2(first.x, first.y) - from).normalized()
		z.free = true
	else:
		z.y = minf(float(first.y) + 1.0, sim.H - 1.0)
	sim.zones.append(z)


static func _roll(sim: BattleSim, z: Dictionary, dt: float) -> void:
	if z.air > 0.0:
		z.air -= dt
		return
	var was := Vector2(z.x, z.y)
	var d: float = z.spd * dt
	if z.get("free", false):   # straight on
		z.x += z.dir.x * d
		z.y += z.dir.y * d
		if sim.camp.is_empty() and sim.is_high(z.x, z.y):
			z.left = 0.0
	elif sim.routes.is_empty():
		sim._march(z, d)
	else:
		var v: Vector2 = sim._flow[z.route][0][sim._tile(z.x, z.y)]
		if v.length() < 0.1:
			v = z.dir
		z.x += v.x * d
		z.y += v.y * d
	var way := Vector2(z.x, z.y) - was
	if way.length() > 0.001:
		z.dir = way.normalized()
	z.left -= d
	z.rolled += d
	for o in HeroPowers._orcs_near(sim, z.x, z.y, z.r):
		if z.hit.has(o.id):
			continue
		z.hit[o.id] = true
		o.hp -= z.dmg * (1.0 - float(o.shield))
		if z.stun > 0.0:
			_stun(o, z.stun)
		_fx(sim, "bump", o, 1, 0.6)
	if z.left > 0.0 and z.y > 0.0 and z.y < sim.H and z.x > 0.0 and z.x < sim.W:
		return
	z.t = 0.0
	for i in int(z.split):
		var n := z.duplicate()
		n.merge({"split": 0, "left": z.split_reach, "r": z.r * 0.6, "free": true, "dir": z.dir.rotated((i - (z.split - 1) * 0.5) * 0.6), "t": 1.0, "hit": z.hit.duplicate(), "x": was.x, "y": was.y}, true)
		sim.zones.append(n)


static func _zones(sim: BattleSim, dt: float) -> void:
	var event := sim.mode == "castle"
	for z in sim.zones.duplicate():   # a rock that ends adds its pieces
		if z.k == "rock":
			_roll(sim, z, dt)
			continue
		z.t -= dt
		var on := _inside(sim, z)
		for o in on:
			if float(z.get("slow", 0.0)) > 0.0:
				o.slow = maxf(float(o.slow), float(z.slow))
			if float(z.get("burn", 0.0)) > 0.0:   # it goes on for a while after the fire
				o.scorch = float(z.burn)
				o.scorch_dmg = float(z.dmg) / float(z.every)
		z.tick -= dt
		if z.tick > 0.0:
			continue
		z.tick += float(z.every)
		for o in on:
			o.hp -= float(z.dmg) * (1.0 - float(o.shield))
	sim.zones = sim.zones.filter(func(z): return z.t > 0.0)
	for o in sim.units:
		if float(o.get("scorch", 0.0)) > 0.0:
			var fresh: bool = float(o.get("scorch_was", 0.0)) < float(o.scorch)
			if not fresh and not sim._in_dark(o):   # out of the wall
				o.hp -= float(o.scorch_dmg) * dt * (1.0 - float(o.shield))
			o.scorch -= dt
			o.scorch_was = o.scorch


## Orcs on a spike floor or in a wall of fire.
static func _inside(sim: BattleSim, z: Dictionary) -> Array:
	if z.get("boss", false):
		return [sim.hunt.boss]
	if z.k == "spikes":
		return HeroPowers._orcs_near(sim, z.x, z.y, z.r)
	var a: Vector2 = z.a
	var b: Vector2 = z.b
	var mid := (a + b) / 2.0
	return HeroPowers._orcs_near(sim, mid.x, mid.y, a.distance_to(b) / 2.0 + z.r).filter(func(o):
		var p := Vector2(o.x, o.y)
		return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= z.r + float(o.r) * 0.5)


## Tells TowerFx what to draw.
static func _fx(sim: BattleSim, id: String, t: Dictionary, st: int, rad: float, more := {}) -> void:
	if not sim.fx_on:
		return
	var e := {"k": "power", "tower": id, "u": t, "st": st, "x": t.x, "y": t.y, "r": rad}
	e.merge(more, true)
	sim._log(e)
