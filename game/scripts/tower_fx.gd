class_name TowerFx
extends HeroFx
## One animation for every tower ability (approved by Wesley, 2026-12-27). Only pictures: TowerPowers does
## the damage at once and logs a "power" event that names the tower; what lies on the road for a while is
## in sim.zones. Orcs that something still in the air kills keep standing until it lands (late, shared
## with HeroFx). Sizes in S, times in s.

## How long each animation runs.
const TIME := {"arrow": 1.3, "drum": 0.95, "ballista": 1.5, "frost": 1.6, "cannon": 2.2, "lightning": 0.9, "shatter": 0.5, "bump": 0.3}
const SHOT := 26.0          # S/s of the fan's arrows
const SPEAR := 24.0
const BOMB := 0.3           # s the bomb flies
const SMALL := 0.42         # ... and then its small ones
const RING := 0.7           # s a wave takes to the edge of the reach
const SPIKES := 26
const MAX_ICE := 60         # orcs drawn in a block of ice
const RED := Color("ff6a4d")
const COLD_BLUE := Color("8fdcff")
const SKY := Color("8fd0ff")


func _life(c: Dictionary) -> float:
	return float(TIME[c.hero])


func start(e: Dictionary) -> void:
	if not TIME.has(e.tower):
		return
	_seed += 1
	e.hero = e.tower
	e.t = 0.0
	e.seed = _seed
	if not e.has("at"):
		e.at = Vector2(e.x, e.y)
	e.from = Vector2(e.x, e.y)
	casts.append(e)
	while casts.size() > MAX_CASTS:
		casts.pop_front()
	match String(e.tower):
		"arrow":
			e.pts = []
			for i in e.hits.size():
				var u: Dictionary = e.hits[i]
				var b: Variant = e.behind[i] if i < e.behind.size() else null
				_hold([u], e.from.distance_to(Vector2(u.x, u.y)) / SHOT, e.from)
				if b != null:
					_hold([b], e.from.distance_to(Vector2(b.x, b.y)) / SHOT, e.from)
				e.pts.append(Vector2(u.x, u.y) if b == null else Vector2(b.x, b.y))
			if e.has("boss"):   # the whole fan on him
				for i in 7:
					e.pts.append(e.pts[0] + Vector2((i - 3) * 0.4, 0.3 * (i % 2)))
		"ballista":
			for u in e.hits:
				_hold([u], e.from.distance_to(Vector2(u.x, u.y)) / SPEAR, e.from)
		"cannon":
			_hold(e.hits, BOMB, e.at)
			for i in e.groups.size():
				_hold(e.groups[i], BOMB + SMALL, e.pts[i])
		"lightning":
			e.spots = e.hits.map(func(u): return Vector2(u.x, u.y))
			for u in e.hits:
				_hold([u], RING * _far(e, u), e.from)
		"shatter":
			_hold(e.hits, 0.08, e.from)


func _far(e: Dictionary, u: Dictionary) -> float:
	return clampf(e.from.distance_to(Vector2(u.x, u.y)) / maxf(0.1, float(e.r)), 0.0, 1.0)


# ---- on the ground, below every unit

func draw_under(view: Dictionary) -> void:
	_look(view)
	for c in casts:
		var o: Vector2 = _px(c.from.x, c.from.y)
		match String(c.hero):
			"drum":
				for q in 3:
					var k := _in(c.t, 0.14 * q, 0.14 * q + 0.65)
					if k > 0.0 and k < 1.0:
						var r: float = float(c.r) * _out(k) * sc
						ci.draw_circle(o, r, Color(RED, 0.13 * (1.0 - k)))
						_arc(o, r, 0.0, TAU, RED if q == 0 else CREAM, 0.22 * (1.0 - k) + 0.05, 1.0 - 0.7 * k)
			"ballista":
				var k := _in(c.t, 0.0, float(c.far) / SPEAR)
				ci.draw_line(o, _px(c.from.x + c.dir.x * c.far * k, c.from.y + c.dir.y * c.far * k), Color(0.29, 0.25, 0.21, 0.5 * (1.0 - _in(c.t, 0.9, 1.5))), 0.26 * sc)
			"frost":
				var k := _in(c.t, 0.0, 0.5)
				ci.draw_circle(o, float(c.r) * k * sc, Color(ICE, 0.26 * (1.0 - _in(c.t, 1.1, 1.6))))
				_arc(o, float(c.r) * k * sc, 0.0, TAU, COLD_BLUE, 0.24 if k < 1.0 else 0.08, 1.0 if k < 1.0 else 0.6 * (1.0 - _in(c.t, 1.1, 1.6)))
			"cannon":
				var a: float = 0.9 * (1.0 - _in(c.t, 1.6, 2.2))
				if c.t > BOMB:
					_cell(SCORCH, _px(c.at.x, c.at.y), float(c.r) * sc, 0.4, Color(1, 1, 1, a))
				if c.t > BOMB + SMALL:
					for p in c.pts:
						_cell(SCORCH, _px(p.x, p.y), float(c.small) * 0.85 * sc, p.x, Color(1, 1, 1, a))
			"lightning":
				var k := _in(c.t, 0.0, RING)
				if k < 1.0:
					ci.draw_circle(o, float(c.r) * k * sc, Color(BOLT, 0.18 * (1.0 - 0.5 * k)))
	for z in sim.zones:
		match String(z.k):
			"spikes":
				var k := _out(minf(1.0, (float(z.life) - float(z.t)) / 0.3)) * minf(1.0, float(z.t) / 0.3)
				var o: Vector2 = _px(z.x, z.y)
				ci.draw_circle(o, float(z.r) * k * sc, Color(0.23, 0.165, 0.11, 0.4 * k))
				_arc(o, float(z.r) * k * sc, 0.0, TAU, Color("e0563f"), 0.12, 0.8 * k)
			"fire":
				var k := minf(1.0, float(z.t) / 0.5)
				var g := _in(float(z.life) - float(z.t), 0.0, 0.4)
				ci.draw_line(_px(z.a.x, z.a.y), _px(lerpf(z.a.x, z.b.x, g), lerpf(z.a.y, z.b.y, g)), Color(0.165, 0.11, 0.08, 0.6 * k), float(z.r) * 1.7 * sc)
			"rock":
				if float(z.air) <= 0.0:
					var p := Vector2(z.x, z.y)
					var back: Vector2 = p - z.dir * minf(5.0, float(z.rolled))
					ci.draw_line(_px(back.x, back.y), _px(p.x, p.y), Color(0.35, 0.3, 0.25, 0.4), float(z.r) * 1.3 * sc)


# ---- above the units, and above the darkness of the night

func draw_over(view: Dictionary) -> void:
	_look(view)
	var ice := 0
	for u in sim.units:
		if u.team < 0 and ice < MAX_ICE and float(u.get("ice", 0.0)) > 0.0 and float(u.get("stun", 0.0)) > 0.0:
			ice += 1
			_block(u)
	for z in sim.zones:
		match String(z.k):
			"spikes":
				_spike_floor(z)
			"fire":
				_fire_wall(z)
			"rock":
				_rock(z)
	for c in casts:
		match String(c.hero):
			"arrow":
				_fan(c)
			"drum":
				_beat(c)
			"ballista":
				_spear(c)
			"frost":
				_blizzard(c)
			"cannon":
				_bombs(c)
			"lightning":
				_wave_of_bolts(c)
			"shatter":
				_shatter(c)
			"bump":
				_cell(FLASH, _px(c.from.x, c.from.y), 0.75 * sc * (1.0 - 0.5 * c.t / 0.3), float(c.seed), Color(1, 1, 1, 1.0 - c.t / 0.3))


## Arrow tower: a fan of arrows, each at its own orc; they stay in the ground for a moment.
func _fan(c: Dictionary) -> void:
	_glow(_px(c.from.x, c.from.y), 1.7, Color("7dff8a", 0.7 * (1.0 - _in(c.t, 0.0, 0.35))))
	for q in c.pts:
		var way: Vector2 = q - c.from
		var time := maxf(0.05, way.length() / SHOT)
		var k: float = c.t / time
		var ang := Vector2.UP.angle_to(way)
		if k < 1.0:
			var a: Vector2 = c.from + way * maxf(0.08, k - 0.4)
			var b: Vector2 = c.from + way * k
			ci.draw_line(_px(a.x, a.y), _px(b.x, b.y), Color(0.85, 1.0, 0.85, 0.6), 0.14 * sc)
			_arrow(_px(b.x, b.y), 0.62, ang)
		else:
			var age: float = c.t - time
			_arrow(_px(q.x, q.y), 0.5, ang, 1.0 - _in(age, 0.45, 0.75))
			if age < 0.25:
				_cell(FLASH, _px(q.x, q.y), 0.5 * sc * (1.0 - age / 0.25), q.x, Color(1, 1, 1, 1.0 - age * 3.0))


## Spike post: steel spikes shoot out of the ground and keep stabbing.
func _spike_floor(z: Dictionary) -> void:
	var age: float = float(z.life) - float(z.t)
	var left := minf(1.0, float(z.t) / 0.25)
	var beat := 0.92 + 0.12 * maxf(0.0, sin(age * 4.0 * PI))
	if age < 0.45:   # dust runs from the post to the group
		for i in 4:
			var k := _in(age, 0.05 * i, 0.3 + 0.05 * i)
			if k > 0.0 and k < 1.0:
				_puff(_px(lerpf(z.from.x, z.x, k), lerpf(z.from.y, z.y, k)), 0.28, 0.7)
	for i in SPIKES:
		var d := sqrt((i + 0.5) / SPIKES)
		var k := _out(_in(age, 0.05 + 0.2 * d, 0.17 + 0.2 * d)) * beat * left
		if k <= 0.02:
			continue
		var r := (0.42 + 0.26 * _rnd(i, 3)) * k
		var p := Vector2(z.x, z.y) + Vector2.from_angle(i * 2.4) * d * float(z.r)
		Art.draw_prop(ci, "spike", _px(p.x, p.y - 0.6 * r), r * sc)


## War drum: a red pulse and short strokes around it; the ring runs on the ground.
func _beat(c: Dictionary) -> void:
	var k: float = fposmod(c.t * 2.6, 1.0)
	var o: Vector2 = _px(c.from.x, c.from.y)
	var a: float = (1.0 - k) * (1.0 - _in(c.t, 0.75, 0.95))
	_glow(o, 2.4, Color(RED, 0.7 * a))
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0 + 0.3) * sc
		_streak(o + d * (1.15 + 0.6 * k), o + d * (1.6 + 0.7 * k), CREAM, 0.13, a)


## Ballista: one huge spear through the whole line.
func _spear(c: Dictionary) -> void:
	_glow(_px(c.from.x, c.from.y), 1.8, Color(SKY, 0.8 * (1.0 - _in(c.t, 0.05, 0.35))))
	var k: float = c.t * SPEAR / float(c.far)
	if k < 1.0:
		var p: Vector2 = c.from + c.dir * float(c.far) * k
		var tail: Vector2 = c.from + c.dir * float(c.far) * maxf(0.0, k - 0.35)
		ci.draw_line(_px(tail.x, tail.y), _px(p.x, p.y), Color(SKY, 0.35), 0.75 * sc)
		ci.draw_line(_px(tail.x, tail.y), _px(p.x, p.y), Color(1, 1, 1, 0.45), 0.35 * sc)
		Art.draw_turned(ci, "spear", _px(p.x, p.y), 1.75 * sc, Vector2.UP.angle_to(c.dir))
	for u in c.hits:
		var age: float = c.t - c.from.distance_to(Vector2(u.x, u.y)) / SPEAR
		if age > 0.0 and age < 0.3:
			_cell(FLASH, _px(u.x, u.y), 0.8 * sc * (1.0 - age * 1.6), u.x, Color(1, 1, 1, 1.0 - age / 0.3))


## Catapult: a huge rock lands and rolls along the road.
func _rock(z: Dictionary) -> void:
	var p := Vector2(z.x, z.y)
	var big := 1.0
	if float(z.air) > 0.0:
		var k := 1.0 - float(z.air) / TowerPowers.ROCK_AIR
		p = Vector2(z.from).lerp(p, k)
		big = 1.0 + 0.6 * sin(PI * k)
	else:
		for i in range(1, 5):
			var q: Vector2 = p - z.dir * (0.4 * i + 0.5) + z.dir.orthogonal() * (0.6 if i % 2 == 0 else -0.6) * float(z.r)
			_puff(_px(q.x, q.y), 0.32 * (1.0 - 0.15 * i), 0.8)
	var r: float = float(z.r) * big * sc
	Art.draw_prop(ci, "dot", _px(p.x, p.y) + Vector2(0.3, 0.5) * sc * big, r * 0.8, Color(0, 0, 0, 0.4))
	_cell(ROCK, _px(p.x, p.y), r, float(z.rolled) * 1.4)


## Frost spire: snow on the front of the wave; frozen orcs stand in a block of ice.
func _blizzard(c: Dictionary) -> void:
	_glow(_px(c.from.x, c.from.y), 2.6, Color(COLD_BLUE, 1.0 - _in(c.t, 0.1, 0.7)))
	var k := _in(c.t, 0.0, 0.5)
	if k >= 1.0:
		return
	for i in 26:
		var p: Vector2 = c.from + Vector2.from_angle(i * TAU / 26.0 + 0.2 * _rnd(i, 1)) * float(c.r) * k * (0.9 + 0.1 * _rnd(i, 2))
		_cell(SPARKLE, _px(p.x, p.y), 0.42 * sc, float(i), Color(1, 1, 1, 0.95))


func _block(u: Dictionary) -> void:
	for c in casts:   # the wave has not reached it yet
		if c.hero == "frost" and c.t < 0.5 and c.from.distance_to(Vector2(u.x, u.y)) <= float(c.r) and _far(c, u) > c.t / 0.5:
			return
	var o: Vector2 = _px(u.x, u.y)
	var r: float = Art.body_of(u, sim.mode == "castle") * 1.5 * sc * minf(1.0, 0.5 + 4.0 * float(u.ice))
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(o + Vector2.from_angle(i * TAU / 7.0 + float(int(u.id) % 6)) * r * (1.02 if i % 2 == 1 else 0.86))
	ci.draw_colored_polygon(pts, Color(0.65, 0.89, 1.0, 0.5))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(0.91, 0.98, 1.0), 0.1 * sc)
	ci.draw_line(o + Vector2(-0.5, -0.1) * r, o + Vector2(-0.1, -0.6) * r, Color.WHITE, 0.09 * sc)


func _shatter(c: Dictionary) -> void:
	var k: float = c.t / float(TIME.shatter)
	var o: Vector2 = _px(c.from.x, c.from.y)
	_glow(o, float(c.r), Color(COLD_BLUE, 0.7 * (1.0 - k)))
	_arc(o, float(c.r) * _out(k) * sc, 0.0, TAU, ICE, 0.16 * (1.0 - k) + 0.03, 1.0 - k)
	for i in 7:
		var d := Vector2.from_angle(i * TAU / 7.0 + float(c.seed))
		Art.draw_turned(ci, "ice", o + d * float(c.r) * (0.2 + 0.8 * _out(k)) * sc, 0.45 * (1.0 - k) * sc, d.angle() + PI / 2.0)


## Cannon: a big bomb, then the small ones it throws around.
func _bombs(c: Dictionary) -> void:
	if c.has("boss"):
		_boom(c.at, 1.9, _in(c.t, BOMB, BOMB + 0.55))
	var k := _in(c.t, 0.0, BOMB)
	if k < 1.0:
		var p: Vector2 = c.from.lerp(c.at, k) - Vector2(0, sin(PI * k) * 1.2)
		_glow(_px(p.x, p.y), 1.1, Color(FLAME, 0.7))
		Art.draw_prop(ci, "ball", _px(p.x, p.y), 0.7 * sc)
		return
	if not c.has("boss"):
		_boom(c.at, float(c.r), _in(c.t, BOMB, BOMB + 0.55))
	for q in c.pts:
		var j := _in(c.t, BOMB, BOMB + SMALL)
		if j < 1.0:
			var p: Vector2 = c.at.lerp(q, j) - Vector2(0, sin(PI * j) * 1.1)
			_glow(_px(p.x, p.y), 0.7, Color(FLAME, 0.8))
			Art.draw_prop(ci, "ball", _px(p.x, p.y), 0.32 * sc)
		else:
			_boom(q, float(c.small), _in(c.t, BOMB + SMALL, BOMB + SMALL + 0.5))


func _boom(at: Vector2, r: float, k: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var o := _px(at.x, at.y)
	_glow(o, r * 1.5, Color(FLAME, 0.9 * (1.0 - k)))
	_cell(FLASH, o, r * (0.5 + 0.6 * _out(k)) * sc, k, Color(1.0, 0.75, 0.35, minf(1.0, (1.0 - k) * 1.4)))
	_cell(FLASH, o, r * (0.3 + 0.4 * _out(k)) * sc, -k, Color(1.0, 0.95, 0.75, minf(1.0, (1.0 - k) * 1.4)))
	_dust(o, r * 1.15, k, 9, 0.24)


## Fire catapult: a wall of the game's own fire across the road.
func _fire_wall(z: Dictionary) -> void:
	var age: float = float(z.life) - float(z.t)
	var a: Vector2 = z.a
	var b: Vector2 = z.b
	if age < 0.3:
		var p: Vector2 = Vector2(z.from).lerp(a, age / 0.3) - Vector2(0, sin(PI * age / 0.3))
		Fire.draw(ci, _px(p.x, p.y), 0.8 * sc, t)
	var n := maxi(4, int(a.distance_to(b) / 0.62))
	var left := minf(1.0, float(z.t) / 0.5)
	for i in range(1, n, 3):
		var p := a.lerp(b, float(i) / n)
		if age > 0.4 * i / n:
			_glow(_px(p.x, p.y), 2.0, Color(FLAME, 0.4 * left))
	for i in n:
		var k := _in(age, 0.1 + 0.4 * i / n, 0.3 + 0.4 * i / n) * left
		if k > 0.0:
			var p := a.lerp(b, (i + 0.5) / n) + Vector2(0, (_rnd(i, 2) - 0.5) * float(z.r) * 1.3)
			Fire.draw(ci, _px(p.x, p.y), (0.62 + 0.3 * _rnd(i, 5)) * k * sc, t, i * 0.31)


## Tesla coil: a ring of lightning runs out to the edge of its reach.
func _wave_of_bolts(c: Dictionary) -> void:
	var o: Vector2 = _px(c.from.x, c.from.y)
	_glow(o - Vector2(0, 0.6 * sc), 2.8, Color(BOLT, 1.0 - _in(c.t, 0.3, 0.8)))
	var k := _in(c.t, 0.0, RING)
	if k < 1.0:
		var s: int = int(c.t * 24.0) + int(c.seed) * 13
		var r: float = float(c.r) * k * sc
		var pts := PackedVector2Array()
		for i in 44:
			pts.append(o + Vector2.from_angle(i * TAU / 44.0) * r * (1.0 + (_rnd(i, s) - 0.5) * 0.13))
		pts.append(pts[0])
		_bolt(pts, 0.2, 1.0)
		for i in 7:
			var way := PackedVector2Array([o])
			for j in range(1, 7):
				way.append(o + Vector2.from_angle(i * TAU / 7.0 + (_rnd(i * 7 + j, s) - 0.5) * 0.25) * r * j / 6.0)
			_bolt(way, 0.07, 0.75)
	for i in c.hits.size():
		var p: Vector2 = c.spots[i]
		var age: float = c.t - RING * clampf(c.from.distance_to(p) / float(c.r), 0.0, 1.0)
		if age > 0.0 and age < 0.35 and i < 40:
			_glow(_px(p.x, p.y), 1.2, Color(BOLT, 1.0 - age / 0.35))
			_cell(FLASH, _px(p.x, p.y), 0.7 * sc * (1.0 - age), p.x, Color(1, 1, 0.9, 1.0 - age / 0.35))
