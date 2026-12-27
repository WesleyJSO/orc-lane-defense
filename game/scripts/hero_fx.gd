class_name HeroFx
extends RefCounted
## One animation for every hero ability (approved by Wesley, 2026-12-24). Only pictures: HeroPowers
## does the damage, stuns and heals at once and logs a "power" event that names the hero; BattleFx
## hands it to start(). Orcs that a falling arrow, bolt or leap kills keep standing until it lands
## (late). Sprites: art/powers.png, drawn by tools/art/bake_powers.js. Sizes in S, times in s.

const TEX := preload("res://art/powers.png")
enum { SHIELD, BUBBLE, FACETS, CLOCK, HOUR, MINUTE, TRAIL, TRAIL2, CRACK, CRACK_HOT, SCORCH, ROCK, AIM, FLASH, SPARKLE, CRYSTAL, BEAM, BADGE }
const RINGS := preload("res://art/rings.png")  # its second cell is the green plus
const COLS := 6
const GOLD := Color("ffd34d")
const CREAM := Color("f4ead2")
const HEAL := Color("6be85f")
const TEAL := Color("7ff0e4")
const BLUE := Color("6fa8dc")
const PURPLE := Color("c3a0ff")
const FLAME := Color("ff9b2f")
const BOLT := Color("ffe169")
const ICE := Color("bff1ff")

## How long each animation runs.
const LIFE := {"captain": 0.5, "ranger": 3.4, "chaplain": 1.4, "warlord": 3.2, "sharpshooter": 0.45, "sage": 2.7,
	"champion": 0.2, "stormcaller": 3.0, "oracle": 1.3, "burst": 0.7, "freeze": 1.2, "revive": 1.5, "pop": 0.3}
const MAX_CASTS := 40
const LEG := 0.42            # one leap of the Warlord
const LEAP_HIGH := 2.6
const RAIN := 0.4            # the first arrow of a volley lands
const RAIN_TIME := 0.6       # ... and the last one this much later
const FALL := 0.22           # an arrow's fall
const STRIKE := 0.25         # the first bolt
const STRIKE_STEP := 0.1     # between two bolts
const SECOND := 0.75         # the second round of bolts (star 5)
const WAVE := 0.1            # a wave of the Chaplain, Sage or Oracle leaves
const WAVE_TIME := 0.6
const BANNER_FALL := 0.3
const SPIN := 13.0           # rad/s of the Champion

var t := 0.0
var casts: Array = []        # the logged events, with t = age
var late: Dictionary = {}    # unit id -> [s until it is hit, from where]; for the events of this frame
var _seed := 0
# where to draw, given by BattleView for each call (`BattleView.fx_look`)
var ci: CanvasItem
var sim: BattleSim
var sc := 20.0
var origin := Vector2.ZERO
var area := Vector2.ZERO


func clear() -> void:
	casts.clear()
	late.clear()


## Called before the events of a frame are read.
func tick(delta: float) -> void:
	t += delta
	late.clear()
	for c in casts:
		c.t += delta
	casts = casts.filter(func(c): return c.t < _life(c))


func _life(c: Dictionary) -> float:
	var extra := 0.0
	if c.hero == "warlord":
		extra = LEG * c.pts.size()
	elif c.hero == "ranger":
		extra = 0.25 * (c.pts.size() - 1)
	return float(LIFE[c.hero]) + extra


func start(e: Dictionary) -> void:
	if not LIFE.has(e.hero):
		return
	_seed += 1
	e.t = 0.0
	e.seed = _seed
	e.at = Vector2(e.x, e.y)
	casts.append(e)
	while casts.size() > MAX_CASTS:
		casts.pop_front()
	if e.has("u"):
		e.u.cast_t = t
	match String(e.hero):
		"captain", "burst", "champion":
			_hold(e.get("hits", []), 0.08, e.at)
		"ranger":
			for i in e.groups.size():
				for u in e.groups[i]:
					_hold([u], RAIN + 0.25 * i + RAIN_TIME * _rnd(int(u.id), 3), Vector2.INF)
		"warlord":
			for i in e.groups.size():
				_hold(e.groups[i], LEG * (e.pts.size() - i), e.pts[i])
		"stormcaller":
			for i in e.hits.size():
				_hold([e.hits[i]], STRIKE + STRIKE_STEP * i, Vector2.INF)
			e.pts = e.hits.map(func(u): return Vector2(u.x, u.y))
		"oracle":
			for u in e.hits:
				if not u.has("bubble"):
					u.bubble = t + _wave_at(e, u)
				u.bubble_end = t + float(e.time)
				u.bubble_hp = float(u.hp) - float(u.maxhp) * float(e.gain)


func _hold(hits: Array, time: float, from: Vector2) -> void:
	for u in hits:
		if not late.has(int(u.id)):
			late[int(u.id)] = [time, from]


## When the wave of a cast reaches a unit.
func _wave_at(c: Dictionary, u: Dictionary) -> float:
	var d := clampf(c.at.distance_to(Vector2(u.x, u.y)) / float(c.r), 0.0, 1.0)
	return WAVE + WAVE_TIME * (1.0 - pow(1.0 - d, 1.0 / 3.0))


## The hero holds up its weapon for a moment.
func casting(u: Dictionary) -> bool:
	return t - float(u.get("cast_t", -9.0)) < 0.45


## The Captain's ability: he steps forward and bashes with the shield on his arm. -1 = he does not.
func bash_pose(u: Dictionary) -> int:
	var age := t - float(u.get("cast_t", -9.0))
	if age >= 0.55:
		return -1
	return Melee.BASH + (0 if age < 0.05 else 1 if age < 0.42 else 2)


func bash_step(u: Dictionary) -> float:
	var age := t - float(u.get("cast_t", -9.0))
	return 0.45 * (smoothstep(0.0, 0.08, age) - smoothstep(0.38, 0.6, age))


## Where a leaping Warlord is: [spot on the ground, height]; empty when he walks.
func leap(u: Dictionary) -> Array:
	if String(u.def.id) != "warlord" or not u.hero:
		return []
	for c in casts:
		if c.hero != "warlord" or not is_same(c.u, u) or c.t >= LEG * c.pts.size():
			continue
		var i := int(c.t / LEG)
		var k := fposmod(c.t, LEG) / LEG
		# the last group first in the list is where the rules put him: he lands there at the end
		var last: int = c.pts.size() - 1
		var a: Vector2 = c.at if i == 0 else c.pts[last - i + 1] + Vector2(0, 0.8)
		var b: Vector2 = Vector2(u.x, u.y) if i == last else c.pts[last - i] + Vector2(0, 0.8)
		return [a.lerp(b, k), sin(PI * k) * LEAP_HIGH]
	return []


func spin_angle(u: Dictionary) -> float:
	return fposmod(t * SPIN + float(u.id), TAU)


func _look(view: Dictionary) -> void:
	ci = view.ci
	sim = view.sim
	sc = view.sc
	origin = view.origin
	area = view.area


func _px(x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * sc


# ---- on the ground, below every unit

func draw_under(view: Dictionary) -> void:
	_look(view)
	for c in casts:
		match String(c.hero):
			"ranger":
				_rain_ground(c)
			"chaplain":
				_wave(c, HEAL, GOLD)
			"warlord":
				_cracks(c)
			"sage":
				_clock(c)
			"stormcaller":
				var a: float = 0.9 * (1.0 - _in(c.t, 2.2, 3.0))
				for i in c.pts.size():
					if c.t > STRIKE + STRIKE_STEP * i:
						_cell(SCORCH, _px(c.pts[i].x, c.pts[i].y), 1.3 * sc, float(i), Color(1, 1, 1, a))
			"oracle":
				_wave(c, TEAL, Color.WHITE)
	for u in sim.units:
		if float(u.get("spin", 0.0)) > 0.0:
			_spin_ground(u)
	for b in sim.banners:
		_banner_ground(b)


# ---- above the units, and above the darkness of the night

func draw_over(view: Dictionary) -> void:
	_look(view)
	for c in casts:
		if c.hero == "stormcaller":  # the sky darkens first, below every light
			var d := _in(c.t, 0.0, 0.2) * (1.0 - _in(c.t, 1.0 + (0.5 if c.st >= 5 else 0.0), 1.9))
			if d > 0.0:
				ci.draw_rect(Rect2(Vector2.ZERO, area), Color(0.04, 0.06, 0.13, 0.4 * d))
	for u in sim.units:
		if u.has("bubble"):
			_bubble(u)
		if u.team > 0 and u.hero:
			if float(u.get("spin", 0.0)) > 0.0:
				_spin(u)
			elif u.def.id == "sharpshooter" and u.tg != null and HeroPowers.headshot_next(sim, u):
				_aim(u)
	for b in sim.banners:
		_banner(b)
	for c in casts:
		match String(c.hero):
			"captain":
				_bash(c)
			"ranger":
				_rain(c)
			"chaplain":
				_beam(_spot(c), _in(c.t, 0.0, 0.15) * (1.0 - _in(c.t, 0.7, 1.2)), c)
				_pluses(c)
			"revive":
				_beam(_spot(c), _in(c.t, 0.0, 0.15) * (1.0 - _in(c.t, 0.9, 1.4)), c)
			"warlord":
				_landing(c)
			"sharpshooter":
				_headshot(c)
			"sage":
				var tip := _muzzle(c.u)
				_glow(tip, 1.5, Color(PURPLE, 0.8 * (1.0 - _in(c.t, 0.8, 1.3))))
			"champion":
				for h in c.pts:
					_cell(FLASH, _px(h.x, h.y), 0.5 * sc * (1.0 - 0.5 * c.t / 0.2), h.x, Color(1, 1, 1, 1.0 - c.t / 0.2))
			"stormcaller":
				_storm(c)
			"oracle":
				_crystal(c)
			"burst":
				_burst(c)
			"freeze":
				_freeze(c)
			"pop":
				var k: float = c.t / LIFE.pop
				_cell(FACETS, _px(c.at.x, c.at.y), float(c.r) * (1.0 + 0.5 * k) * sc, 0.0, Color(1, 1, 1, 0.8 * (1.0 - k)))


# ---- Captain: waves of light leave the shield he bashes with (star 3: a wide arc)

func _bash(c: Dictionary) -> void:
	var k: float = c.t / LIFE.captain
	var a := clampf((1.0 - k) * 2.2, 0.0, 1.0)
	var wide: float = float(c.r) / 1.5
	var o: Vector2 = _px(c.at.x, c.at.y)
	var half := PI * (0.32 if wide < 1.5 else 0.45)
	var way: float = float(c.u.get("ang", 0.0)) - PI / 2.0
	for q in 2:
		var z := _out(clampf(k * 1.25 - 0.22 * q, 0.0, 1.0))
		if z > 0.0:
			_arc(o, z * (1.0 + wide) * 1.2 * sc, way - half, way + half, CREAM if q == 1 else GOLD, 0.2 * (1.0 - 0.6 * z), minf(1.0, (1.0 - z) * 1.6))
	_dust(o, 2.2 * minf(wide, 1.6), k, 7, 0.32, way - half, 2.0 * half)
	var p := o + Vector2.from_angle(way) * (1.9 * Art.body_of(c.u, false) + 0.3) * sc
	_glow(p, 1.6, Color(GOLD, 0.6 * (1.0 - k)))
	_cell(FLASH, p, 0.65 * sc * (1.0 - k), k * 1.5, Color(1, 1, 1, a))


# ---- Ranger: four arrows fly up, towards the eye (Wesley's pick, 2026-12-27), rain on the group and stay stuck in the ground (star 3: they burn, star 5: two groups)

func _count(c: Dictionary) -> int:
	return 18 if c.st < 3 else 28


## The n-th arrow of group g: [spot, lean, when it lands].
func _arrow_of(c: Dictionary, g: int, n: int) -> Array:
	var d := sqrt((n + 0.5) / _count(c)) * float(c.r)
	return [c.pts[g] + Vector2.from_angle(n * 2.4) * d, 0.28 + 0.18 * _rnd(n, c.seed), RAIN + 0.25 * g + RAIN_TIME * _rnd(n, c.seed + 7)]


func _rain_ground(c: Dictionary) -> void:
	for g in c.pts.size():
		var k: float = _in(c.t, 0.05 + 0.25 * g, 0.35 + 0.25 * g)
		var a: float = k * (1.0 - _in(c.t, 1.3 + 0.25 * g, 1.7 + 0.25 * g))
		var o: Vector2 = _px(c.pts[g].x, c.pts[g].y)
		var r: float = float(c.r) * (0.6 + 0.4 * k) * sc
		if a > 0.0:
			ci.draw_circle(o, r, Color(Art.INK, 0.24 * a))
			_arc(o, r, 0.0, TAU, CREAM, 0.08, 0.6 * a)
		for n in _count(c):
			var w := _arrow_of(c, g, n)
			var age: float = c.t - w[2]
			if age <= 0.0:
				continue
			var left := 1.0 - _in(c.t, 2.8 + 0.25 * g, 3.3 + 0.25 * g)
			var p: Vector2 = _px(w[0].x, w[0].y)
			var shake := 0.12 * sin(age * 45.0) * maxf(0.0, 1.0 - age * 4.0)
			if c.st >= 3:  # the fire it brought burns on around it
				var f := (0.8 + 0.2 * sin(t * 17.0 + n)) * (1.0 - _in(age, 0.8, 1.6))
				if f > 0.0:
					Art.draw_prop(ci, "glow", p, 0.8 * sc * f, Color(FLAME, 0.6 * f))
					Fire.draw(ci, p, 0.36 * sc * f, t, n * 0.3)
			_arrow(p - Vector2(0, 0.25 * sc), 0.42, PI + w[1] + shake, left)


func _rain(c: Dictionary) -> void:
	if c.t < 0.75:
		_launch(c)
	for g in c.pts.size():
		for n in _count(c):
			var w := _arrow_of(c, g, n)
			var p: Vector2 = _px(w[0].x, w[0].y)
			var k: float = (c.t - w[2] + FALL) / FALL
			if k > 0.0 and k < 1.0:
				var back := Vector2(sin(w[1]), -cos(w[1])) * sc
				var at: Vector2 = p + back * 9.0 * (1.0 - k) - Vector2(0, 0.25 * sc)
				ci.draw_line(at + back, at + back * 2.4, Color(1, 1, 1, 0.5), 0.09 * sc)
				if c.st >= 3:
					_glow(at, 0.8, Color(FLAME, 0.8))
				_arrow(at, 0.6, PI + w[1])
			var j: float = (c.t - w[2]) / 0.22
			if j > 0.0 and j < 1.0:
				_cell(FLASH, p, 0.42 * sc * (1.0 - 0.6 * j), n, Color(1, 1, 1, 1.0 - j))


## The arrows leave the bow upwards: they grow and fade, their shadows shrink under them.
func _launch(c: Dictionary) -> void:
	var o: Vector2 = _px(c.at.x, c.at.y)
	var r := Art.body_of(c.u, false)
	for i in 4:
		var k := _in(c.t, i * 0.09, 0.62 + i * 0.09)
		if k > 0.0 and k < 1.0:
			var small := 1.0 - 0.6 * k
			Art.draw_prop(ci, "dot", o + Vector2((i - 1.5) * 0.4, -0.9 - k) * sc, 0.25 * small * sc, Color(0, 0, 0, 0.3 * (1.0 - k)), 0.5)
	var d := _in(c.t, 0.0, 0.52)
	_dust(o + Vector2(0, 0.2 * sc), 1.5, d, 8, 0.24)
	if d < 1.0:
		_arc(o, 1.7 * _out(d) * sc, 0.0, TAU, CREAM, 0.12 * (1.0 - d) + 0.04, 1.0 - d)
	for i in 4:
		var k := _in(c.t, i * 0.05, 0.54 + i * 0.05)
		if k <= 0.0 or k >= 1.0:
			continue
		var z := 0.7 + 2.0 * k * k
		ci.draw_set_transform(o + Vector2((i - 1.5) * 1.15 * k, -0.9 * r - 1.3 * k) * sc, (i - 1.5) * 0.16, Vector2(1.0, 0.75 - 0.35 * k))
		Art.draw_prop(ci, "arrow", Vector2.ZERO, z * sc, Color(1, 1, 1, 1.0 - _in(k, 0.6, 1.0)))
		ci.draw_set_transform(Vector2.ZERO)


# ---- Chaplain: light from the sky, a green wave, plus signs rise from the healed

func _beam(at: Vector2, a: float, c: Dictionary) -> void:
	if a <= 0.0:
		return
	var o: Vector2 = _px(at.x, at.y) + Vector2(0, 0.5 * sc)
	var w: float = 1.9 * sc * (0.95 + 0.05 * sin(t * 30.0))
	ci.draw_texture_rect_region(TEX, Rect2(o.x - w / 2.0, 0.0, w, maxf(0.0, o.y)), _src(BEAM).grow(-2.0), Color(1, 1, 1, 0.8 * a))
	_glow(o - Vector2(0, 0.5 * sc), 2.0, Color(GOLD, 0.6 * a))
	for i in 8:
		var z := fposmod(t * 1.2 + _rnd(i, c.seed), 1.0)
		_cell(SPARKLE, o + Vector2((_rnd(i, 4) - 0.5) * 1.5, -5.0 * (1.0 - z)) * sc, 0.2 * sc, 0.0, Color(1, 1, 1, a * (1.0 - z)))


func _pluses(c: Dictionary) -> void:
	var left := 90  # pictures at most: big armies need no more
	for u in sim.units:
		if u.team < 0 or c.at.distance_to(Vector2(u.x, u.y)) > float(c.r):
			continue
		var j: float = (c.t - _wave_at(c, u)) / 0.7
		if j <= 0.0 or j >= 1.45:
			continue
		var r: float = Art.body_of(u, false) * sc
		var at: Vector2 = _px(u.x, u.y)
		for i in 3:
			var z := j - 0.22 * i
			if z <= 0.0 or z >= 1.0 or left <= 0:
				continue
			left -= 1
			var p := at + Vector2([-0.75, 0.7, 0.0][i], 0.4 - 2.2 * z) * r
			ci.draw_texture_rect_region(RINGS, Rect2(p - Vector2.ONE * r * 0.5, Vector2.ONE * r), Rect2(256, 0, 256, 256), Color(1, 1, 1, minf(1.0, (1.0 - z) * 2.5)))


## A ring of light that runs out to the reach of a cast.
func _wave(c: Dictionary, col: Color, inner: Color) -> void:
	var k := _in(c.t, WAVE, WAVE + WAVE_TIME)
	if k <= 0.0 or k >= 1.0:
		return
	var o: Vector2 = _px(c.at.x, c.at.y)
	var r: float = _out(k) * float(c.r) * sc
	ci.draw_circle(o, r, Color(col, 0.28 * (1.0 - k)))
	_arc(o, r, 0.0, TAU, col, 0.23 * (1.0 - k) + 0.06, 1.0 - 0.8 * k)
	_arc(o, r * 0.86, 0.0, TAU, inner, 0.09, 0.7 * (1.0 - k))


# ---- Warlord: leaps on the group and cracks the ground (star 5: two leaps)

## Seconds since he landed on group i; the rules put him on group 0, so that one comes last.
func _landed(c: Dictionary, i: int) -> float:
	return c.t - LEG * (c.pts.size() - i)


func _cracks(c: Dictionary) -> void:
	for i in c.pts.size():
		var age := _landed(c, i)
		if age <= 0.0:
			continue
		var o: Vector2 = _px(c.pts[i].x, c.pts[i].y)
		var r: float = float(c.r) * 1.05 * sc * _out(minf(1.0, age / 0.15))
		_cell(CRACK, o, r, float(i), Color(1, 1, 1, 1.0 - _in(age, 1.8, 2.6)))
		_cell(CRACK_HOT, o, r, float(i), Color(1, 1, 1, 1.0 - _in(age, 0.3, 1.3)))
		if age < 0.5:
			_dust(o, float(c.r) * 1.2, age / 0.5, 12, 0.34)


func _landing(c: Dictionary) -> void:
	for i in c.pts.size():
		var k := _landed(c, i) / 0.5
		if k <= 0.0 or k >= 1.0:
			continue
		var o: Vector2 = _px(c.pts[i].x, c.pts[i].y)
		_glow(o, 2.6, Color(FLAME, 0.7 * (1.0 - k)))
		_arc(o, float(c.r) * _out(k) * sc, 0.0, TAU, CREAM, 0.2 * (1.0 - k) + 0.04, 1.0 - k)
		for n in 10:
			var d: float = (0.5 + 2.0 * _rnd(n, c.seed)) * _out(k)
			var p := o + (Vector2.from_angle(n * TAU / 10.0 + _rnd(n, 2)) * d - Vector2(0, 1.1 * sin(PI * k))) * sc
			_cell(ROCK, p, (0.16 + 0.14 * _rnd(n, 5)) * sc, t * 9.0 + n, Color(1, 1, 1, minf(1.0, (1.0 - k) * 3.0)))
		var j := k * 1.8
		if j < 1.0:
			_arc(o + Vector2(0, 0.8 * sc), 1.35 * sc, -PI * 0.95 + j * 1.3, -PI * 0.95 + j * 2.6 + 0.3, Color.WHITE, 0.2 * (1.0 - j) + 0.04, 1.0 - j)


# ---- Sharpshooter: a red aim on the strongest orc, then a much bigger shot (star 3: through to the one behind)

func _aim(u: Dictionary) -> void:
	var k := clampf(1.0 - float(u.t) / float(u.cd), 0.0, 1.0)
	var o: Dictionary = HeroPowers.headshot_target(sim, u, u.tg)
	var p: Vector2 = _px(o.x, o.y)
	var a := minf(1.0, k * 4.0)
	ci.draw_line(_muzzle(u), p, Color(1.0, 0.23, 0.19, 0.85 * a), (0.06 + 0.05 * k) * sc)
	_cell(AIM, p, lerpf(2.6, 1.5, _out(k)) * maxf(0.6, Art.body_of(o, false)) * sc, (1.0 - k) * 1.6, Color(1, 1, 1, a))


func _headshot(c: Dictionary) -> void:
	var k: float = c.t / LIFE.sharpshooter
	var a := _muzzle(c.u)
	var end: Vector2 = c.pts[c.pts.size() - 1]
	var b: Vector2 = _px(end.x, end.y)
	var tip := a.lerp(b, _in(c.t, 0.0, 0.06))
	var side := (b - a).normalized().orthogonal() * 0.26 * sc * (1.0 - k)
	if side.length() > 0.5 and a.distance_to(tip) > 2.0:
		ci.draw_colored_polygon(PackedVector2Array([a, tip + side * 1.35, tip - side * 1.35]), Color(Art.INK, 1.0 - k))
		ci.draw_colored_polygon(PackedVector2Array([a, tip + side, tip - side]), Color(FLAME, 1.0 - k))
		ci.draw_colored_polygon(PackedVector2Array([a, tip + side * 0.45, tip - side * 0.45]), Color(1.0, 0.96, 0.82, 1.0 - k))
	var m := 1.0 - _in(c.t, 0.0, 0.2)
	_glow(a, 1.7, Color(FLAME, 0.9 * m))
	_cell(FLASH, a, 0.75 * sc, k, Color(1, 1, 1, m))
	if c.t < 0.06:
		return
	var way := (b - a).angle()
	for i in c.pts.size():
		var p: Vector2 = _px(c.pts[i].x, c.pts[i].y)
		var s := 1.0 if i == 0 else 0.7
		_glow(p, 2.6 * s, Color(FLAME, 0.8 * (1.0 - k)))
		_cell(FLASH, p, (0.9 + 0.6 * _out(k)) * s * sc, 0.3, Color(1, 1, 1, 1.0 - k))
		for n in 8:
			var d := Vector2.from_angle(way + (n - 3.5) * 0.26) * sc * s
			var from := p + d * (1.0 + 1.6 * _out(k))
			_streak(from, from + d * 0.6 * (1.0 - k), BOLT, 0.13, 1.0 - k)


# ---- Sage: a clock opens on the ground (star 3: a cold wave slows the orcs)

func _clock(c: Dictionary) -> void:
	var o: Vector2 = _px(c.at.x, c.at.y)
	var a: float = _in(c.t, 0.0, 0.2) * (1.0 - _in(c.t, 2.1, 2.6))
	var r: float = 3.3 * _out(_in(c.t, 0.0, 0.4)) * sc
	var turn: float = pow(c.t, 1.5) * 4.0
	_cell(CLOCK, o, r, 0.0, Color(1, 1, 1, a))
	_cell(HOUR, o, r, turn * 0.25, Color(1, 1, 1, a))
	_cell(MINUTE, o, r, turn, Color(1, 1, 1, a))
	var k := _in(c.t, 0.25, 0.9)
	if k > 0.0 and k < 1.0:
		_arc(o, _out(k) * float(c.r) * sc, 0.0, TAU, GOLD, 0.19 * (1.0 - k) + 0.06, 1.0 - 0.8 * k)
	k = _in(c.t, 0.4, 1.2)
	if c.st >= 3 and k > 0.0 and k < 1.0:
		_arc(o, _out(k) * float(c.r) * 1.5 * sc, 0.0, TAU, Color("58d6e8"), 0.3 * (1.0 - k) + 0.06, 1.0 - 0.8 * k)


# ---- Champion: spins with the sword, the trail shows the reach (star 3: the wind pulls the orcs in)

func _spin_fade(u: Dictionary) -> float:
	var p: Dictionary = HeroPowers.spec(sim.B, "champion")
	return clampf((float(p.t) - float(u.spin)) / 0.2, 0.0, 1.0) * clampf(float(u.spin) / 0.15, 0.0, 1.0)


func _spin_ground(u: Dictionary) -> void:
	var a := _spin_fade(u)
	var o: Vector2 = _px(u.x, u.y)
	var r := float(HeroPowers.spec(sim.B, "champion").radius)
	ci.draw_circle(o, r * sc, Color(GOLD, 0.2 * a))
	for i in 7:
		var z := fposmod(t * 1.5 + i / 7.0, 1.0)
		if int(u.stars) >= 3:  # inwards, from further out
			var d := r * lerpf(1.9, 0.9, z)
			var b := t * 5.0 + i * TAU / 7.0
			_arc(o, d * sc, b, b + 0.7, Color.WHITE, 0.09, a * sin(PI * z) * 0.8)
		else:
			_puff(o + Vector2.from_angle(t * 6.0 + i * TAU / 7.0) * (1.3 + z) * sc, 0.3 * (1.0 - 0.5 * z), 0.7 * a * (1.0 - z))


func _spin(u: Dictionary) -> void:
	var a := _spin_fade(u)
	var o: Vector2 = _px(u.x, u.y)
	var r: float = float(HeroPowers.spec(sim.B, "champion").radius) / 0.96 * sc
	var ang := spin_angle(u) + 0.38  # his sword is on the right side
	_cell(TRAIL2, o, r, ang + PI, Color(1, 1, 1, 0.75 * a))
	_cell(TRAIL, o, r, ang, Color(1, 1, 1, a))


# ---- Stormcaller: the sky darkens and a bolt falls on each of the strongest orcs (star 5: twice)

func _storm(c: Dictionary) -> void:
	var live: float = _in(c.t, 0.0, 0.2) * (1.0 - _in(c.t, 0.9, 1.3))
	if live > 0.0:
		var m := _muzzle(c.u)
		_glow(m, 1.9 + 0.3 * sin(t * 40.0), Color(BOLT, 0.9 * live))
		for i in 3:
			var n := int(t * 15.0) + i * 31
			var d := Vector2.from_angle(_rnd(n, 1) * TAU) * sc
			_bolt(PackedVector2Array([m, m + d.rotated(0.4) * 0.5, m + d * 0.95]), 0.08, live)
	for round_i in (2 if c.st >= 5 else 1):
		for i in c.pts.size():
			var age: float = c.t - STRIKE - STRIKE_STEP * i - SECOND * round_i
			var k := age / 0.42
			if k <= 0.0 or k >= 1.0:
				continue
			var p: Vector2 = _px(c.pts[i].x, c.pts[i].y)
			var a := minf(1.0, (1.0 - k) * 2.0)
			_glow(p, 3.0, Color(BOLT, 0.8 * (1.0 - k)))
			_arc(p, (0.6 + 1.3 * _out(k)) * sc, 0.0, TAU, BOLT, 0.13 * (1.0 - k) + 0.04, 1.0 - k)
			var way := PackedVector2Array()
			var s: int = int(age * 12.0) + i * 50 + round_i * 9 + int(c.seed)
			for n in 10:
				var q := n / 9.0
				var x := 0.0 if n == 9 else (_rnd(n, s) - 0.5) * 1.5 * (1.0 - 0.4 * q) + (1.0 - q) * 0.8
				way.append(Vector2(p.x + x * sc, lerpf(-10.0, p.y, q)))
			var fork: Vector2 = way[5]
			_bolt(PackedVector2Array([fork, fork + Vector2(0.8, 0.6) * sc, fork + Vector2(0.7, 1.1) * sc, fork + Vector2(1.3, 1.7) * sc]), 0.12 * (1.0 - k) + 0.03, a)
			_bolt(way, 0.4 * (1.0 - k) + 0.07, a)
			_cell(FLASH, p, sc * (1.0 - 0.4 * k), k, Color(1, 1, 1, a))


func _bolt(pts: PackedVector2Array, w: float, a: float) -> void:
	ci.draw_polyline(pts, Color(Art.INK, a), (w + 0.15) * sc)
	ci.draw_polyline(pts, Color(BOLT, a), w * sc)
	ci.draw_polyline(pts, Color(1.0, 0.98, 0.88, a), w * 0.4 * sc)


# ---- Oracle: the crystal shines and a bubble closes around each troop, until the extra life or
# the time of the shield is used up (star 3: it bursts at the end, star 5: the first one freezes every orc)

func _crystal(c: Dictionary) -> void:
	var a: float = _in(c.t, 0.0, 0.2) * (1.0 - _in(c.t, 0.7, 1.2))
	if a <= 0.0:
		return
	var p: Vector2 = _px(c.u.x, c.u.y) - Vector2(0, 1.5 * Art.body_of(c.u, false) * sc)
	_glow(p, 2.0, Color(TEAL, 0.9 * a))
	_cell(CRYSTAL, p, 0.85 * sc * (0.85 + 0.15 * sin(t * 20.0)), 0.0, Color(1, 1, 1, a))
	for i in 6:
		_cell(SPARKLE, p + Vector2.from_angle(t * 3.0 + i * TAU / 6.0) * 1.1 * sc, 0.2 * sc, 0.0, Color(1, 1, 1, a))


func _bubble(u: Dictionary) -> void:
	var r: float = Art.body_of(u, false) * 1.55
	var age: float = t - float(u.bubble)
	if u.hp <= u.bubble_hp or t > float(u.bubble_end):  # the extra life is used up, or the time
		u.erase("bubble")
		if age > 0.0 and casts.size() < MAX_CASTS / 2:
			casts.append({"hero": "pop", "t": 0.0, "st": 1, "seed": 0, "at": Vector2(u.x, u.y), "r": r})
		return
	if age < 0.0:
		return
	var o: Vector2 = _px(u.x, u.y)
	var j := minf(1.0, age / 0.25)
	var big: float = r * (1.0 + 0.25 * sin(PI * j)) * sc
	_cell(BUBBLE, o, big, 0.0, Color(1, 1, 1, j * (0.88 + 0.12 * sin(t * 4.0 + u.x))))
	if age < 0.55:
		var w := 1.0 - age / 0.55
		_glow(o, r * 1.6, Color(TEAL, 0.5 * w))
		_cell(FACETS, o, big, 0.0, Color(1, 1, 1, w))


func _burst(c: Dictionary) -> void:
	var k: float = c.t / LIFE.burst
	var o: Vector2 = _px(c.at.x, c.at.y)
	_glow(o, float(c.r) * 0.8, Color(TEAL, 0.8 * (1.0 - k)))
	_arc(o, float(c.r) * _out(k) * sc, 0.0, TAU, TEAL, 0.3 * (1.0 - k) + 0.05, 1.0 - k)
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12.0 + 0.2)
		_cell(CRYSTAL, o + d * float(c.r) * (0.15 + 0.85 * _out(k)) * sc, 0.45 * sc, d.angle() + PI / 2.0, Color(1, 1, 1, minf(1.0, (1.0 - k) * 2.0)))


func _freeze(c: Dictionary) -> void:
	var k: float = c.t / LIFE.freeze
	var o: Vector2 = _px(c.at.x, c.at.y)
	ci.draw_rect(Rect2(Vector2.ZERO, area), Color(ICE, 0.35 * sin(PI * minf(1.0, k * 1.3 + 0.1)) if k < 0.69 else 0.0))
	_arc(o, float(c.r) * k * sc, 0.0, TAU, ICE, 0.5, 1.0 - k)
	for i in 24:
		var d := Vector2.from_angle(i * TAU / 24.0)
		Art.draw_prop(ci, "ice", o + d * float(c.r) * k * sc, 0.8 * sc * (1.0 - k))


# ---- Warden: the banner falls from the sky and waves (star 3: with a plus sign, it heals)

func _banner_ground(b: Dictionary) -> void:
	var age: float = float(b.life) - float(b.t)
	var o: Vector2 = _px(b.x, b.y)
	if age < BANNER_FALL:
		ci.draw_circle(o, 0.45 * sc, Color(0, 0, 0, 0.45 * age / BANNER_FALL))
		return
	var k := _out(minf(1.0, (age - BANNER_FALL) / 0.35))
	var a := minf(1.0, float(b.t) / 0.4)
	ci.draw_circle(o, float(b.r) * k * sc, Color(BLUE, 0.16 * a))
	_arc(o, float(b.r) * k * sc, 0.0, TAU, BLUE, 0.12, 0.8 * a)


func _banner(b: Dictionary) -> void:
	var age: float = float(b.life) - float(b.t)
	var o: Vector2 = _px(b.x, b.y)
	var k := minf(1.0, age / BANNER_FALL)
	var a := minf(1.0, float(b.t) / 0.4)
	var foot := o - Vector2(0, (1.0 - k * k) * 9.0 * sc)
	var top := foot - Vector2(0, 2.4 * sc)
	ci.draw_line(foot, top, Color(Art.INK, a), 0.33 * sc)
	ci.draw_line(foot, top, Color(0.655, 0.475, 0.247, a), 0.17 * sc)
	var up := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 9:
		var q := i / 8.0
		var w := sin(t * 7.0 - q * 4.0) * q * 0.13
		up.append(top + Vector2(q * 1.75, w) * sc)
		low.append(top + Vector2(q * 1.75, 1.15 + w) * sc)
	low.reverse()
	var shape := up.duplicate()
	shape.append(top + Vector2(1.38, 0.58 + sin(t * 7.0 - 3.2) * 0.11) * sc)
	shape.append_array(low)
	var edge := shape.duplicate()
	edge.append(shape[0])
	ci.draw_polyline(edge, Color(Art.INK, a), 0.22 * sc)
	ci.draw_colored_polygon(shape, Color(BLUE, a))
	var mid := top + Vector2(0.7, 0.57 + sin(t * 7.0 - 1.6) * 0.05) * sc
	if float(b.heal) > 0.0:
		var s: float = 0.95 * sc
		ci.draw_texture_rect_region(RINGS, Rect2(mid - Vector2.ONE * s / 2.0, Vector2.ONE * s), Rect2(256, 0, 256, 256), Color(1, 1, 1, a))
	else:
		_cell(BADGE, mid, 0.36 * sc, 0.0, Color(1, 1, 1, a))
	_cell(SPARKLE, top, 0.26 * sc, 0.0, Color(1, 1, 1, a))
	var j := (age - BANNER_FALL) / 0.45
	if j > 0.0 and j < 1.0:
		_glow(o, 2.0, Color(BLUE, 0.8 * (1.0 - j)))
		_dust(o, 1.3, j, 8, 0.32)
		_arc(o, float(b.r) * _out(j) * sc, 0.0, TAU, CREAM, 0.17 * (1.0 - j) + 0.04, 1.0 - j)


# ---- helpers

static func _in(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)


static func _out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


## The same "random" number 0..1 for the same two numbers.
static func _rnd(i: int, s: int) -> float:
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


## A cast that follows its unit while it lives (the revived hero walks), else where it was cast.
func _spot(c: Dictionary) -> Vector2:
	if c.has("u") and float(c.u.hp) > 0.0:
		return Vector2(c.u.x, c.u.y)
	return c.at


## The tip of a hero's weapon on the screen.
func _muzzle(u: Dictionary) -> Vector2:
	var m: Vector2 = BattleFx.MUZZLE.get(u.def.id, Vector2(0, -1))
	var p := Vector2(u.x, u.y) + m.rotated(float(u.get("ang", 0.0))) * Art.body_of(u, false)
	return _px(p.x, p.y)


static func _src(i: int) -> Rect2:
	return Rect2(i % COLS * 256, i / COLS * 256, 256, 256)


## One picture of powers.png with radius r px (108 of its 256 px), turned by ang.
func _cell(i: int, at: Vector2, r: float, ang := 0.0, tint := Color.WHITE) -> void:
	if tint.a <= 0.01 or r < 0.5:
		return
	var half := r * 128.0 / 108.0
	ci.draw_set_transform(at, ang)
	ci.draw_texture_rect_region(TEX, Rect2(-half, -half, half * 2.0, half * 2.0), _src(i), tint)
	ci.draw_set_transform(Vector2.ZERO)


func _glow(at: Vector2, r: float, col: Color) -> void:
	if col.a > 0.01:
		Art.draw_prop(ci, "glow", at, r * sc, col)


## An arc with an ink edge; r in px, w in S.
func _arc(at: Vector2, r: float, a0: float, a1: float, col: Color, w: float, a: float) -> void:
	if r < 1.0 or a <= 0.01:
		return
	var n := clampi(int(r * absf(a1 - a0) / 8.0), 8, 72)
	ci.draw_arc(at, r, a0, a1, n, Color(Art.INK, 0.8 * a), (w + 0.11) * sc)
	ci.draw_arc(at, r, a0, a1, n, Color(col, a), w * sc)


func _streak(a: Vector2, b: Vector2, col: Color, w: float, alpha: float) -> void:
	if a.distance_to(b) > 0.5:
		ci.draw_line(a, b, Color(Art.INK, alpha), (w + 0.13) * sc)
		ci.draw_line(a, b, Color(col, alpha), w * sc)


func _arrow(at: Vector2, r: float, ang: float, a := 1.0) -> void:
	if a > 0.01:
		ci.draw_set_transform(at, ang)
		Art.draw_prop(ci, "arrow", Vector2.ZERO, r * sc, Color(1, 1, 1, a))
		ci.draw_set_transform(Vector2.ZERO)


func _puff(at: Vector2, r: float, a: float) -> void:
	Art.draw_prop(ci, "puff", at, r * sc, Color(BattleFx.SMOKE, a))


## n puffs that fly apart up to r S.
func _dust(at: Vector2, r: float, k: float, n: int, size: float, a0 := 0.0, span := TAU) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	for i in n:
		var d := Vector2.from_angle(a0 + span * (i + 0.5) / n) * r * (0.35 + 0.65 * _out(k))
		_puff(at + d * sc, size * (1.0 - 0.6 * k), 0.85 * (1.0 - k))
