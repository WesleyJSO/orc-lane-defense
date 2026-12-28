class_name HeroPowers
extends RefCounted
## Hero stars (balance.stars): Hero Sigils buy stars, each star raises the hero's level cap and
## unlocks the next row: 1 ability, 2 passive, 3 ability improvement, 4 passive, 5 improvement.
## They work in the events too, as much as events.castle.stars says (BattleSim.star_k); there are no
## troops there, so what helps troops helps heroes and towers (Wesley, 2026-12-25). Towers: TowerPowers.
## Pure logic for BattleSim.

const MAX_STARS := 5


## Level cap of a hero or a tower, from its stars.
static func level_cap(B: Dictionary, is_hero: bool, stars: int) -> int:
	var s: Dictionary = B.stars
	if not is_hero:
		return int(s.tower_cap) + int(s.tower_cap_per_star) * clampi(stars, 0, MAX_STARS)
	return int(s.cap_base) + int(s.cap_per_star) * clampi(stars, 0, MAX_STARS)


## Sigils for the next star (stars -> stars + 1); -1 when maxed.
static func star_cost(B: Dictionary, tier: int, stars: int) -> int:
	var s: Dictionary = B.stars
	if stars >= MAX_STARS:
		return -1
	return int(ceil(float(s.costs[stars]) * float(s.tier_mult[clampi(tier, 1, 3) - 1])))


## Army damage and life bonus for one owned hero with `stars` stars.
static func owned_bonus(B: Dictionary, stars: int) -> float:
	return float(B.stars.owned_base) + float(B.stars.owned_per_star) * clampi(stars, 0, MAX_STARS)


## Damage bonus for every tower from one owned tower with `stars` stars.
static func tower_owned(B: Dictionary, stars: int) -> float:
	return float(B.stars.tower_owned_base) + float(B.stars.tower_owned_per_star) * clampi(stars, 0, MAX_STARS)


static func spec(B: Dictionary, id: String) -> Dictionary:
	return B.stars.powers.get(id, {})


## Passives (star 2 and 4) on a hero that just joined the lane or the event.
static func on_spawn(sim: BattleSim, u: Dictionary) -> void:
	var st := int(sim.hero_stars.get(u.def.id, 0))
	var p := spec(sim.B, u.def.id)
	if sim.reborn == String(u.def.id):  # brought back by the Chaplain: light falls on it
		sim.reborn = ""
		_fx(sim, "revive", u, 1.0)
	if st < 1 or p.is_empty():
		return
	u.pcd = float(p.cd) * 0.5 if p.has("cd") else 0.0
	passives(sim, u)


## Puts the passives on fresh numbers of u. own_only: just its life and damage (a level bought in an event).
static func passives(sim: BattleSim, u: Dictionary, own_only := false) -> void:
	var st := int(sim.hero_stars.get(u.def.id, 0))
	var p := spec(sim.B, u.def.id)
	if st < 1 or p.is_empty():
		return
	u.stars = st
	for k in ["p2", "p4"]:
		if st < (2 if k == "p2" else 4):
			continue
		var e: Dictionary = p[k]
		var v := float(e.v) * sim.star_k("passive")
		var what := String(e.k)
		if sim.is_hunt():   # no range there: more damage or a stronger help instead, like the towers
			what = {"range": "atk", "aura": "haste"}.get(what, what)
		if own_only and not what in ["hp", "atk"]:
			continue
		match what:
			"hp":
				u.hp *= 1.0 + v
				u.maxhp *= 1.0 + v
				u.hpm = 1.0 + v
			"atk":
				u.atk *= 1.0 + v
			"atk_speed":
				u.cd /= 1.0 + v
			"range":
				u.range *= 1.0 + v
			"heal":
				u.healm = 1.0 + v
			"aura":
				u.aura = float(u.def.range) * (1.0 + v)
			"haste":
				u.hastem = 1.0 + v
			"chain":
				u.chain_x = maxi(1, int(round(v)))
			"cdr":
				u.cdr = v
			"shield":
				u.shieldm = 1.0 + v
			"army_hp":
				pass  # applied to troops by BattleSim.army_hp_bonus


## Extra army life from star 2 passives that raise the whole army (the Warden).
static func army_hp(B: Dictionary, stars: Dictionary, heroes: Array) -> float:
	var out := 0.0
	for h in heroes:
		var p := spec(B, h.id)
		if not p.is_empty() and int(stars.get(h.id, 0)) >= 2 and String(p.p2.k) == "army_hp":
			out += float(p.p2.v)
	return out


## Every step after the auras: timed effects, banners, and hero abilities.
static func step(sim: BattleSim, dt: float, army: float) -> void:
	for u in sim.units:
		u.dmgb = 0.0
		if u.get("stun", 0.0) > 0.0:
			u.stun = maxf(0.0, u.stun - dt)
			u.ice = maxf(0.0, float(u.get("ice", 0.0)) - dt)
		if u.get("bh_t", 0.0) > 0.0:
			u.bh_t -= dt
			u.haste = minf(u.haste + float(u.bh), BattleSim.haste_cap(sim.B))   # Time Ward adds to the drums
		if u.get("bsl_t", 0.0) > 0.0:
			u.bsl_t -= dt
			u.slow = maxf(u.slow, float(u.bsl))
		if u.get("bd_t", 0.0) > 0.0:
			u.bd_t -= dt
			u.dmgb = maxf(u.dmgb, float(u.bd))
		if u.get("ba_t", 0.0) > 0.0:
			u.ba_t -= dt
			u.shield = maxf(u.shield, float(u.ba))
	_banners(sim, dt)
	for u in sim.units:
		if u.team != 1 or not u.hero or int(u.get("stars", 0)) < 1:
			continue
		var p := spec(sim.B, u.def.id)
		var st := int(u.stars)
		var ek := sim.star_k("ability")
		if p.has("always5") and st >= 5:
			for o in sim.units:
				if o.team == 1:
					o.haste = minf(o.haste + float(p.always5) * ek, BattleSim.haste_cap(sim.B))
			for t in _walls(sim):
				t.always = maxf(float(t.get("always", 0.0)), float(p.always5) * ek)
		if u.get("spin", 0.0) > 0.0:
			_spin(sim, u, p, dt, army)
		if u.get("aegis", 0.0) > 0.0:
			u.aegis -= dt
			if u.aegis <= 0.0 and st >= 3:
				_fx(sim, "burst", u, float(u.range), {"hits": _orcs_near(sim, u.x, u.y, float(u.range))})
				_area(sim, u.x, u.y, float(u.range), army * float(p.burst3) * ek, u)
		if not p.has("cd"):
			continue
		u.pcd = float(u.get("pcd", 0.0)) - dt
		if u.pcd > 0.0:
			continue
		if _cast(sim, u, p, st, army):
			u.casts = int(u.get("casts", 0)) + 1
			u.pcd = float(p.cd) * (1.0 - float(u.get("cdr", 0.0)))
		else:
			u.pcd = 0.5  # nobody to use it on yet


## Damage of one hero hit, the base of its ability damage.
static func _hit_of(u: Dictionary, army: float) -> float:
	return float(u.atk) + float(u.get("share", 0.0)) * army


## The towers, where they get what the abilities give: in the events, up to rad S away.
static func _walls(sim: BattleSim, x := 0.0, y := 0.0, rad := 1e9) -> Array:
	if sim.mode != "castle":
		return []
	return sim.towers.filter(func(t): return sim.is_hunt() or Vector2(t.x - x, t.y - y).length() <= rad)


## An orc can't move for sec s. The Hunt's boss can't be stopped: hits of damage instead.
static func stun(sim: BattleSim, o: Dictionary, sec: float, hit: float) -> void:
	if o.has("boss"):
		o.hp -= hit * sec * float(sim.cc.stars.control)
	else:
		o.stun = maxf(float(o.get("stun", 0.0)), sec)


## How far a hero looks for orcs to use its ability on. In the events no army holds them close, so
## at least as far as it shoots (the Ranger never saw any in the Castle Siege).
static func _sight(sim: BattleSim, u: Dictionary) -> float:
	return maxf(float(sim.B.sight), float(u.range)) if sim.mode == "castle" else float(sim.B.sight)


static func _cast(sim: BattleSim, u: Dictionary, p: Dictionary, st: int, army: float) -> bool:
	var k := sim.star_k("ability")
	var full := _hit_of(u, army)
	var base := full * k
	match String(u.def.id):
		"captain":
			var rad := float(p.radius3) if st >= 3 else float(p.radius)
			var hit := _orcs_near(sim, u.x, u.y - 0.8, rad)
			if hit.is_empty():
				return false
			for o in hit:
				stun(sim, o, float(p.stun) * k, full)
			if st >= 5:
				for o in _allies_near(sim, u.x, u.y, 4.0) + _walls(sim, u.x, u.y, 4.0):
					TowerPowers.rally(o, float(p.buff) * k, float(p.buff_t))
			_fx(sim, "captain", u, rad, {"hits": hit})
			return true
		"ranger", "warlord":
			var n := int(p.count5) if st >= 5 else 1
			var from := Vector2(u.x, u.y)
			var size := 0.0
			var spots: Array = []   # for HeroFx: the groups it hits, and who stood there
			var groups: Array = []
			for i in n:
				var c: Variant = _crowd(sim, u, _sight(sim, u))
				if c == null:
					break
				var rad := float(p.get("radius3", p.radius)) if st >= 3 else float(p.radius)
				var mult := float(p.mult) * (1.0 + (float(p.get("burn3", 0.0)) if st >= 3 else 0.0))
				var at := Vector2(c.x, c.y)
				if sim.fx_on:
					groups.append(_orcs_near(sim, at.x, at.y, rad))
				_area(sim, c.x, c.y, rad, base * mult, u)
				if p.has("stun3") and st >= 3:
					for o in _orcs_near(sim, c.x, c.y, rad):
						stun(sim, o, float(p.stun3) * k, full)
				if u.def.id == "warlord" and i == 0:
					u.x = c.x
					u.y = c.y + 0.8
				size = rad
				spots.append(at)
			if spots.is_empty():
				return false
			_fx(sim, String(u.def.id), u, size, {"x": from.x, "y": from.y, "pts": spots, "groups": groups})
			return true
		"chaplain":
			var allies := _allies_near(sim, u.x, u.y, float(u.range) * 1.5)
			if allies.is_empty():
				return false
			for o in allies:
				BattleSim.heal(o, float(p.heal) * k * float(u.get("healm", 1.0)))
				if st >= 3:
					o.ba = float(p.armor3) * k
					o.ba_t = float(p.armor_t)
			_fx(sim, "chaplain", u, float(u.range) * 1.5)
			return true
		"sage":
			if _orcs_near(sim, u.x, u.y, _sight(sim, u)).is_empty():
				return false
			var rad := float(u.get("aura", u.range)) * 1.5
			for o in _allies_near(sim, u.x, u.y, rad) + _walls(sim, u.x, u.y, rad):
				o.bh = float(p.haste) * k
				o.bh_t = float(p.t)
			if st >= 3:
				for o in _orcs_near(sim, u.x, u.y, rad * 1.5):
					o.bsl = float(p.slow3) * k
					o.bsl_t = float(p.t)
			_fx(sim, "sage", u, rad)
			return true
		"champion":
			if _orcs_near(sim, u.x, u.y, float(p.radius) + 1.0).is_empty():
				return false
			u.spin = float(p.t)
			u.spin_tick = 0.0
			return true
		"stormcaller":
			var orcs: Array = []
			for o in sim.units:
				if o.team < 0 and o.hp > 0 and (o.y > 0.5 or not sim.camp.is_empty()) and not sim._in_dark(o):
					orcs.append(o)
			if orcs.is_empty():
				return false
			orcs.sort_custom(func(a, b): return a.hp > b.hp)
			var n := int(p.count)
			_fx(sim, "stormcaller", u, 1.0, {"hits": orcs.slice(0, n)})
			for _k in (2 if st >= 5 else 1):
				for o in orcs.slice(0, n):
					o.hp -= base * float(p.mult)
					if st >= 3:
						stun(sim, o, float(p.stun3) * k, full)
			return true
		"oracle":
			var allies := _allies_near(sim, u.x, u.y, float(u.range) * 1.5)
			if allies.is_empty() or _orcs_near(sim, u.x, u.y, _sight(sim, u)).is_empty():
				return false
			for o in allies:
				o.hp += o.maxhp * float(p.shield) * k * float(u.get("shieldm", 1.0))
			u.aegis = float(p.t)
			if st >= 5 and not sim.froze:
				sim.froze = true
				_fx(sim, "freeze", u, sim.H)
				for o in sim.units:
					if o.team < 0 and not sim._in_dark(o):
						stun(sim, o, float(p.freeze5) * k, army * 0.5)
						if not o.has("boss"):
							o.ice = float(p.freeze5) * k  # stunned by ice: only the drawing differs
			_fx(sim, "oracle", u, float(u.range) * 1.5, {"hits": allies,
				"gain": float(p.shield) * k * float(u.get("shieldm", 1.0)), "time": float(p.t)})
			return true
		"warden":
			if _orcs_near(sim, u.x, u.y, _sight(sim, u)).is_empty():
				return false
			var n := int(p.count5) if st >= 5 else 1
			for i in n:
				var spot := Vector2(u.x + (i - (n - 1) * 0.5) * 3.0, u.y - 1.0)
				sim.banners.append({"x": spot.x, "y": spot.y, "t": float(p.t), "life": float(p.t), "r": float(p.radius),
					"buff": float(p.buff) * k, "heal": float(p.heal3) * k if st >= 3 else 0.0})
			return true
	return false


## The next shot of a Sharpshooter is a headshot.
static func headshot_next(sim: BattleSim, u: Dictionary) -> bool:
	var st := int(u.get("stars", 0))
	if st < 1 or u.def.id != "sharpshooter":
		return false
	var p := spec(sim.B, "sharpshooter")
	return int(u.get("shots", 0)) + 1 >= (int(p.every5) if st >= 5 else int(p.every))


## The strongest orc in range, else the one it aims at.
static func headshot_target(sim: BattleSim, u: Dictionary, tg: Dictionary) -> Dictionary:
	var best: Dictionary = tg
	for o in sim._near(u.x, u.y, float(u.range) + 1.0):
		if o.team < 0 and not sim._in_dark(o) and o.hp > best.hp and Vector2(o.x - u.x, o.y - u.y).length() <= float(u.range) + o.r:
			best = o
	return best


## Sharpshooter: every Nth shot hits the strongest orc in range much harder (star 3: and the one behind).
static func shot(sim: BattleSim, u: Dictionary, tg: Dictionary, dmg: float) -> Array:
	var st := int(u.get("stars", 0))
	if st < 1 or u.def.id != "sharpshooter":
		return [tg, dmg]
	if not headshot_next(sim, u):
		u.shots = int(u.get("shots", 0)) + 1
		return [tg, dmg]
	var p := spec(sim.B, "sharpshooter")
	u.shots = 0
	u.casts = int(u.get("casts", 0)) + 1
	var mult := 1.0 + (float(p.mult) - 1.0) * sim.star_k("ability")
	var best := headshot_target(sim, u, tg)
	var spots: Array = [Vector2(best.x, best.y)]
	if st >= 3:
		for o in sim._near(best.x, best.y, 1.6):
			if o.team < 0 and o.id != best.id and not sim._in_dark(o):
				o.hp -= dmg * mult * 0.5
				spots.append(Vector2(o.x, o.y))
				break
	_fx(sim, "sharpshooter", u, 1.0, {"pts": spots, "tg": best})
	return [best, dmg * mult]


## Champion whirlwind: hits everything around him every tick (star 3 pulls orcs in, star 5 heals him).
static func _spin(sim: BattleSim, u: Dictionary, p: Dictionary, dt: float, army: float) -> void:
	u.spin -= dt
	u.spin_tick -= dt
	if u.spin_tick > 0.0:
		return
	u.spin_tick = float(p.tick)
	var st := int(u.stars)
	var k := sim.star_k("ability")
	var hit := _orcs_near(sim, u.x, u.y, float(p.radius))
	for o in hit:
		o.hp -= _hit_of(u, army) * float(p.mult) * k
		if st >= 3 and not o.has("boss"):
			var d := Vector2(u.x - o.x, u.y - o.y)
			if d.length() > 0.6:
				o.x += d.normalized().x * float(p.pull3)
				o.y += d.normalized().y * float(p.pull3)
	if st >= 5:
		BattleSim.heal(u, float(p.heal5) * k * hit.size())
	if sim.fx_on:
		var spots: Array = []
		for o in hit.slice(0, 8):
			spots.append(Vector2(o.x, o.y))
		_fx(sim, "champion", u, float(p.radius), {"pts": spots, "hits": hit})


## Warden banners: troops near one deal more damage (star 3: and heal).
static func _banners(sim: BattleSim, dt: float) -> void:
	var keep: Array = []
	for b in sim.banners:
		b.t -= dt
		if b.t <= 0.0:
			continue
		keep.append(b)
		for o in _allies_near(sim, b.x, b.y, b.r):
			o.dmgb = maxf(o.dmgb, float(b.buff))
			if b.heal > 0.0:
				BattleSim.heal(o, float(b.heal) * dt)
	sim.banners = keep


## Chaplain star 5: the first hero that falls on a map comes back at once.
static func respawn_time(sim: BattleSim, u: Dictionary, time: float) -> float:
	for h in sim.units:
		if h.team == 1 and h.hero and h.def.id == "chaplain" and int(h.get("stars", 0)) >= 5 and not sim.revived and h.hp > 0:
			sim.revived = true
			sim.reborn = String(u.def.id)
			_fx(sim, "revive", u, 1.0)
			return 0.05
	return time


static func _orcs_near(sim: BattleSim, x: float, y: float, rad: float) -> Array:
	var out: Array = []
	for o in sim._near(x, y, rad + (3.0 if sim.is_hunt() else 1.0)):   # the boss is wide
		if o.team < 0 and o.hp > 0 and not sim._in_dark(o) and Vector2(o.x - x, o.y - y).length() <= rad + o.r:
			out.append(o)
	return out


static func _allies_near(sim: BattleSim, x: float, y: float, rad: float) -> Array:
	var out: Array = []
	for o in sim._near(x, y, rad + 1.0):
		if o.team == 1 and o.hp > 0 and Vector2(o.x - x, o.y - y).length() <= rad:
			out.append(o)
	return out


## The orc with the most other orcs around it, in sight of u.
static func _crowd(sim: BattleSim, u: Dictionary, sight: float) -> Variant:
	var best: Variant = null
	var bn := 0
	for o in _orcs_near(sim, u.x, u.y, sight):
		var n := _orcs_near(sim, o.x, o.y, 2.0).size()
		if n > bn:
			bn = n
			best = o
	return best


static func _area(sim: BattleSim, x: float, y: float, rad: float, dmg: float, _src: Dictionary) -> void:
	for o in _orcs_near(sim, x, y, rad):
		o.hp -= dmg * (1.0 - o.shield)


## Tells HeroFx which ability to draw; more = what that animation needs to know.
static func _fx(sim: BattleSim, id: String, u: Dictionary, rad: float, more := {}) -> void:
	if not sim.fx_on:
		return
	var e := {"k": "power", "hero": id, "u": u, "st": int(u.get("stars", 0)), "x": u.x, "y": u.y, "r": rad}
	e.merge(more, true)
	sim._log(e)
