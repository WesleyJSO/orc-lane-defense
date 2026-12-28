class_name Ground
extends Control
## The still picture of a map, drawn behind the units: ground shader, trees and rocks. The orc gates and
## the castle go over the units (draw_roof), its `cover` over everything: banners, darkness, glows, weather.
## BattleView calls sync() every frame; the picture is rebuilt only when the map, look or size changes.

const GROUND := preload("res://shaders/ground.gdshader")
const NIGHT := preload("res://shaders/night.gdshader")
const CAMP_NIGHT := preload("res://shaders/camp_night.gdshader")
const CAMP_DARK := Color(0.02, 0.035, 0.085, 0.87)
const CAMP_EARTH := [Color("6f5a45"), Color("5f4c3a")]
const CAMP_LIGHTS := 16    # size of the light list in camp_night.gdshader
## Horde Night: trails from the edges to the bonfire and tents, [x, y] / [x, y, turn, look] in S.
const TRAILS := [[[-1.1, 2.2], [6.9, 9.7]], [[33.1, 3.4], [24.6, 10.3]], [[-1.1, 35.5], [8.0, 30.4]], [[33.1, 36.7], [24.6, 30.9]], [[16.9, -1.2], [15.1, 9.1]], [[15.4, 40.1], [16.9, 31.5]]]
const TENTS := [[5.9, 15.7, -0.5, "tent1"], [26.1, 15.4, 0.5, "tent2"], [6.4, 27.6, 0.45, "tent3"], [25.6, 27.9, -0.45, "tent1"]]
const CLEARING := 9.0      # S around the bonfire without trees, wide enough for the towers
const MASK_PX := 6        # mask pixels per S
const DECO := 110         # trees, rocks and grass per map
const BANNERS := preload("res://art/banners.png")
const GATE := preload("res://art/gate.png")
const GATE_SHADE := [[-1.0, 0.71, 0.92, 0.7], [0.71, 2.1, 0.7, 0.0], [1.6, 2.45, 0.42, 0.0]]   # dark entrance, shadow on the road
const GATE_LOW := 2.5      # rows (S) the skull reaches down
const BANNER_GAP := 2.2    # banners of one side closer than this (S) share one spot
const BANNER_BOX := Rect2(-0.95, -1.35, 1.9, 2.75)   # room a banner takes around its spot, waving
const TORCH_BOX := Rect2(-0.6, -0.6, 1.2, 1.2)
const CAMP_DECO := 135     # ... at the camp, which shows more ground
const PAD_GAP := 2.9       # S around an event tower spot without trees: room for a big tower
const TORCH_TOP := 11.0    # first row (S) with road torches
const TORCH_STEP := 8.0    # rows between them
const TORCH_GAP := 9.0     # least distance between two

var cover := Control.new()
var look := ""
var _view                 # BattleView
var _key := ""
var _quad := Layer.new()
var _props := Layer.new()
var _cloth := Layer.new()   # waving banners, over the castle wall and the gates
var _dark := Layer.new()
var _flames := Layer.new()  # fire of the torches, over the darkness
var _glow := Layer.new()
var _weather := Layer.new()
var _deco: Array = []     # [sprite, x, y, size]
var _torches: Array = []  # Vector2, torches along the road (night)
var _fires: Array = []    # [x, y, size] of every torch in S: along the road, at the gates, at the castle
var _banners: Array = []  # [x, y, size, player's], on bright maps instead of the torches
var _lights: Array = []   # [x, y, radius, colour, strength, is it a fire]
var _beat := -1           # picture of the fires drawn last
var _night_mat := ShaderMaterial.new()
var _camp_mat := ShaderMaterial.new()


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
	_night_mat.shader = NIGHT
	_camp_mat.shader = CAMP_NIGHT
	_dark.material = _night_mat
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_quad.draw_fn = func(l): l.draw_rect(Rect2(Vector2.ZERO, l.size), Color.WHITE)
	_dark.draw_fn = func(l): l.draw_rect(Rect2(Vector2.ZERO, l.size), Color.WHITE)
	_props.draw_fn = _draw_props
	_cloth.draw_fn = _draw_banners
	_flames.draw_fn = _draw_flames
	_glow.draw_fn = _draw_glow
	_weather.draw_fn = _draw_weather
	add_child(_quad)
	add_child(_props)
	for l in [_cloth, _dark, _flames, _glow, _weather]:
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
	if not s.camp.is_empty():
		_sync_camp(s)
	elif _beat != Fire.beat():  # fires and banners have few pictures: no need to redraw them every frame
		_beat = Fire.beat()
		if not _banners.is_empty():
			_cloth.queue_redraw()
		if not _fires.is_empty():
			_flames.queue_redraw()
		if _lights.any(func(g): return g[5]):
			_glow.queue_redraw()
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
	var camp := not s.camp.is_empty()
	gm.set_shader_parameter("soft", 1.0 if camp else 0.0)  # worn earth, not a road between cliffs
	if camp:
		gm.set_shader_parameter("floor1", CAMP_EARTH[0])
		gm.set_shader_parameter("floor2", CAMP_EARTH[1])
		gm.set_shader_parameter("cliff", CAMP_EARTH[1])
	_torches = road_torches(s, _view.wall_row()) if lk.get("torches", false) and s.mode != "castle" else []
	_fires.clear()
	_banners.clear()
	if lk.get("banners", false) and not camp:
		_banners = banner_spots(s, _gates(s), _view.wall_row())
	elif not camp:
		_fires = _torch_spots(s)
	_place_deco(s)
	if camp:
		_lights.clear()
	else:
		_place_lights(s, lk)
	var dark: Color = lk.dark
	_dark.visible = dark.a > 0.0 or camp
	_dark.material = _camp_mat if camp else _night_mat
	if _dark.visible and not camp:
		var nm: ShaderMaterial = _dark.material
		nm.set_shader_parameter("dark", dark)
		_light_map(s, nm)
	_weather.visible = lk.has("weather") or lk.has("sun")
	for l in [_quad, _props, _cloth, _dark, _flames, _glow, _weather]:
		l.queue_redraw()


static func _road_grid(s: BattleSim) -> PackedFloat32Array:
	var w := int(s.W)
	var h := int(s.H)
	var g := PackedFloat32Array()
	g.resize(w * h)
	if not s.camp.is_empty():
		for y in h:
			for x in w:
				g[y * w + x] = 1.0 if on_camp_ground(s, Vector2(x + 0.5, y + 0.5), 0.0) else 0.0
		return g
	for y in h:
		for x in w:
			g[y * w + x] = 0.0 if s.is_high(x + 0.5, y + 0.5) else 1.0
	return g


## Horde Night: is p on the clearing or a trail (or closer to one than more)?
static func on_camp_ground(s: BattleSim, p: Vector2, more: float) -> bool:
	var mid := Camp.centre(s)
	var d := p - mid
	var a := d.angle()
	if d.length() < CLEARING + 0.5 * sin(3.0 * a + 1.0) + 0.4 * sin(5.0 * a) + more:
		return true
	for t in TRAILS:
		var a0 := Vector2(t[0][0], t[0][1])
		var b0 := Vector2(t[1][0], t[1][1])
		for seg in [[a0, b0], [b0, mid]]:
			if Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1]).distance_to(p) < 1.4 + more:
				return true
	return false


## Horde Night: the lights move all the time, so they go to the shader every frame: the bonfire (or
## the Great Flame's ring, when it is wider) and the torches.
func _camp_lights(s: BattleSim) -> Array:
	var out: Array = [[float(s.cc.camp.x), float(s.cc.camp.y), maxf(float(s.camp.light), float(s.camp.ring) + 1.0)]]
	for i in range(s.camp.torches.size() - 1, -1, -1):
		var t: Dictionary = s.camp.torches[i]
		if t.air <= 0.0 and out.size() < CAMP_LIGHTS:
			out.append([t.x, t.y, float(s.cc.camp.torch_r) * minf(1.0, float(t.left) * 2.0)])
	return out


func _sync_camp(s: BattleSim) -> void:
	_lights = _camp_lights(s)
	var spots := PackedVector3Array()
	for l in _lights:
		var p: Vector2 = _view.to_screen(l[0], l[1])
		spots.append(Vector3(p.x, p.y, float(l[2]) * _view.sc))
	spots.resize(CAMP_LIGHTS)
	_camp_mat.set_shader_parameter("dark", CAMP_DARK)
	_camp_mat.set_shader_parameter("spots", spots)
	_camp_mat.set_shader_parameter("count", _lights.size())
	_glow.queue_redraw()


## Warm light around the fires, and the eyes of the orcs in the dark.
func _draw_camp_glow(l: Control, s: BattleSim) -> void:
	var sc: float = _view.sc
	var now := Time.get_ticks_msec() / 1000.0
	for g in _lights:
		var c: Vector2 = _view.to_screen(g[0], g[1])
		var f := Fire.flicker(now, g[0] * 0.13)
		Art.draw_prop(l, "glow", c, float(g[2]) * 0.8 * sc, Color(1.0, 0.5, 0.18, 0.27 * f))
		Art.draw_prop(l, "glow", c, float(g[2]) * 0.4 * f * sc, Color(1.0, 0.66, 0.28, 0.22 * f))
	for u in s.units:
		if u.team < 0 and float(u.get("burn", 0.0)) > 0.0:
			_draw_burn(l, u, now)
		if u.team > 0 or _lights.any(func(g): return Vector2(u.x - g[0], u.y - g[1]).length() < g[2] * 0.85):
			continue
		var c: Vector2 = _view.to_screen(u.x, u.y)
		var face := Vector2.DOWN.rotated(float(u.get("ang", 0.0)))
		var side := face.orthogonal() * 0.17 * sc
		var at := c + face * 0.2 * sc
		Art.draw_prop(l, "glow", at, 0.55 * sc, Color(1.0, 0.25, 0.08, 0.5))
		for d in [-1.0, 1.0]:
			Art.draw_prop(l, "dot", at + side * d, 0.11 * sc, Color(1.0, 0.7, 0.2))


## Small flames on an orc that a torch set on fire: above the darkness, so they also show in it.
func _draw_burn(l: Control, u: Dictionary, now: float) -> void:
	var sc: float = _view.sc
	var c: Vector2 = _view.to_screen(u.x, u.y)
	var k := minf(1.0, float(u.burn) * 2.0) * float(u.r) / 0.5
	for f in [[-0.3, 0.0, 0.3, 0.0], [0.28, -0.2, 0.36, 2.1]]:
		var r: float = f[2]
		Fire.draw(l, c + Vector2(f[0], f[1]) * sc * k, r * sc * k, now, f[3] + float(u.id) * 0.13)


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
	var camp := not s.camp.is_empty()
	var bottom: float = y0 + size.y / _view.sc if camp else _view.wall_row() - 0.8
	var tries := 0
	var pads: Array = s.cc.pads if s.mode == "castle" else []
	while _deco.size() < (CAMP_DECO if camp else DECO) and tries < 2500:
		tries += 1
		var p := Vector2(rng.randf_range(x0, x1), rng.randf_range(y0, bottom))
		if on_camp_ground(s, p, 0.9) if camp else _near_road(s, p, 1.15):
			continue
		if s.towers.any(func(t): return Vector2(t.x, t.y).distance_to(p) < float(t.def.r) + 1.0):
			continue
		if pads.any(func(q): return Vector2(q[0], q[1]).distance_to(p) < PAD_GAP):
			continue
		if s.cc.get("drummers", []).any(func(q): return Vector2(q[0], q[1]).distance_to(p) < 2.2):
			continue
		if camp and TENTS.any(func(t): return Vector2(t[0], t[1]).distance_to(p) < 2.0):
			continue
		if _torches.any(func(t): return t.distance_to(p) < 1.6) or _banners.any(func(b): return Vector2(b[0], b[1]).distance_to(p) < 1.9):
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
	for f in _fires:  # the ones at the castle are bigger
		var big: bool = f[2] > 0.9
		_lights.append([f[0], f[1], 10.0 if big else 5.5, Fire.WARM, 1.0 if big else 0.8, true])
	for t in s.towers:
		match str(t.def.id):
			"fire":
				_lights.append([t.x, t.y, 6.0, Fire.WARM, 1.0, true])
			"frost":
				_lights.append([t.x, t.y, 5.0, Color(0.47, 0.75, 1.0), 0.7, false])
			"lightning":
				_lights.append([t.x, t.y, 5.0, Color(1.0, 0.92, 0.47), 0.7, false])
			_:
				if lk.dark.a > 0.3:
					_lights.append([t.x, t.y, 3.0, Color(1.0, 0.75, 0.43), 0.6, false])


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
	if not s.camp.is_empty():
		for t in TENTS:
			Art.draw_turned(l, t[3], _view.to_screen(t[0], t[1]), 1.25 * sc, t[2])
		_view.draw_wall_extra(l)
		return
	for f in _fires:
		if not _on_castle(f[1]):
			Art.draw_prop(l, "torch", _view.to_screen(f[0], f[1]), f[2] * sc)
	if s.mode == "castle":   # its gate stays shut: the orcs beat on it, nobody goes under
		_draw_castle(l)


## What units walk under (Wesley, 2026-12-28): the orc gates and, in the main game, the castle. BattleView
## draws it over the units and under the shots and life bars.
func draw_roof(l: Control) -> void:
	var s: BattleSim = _view.sim
	if s == null or look == "" or not s.camp.is_empty():
		return
	var sc: float = _view.sc
	for g in _gates(s):
		_draw_gate(l, _view.to_screen(g[0], 0.0), g[1], g[2], sc)
	if s.mode != "castle":
		_draw_castle(l)


## The orc gate, a giant's bones across the road (picked by Wesley, 2026-12-28): two ribs, a spine with strips
## of cloth and a dragon skull, or the player's shield and blue cloth once it is taken. The orcs come out of
## the dark under it. at = middle of the road in the top row, w = width of the road in S.
static func _draw_gate(l: CanvasItem, at: Vector2, w: float, taken: bool, sc: float) -> void:
	var half := w / 2.0
	for q in GATE_SHADE:   # [from row, to row, darkness there and there]
		var c0 := Color(0.03, 0.035, 0.047, q[2])
		var c1 := Color(0.03, 0.035, 0.047, q[3])
		var a := at + Vector2(-half, q[0]) * sc
		var b := at + Vector2(half, q[1]) * sc
		l.draw_polygon(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]), PackedColorArray([c0, c0, c1, c1]))
	l.draw_line(at + Vector2(-half, 1.0) * sc, at + Vector2(half, 1.0) * sc, Art.INK, 0.36 * sc)
	l.draw_line(at + Vector2(-half, 1.0) * sc, at + Vector2(half, 1.0) * sc, Color("c9bd9d"), 0.16 * sc)
	var n := maxi(6, roundi(w / 0.72))
	var step := (w + 0.4) / n
	for i in n:
		var x := -half - 0.2 + step * (i + 0.5)
		if absf(x) >= 0.85 * minf(1.0, w / 4.0):   # the skull hangs there
			_gate_part(l, 1, at + Vector2(x, 0.2 - 0.12 * cos(x / half * 1.4)) * sc, Vector2(step / 0.72, 1.0) * sc)
	for k in ([0.2, 0.36] if w > 8.0 else [0.31]):
		for d in [-1.0, 1.0]:
			_gate_part(l, 5 if taken else 4, at + Vector2(d * w * k, 1.2) * sc, Vector2(sc, sc))
	for d in [-1.0, 1.0]:
		_gate_part(l, 0, at + Vector2(d * (half + 0.45), 0.0) * sc, Vector2(d * sc, sc))
	var z := minf(1.0, w / 4.0)   # smaller on the narrow roads of Castle Siege
	_gate_part(l, 3 if taken else 2, at + Vector2(0.0, (1.05 if taken else 0.15) * (1.0 - z)) * sc, Vector2(z, z) * sc)


## One part of the gate (cells of gate.png in bake.html) with its spot at `at`; k = px per S, negative = mirrored.
static func _gate_part(l: CanvasItem, i: int, at: Vector2, k: Vector2) -> void:
	var m: Dictionary = Art.meta().gate
	var cell := float(m.size)
	var px := float(m.k)
	l.draw_set_transform(at, 0.0, k / px)
	l.draw_texture_rect_region(GATE, Rect2(-cell / 2.0, -0.5 * px, cell, cell), Rect2(i * cell, 0, cell, cell))
	l.draw_set_transform(Vector2.ZERO)


## Is a unit in this row (S) hidden by the castle?
func under_castle(y: float) -> bool:
	return visible and _view.sim.mode != "castle" and y > _view.wall_row() - 0.4


func _on_castle(y: float) -> bool:
	return y > _view.wall_row() - 0.5


## The castle wall with its torches and flags.
func _draw_castle(l: Control) -> void:
	var s: BattleSim = _view.sim
	var sc: float = _view.sc
	var wall: float = _view.wall_row()
	var top: Vector2 = _view.to_screen(s.W / 2.0 - 20.0, wall - 0.8)
	l.draw_rect(Rect2(Vector2(0, top.y + 5.0 * sc), Vector2(l.size.x, maxf(0.0, l.size.y - top.y))), Looks.ALL[look].base)
	Art.draw_wall(l, look, Rect2(top, Vector2(40.0, 5.5) * sc))
	for f in _fires:
		if _on_castle(f[1]):
			Art.draw_prop(l, "torch", _view.to_screen(f[0], f[1]), f[2] * sc)
	for x in ([] if s.mode == "castle" else [2.0, s.W - 2.0]):  # the castle has tower pads there
		# the player's side is blue where the orcs have red banners
		Art.draw_prop(l, "flag" if _banners.is_empty() else "flagwon", _view.to_screen(x, wall + 2.1), 1.1 * sc)
	_view.draw_wall_extra(l)


## How far from the middle of the wall its torches and banners stand at least: at the ends of it in
## Castle Siege, which has tower spots beside the gate.
static func _castle_side(s: BattleSim, side: float) -> float:
	return s.W / 2.0 - 1.3 if s.cc.has("pads") else side


## Every torch of a map as [x, y, size]: along the road, two at each orc gate, two at the castle.
func _torch_spots(s: BattleSim) -> Array:
	var out: Array = _torches.map(func(p): return [p.x, p.y, 0.85])
	for g in _gates(s):
		for d in [-1.0, 1.0]:
			var p := _beside_road(s, Vector2(g[0] + d * (g[1] / 2.0 + 1.0), 3.4), d, TORCH_BOX, [])
			if p != Vector2.INF:
				out.append([p.x, p.y, 0.85])
	for d in [-1.0, 1.0]:
		var p := _beside_road(s, Vector2(s.W / 2.0 + d * _castle_side(s, 3.2), _view.wall_row()), d, TORCH_BOX, [], true)
		if p != Vector2.INF:
			out.append([p.x, p.y, 0.95])
	return out


## The place closest to p for something as big as box where nobody walks: farther out (d = -1 left, 1 right,
## 0 either way), a little higher or lower, never on the road, a tower, a tower spot or on one of `others`.
## At the wall it only moves sideways. Vector2.INF = no room.
static func _beside_road(s: BattleSim, p: Vector2, d: float, box: Rect2, others: Array, at_wall := false) -> Vector2:
	var solid: Array = s.towers.map(func(t): return Vector3(t.x, t.y, t.def.r))
	solid.append_array(s.cc.get("pads", []).map(func(q): return Vector3(q[0], q[1], 1.2)))
	for down in ([0] if at_wall else [0, -1, -2, 1, 2, 3, 4, 5, 6, 7, 8]):
		for out in (30 if at_wall else 16):
			for side in ([d] if d != 0.0 else [-1.0, 1.0]):
				var at := p + Vector2(side * out * 0.3, down * 0.5)
				var area := Rect2(box.position + at, box.size)
				if _on_road(s, area) or others.any(func(o): return area.intersects(Rect2(box.position + o, box.size))):
					continue
				if solid.any(func(q): return Vector2(q.x, q.y).distance_to(Vector2(q.x, q.y).clamp(area.position, area.end)) < q.z):
					continue
				return at
	return Vector2.INF


## Does any part of the area lie where units walk? Rows past the map count as its first and last one.
static func _on_road(s: BattleSim, area: Rect2) -> bool:
	for i in 7:
		for j in 9:
			var q := area.position + area.size * Vector2(i / 6.0, j / 8.0)
			if q.x >= 0.0 and q.x < s.W and not s.is_high(q.x, clampf(q.y, 0.0, s.H - 0.01)):
				return true
	return false


## Banners as [x, y, size, player's]: two at each gate ([centre x, width, taken]), the orcs' until it is
## taken, and two of the player at the castle, all beside the road (Wesley, 2026-12-28). Where two gates
## are close, banners of the same side become one.
static func banner_spots(s: BattleSim, gates: Array, wall: float) -> Array:
	var want: Array = []   # [x, way out, player's]
	for g in gates:
		for d in [-1.0, 1.0]:
			want.append([g[0] + d * (g[1] / 2.0 + 1.1), d, bool(g[2])])
	want.sort_custom(func(a, b): return a[0] < b[0])
	for i in range(want.size() - 1, 0, -1):
		var a: Array = want[i - 1]
		var b: Array = want[i]
		if b[0] - a[0] < BANNER_GAP and a[2] == b[2]:
			a[0] = (a[0] + b[0]) / 2.0
			a[1] = 0.0
			want.remove_at(i)
	var out: Array = []
	var taken: Array = []
	for b in want:
		var p := _beside_road(s, Vector2(b[0], 3.6), b[1], BANNER_BOX, taken)
		if p != Vector2.INF:
			taken.append(p)
			out.append([p.x, p.y, 1.05, b[2]])
	for d in [-1.0, 1.0]:
		var p := _beside_road(s, Vector2(s.W / 2.0 + d * _castle_side(s, 3.8), wall), d, BANNER_BOX, taken, true)
		if p != Vector2.INF:
			out.append([p.x, p.y, 1.12, true])
	return out


func _draw_banners(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	var m: Dictionary = Art.meta().banners
	var cell := float(m.size)
	var n := int(m.frames)
	var now := Time.get_ticks_msec() / 1000.0
	for b in _banners:
		var i := posmod(int(now * n / 2.3 + b[0] * 3.0), n) + (n if b[3] else 0)
		var s: float = cell * b[2] * _view.sc / float(m.k)
		l.draw_texture_rect_region(BANNERS, Rect2(_view.to_screen(b[0], b[1]) - Vector2(s, s) / 2.0, Vector2(s, s)),
			Rect2((i % 8) * cell, (i / 8) * cell, cell, cell))


func _draw_flames(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	var now := Time.get_ticks_msec() / 1000.0
	for f in _fires:
		Fire.draw(l, _view.to_screen(f[0], f[1]), f[2] * 0.9 * _view.sc, now, f[0] * 0.13 + f[1] * 0.07)


func _draw_glow(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	if not _view.sim.camp.is_empty():
		_draw_camp_glow(l, _view.sim)
		return
	var fire: float = Looks.ALL[look].fire
	var flame: float = Looks.ALL[look].get("flame", fire)
	var now := Time.get_ticks_msec() / 1000.0
	for g in _lights:
		if g[5]:
			Fire.light(l, _view.to_screen(g[0], g[1]), float(g[2]) * _view.sc, 0.85 * float(g[4]) * flame, now, g[0] * 0.13)
			continue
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
