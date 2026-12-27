class_name BattleFx
extends RefCounted
## Projectiles, impacts, lightning and falling bodies of a battle. Only pictures: BattleSim does the
## damage when a shot leaves, so the target keeps standing here until that shot lands.
## BattleView (v below) calls sync() every frame, draw_bodies() before the units and draw_shots() after them.

## Shooter id -> [sprite, speed (S/s), height of the arc (S), size (S), impact, its colour]. The sprite is
## the very thing drawn on the weapon (map approved by Wesley, 2026-12-27). Others shoot an arrow.
const SHOTS := {
	"slinger": ["stone", 17.0, 0.9, 0.2, "hit"],
	"crossbow": ["bolt", 28.0, 0.0, 0.5, "hit"],
	"mage": ["orb_blue", 13.0, 0.0, 0.5, "magic", Color("7fa9e6")],
	"sage": ["orb", 13.0, 0.0, 0.55, "magic", Color("b79be0")],
	"chaplain": ["holy", 13.0, 0.0, 0.6, "magic", Color("ffd34d")],
	"oracle": ["crystal", 15.0, 0.0, 0.55, "magic", Color("7ff0e4")],
	"ranger": ["arrow", 24.0, 0.4, 0.62, "hit"],
	"sharpshooter": ["bullet", 44.0, 0.0, 0.16, "hit"],   # a rifle: small fast bullet with a short streak
	"arrow": ["arrow", 24.0, 0.5, 0.6, "hit"],
	"ballista": ["spear", 28.0, 0.0, 1.0, "hit"],
	"catapult": ["stone", 14.0, 3.2, 0.5, "boom"],
	"cannon": ["ball", 24.0, 0.8, 0.42, "blast"],
	"fire": ["fireball", 14.0, 2.4, 0.85, "fire"],
}
## What the evolved looks (stage 0-5, tools/art/evo.js) have on the bow, in the sling or on the crossbow.
const EVOLVED := {
	"archer": ["arrow", "arrow", "arrow", "arrow", "arrow_glow", "arrow_light"],
	"ranger": ["arrow", "arrow", "arrow", "arrow", "arrow_glow", "arrow_light"],
	"slinger": ["stone", "stone", "ball", "ball", "sling_fire", "sling_light"],
	"crossbow": ["bolt", "bolt", "bolt", "bolt", "bolt", "bolt_light"],
}
const BIGGER := {"sling_fire": 0.32, "sling_light": 0.32}   # their glow needs room
## Where the shot leaves each shooter's weapon, in body radii, drawn facing up (-y is forward,
## +x is the right hand); taken from tools/art/units.js.
const MUZZLE := {
	"stormcaller": Vector2(0.98, -1.3), "sage": Vector2(1.0, -1.8), "mage": Vector2(0.95, -1.6),
	"ranger": Vector2(0.0, -1.0), "archer": Vector2(0.0, -0.95), "sharpshooter": Vector2(0.4, -2.3),
	"crossbow": Vector2(0.35, -1.4), "slinger": Vector2(-0.6, -1.5), "chaplain": Vector2(0.95, -1.3), "oracle": Vector2(0.0, -1.5),
}
const SPIKE := ["spike", 14.0, 0.0, 0.42, "hit"]
const SPIKE_MISS := ["spike", 14.0, 0.0, 0.42, ""]
const ICE := ["ice", 14.0, 0.0, 0.5, "ice"]
const ARROW := ["arrow", 20.0, 0.6, 0.5, "hit"]
const IMPACT_TIME := {"hit": 0.18, "magic": 0.35, "boom": 0.5, "blast": 0.4, "ice": 0.35, "fire": 0.4, "zap": 0.2, "slam": 0.25, "puff": 0.4}
const MAX_SHOTS := 80
const MAX_IMPACTS := 60
const MAX_BODIES := 60
const FALL := 0.25         # s to fall over
const FADE := 0.4          # s to fade away at the end
const SPARK := Color("ffe169")
const VIOLET := Color("b79be0")
const FLAME := Color("ff9b2f")
const COLD := Color("a9d3e6")
const SMOKE := Color("d8d4cb")

var shots: Array = []      # {from, to, tg, t, time, style, splash, big}
var jumps: Array = []      # lightning: {a, b, t}
var impacts: Array = []    # {at, kind, r, t, dir}
var bodies: Array = []     # {def, team, at, dir, turn, ang, wait, t, life, hero, puffed}
var _fresh: Array = []     # shots fired since the last frame
var heroes := HeroFx.new() # the animations of the hero abilities
var towers := TowerFx.new() # and of the tower abilities
var hits: Array = []       # blows on the Hunt's boss: {at, lost, id, t} until they land, for HuntView's numbers
var _drawn := -1           # target of a headshot HeroFx draws: no bullet for it


func _init() -> void:
	towers.late = heroes.late   # one list of the orcs that wait for their hit


func clear() -> void:
	for a in [shots, jumps, impacts, bodies, _fresh, hits]:
		a.clear()
	heroes.clear()
	towers.clear()
	_drawn = -1


func sync(sim: BattleSim, delta: float) -> void:
	sim.fx_on = true
	_move(delta)
	_fresh.clear()
	heroes.tick(delta)
	towers.tick(delta)
	for e in sim.fx:
		match e.k:
			"shot":
				_shot(e)
				if e.has("lost"):
					_hit_boss(e)
			"jump":
				_jump(Vector2(e.x, e.y), Vector2(e.x2, e.y2))
			"death":
				_body(e.u)
			"power":  # a hero ability (HeroPowers), or a blow of the Warlord Hunt
				if e.has("tower"):
					towers.start(e)
					if e.has("lost"):
						_hit_boss(e)
					continue
				if e.has("hero"):
					heroes.start(e)
					if e.has("lost"):
						_hit_boss(e)
					if e.hero == "sharpshooter":
						_drawn = int(e.tg.id)
					continue
				_impact(Vector2(e.x, e.y), "slam", float(e.r))
			"escape":
				_impact(Vector2(e.u.x, e.u.y), "puff", float(e.u.def.r) * 1.6)
	sim.fx.clear()
	for l in [[shots, MAX_SHOTS], [impacts, MAX_IMPACTS], [bodies, MAX_BODIES]]:
		while l[0].size() > l[1]:
			l[0].pop_front()


## A blow that cost the Hunt's boss life (HuntView put "lost" on it): its number waits for the shot.
func _hit_boss(e: Dictionary) -> void:
	var b: Dictionary = e.tg if e.has("tg") else e.boss
	var at := Vector2(b.x, b.y) + _boss_edge(b, Vector2(e.x, e.y))
	var time := 0.0
	if e.k == "power":
		time = wait_for(b)
	for s in _fresh:   # the first of several spikes or pieces of ice
		if is_same(s.get("e"), e):
			at = s.to
			time = s.time
			break
	hits.append({"at": at, "lost": e.lost, "id": e.def.id if e.has("def") else e.get("tower", e.get("hero")), "t": time, "power": e.k == "power"})


## The numbers whose blow lands in this frame.
func landed() -> Array:
	var now := hits.filter(func(h): return h.t <= 0.0)
	hits = hits.filter(func(h): return h.t > 0.0)
	return now


## Shots at the Hunt's giant hit him on the side they come from, not all in his middle.
static func _boss_edge(b: Dictionary, from: Vector2) -> Vector2:
	var way := (from - Vector2(b.x, b.y)).normalized()
	return way * float(b.r) * randf_range(0.7, 1.1) + way.orthogonal() * randf_range(-1.1, 1.1)


## Seconds until the shot fired this frame at u (or beside it, with splash) lands. 0 = hit by hand.
func wait_for(u: Dictionary) -> float:
	if heroes.late.has(int(u.id)):
		return heroes.late[int(u.id)][0]
	for s in _fresh:
		if int(s.tg.id) == int(u.id) or (s.splash > 0.0 and s.to.distance_to(Vector2(u.x, u.y)) <= s.splash + float(u.r)):
			return s.time
	return 0.0


func _move(delta: float) -> void:
	for s in shots:
		s.t += delta
		if float(s.tg.hp) > 0.0:
			s.to = Vector2(s.tg.x, s.tg.y) + s.get("off", Vector2.ZERO)
		if s.t >= s.time:
			_impact(s.to, s.style[4], maxf(s.splash, float(s.style[3])), s.to - s.from, s.style[5] if s.style.size() > 5 else VIOLET)
	shots = shots.filter(func(s): return s.t < s.time)
	for b in bodies:
		b.t += delta
		if not b.puffed and b.t >= b.wait:
			b.puffed = true
			_impact(b.at, "puff", float(b.def.r) * (1.7 if b.hero else 1.3))
	for h in hits:
		h.t -= delta
	bodies = bodies.filter(func(b): return b.t < b.wait + b.life)
	for j in jumps:
		j.t += delta
	jumps = jumps.filter(func(j): return j.t < IMPACT_TIME.zap)
	for i in impacts:
		i.t += delta
	impacts = impacts.filter(func(i): return i.t < IMPACT_TIME[i.kind])


func _shot(e: Dictionary) -> void:
	var def: Dictionary = e.def
	var from := Vector2(e.x, e.y)
	var to := Vector2(e.tg.x, e.tg.y)
	if e.tg.has("boss") and int(e.def.get("chain", 0)) > 0:
		to += _boss_edge(e.tg, from)
	if _drawn >= 0 and def.id == "sharpshooter" and int(e.tg.id) == _drawn:
		_drawn = -1
		return
	if e.get("team", 0) > 0 and MUZZLE.has(def.id):
		var ang: float = float(e.get("ang", Vector2.UP.angle_to(to - from)))
		from += MUZZLE[def.id].rotated(ang) * Art.body_of(e, bool(e.get("castle", false)))
		if int(def.get("chain", 0)) > 0:
			_jump(from, to)
			return
		_add_shot(e, from, to)
		return
	if int(def.get("chain", 0)) > 0:
		if def.id == "lightning":
			from.y -= float(def.r) * 0.62  # it leaves the ball on top of the coil
		_jump(from, to)
		return
	if def.get("explode", false):
		_impact(to, "boom", e.splash)
		return
	if def.id == "frost":
		_throw_ice(from, e)
		return
	if def.role == "m":
		if e.has("hits"):
			_spikes(from, e)
		elif e.get("team", 0) > 0 and Melee.has(def):  # BattleView draws his blow
			Melee.jolt(e.tg, from, Time.get_ticks_msec() / 1000.0)
		elif float(def.get("splash", 0.0)) > 0.0:  # a wide swing
			_impact(to, "slam", e.splash)
		return
	from += (to - from).limit_length(float(def.r) * 0.8)
	_add_shot(e, from, to)


func _add_shot(e: Dictionary, from: Vector2, to: Vector2) -> void:
	var def: Dictionary = e.def
	var style: Array = SHOTS.get(def.id, ARROW)
	if e.get("team", 0) > 0 and EVOLVED.has(def.id):
		style = _evolved(def.id, Art.stage_of(def.id), style)
	var off := _boss_edge(e.tg, from) if e.tg.has("boss") else Vector2.ZERO
	to += off
	var s := {"from": from, "to": to, "off": off, "e": e, "tg": e.tg, "t": 0.0, "style": style, "splash": float(e.splash),
		"time": clampf(from.distance_to(to) / float(style[1]), 0.08, 0.8)}
	shots.append(s)
	_fresh.append(s)


static var _looks: Dictionary = {}

static func _evolved(id: String, stage: int, first: Array) -> Array:
	var key := id + str(stage)
	if not _looks.has(key):
		var style := first.duplicate()
		style[0] = EVOLVED[id][stage]
		style[3] = BIGGER.get(style[0], style[3])
		_looks[key] = style
	return _looks[key]


## The spikes of a spike post: one for every orc it hits, the rest fly off all around.
func _spikes(from: Vector2, e: Dictionary) -> void:
	var n := int(e.def.spikes)
	for i in n:
		var to: Vector2 = from + Vector2.from_angle(i * TAU / n) * float(e.def.range)
		var s := {"from": from, "to": to, "e": e if i == 0 else {}, "tg": {"id": -1, "hp": 0.0}, "t": 0.0, "style": SPIKE_MISS, "splash": 0.0}
		if i < e.hits.size():
			s.tg = e.hits[i]
			s.off = _boss_edge(s.tg, from) if s.tg.has("boss") else Vector2.ZERO
			s.to = Vector2(s.tg.x, s.tg.y) + s.off
			s.style = SPIKE
		s.time = clampf(from.distance_to(s.to) / float(SPIKE[1]), 0.08, 0.8)
		shots.append(s)
		_fresh.append(s)


## The ice of a frost tower: one piece for every hit (in the Warlord Hunt all of them on the boss).
func _throw_ice(at: Vector2, e: Dictionary) -> void:
	for u in e.hits:
		var off := _boss_edge(u, at) if u.has("boss") else Vector2.ZERO
		var to := Vector2(u.x, u.y) + off
		var s := {"off": off, "e": e, "from": at + (to - at).limit_length(float(e.def.r) * 0.7), "to": to, "tg": u, "t": 0.0, "style": ICE,
			"splash": 0.0, "time": clampf(at.distance_to(to) / float(ICE[1]) + 0.05 * (_fresh.size() % 3), 0.08, 0.8)}
		shots.append(s)
		_fresh.append(s)


func _jump(a: Vector2, b: Vector2) -> void:
	jumps.append({"a": a, "b": b, "t": 0.0})
	_impact(b, "zap", 0.7)


func _impact(at: Vector2, kind: String, r: float, dir := Vector2.UP, col := VIOLET) -> void:
	if kind == "":
		return
	if kind == "hit":  # many arrows on one spot: one spark is enough
		for i in impacts:
			if i.kind == "hit" and at.distance_to(i.at) < 0.7:
				return
	impacts.append({"at": at, "kind": kind, "r": r, "t": 0.0, "dir": dir.normalized(), "col": col})


func _body(u: Dictionary) -> void:
	var at := Vector2(u.x, u.y)
	var dir := Vector2.DOWN if u.team > 0 else Vector2.UP
	for s in _fresh:
		if int(s.tg.id) == int(u.id):
			dir = (s.to - s.from).normalized()
	var held: Array = heroes.late.get(int(u.id), [])
	if not held.is_empty() and held[1] != Vector2.INF and at.distance_to(held[1]) > 0.1:
		dir = (at - held[1]).normalized()
	bodies.append({"def": u.def, "team": u.team, "at": at, "dir": dir, "ang": float(u.get("ang", 0.0)),
		"turn": 0.7 if int(u.id) % 2 == 0 else -0.7, "wait": wait_for(u), "t": 0.0, "hero": u.hero,
		"life": 1.8 if u.hero else 1.1, "puffed": false})


## Fallen units: knocked back, on the ground, a bit darker, then gone.
func draw_bodies(v) -> void:
	for b in bodies:
		var t: float = b.t - b.wait
		if t < 0.0:
			Art.draw_unit(v, b.def, b.team, v.to_screen(b.at.x, b.at.y), v.sc, b.ang)
			continue
		var k := ease(minf(1.0, t / FALL), 0.4)
		var a := clampf((b.life - t) / FADE, 0.0, 1.0)
		var p: Vector2 = b.at + b.dir * 0.5 * k
		var g := 1.0 - 0.25 * k
		var c: Vector2 = v.to_screen(p.x, p.y)
		if b.hero:
			Art.draw_prop(v, "glow", c, float(b.def.r) * 2.2 * v.sc, Color(1.0, 0.8, 0.4, 0.5 * a))
		Art.draw_unit(v, b.def, b.team, c, v.sc, b.ang + b.turn * k, Color(g, g, g, a), Art.FALL if t < FALL else Art.DEAD)


func draw_shots(v) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for s in shots:
		var k: float = s.t / s.time
		var g: Vector2 = s.from.lerp(s.to, k)
		var lift := Vector2(0, -float(s.style[2]))
		var p := g + lift * sin(PI * k)
		var way: Vector2 = s.to - s.from + lift * PI * cos(PI * k)
		var r: float = float(s.style[3]) * v.sc
		if float(s.style[2]) > 0.7:
			Art.draw_prop(v, "dot", v.to_screen(g.x, g.y), r * 0.7, Color(0, 0, 0, 0.35), 0.7)
			r *= 1.0 + 0.35 * sin(PI * k)  # closer to the eye at the top of the arc
		if s.style[0] == "bullet":  # no sprite: a short bright streak behind a dark lead ball
			var at: Vector2 = v.to_screen(p.x, p.y)
			var tail: Vector2 = at - way.normalized() * 0.9 * v.sc
			v.draw_line(tail, at, Color(1.0, 0.86, 0.5, 0.7), r * 0.9)
			v.draw_circle(at, r * 0.75, Art.INK)
			v.draw_circle(at, r * 0.45, Color("c9b27a"))
			continue
		if s.style[0] == "fireball":  # the fire itself flies, smaller ones follow it
			for n in range(3, -1, -1):
				var kn := maxf(0.0, k - n * 0.05)
				var pn: Vector2 = s.from.lerp(s.to, kn) + lift * sin(PI * kn)
				Fire.draw(v, v.to_screen(pn.x, pn.y), r * (0.8 - 0.16 * n), now, n * 0.23, Color(1, 1, 1, 1.0 - 0.25 * n))
			continue
		Art.draw_turned(v, s.style[0], v.to_screen(p.x, p.y), r, Vector2.UP.angle_to(way))
	for j in jumps:
		_draw_jump(v, j)
	for i in impacts:
		_draw_impact(v, i)


func _draw_jump(v, j: Dictionary) -> void:
	var a: Vector2 = v.to_screen(j.a.x, j.a.y)
	var b: Vector2 = v.to_screen(j.b.x, j.b.y)
	var side: Vector2 = (b - a).orthogonal().normalized() * 0.35 * v.sc
	var n: int = maxi(3, int(a.distance_to(b) / v.sc))
	var pts := PackedVector2Array([a])
	for i in range(1, n):
		pts.append(a.lerp(b, float(i) / n) + side * randf_range(-1.0, 1.0))
	pts.append(b)
	var w := 1.0 - 0.6 * float(j.t) / float(IMPACT_TIME.zap)
	v.draw_polyline(pts, Art.INK, 0.36 * v.sc * w)
	v.draw_polyline(pts, SPARK, 0.17 * v.sc * w)


func _draw_impact(v, i: Dictionary) -> void:
	var k: float = i.t / float(IMPACT_TIME[i.kind])
	var c: Vector2 = v.to_screen(i.at.x, i.at.y)
	var r: float = float(i.r) * v.sc
	var left := 1.0 - k
	match i.kind:
		"hit":  # sparks thrown on along the shot
			var back: float = i.dir.angle()
			for n in 3:
				var d := Vector2.from_angle(back + (n - 1) * 0.7)
				var a: Vector2 = c + d * (0.25 + 0.5 * k) * v.sc
				var b: Vector2 = a + d * 0.5 * left * v.sc
				v.draw_line(a, b, Art.INK, 0.32 * v.sc)
				v.draw_line(a, b, SPARK, 0.17 * v.sc)
		"magic":
			Art.draw_prop(v, "glow", c, r * 1.3, Color(i.col, 0.8 * left))
			ring(v, c, r * ease(k, 0.4), i.col, left)
		"boom":
			Art.draw_prop(v, "glow", c, r * 1.3, Color(FLAME, 0.9 * left))
			ring(v, c, r * ease(k, 0.3), Color("f4ead2"), left)
			_puffs(v, c, r * 0.75, k, 6)
		"blast":  # cannonball: flash and ring, no smoke
			Art.draw_prop(v, "glow", c, r * 1.4, Color(FLAME, 0.9 * left))
			ring(v, c, r * ease(k, 0.3), FLAME, left)
			Art.draw_prop(v, "star", c, r * (0.5 + 0.3 * k), Color(1, 1, 1, left))
		"ice":
			ring(v, c, r * (0.8 + 0.8 * k), COLD, 0.8 * left)
			for n in 4:
				Art.draw_turned(v, "ice", c + Vector2.from_angle(n * TAU / 4.0 + 0.5) * r * (0.7 + 1.2 * k), r * 0.4 * left, n * TAU / 4.0 + 0.5 + PI / 2.0)
		"fire":
			Art.draw_prop(v, "glow", c, r * 1.4, Color(FLAME, 0.9 * left))
			Fire.draw(v, c, r * (0.55 + 0.45 * ease(k, 0.4)), Time.get_ticks_msec() / 1000.0, i.at.x * 0.1, Color(1, 1, 1, minf(1.0, left * 1.6)))
		"zap":
			Art.draw_prop(v, "glow", c, r * 1.4, Color(SPARK, 0.9 * left))
		"slam":
			ring(v, c, r * ease(k, 0.4), Color("f4ead2"), left)
		"puff":
			_puffs(v, c, r, k, 3)


func ring(v, c: Vector2, r: float, col: Color, alpha: float) -> void:
	if r > 1.0:
		v.draw_arc(c, r, 0.0, TAU, 28, Color(Art.INK, 0.7 * alpha), 0.26 * v.sc * alpha + 1.0)
		v.draw_arc(c, r, 0.0, TAU, 28, Color(col, alpha), 0.13 * v.sc * alpha + 0.5)


func _puffs(v, c: Vector2, r: float, k: float, n: int) -> void:
	for i in n:
		var d := Vector2.from_angle(i * TAU / n + 0.6) * r * (0.35 + 0.65 * ease(k, 0.4))
		Art.draw_prop(v, "puff", c + d, r * 0.42 * (1.0 - 0.5 * k), Color(SMOKE, 0.9 * (1.0 - k)))
