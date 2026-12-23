class_name Ground
extends Control
## The still picture of a map, drawn behind the units: ground shader, trees and rocks, orc gates and
## the castle wall. Its `cover` goes over the units: darkness, light glows and weather.
## BattleView calls sync() every frame; the picture is rebuilt only when the map, look or size changes.

const GROUND := preload("res://shaders/ground.gdshader")
const NIGHT := preload("res://shaders/night.gdshader")
const MASK_PX := 6        # mask pixels per S
const DECO := 110         # trees, rocks and grass per map
const FIRE := Color(1.0, 0.47, 0.18)
const TORCH_TOP := 11.0    # first row (S) with road torches
const TORCH_STEP := 8.0    # rows between them
const TORCH_GAP := 7.0     # least distance between two

var cover := Control.new()
var look := ""
var _view                 # BattleView
var _key := ""
var _quad := Layer.new()
var _props := Layer.new()
var _dark := Layer.new()
var _glow := Layer.new()
var _weather := Layer.new()
var _deco: Array = []     # [sprite, x, y, size]
var _torches: Array = []  # Vector2, torches along the road (night)
var _lights: Array = []   # [x, y, radius, colour, strength]


## One drawing layer: calls its function when it redraws.
class Layer extends Control:
	var draw_fn: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)


func _init(view) -> void:
	_view = view
	show_behind_parent = true
	for c in [self, cover]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gm := ShaderMaterial.new()
	gm.shader = GROUND
	gm.set_shader_parameter("pattern", preload("res://art/pattern.png"))
	gm.set_shader_parameter("noise", preload("res://art/noise.png"))
	_quad.material = gm
	var nm := ShaderMaterial.new()
	nm.shader = NIGHT
	_dark.material = nm
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_quad.draw_fn = func(l): l.draw_rect(Rect2(Vector2.ZERO, l.size), Color.WHITE)
	_dark.draw_fn = func(l): l.draw_rect(Rect2(Vector2.ZERO, l.size), Color.WHITE)
	_props.draw_fn = _draw_props
	_glow.draw_fn = _draw_glow
	_weather.draw_fn = _draw_weather
	add_child(_quad)
	add_child(_props)
	for l in [_dark, _glow, _weather]:
		cover.add_child(l)


func sync(new_look: String) -> void:
	var s: BattleSim = _view.sim
	var tw := ""
	for t in s.towers:
		tw += "%s%.1f,%.1f " % [t.def.id, t.x, t.y]
	var key := "%s|%s|%s|%.2f|%s|%s|%s" % [s.mode, s.layout.get("id", ""), new_look, _view.sc, _view.origin, s.gates_taken, tw]
	if key != _key and size.x > 0.0:
		_key = key
		look = new_look
		_rebuild()
	if _weather.visible:
		_weather.queue_redraw()


func _rebuild() -> void:
	var s: BattleSim = _view.sim
	var lk: Dictionary = Looks.ALL[look]
	var low := _road_grid(s)
	var gm: ShaderMaterial = _quad.material
	for k in ["high", "high2", "floor2", "cliff"]:
		gm.set_shader_parameter(k, lk[k])
	gm.set_shader_parameter("floor1", lk.floor)
	gm.set_shader_parameter("pool", lk.get("pool", Color(0, 0, 0, 0)))
	gm.set_shader_parameter("rim", lk.get("rim", 0.0))
	gm.set_shader_parameter("grid", Vector2(s.W, s.H))
	gm.set_shader_parameter("origin", _view.origin)
	gm.set_shader_parameter("sc", _view.sc)
	gm.set_shader_parameter("mask", _mask(low, int(s.W), int(s.H)))
	_torches = road_torches(s, _view.wall_row()) if lk.get("torches", false) and s.mode != "castle" else []
	_place_deco(s)
	_place_lights(s, lk)
	var dark: Color = lk.dark
	_dark.visible = dark.a > 0.0
	if _dark.visible:
		var nm: ShaderMaterial = _dark.material
		nm.set_shader_parameter("dark", dark)
		_light_map(s, nm)
	_weather.visible = lk.has("weather") or lk.has("sun")
	for l in [_quad, _props, _dark, _glow, _weather]:
		l.queue_redraw()


static func _road_grid(s: BattleSim) -> PackedFloat32Array:
	var w := int(s.W)
	var h := int(s.H)
	var g := PackedFloat32Array()
	g.resize(w * h)
	for y in h:
		for x in w:
			g[y * w + x] = 0.0 if s.is_high(x + 0.5, y + 0.5) else 1.0
	return g


## Road tiles as a small smooth texture: blur once (1 2 1), then scale up.
static func _mask(g: PackedFloat32Array, w: int, h: int) -> ImageTexture:
	var b := PackedFloat32Array()
	b.resize(w * h)
	for y in h:
		for x in w:
			b[y * w + x] = (g[y * w + maxi(x - 1, 0)] + 2.0 * g[y * w + x] + g[y * w + mini(x + 1, w - 1)]) / 4.0
	var img := Image.create_empty(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			var v := (b[maxi(y - 1, 0) * w + x] + 2.0 * b[y * w + x] + b[mini(y + 1, h - 1) * w + x]) / 4.0
			img.set_pixel(x, y, Color(v, v, v))
	img.resize(w * MASK_PX, h * MASK_PX, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(img)


## Trees, rocks and grass on the high ground, away from the road, the towers and each other.
func _place_deco(s: BattleSim) -> void:
	_deco.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(s.layout.get("id", s.mode)) + look)
	var x0: float = -_view.origin.x / _view.sc
	var y0: float = -_view.origin.y / _view.sc
	var x1: float = x0 + size.x / _view.sc
	var bottom: float = _view.wall_row() - 0.8
	var tries := 0
	while _deco.size() < DECO and tries < 1500:
		tries += 1
		var p := Vector2(rng.randf_range(x0, x1), rng.randf_range(y0, bottom))
		if _near_road(s, p, 1.15):
			continue
		if s.towers.any(func(t): return Vector2(t.x, t.y).distance_to(p) < float(t.def.r) + 1.0):
			continue
		if _torches.any(func(t): return t.distance_to(p) < 1.6):
			continue
		if _deco.any(func(d): return Vector2(d[1], d[2]).distance_to(p) < 1.1):
			continue
		var k := rng.randf()
		if look == "lava" and k > 0.8:
			_deco.append(["crack%d" % (rng.randi() % 3), p.x, p.y, 1.2 + rng.randf()])
		elif look == "desert" and k > 0.92:
			_deco.append(["skull", p.x, p.y, 0.5])
		elif k < (0.25 if look == "desert" else 0.42):
			_deco.append([look + "_tree", p.x, p.y, 0.7 + k * 0.9])
		elif k < 0.66:
			_deco.append([look + "_rock", p.x, p.y, 0.4 + k * 0.4])
		else:
			_deco.append([look + "_grass", p.x, p.y, 0.5])
	_deco.sort_custom(func(a, b): return a[2] < b[2])


static func _near_road(s: BattleSim, p: Vector2, r: float) -> bool:
	for d in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, -r) * 0.7]:
		var q: Vector2 = p + d
		if q.x >= 0.0 and q.x < s.W and not s.is_high(q.x, clampf(q.y, 0.0, s.H - 0.01)):
			return true
	return false


## A few torches on the high ground beside the road, so the middle of a night map is not all dark.
## Sides alternate from row to row and between two roads; none near a tower or another torch.
static func road_torches(s: BattleSim, wall: float) -> Array:
	var out: Array = []
	var y := TORCH_TOP
	var n := 0
	while y < wall - TORCH_TOP * 0.6:
		var x := 0
		var k := n
		while x < int(s.W):
			if s.is_high(x + 0.5, y):
				x += 1
				continue
			var a := x
			while x < int(s.W) and not s.is_high(x + 0.5, y):
				x += 1
			var sides := [a - 0.9, x + 0.9, a - 1.7, x + 1.7]  # the farther ones are for slanted roads
			if k % 2 == 1:
				sides = [sides[1], sides[0], sides[3], sides[2]]
			k += 1
			for sx in sides:
				var p := Vector2(sx, y)
				if sx > 0.8 and sx < s.W - 0.8 and s.is_high(sx, y) and not _near_road(s, p, 0.6) \
						and not s.towers.any(func(t): return Vector2(t.x, t.y).distance_to(p) < float(t.def.r) + 2.5) \
						and not out.any(func(q): return q.distance_to(p) < TORCH_GAP):
					out.append(p)
					break
		n += 1
		y += TORCH_STEP
	return out


## Orc gates as [centre x, width, taken]. The single lane and the castle have one, as wide as the road.
func _gates(s: BattleSim) -> Array:
	var out: Array = []
	for i in s.gates_taken.size():
		var g: Array = s.layout.gates[i]
		out.append([float(g[0]), float(g[1]), bool(s.gates_taken[i])])
	if out.is_empty():
		var r := s.row(0)
		out.append([(float(r[0]) + float(r[1])) / 2.0, float(r[1]) - float(r[0]), false])
	return out


func _place_lights(s: BattleSim, lk: Dictionary) -> void:
	_lights.clear()
	for g in _gates(s):
		for d in [-1.0, 1.0]:
			_lights.append([g[0] + d * (g[1] / 2.0 + 0.6), 3.4, 5.0, FIRE, 0.85])
	for d in [-3.2, 3.2]:
		_lights.append([s.W / 2.0 + d, _view.wall_row() + 0.2, 10.0, Color(1.0, 0.6, 0.25), 1.0])
	for p in _torches:
		_lights.append([p.x, p.y, 5.5, FIRE, 0.8])
	for t in s.towers:
		match str(t.def.id):
			"fire":
				_lights.append([t.x, t.y, 6.0, Color(1.0, 0.51, 0.16), 1.0])
			"frost":
				_lights.append([t.x, t.y, 5.0, Color(0.47, 0.75, 1.0), 0.7])
			"lightning":
				_lights.append([t.x, t.y, 5.0, Color(1.0, 0.92, 0.47), 0.7])
			_:
				if lk.dark.a > 0.3:
					_lights.append([t.x, t.y, 3.0, Color(1.0, 0.75, 0.43), 0.6])


## Small texture with how lit every spot is (0..1).
func _light_map(s: BattleSim, nm: ShaderMaterial) -> void:
	var w := int(s.W) + 16
	var h := int(s.H) + 8
	var img := Image.create_empty(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			var p := Vector2(x - 8 + 0.5, y - 4 + 0.5)
			var shade := 1.0
			for l in _lights:
				var d: float = Vector2(l[0], l[1]).distance_to(p) / (float(l[2]) * 1.25)
				if d < 1.0:
					shade *= 1.0 - (1.0 - d) * float(l[4]) * 0.9
			img.set_pixel(x, y, Color(1.0 - shade, 1.0 - shade, 1.0 - shade))
	nm.set_shader_parameter("light", ImageTexture.create_from_image(img))
	nm.set_shader_parameter("light_origin", _view.to_screen(-8.0, -4.0))
	nm.set_shader_parameter("light_size", Vector2(w, h) * _view.sc)


func _draw_props(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	var s: BattleSim = _view.sim
	var sc: float = _view.sc
	for d in _deco:
		Art.draw_prop(l, d[0], _view.to_screen(d[1], d[2]), d[3] * sc)
	for p in _torches:
		Art.draw_prop(l, "torch", _view.to_screen(p.x, p.y), 0.6 * sc)
	# orc gates: stakes, a beam with a skull (a blue flag once taken), torches
	for g in _gates(s):
		var half: float = g[1] / 2.0
		for d in [-1.0, 1.0]:
			for i in 3:
				Art.draw_prop(l, "stake", _view.to_screen(g[0] + d * (half + 0.15), 0.9 + i * 0.8), 0.55 * sc)
			Art.draw_prop(l, "torch", _view.to_screen(g[0] + d * (half + 0.6), 3.4), 0.6 * sc)
		var a: Vector2 = _view.to_screen(g[0] - half, 0.75)
		var b: Vector2 = _view.to_screen(g[0] + half, 0.75)
		l.draw_line(a, b, Art.INK, 0.8 * sc)
		l.draw_line(a, b, Color("7f97b5") if g[2] else Color("7a4232"), 0.5 * sc)
		Art.draw_prop(l, "flagwon" if g[2] else "totem", _view.to_screen(g[0], 0.75), (0.9 if g[2] else 1.0) * sc)
	# castle wall
	var wall: float = _view.wall_row()
	var top: Vector2 = _view.to_screen(s.W / 2.0 - 20.0, wall - 0.8)
	l.draw_rect(Rect2(Vector2(0, top.y + 5.0 * sc), Vector2(l.size.x, maxf(0.0, l.size.y - top.y))), Looks.ALL[look].base)
	Art.draw_wall(l, look, Rect2(top, Vector2(40.0, 5.5) * sc))
	for d in [-3.2, 3.2]:
		Art.draw_prop(l, "torch", _view.to_screen(s.W / 2.0 + d, wall), 0.85 * sc)
	for x in ([] if s.mode == "castle" else [2.0, s.W - 2.0]):  # the castle has tower pads there
		Art.draw_prop(l, "flag", _view.to_screen(x, wall + 2.1), 1.1 * sc)
	_view.draw_wall_extra(l)


func _draw_glow(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	var fire: float = Looks.ALL[look].fire
	for g in _lights:
		var c: Color = g[3]
		c.a = 0.42 * float(g[4]) * fire
		Art.draw_prop(l, "glow", _view.to_screen(g[0], g[1]), float(g[2]) * 0.74 * _view.sc, c)


## Weather from the clock alone (no particles to keep): snow, embers, fireflies, fog, dust.
func _draw_weather(l: Control) -> void:
	if look == "":
		return
	var lk: Dictionary = Looks.ALL[look]
	var w: float = l.size.x
	var h: float = l.size.y
	var sc: float = _view.sc
	var t := Time.get_ticks_msec() / 1000.0
	if lk.has("sun"):
		var c: Color = lk.sun
		var no := Color(c.r, c.g, c.b, 0.0)
		l.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h * 0.5), Vector2(0, h)]), PackedColorArray([c, no, no, no]))
	match str(lk.get("weather", "")):
		"snow":
			for i in 70:
				var a := _r(i)
				var y := fposmod(_r(i + 100) * h + t * (22.0 + 30.0 * a), h)
				var x := fposmod(_r(i + 200) * w + sin(t * 0.7 + i) * 14.0 + t * 6.0, w)
				Art.draw_prop(l, "dot", Vector2(x, y), (0.07 + 0.11 * a) * sc, Color(1, 1, 1, 0.55 + 0.4 * a))
		"embers":
			for i in 40:
				var a := _r(i)
				var y := h - fposmod(_r(i + 100) * h + t * (18.0 + 34.0 * a), h)
				var x := fposmod(_r(i + 200) * w + sin(t * 1.1 + i) * 18.0, w)
				Art.draw_prop(l, "dot", Vector2(x, y), (0.05 + 0.07 * a) * sc, Color(1.0, 0.6 + 0.25 * a, 0.25, 0.5 + 0.4 * sin(t * 3.0 + i)))
		"fireflies":
			for i in 22:
				var p := Vector2(_r(i) * w + sin(t * 0.5 + i) * 20.0, _r(i + 100) * h * 0.85 + cos(t * 0.4 + i * 2.0) * 16.0)
				Art.draw_prop(l, "dot", p, 0.08 * sc, Color(0.8, 0.94, 0.55, maxf(0.0, sin(t * 1.3 + i * 1.7)) * 0.9))
		"dust":
			for i in 18:
				var a := _r(i)
				var p := Vector2(fposmod(_r(i + 100) * w + t * (30.0 + 40.0 * a), w + 80.0) - 40.0, _r(i + 200) * h)
				l.draw_line(p, p + Vector2(1.5 + 2.0 * a, -0.25) * sc, Color(1.0, 0.92, 0.76, 0.28), maxf(1.0, 0.07 * sc))
		"fog":
			for i in 7:
				var rad := (5.0 + 3.0 * _r(i)) * sc
				var p := Vector2(fposmod(_r(i + 100) * w + t * (5.0 + 5.0 * _r(i + 50)), w + rad * 2.0) - rad, _r(i + 200) * h * 0.85)
				Art.draw_prop(l, "glow", p, rad, Color(0.75, 0.84, 0.67, 0.26), 0.34)


static func _r(i: int) -> float:
	return fposmod(sin(i * 127.1 + 311.7) * 43758.5453, 1.0)
