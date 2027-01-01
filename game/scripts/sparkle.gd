class_name Sparkle
extends Control
## Sparks, rings, rays and flying icons over the whole screen, for celebrations (star_party.gd,
## thanks_card.gd) and for what the screen does after a purchase (thanks.gd). It never takes a tap.
## Everything is a function of the time `t`, so a screenshot can stop it anywhere (`hold`).
## As an overlay: add effects with ring(), burst(), fly()... ; it goes away after the last one.

const GOLDS := [Color("fff6cf"), Color("ffd65a"), Color("f59538")]
const CREAM := Color("fff6cf")

var t := 0.0
var hold := false
var _end := 0.0
var _acts: Array = []        # [draw Callable]
var _calls: Array = []       # [time, Callable], in no order


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if not hold:
		t += delta
	for c in _calls.duplicate():
		if t >= c[0]:
			_calls.erase(c)
			c[1].call()
	queue_redraw()
	if t >= _end and _calls.is_empty() and not hold:
		queue_free()


## Going away early (the screen is closed): nothing that waits for an effect may stay waiting.
func _exit_tree() -> void:
	for c in _calls:
		if c[1].is_valid():
			c[1].call()
	_calls.clear()


func _draw() -> void:
	for a in _acts:
		a.call()


func _add(until: float, what: Callable) -> void:
	_end = maxf(_end, until)
	_acts.append(what)


func at(when: float, what: Callable) -> void:
	_end = maxf(_end, when)
	_calls.append([when, what])


func ring(t0: float, p: Vector2, r: float, col := Color("ffe59a")) -> void:
	_add(t0 + 0.55, func(): draw_ring(self, seg(t, t0, 0.55), p, r, col))


func burst(t0: float, p: Vector2, n: int, r: float, secs := 0.9, cols: Array = GOLDS) -> void:
	_add(t0 + secs, func(): draw_burst(self, seg(t, t0, secs), p, n, r, cols, int(p.x)))


## n icons, one after the other, from the point a to the point b, each in its own arc. Returns when the first one arrives.
func fly(t0: float, icon: String, n: int, px: float, from: Vector2, to: Vector2, secs := 0.6, gap := 0.045, lift := 200.0) -> float:
	_add(t0 + secs + n * gap, func(): draw_fly(self, t - t0, icon, n, px, from, to, secs, gap, lift))
	return t0 + secs


## The xN seal that lands on what it multiplies.
func seal(t0: float, m: Control, mult: int, from: Vector2, to: Vector2) -> void:
	_add(t0, func():
		var k := seg(t, t0 - 0.55, 0.55)
		if k <= 0.0 or k >= 1.0:
			return
		var p := from.lerp(to, k * k) - Vector2(0, 110.0 * sin(PI * k))
		draw_word(self, m.title_font, "x%d" % mult, p, 96.0 * (1.0 - 0.55 * k), Glow.X_FACE, Glow.x_ink(mult)))


## Big words over the battle.
func say(t0: float, m: Control, text: String, y: float, secs := 1.5) -> void:
	var px := fit(m.title_font, text, 64, size.x - 40.0)
	_add(t0 + secs + 0.4, func():
		var a := 1.0 - seg(t, t0 + secs, 0.4)
		if t >= t0:
			draw_word(self, m.title_font, text, Vector2(size.x / 2.0, y), px * maxf(0.01, back(seg(t, t0, 0.35))), Color("ffe59a"), Color("0d0f12"), a))


## Gold falling over the battle.
func rain(t0: float, icon: String, n: int, secs: float, height: float) -> void:
	_add(t0 + secs, func():
		var u := t - t0
		if u < 0.0 or u > secs:
			return
		for i in n:
			var k := (u - rnd(i) * (secs - 1.1)) / 1.1
			if k > 0.0 and k < 1.0:
				var s := 34.0 + 26.0 * rnd(i + 7)
				draw_texture_rect(Art.icon(icon), Rect2(Vector2(20.0 + (size.x - 40.0) * rnd(i + 40), -40.0 + k * k * (height + 80.0)) - Vector2(s, s) / 2.0, Vector2(s, s)), false))


## A soft light on a small place, that comes at once and goes slowly.
func glow(t0: float, p: Vector2, r: float, col: Color, secs := 1.0) -> void:
	_add(t0 + secs, func():
		var a := minf(seg(t, t0, 0.1), 1.0 - seg(t, t0 + 0.1, secs - 0.1))
		if a > 0.0:
			draw_texture_rect(_soft_light(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, 0.6 * a)))


## A golden frame around a place on the screen, for a moment.
func frame(t0: float, r: Rect2, secs := 1.4) -> void:
	_add(t0 + secs, func():
		var a := minf(seg(t, t0, 0.15), 1.0 - seg(t, t0 + secs - 0.4, 0.4))
		if a > 0.0:
			var s := Glow.box(12, 0.0, 16)
			s.draw_center = false
			s.set_border_width_all(4)
			s.border_color.a = a
			s.shadow_color.a *= a
			draw_style_box(s, r))


# ---------- the drawings ----------

static func seg(x: float, from: float, len: float) -> float:
	return clampf((x - from) / len, 0.0, 1.0)


static func out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


## Overshoots a little before it stops.
static func back(k: float) -> float:
	return 0.0 if k <= 0.0 else 1.0 if k >= 1.0 else 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0)


static func rnd(i: int) -> float:
	var x := sin(i * 127.1 + 311.7) * 43758.5453
	return x - floorf(x)


## Font size at which the text is at most `room` wide.
static func fit(font: Font, text: String, px: int, room: float) -> int:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return px if w <= room else int(px * room / w)


static func draw_word(on: CanvasItem, font: Font, text: String, mid: Vector2, px: float, face: Color, ink: Color, a := 1.0) -> void:
	# drawn at one size and scaled, or every size of a growing word would make its own letters
	var base := 96
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x
	var p := Vector2(-w / 2.0, font.get_ascent(base) / 2.0 - font.get_descent(base) / 2.0)
	on.draw_set_transform(mid, 0.0, Vector2.ONE * px / base)
	on.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, base, 26, Color(ink, a))
	on.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, base, Color(face, a))
	on.draw_set_transform(Vector2.ZERO)


static func draw_spark(on: CanvasItem, p: Vector2, s: float, col := CREAM) -> void:
	if s < 2.0:
		return
	var pts := PackedVector2Array()
	for k in 8:
		pts.append(p + Vector2.from_angle(k * PI / 4.0) * s * (0.5 if k % 2 == 0 else 0.153))
	on.draw_colored_polygon(pts, col)


static func draw_burst(on: CanvasItem, k: float, p: Vector2, n: int, r: float, cols: Array = GOLDS, seed := 0) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var e := out(k)
	for i in n:
		var v := r * (0.45 + 0.55 * rnd(i + seed + 50)) * e
		draw_spark(on, p + Vector2.from_angle(rnd(i + seed) * TAU) * v + Vector2(0, 70.0 * k * k),
			(14.0 + 20.0 * rnd(i + seed + 90)) * (1.0 - k * 0.7), Color(cols[i % cols.size()], 1.0 - k * k))


static func draw_ring(on: CanvasItem, k: float, p: Vector2, r: float, col := Color("ffe59a")) -> void:
	if k > 0.0 and k < 1.0:
		on.draw_arc(p, r * out(k), 0.0, TAU, 64, Color(col, 1.0 - k), 14.0 * (1.0 - k) + 1.0, true)


static func draw_fly(on: CanvasItem, u: float, icon: String, n: int, px: float, from: Vector2, to: Vector2, secs: float, gap: float, lift: float) -> void:
	for i in n:
		var k := seg(u, i * gap, secs)
		if k <= 0.0 or k >= 1.0:
			continue
		var e := k * k * (3.0 - 2.0 * k)
		var p := from.lerp(to, e) + Vector2((rnd(i) - 0.5) * 130.0 * sin(PI * e), -lift * sin(PI * e) * (0.6 + 0.6 * rnd(i + 9)))
		var s := px * (1.1 - 0.4 * e)
		on.draw_texture_rect(Art.icon(icon), Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), false)


## Glints that come and go: [[x, y, size], ...]
static func draw_twinkle(on: CanvasItem, t: float, pts: Array) -> void:
	for i in pts.size():
		draw_spark(on, Vector2(pts[i][0], pts[i][1]), float(pts[i][2]) * (0.35 + 0.65 * absf(sin(t * 2.6 + i * 1.7))))


static var _soft: GradientTexture2D

static func _soft_light() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.width = 128
		_soft.height = 128
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
	return _soft


## Turning light rays that fade outward, over a soft light.
static func draw_halo(on: CanvasItem, p: Vector2, r: float, turn: float, a: float, col := RIM_LIGHT) -> void:
	if a <= 0.0:
		return
	_soft_light()
	var clear := Color(col, 0.0)
	var full := Color(col, 0.55 * a)
	for i in 16:
		var b := turn + i * TAU / 16.0
		on.draw_polygon(PackedVector2Array([p, p + Vector2.from_angle(b) * r, p + Vector2.from_angle(b + 0.157) * r]), PackedColorArray([full, clear, clear]))
	on.draw_texture_rect(_soft, Rect2(p - Vector2(r, r) * 0.75, Vector2(r, r) * 1.5), false, Color(col, a))


const RIM_LIGHT := Color("ffd65a")
