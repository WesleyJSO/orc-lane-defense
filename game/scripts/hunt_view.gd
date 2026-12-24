class_name HuntView
extends RefCounted
## Pictures of the Warlord Hunt (HuntBattle): the lava crater, the boss in layers, the red areas of
## his big blow, falling armour, "Dodged!" and damage numbers. EventView (v below) calls sync() every
## frame, draw_under() before the units, draw_boss() in their order and draw_over() after them.
## The pictures are baked by tools/art/bake_hunt.js.

const CRATER_TEX := preload("res://art/hunt_crater.png")
const FLOOR_TEX := preload("res://art/hunt_floor.png")
const BOSSES := preload("res://art/hunt_bosses.png")
const CRATER := Rect2(-5.0, -4.0, 28.0, 29.0)   # what the crater picture covers, in S
const FLOOR_S := 14.4        # side of the floor picture in S; its floor has the radius FLOOR_R
const FLOOR_R := 6.4
const ROWS := 22.4           # rows of the field that must be in view
const BODY := 1.85           # drawn body radius of a boss in S
const EDGE := Color("120d0e")
const RED := Color("ff3b22")
const EMBER := Color("ff9b3d")
const STRIKE_S := 0.35       # s he holds the pose after a blow
const BITS_S := 0.8          # s a broken piece flies
const POP_S := 0.9           # s a number or "Dodged!" stays
const NUMBER_EVERY := 0.6    # s of damage added up in one number
## Where each piece sits on the boss, in body radii (he faces up).
const SPOTS := {
	"helm": [Vector2(0, -0.25)], "shoulder": [Vector2(-1.05, 0), Vector2(1.05, 0)],
	"weapon0": [Vector2(1.9, -1.0)], "weapon1": [Vector2(-1.9, -1.25), Vector2(1.9, -1.25)], "weapon2": [Vector2(1.2, -1.95)],
}

var t := 0.0
var _struck := -9.0          # when he last hit
var _bits: Array = []        # flying armour: {at, v, spin, t, col, r}
var _pops: Array = []        # {at, text, t, col, fs}
var _dealt := 0.0
var _seen := -1.0            # his life in the last frame
var _number_t := 0.0
var _side := 1.0
static var _meta: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/hunt_atlas.json"))
	return _meta


func clear() -> void:
	_bits.clear()
	_pops.clear()
	_seen = -1.0
	_dealt = 0.0


## Reads the events of this frame; call it before BattleFx.sync, which clears them.
func sync(sim: BattleSim, delta: float) -> void:
	t += delta
	var b: Dictionary = sim.hunt.boss
	for e in sim.fx:
		match e.k:
			"dodge":
				_pop(Vector2(e.x, e.y - 1.0), TranslationServer.translate("Dodged!"), Color("8fe07a"), 0.95)
			"part":
				match str(e.part):
					"blow":
						_struck = t
					"helm", "shoulder", "weapon":
						_shatter(sim, str(e.part))
	for l in [_bits, _pops]:
		for x in l:
			x.t += delta
	for x in _bits:
		x.at += x.v * delta
		x.v *= 1.0 - minf(1.0, 2.5 * delta)
	_bits = _bits.filter(func(x): return x.t < BITS_S)
	_pops = _pops.filter(func(x): return x.t < POP_S)
	# his lost life as numbers, added up so that fast towers do not fill the screen
	var hp := float(b.hp)
	if _seen >= 0.0 and hp < _seen and int(sim.hunt.phase) != HuntBattle.ENTER:
		_dealt += _seen - hp
	_seen = hp
	_number_t -= delta
	if _dealt > 0.0 and _number_t <= 0.0:
		_side = -_side
		_pop(Vector2(b.x + _side * 2.9, b.y - 0.6 - 0.5 * _side), "-" + Game.fmt(_dealt), Color("ffe7b0"), 0.9)
		_dealt = 0.0
		_number_t = NUMBER_EVERY


func _pop(at: Vector2, text: String, col: Color, fs: float) -> void:
	_pops.append({"at": at, "text": text, "t": 0.0, "col": col, "fs": fs})


## Where the pieces of a part are now, in S.
func _spots(sim: BattleSim, part: String) -> Array:
	var b: Dictionary = sim.hunt.boss
	var l: Array = SPOTS[part if part != "weapon" else "weapon%d" % int(sim.hunt.kind)]
	return l.map(func(p): return Vector2(b.x, b.y) + (p as Vector2).rotated(float(b.face)) * BODY)


func _shatter(sim: BattleSim, part: String) -> void:
	for at in _spots(sim, part):
		for i in 7:
			var a := i * TAU / 7.0 + randf()
			_bits.append({"at": at, "v": Vector2.from_angle(a) * randf_range(3.0, 7.0), "spin": randf_range(-9.0, 9.0), "t": 0.0,
				"col": Color("6b737d") if i % 3 else Color("f2b23c"), "r": randf_range(0.22, 0.45)})


# ---------- under the units ----------

func draw_under(v: EventView) -> void:
	var sim := v.sim
	var h: Dictionary = sim.hunt
	var c := HuntBattle.center(sim)
	v.draw_rect(Rect2(Vector2.ZERO, v.size), EDGE)
	v.draw_texture_rect(CRATER_TEX, Rect2(v.to_screen(CRATER.position.x, CRATER.position.y), CRATER.size * v.sc), false)
	_draw_bubbles(v, c)
	var k := float(h.floor_r) / FLOOR_R
	var side := FLOOR_S * k * v.sc
	var glow := 0.5 + 0.5 * sin(t * 2.2)
	if h.fury:   # the lava rises: its edge glows
		v.draw_circle(v.to_screen(c.x, c.y), float(h.floor_r) * v.sc * 1.045, Color(1.0, 0.75, 0.3, 0.5 + 0.4 * glow))
	v.draw_texture_rect(FLOOR_TEX, Rect2(v.to_screen(c.x, c.y) - Vector2(side, side) / 2.0, Vector2(side, side)), false)
	# lava rocks still free for a tower
	var used := {}
	for i in sim.tower_pads:
		used[int(i)] = true
	for i in sim.cc.pads.size():
		if not used.has(i):
			Art.draw_prop(v, "emptypad", v.to_screen(float(sim.cc.pads[i][0]), float(sim.cc.pads[i][1])), 0.95 * v.sc)
	_draw_areas(v, h.blow)


## Slow bubbles in the lava ring.
func _draw_bubbles(v: EventView, c: Vector2) -> void:
	for i in 12:
		var age := fposmod(t * 0.45 + i * 0.37, 1.0)
		var turn := floorf(t * 0.45 + i * 0.37)
		var a := i * TAU / 12.0 + turn * 1.7
		var at := c + Vector2.from_angle(a) * (7.35 + 0.35 * sin(i * 5.0 + turn))
		v.draw_arc(v.to_screen(at.x, at.y), (0.1 + 0.4 * age) * v.sc, 0.0, TAU, 16, Color(1.0, 0.87, 0.5, 0.8 * (1.0 - age)), maxf(1.5, 0.1 * v.sc))


## The red ground of a big blow: the outline shows all of it, the fill grows until it lands.
func _draw_areas(v: EventView, blow: Dictionary) -> void:
	if blow.is_empty():
		return
	var k := clampf(1.0 - float(blow.t) / float(blow.time), 0.0, 1.0)
	for a in blow.areas:
		var pts := area_points(a)
		var full := PackedVector2Array()
		var fill := PackedVector2Array()
		for p in pts:
			full.append(v.to_screen(p.x, p.y))
			var q := Vector2(a.x, a.y).lerp(p, maxf(0.05, k))
			fill.append(v.to_screen(q.x, q.y))
		v.draw_colored_polygon(full, Color(RED, 0.22))
		v.draw_colored_polygon(fill, Color(RED, 0.32))
		full.append(full[0])
		v.draw_polyline(full, Color(Art.INK, 0.8), maxf(4.0, 0.3 * v.sc))
		v.draw_polyline(full, Color(RED, 0.75 + 0.25 * sin(t * 18.0)), maxf(2.0, 0.15 * v.sc))


## Outline of a circle or cone area, in S.
static func area_points(a: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var at := Vector2(a.x, a.y)
	if a.k == "circle":
		for i in 36:
			pts.append(at + Vector2.from_angle(i * TAU / 36.0) * float(a.r))
	else:
		pts.append(at)
		for i in 17:
			pts.append(at + Vector2.from_angle(float(a.a) + float(a.half) * (i / 8.0 - 1.0)) * float(a.r))
	return pts


# ---------- the boss ----------

func draw_boss(v: EventView, u: Dictionary) -> void:
	var h: Dictionary = v.sim.hunt
	var c := v.to_screen(u.x, u.y)
	var r := BODY * v.sc
	var ang := float(u.face)
	var tint := Color.WHITE
	var phase := int(h.phase)
	if phase == HuntBattle.ENTER:   # he drops into the crater
		var k := clampf(float(h.t) / float(v.sim.cc.hunt.enter_s), 0.0, 1.0)
		if v.sim.heroes.is_empty() and v.sim.towers.is_empty():
			k = 0.0   # he waits in full view until the first hero or tower is picked
		r *= 1.0 + 0.35 * k
		tint.a = 1.0 - 0.7 * k
	elif phase == HuntBattle.FALL:
		var k := clampf(1.0 - float(h.t) / float(v.sim.cc.hunt.fall_s), 0.0, 1.0)
		ang += 0.6 * ease(minf(1.0, k * 2.5), 0.4)
		r *= 1.0 - 0.08 * k
		var g := 1.0 - 0.45 * k
		tint = Color(g, g, g, clampf((1.0 - k) / 0.35, 0.0, 1.0))
	elif h.fury:
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		Art.draw_prop(v, "glow", c, r * 2.1, Color(1.0, 0.25, 0.1, 0.55 + 0.3 * pulse))
		tint = Color(1.35 + 0.25 * pulse, 0.85, 0.8)
	Art.draw_prop(v, "dot", c + Vector2(0, 0.35 * v.sc), r * 1.75, Color(0, 0, 0, 0.4 * tint.a), 0.85)
	var pose := 0
	if not h.blow.is_empty():
		pose = 1
	elif t - _struck < STRIKE_S or (u.tg != null and float(u.t) > float(u.cd) - 0.22):
		pose = 2
	var stunned: bool = float(h.stun) > 0.0 and phase == HuntBattle.FIGHT
	if stunned:
		ang += 0.12 * sin(t * 5.0)
	var kind := int(h.kind)
	v.draw_set_transform(c, ang)
	for id in ["body%d" % kind,
			"arms%d_%d_%d" % [kind, pose, 0 if HuntBattle.broken(v.sim, "weapon") else 1],
			"pads0" if HuntBattle.broken(v.sim, "shoulder") else "pads1",
			"head_bare" if HuntBattle.broken(v.sim, "helm") else "head%d" % kind]:
		_layer(v, id, r, tint)
	v.draw_set_transform(Vector2.ZERO)
	if phase == HuntBattle.FIGHT:
		if str(h.focus) != "":
			_draw_focus(v, str(h.focus))
		if stunned:
			for i in 4:
				var a := t * 4.0 + i * TAU / 4.0
				Art.draw_prop(v, "star", c + Vector2(cos(a) * 1.1, sin(a) * 0.55 - 0.9) * v.sc, 0.42 * v.sc)


static func _layer(ci: CanvasItem, id: String, r: float, tint: Color) -> void:
	var m := meta()
	var cell := float(m.size)
	var s := cell * r / float(m.k)
	var at: Array = m.ids[id]
	ci.draw_texture_rect_region(BOSSES, Rect2(-Vector2(s, s) / 2.0, Vector2(s, s)), Rect2(float(at[0]), float(at[1]), cell, cell), tint)


## Gold marks around the piece the heroes are breaking; the arc is what is left of it.
func _draw_focus(v: EventView, part: String) -> void:
	var p: Dictionary = v.sim.hunt.parts[part]
	var left := clampf(float(p.hp) / float(p.max), 0.0, 1.0)
	for at in _spots(v.sim, part):
		var c := v.to_screen(at.x, at.y)
		var r := (1.15 + 0.05 * sin(t * 5.0)) * v.sc
		var w := maxf(2.0, 0.16 * v.sc)
		v.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Art.INK, w * 2.0)
		v.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Color("f2b23c"), w)
		for i in 4:
			var d := Vector2.from_angle(t * 0.9 + i * TAU / 4.0)
			var tip := c + d * r * 0.86
			var back := c + d * r * 1.32
			var side := d.orthogonal() * r * 0.18
			v.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color("f2b23c"))
			v.draw_polyline(PackedVector2Array([tip, back + side, back - side, tip]), Art.INK, maxf(1.5, 0.08 * v.sc))


# ---------- over the units ----------

func draw_over(v: EventView) -> void:
	for x in _bits:
		var k := float(x.t) / BITS_S
		var r := float(x.r) * v.sc
		v.draw_set_transform(v.to_screen(x.at.x, x.at.y) - Vector2(0, sin(PI * k) * 1.2 * v.sc), float(x.spin) * float(x.t))
		var pts := PackedVector2Array([Vector2(-r, -r * 0.7), Vector2(r * 0.8, -r), Vector2(r, r * 0.6), Vector2(-r * 0.4, r)])
		v.draw_colored_polygon(pts, Color(x.col, 1.0 - k * k))
		pts.append(pts[0])
		v.draw_polyline(pts, Color(Art.INK, 1.0 - k * k), maxf(1.5, 0.1 * v.sc))
	v.draw_set_transform(Vector2.ZERO)
	# embers rising from the lava
	for i in 26:
		var age := fposmod(t * (0.10 + 0.05 * fposmod(i * 0.618, 1.0)) + i * 0.137, 1.0)
		var x := fposmod(i * 0.3819, 1.0) * v.size.x + sin(t * 1.3 + i) * 0.5 * v.sc
		var at := Vector2(x, v.size.y * (1.05 - 1.1 * age))
		v.draw_circle(at, (0.06 + 0.05 * (i % 3)) * v.sc, Color(EMBER, 0.85 * sin(PI * age)))
	var font := v.get_theme_font("font", "Label")
	for p in _pops:
		var k := float(p.t) / POP_S
		var fs := int(maxf(16.0, float(p.fs) * v.sc))
		var w := font.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := v.to_screen(p.at.x, p.at.y - 1.1 * ease(k, 0.5)) - Vector2(w / 2.0, 0)
		at.x = clampf(at.x, 6.0, maxf(6.0, v.size.x - w - 6.0))
		var a := clampf((1.0 - k) / 0.35, 0.0, 1.0)
		v.draw_string_outline(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(5, fs / 4), Color(Art.INK, a))
		v.draw_string(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p.col, a))
