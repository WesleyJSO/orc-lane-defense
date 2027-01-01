class_name Ground
extends Control
## The picture of a map, drawn behind the units: the ground (PlaceGround), the trees and things on it (sprites that
## tools/art/bake_places.js draws, moved by the wind in a shader). The orc gates and the castle go over the units
## (draw_roof), its `cover` over everything: banners, darkness, glows, weather (weather.gdshader), birds (Life).
## BattleView calls sync() every frame; the picture is rebuilt only when the map, look or size changes. The ground of
## the next map is drawn during the battle, so that a new map is there at once, complete (Wesley, 2026-12-28).

const NIGHT := preload("res://shaders/night.gdshader")
const CAMP_NIGHT := preload("res://shaders/camp_night.gdshader")
const CAMP_DARK := Color(0.024, 0.04, 0.11, 0.77)
const CAMP_LIGHTS := 16    # size of the light list in camp_night.gdshader
## The arenas of the events are one picture each (tools/art/places/arenas.js) that covers this part of the field, in S.
const ARENAS := {"siege": Rect2(-10.0, -10.0, 38.0, 46.0), "horde": Rect2(-5.0, -6.0, 42.0, 52.0)}
## Banners of Castle Siege as in the picture Wesley approved: [x, y, size, player's].
const SIEGE_BANNERS := [[0.1, 3.75, 1.0, false], [5.7, 3.75, 1.0, false], [12.3, 3.75, 1.0, false], [17.9, 3.75, 1.0, false], [2.1, 30.75, 1.25, true], [15.9, 30.75, 1.25, true]]
## Smoke over the holes in the ground of Castle Siege: [x, y, size].
const SIEGE_SMOKE := [[20.6, 9.0, 2.6], [-2.2, 13.2, 2.4], [19.4, 17.4, 2.0]]
## Things that never make room for a torch or a banner; the torches keep away from them.
const BIG := ["house", "temple", "fountain", "arch", "statue", "wreck", "chest", "ribcage", "skull", "totem", "camp", "bones", "croc", "goat", "plank", "rail", "fence", "hay"]
const AHEAD := 1.0         # s after a map opens until the next one is drawn
const VEIL := 0.2          # s the dark takes to lift from a map that was not drawn ahead
const BANNERS := preload("res://art/banners.png")
const GATE := preload("res://art/gate.png")
const GATE_SHADE := [[-1.0, 0.71, 0.92, 0.7], [0.71, 2.1, 0.7, 0.0], [1.6, 2.45, 0.42, 0.0]]   # dark entrance, shadow on the road
const GATE_LOW := 2.5      # rows (S) the skull reaches down
const BANNER_GAP := 2.2    # banners of one side closer than this (S) share one spot
const BANNER_BOX := Rect2(-0.95, -1.35, 1.9, 2.75)   # room a banner takes around its spot, waving
const TORCH_BOX := Rect2(-0.6, -0.6, 1.2, 1.2)
const TORCH_TOP := 11.0    # first row (S) with road torches
const TORCH_STEP := 8.0    # rows between them
const TORCH_GAP := 9.0     # least distance between two

var cover := Control.new()
var look := ""
var _view                 # BattleView
var _key := ""
var _ground := PlaceGround.new()
var _next := PlaceGround.new()   # the next map, not shown yet
var _next_sheet := ""            # path of its things, being loaded
var _next_things: Texture2D
var _ahead := AHEAD              # s left until the next map is drawn, < 0 = asked for
var _veil := ColorRect.new()     # hides everything while a map that was not drawn ahead is incomplete
var _things := Layer.new()  # trees and things of the place, one draw
var _props := Layer.new()
var _cloth := Layer.new()   # waving banners, over the castle wall and the gates
var _dark := Layer.new()
var _flames := Layer.new()  # fire of the torches, over the darkness
var _glow := Layer.new()
var _lava := Layer.new()    # light of the lava
var _tint := Layer.new()    # light of the day and the weather over everything
var _wet := Layer.new()     # rings of the rain and bubbles: on the ground, under the trees
var _weather := Layer.new() # rain, snow, sand ...: one draw, moved by its shader
var _life := Life.new()     # birds, butterflies, ducks, shadows of clouds
var _scene: Dictionary = {} # what the place has on this map (data/places)
var _torches: Array = []  # Vector2, torches along the road (night)
var _fires: Array = []    # [x, y, size] of every torch in S: along the road, at the gates, at the castle
var _banners: Array = []  # [x, y, size, player's], on bright maps instead of the torches
var _lights: Array = []   # [x, y, radius, colour, strength, is it a fire]
var _beat := -1           # picture of the fires drawn last
static var _sceneries := {}
var _sheet: Texture2D      # keeps the picture of the things loaded while it is on the screen
var _night_mat := ShaderMaterial.new()
var _sway_mat := ShaderMaterial.new()
var _lava_mat := ShaderMaterial.new()
var _weather_mat := ShaderMaterial.new()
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
	_sway_mat.shader = preload("res://shaders/places/sway.gdshader")
	_things.material = _sway_mat
	_lava_mat.shader = preload("res://shaders/places/lava_glow.gdshader")
	_lava.material = _lava_mat
	_weather_mat.shader = preload("res://shaders/places/weather.gdshader")
	_weather.material = _weather_mat
	_wet.material = _weather_mat
	_night_mat.shader = NIGHT
	_camp_mat.shader = CAMP_NIGHT
	_dark.material = _night_mat
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_dark.draw_fn = func(l): l.draw_rect(Rect2(Vector2.ZERO, l.size), Color.WHITE)
	_props.draw_fn = _draw_props
	_cloth.draw_fn = _draw_banners
	_flames.draw_fn = _draw_flames
	_glow.draw_fn = _draw_glow
	_things.draw_fn = _draw_things
	_lava.draw_fn = func(l):
		if _ground.heat != null:
			l.draw_texture_rect(_ground.heat, Rect2(Vector2.ZERO, l.size), false)
	_tint.draw_fn = _draw_tint
	_wet.draw_fn = func(l): Weather.draw_ground(l, look, _scene, _seen_area())
	_weather.draw_fn = func(l): Weather.draw(l, look, _scene, _seen_area())
	_next.visible = false
	_veil.color = Color("14171b")
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.visible = false
	for l in [_ground, _next, _wet, _things, _props, _life.under]:
		add_child(l)
	for l in [_cloth, _dark, _lava, _flames, _glow, _tint, _weather, _life, _veil]:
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
	_life.step(_view.sc, _view.origin)
	var dt := get_process_delta_time()
	if _veil.visible and _ground.ready_now():
		_veil.modulate.a -= dt / VEIL
		_veil.visible = _veil.modulate.a > 0.0
	if _ahead > 0.0 and _ground.ready_now():
		_ahead -= dt
		if _ahead <= 0.0:
			_draw_ahead(s)
	elif _next_sheet != "" and _next.ready_now():
		_next_things = ResourceLoader.load_threaded_get(_next_sheet)
		_next_sheet = ""


## The ground of the map after this one, and the picture of its things.
func _draw_ahead(s: BattleSim) -> void:
	if s.mode == "castle" or _view.force_look != "" or s.force_layout != -1:
		return
	var to := Looks.for_map(s.places, s.map_index + 1)
	var place := Looks.place(to)
	var l := s.layout_for(s.map_index + 1)
	_next.slow = true
	_next.build(place, Looks.sky(to), l, scenery(place).maps[_map_of(l)], size, _view.sc, _view.origin, _pixels())
	var path := sheet_path(place, Looks.sky(to))
	if ResourceLoader.load_threaded_request(path) == OK:
		_next_sheet = path


## The ground of the map on the screen: the one drawn ahead, or a new one behind the veil.
func _show_ground(place: String, sky: String, l: Dictionary) -> void:
	var k := _pixels()
	if _next.shows(PlaceGround.key_of(place, sky, l, size, _view.sc, _view.origin, k)):
		var old := _ground
		_ground = _next
		_next = old
		_next.visible = false
		_ground.visible = true
		_ground.slow = false
		_ground.finish()
	else:
		_ground.build(place, sky, l, _scene, size, _view.sc, _view.origin, k)
		if not _ground.ready_now():
			_veil.modulate.a = 1.0
			_veil.visible = true


## Real pixels per pixel of the game.
func _pixels() -> float:
	return clampf(get_viewport().get_screen_transform().get_scale().x if is_inside_tree() else 1.0, 1.0, 2.5)


## The part of the field on the screen, in S.
func _seen_area() -> Rect2:
	return Rect2(-_view.origin / _view.sc, size / _view.sc)


## What stands on the ten maps of a place, and the cells of its pictures (tools/art/bake_places.js).
static func scenery(place: String) -> Dictionary:
	if not _sceneries.has(place):
		if _sceneries.size() > 1:   # this map's and the next one's are enough
			_sceneries.clear()
		_sceneries[place] = JSON.parse_string(FileAccess.get_file_as_string("res://data/places/%s.json" % place))
	return _sceneries[place]


## Pictures of the things of a place: with snow, ash or autumn leaves where it has them.
static func sheet(place: String, sky: String) -> Texture2D:
	return load(sheet_path(place, sky))


static func sheet_path(place: String, sky: String) -> String:
	return "res://art/places/%s%s.webp" % [place, "" if _cells_of(place, sky) == "clear" else "_" + sky]


static func _cells_of(place: String, sky: String) -> String:
	return sky if scenery(place).cells.has(sky) else "clear"


func _rebuild() -> void:
	var s: BattleSim = _view.sim
	var place := Looks.place(look)
	var sky := Looks.sky(look)
	var night := Looks.night(look)
	var camp := not s.camp.is_empty()
	var arena := s.mode == "castle"
	_ahead = AHEAD
	_scene = {"smoke": SIEGE_SMOKE if place == "siege" else []} if arena else scenery(place).maps[_map_of(s.layout)]
	_torches.clear()
	_fires.clear()
	_banners.clear()
	if arena:
		_ground.clear()
		_ground.texture = null
		if not camp:
			_banners = SIEGE_BANNERS.duplicate()
	else:
		_show_ground(place, sky, s.layout)
		if night:
			_torches = road_torches(s, _view.wall_row(), _solid())
			_fires = _torch_spots(s)
		else:
			_banners = banner_spots(s, _gates(s), _view.wall_row())
	_sway_mat.set_shader_parameter("sc", _view.sc)
	_sway_mat.set_shader_parameter("wind", {"rain": 1.7, "leaves": 1.7, "sand": 2.4}.get(sky, 1.0))
	if camp:
		_lights.clear()
	else:
		_place_lights(s, night)
	_dark.visible = night
	_dark.material = _camp_mat if camp else _night_mat
	if night and not camp:
		var c := Color("10070e") if place == "lava" else Color("060b1e")
		c.a = minf(0.7, float(Looks.ALL[place].night) * (1.08 if sky == "rain" else 1.0))
		_night_mat.set_shader_parameter("dark", c)
		_light_map(s, _night_mat, 0.62 if sky == "snow" else 0.92, Looks.road_light(look))
	_lava.visible = _ground.heat != null
	_lava_mat.set_shader_parameter("ground", _ground.texture)
	_lava_mat.set_shader_parameter("soft", 0.75 if night else 0.42)
	_lava_mat.set_shader_parameter("sharp", 0.55 if night else 0.0)
	_weather_mat.set_shader_parameter("sc", _view.sc)
	_weather_mat.set_shader_parameter("origin", _view.origin)
	_weather_mat.set_shader_parameter("area", Vector4(_seen_area().position.x, _seen_area().position.y, _seen_area().size.x, _seen_area().size.y))
	_life.start(look, _scene, _seen_area())
	for l in [_wet, _things, _props, _cloth, _dark, _lava, _flames, _glow, _tint, _weather]:
		l.queue_redraw()


## Which of the ten maps of its place a layout is.
static func _map_of(layout: Dictionary) -> int:
	return int(str(layout.id).trim_prefix(str(layout.place))) - 1


## The big things of this map as circles: x, y, radius.
func _solid() -> Array:
	var out: Array = []
	var d := scenery(Looks.place(look))
	for i in _scene.items:
		if BIG.has(d.sprites[int(i[0])][0]) and i.size() == 4:
			out.append(Vector3(i[1], i[2], float(i[3]) * 1.1))
	for r in _scene.relief + _scene.ponds:
		out.append(Vector3(r[0], r[1], float(r[2]) * 1.1))
	if not _scene.fields.is_empty():
		out.append(Vector3(_scene.fields[0][0], _scene.fields[0][1], _scene.fields[0][2]))
	return out


## Everything that stands on the ground, in one draw: the graphics chip moves what sways (sway.gdshader).
func _draw_things(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	if _view.sim.mode == "castle":
		var place := Looks.place(look)
		if ARENAS.has(place):
			var r: Rect2 = ARENAS[place]
			_sway_mat.set_shader_parameter("wind", 0.0)
			_sheet = load("res://art/places/%s.webp" % place)
			l.draw_texture_rect(_sheet, Rect2(_view.to_screen(r.position.x, r.position.y), r.size * _view.sc), false)
		return
	var place := Looks.place(look)
	var sky := Looks.sky(look)
	var d := scenery(place)
	var cells: Array = d.cells[_cells_of(place, sky)]
	_sheet = sheet(place, sky)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var seen := _seen_area().grow(2.5)
	var taken: Array = _fires.map(func(f): return Vector3(f[0], f[1], 0.7))
	taken.append_array(_banners.map(func(b): return Vector3(b[0], b[1], 1.0)))
	for i in _scene.items:
		var at := Vector2(i[1], i[2])
		if not seen.has_point(at):
			continue
		var kind: String = d.sprites[int(i[0])][0]
		var s := float(i[3])
		if kind == "flowers" and sky in ["snow", "ash"]:
			continue
		if not BIG.has(kind) and taken.any(func(t): return absf(t.x - at.x) < t.z + s * 0.7 and absf(t.y - at.y) < t.z + s * 0.7):
			continue
		var c: Array = cells[int(i[0])]
		var k: float = s * _view.sc / float(c[6])
		var turn := Transform2D.IDENTITY
		if i.size() > 4:
			turn = Transform2D(float(i[4]), Vector2.ZERO) * Transform2D(0.0, Vector2(1.0, float(i[5])), 0.0, Vector2.ZERO)
		var mid := _view.to_screen(at.x, at.y) as Vector2
		var wave := Color(float(d.sway[int(i[0])]) / 2.0, fposmod((at.x * 0.35 + at.y * 0.22) / TAU, 1.0), fposmod(at.x * 0.9 / TAU, 1.0))
		if kind == "crab":   # it walks sideways, as far as there is sand (Wesley, 2026-12-29)
			var way := fposmod(float(d.sprites[int(i[0])][1]) * 1.1, TAU)
			var room := _crab_walk(at, Vector2.from_angle(way))
			mid += Vector2.from_angle(way) * (room.x + room.y) / 2.0 * _view.sc
			wave = Color(0.0, fposmod(at.x * 0.37 + at.y * 0.61, 1.0), way / TAU, 1.0 - (room.y - room.x) / 2.0)
		var n := pts.size()
		for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var p: Vector2 = Vector2(float(c[2]), float(c[3])) * q
			pts.append(mid + turn * ((p - Vector2(float(c[4]), float(c[5]))) * k))
			uvs.append((Vector2(float(c[0]), float(c[1])) + p) / _sheet.get_size())
			cols.append(wave)
		idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	if not pts.is_empty():
		RenderingServer.canvas_item_add_triangle_array(l.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), _sheet.get_rid())


## How far a crab can walk before the road, to one side (< 0) and to the other, in S.
func _crab_walk(at: Vector2, way: Vector2) -> Vector2:
	var out := Vector2.ZERO
	for side in [-1.0, 1.0]:
		for k in range(1, 4):
			var p: Vector2 = at + way * side * k * 0.25
			if _near_road(_view.sim, p, 0.75):
				break
			out[0 if side < 0.0 else 1] = side * k * 0.25
	return out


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


static func _near_road(s: BattleSim, p: Vector2, r: float) -> bool:
	for d in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, -r) * 0.7]:
		var q: Vector2 = p + d
		if q.x >= 0.0 and q.x < s.W and not s.is_high(q.x, clampf(q.y, 0.0, s.H - 0.01)):
			return true
	return false


## A few torches on the high ground beside the road, so the middle of a night map is not all dark.
## Sides alternate from row to row and between two roads; none near a tower or another torch.
static func road_torches(s: BattleSim, wall: float, solid: Array = []) -> Array:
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
						and not solid.any(func(q): return Vector2(q.x, q.y).distance_to(p) < q.z + 0.6) \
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


func _place_lights(s: BattleSim, night: bool) -> void:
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
				if night:
					_lights.append([t.x, t.y, 3.0, Color(1.0, 0.75, 0.43), 0.6, false])
	_place_glows(night)


## Lights of the place itself: windows, candles, the craters of the volcanoes.
func _place_glows(night: bool) -> void:
	if not _scene.has("items"):   # an arena
		return
	var d := scenery(Looks.place(look))
	for i in (_scene.items if night else []):
		match str(d.sprites[int(i[0])][0]):
			"house":
				_lights.append([i[1], i[2], 3.8, Color(1.0, 0.8, 0.43), 0.7, false])
			"camp", "candle":
				_lights.append([i[1], i[2], 3.2, Color(1.0, 0.7, 0.36), 0.8, false])
	for v in _scene.smoke:
		_lights.append([v[0], v[1], 3.2, Color(1.0, 0.47, 0.16), 0.9, false])


## The cells of the light map that are road, 0..1: soft towards the edge.
func _road_cells(s: BattleSim, w: int, h: int) -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	raw.resize(w * h)
	for y in h:
		var at := clampf(y - 4 + 0.5, 0.0, s.H - 0.5)
		for x in range(8, w - 8):
			raw[y * w + x] = 0.0 if s.is_high(x - 8 + 0.5, at) else 1.0
	var out := raw.duplicate()
	for y in range(1, h - 1):
		for x in range(7, w - 7):
			var i := y * w + x
			out[i] = minf(1.0, (raw[i] * 2.0 + raw[i - 1] + raw[i + 1] + raw[i - w] + raw[i + w]) / 5.0)
	return out


## Small texture with how lit every spot is (0..1): most = the strongest light, road = the least there is on the road.
func _light_map(s: BattleSim, nm: ShaderMaterial, most: float, road: float) -> void:
	var w := int(s.W) + 16
	var h := int(s.H) + 8
	var img := Image.create_empty(w, h, false, Image.FORMAT_L8)
	var way := _road_cells(s, w, h) if road > 0.0 else PackedFloat32Array()
	for y in h:
		for x in w:
			var p := Vector2(x - 8 + 0.5, y - 4 + 0.5)
			var shade := 1.0
			for l in _lights:
				var d: float = Vector2(l[0], l[1]).distance_to(p) / (float(l[2]) * 1.25)
				if d < 1.0:
					shade *= 1.0 - (1.0 - d) * float(l[4]) * most
			var lit := 1.0 - shade
			if road > 0.0:
				lit = maxf(lit, road * way[y * w + x])
			img.set_pixel(x, y, Color(lit, lit, lit))
	nm.set_shader_parameter("light", ImageTexture.create_from_image(img))
	nm.set_shader_parameter("light_origin", _view.to_screen(-8.0, -4.0))
	nm.set_shader_parameter("light_size", Vector2(w, h) * _view.sc)


func _draw_props(l: Control) -> void:
	if _view.sim == null or look == "":
		return
	var s: BattleSim = _view.sim
	var sc: float = _view.sc
	for f in _fires:
		if not _on_castle(f[1]):
			Art.draw_prop(l, "torch", _view.to_screen(f[0], f[1]), f[2] * sc)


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
	l.draw_rect(Rect2(Vector2(0, top.y + 5.0 * sc), Vector2(l.size.x, maxf(0.0, l.size.y - top.y))), Looks.ALL[Looks.place(look)].base)
	Art.draw_wall(l, look, Rect2(top, Vector2(40.0, 5.5) * sc))
	for f in _fires:
		if _on_castle(f[1]):
			Art.draw_prop(l, "torch", _view.to_screen(f[0], f[1]), f[2] * sc)
	for x in [2.0, s.W - 2.0]:
		# the player's side is blue where the orcs have red banners
		Art.draw_prop(l, "flag" if _banners.is_empty() else "flagwon", _view.to_screen(x, wall + 2.1), 1.1 * sc)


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
	for down in ([0] if at_wall else [0, -1, -2, 1, 2, 3, 4, 5, 6, 7, 8, -3, -4, 9, 10, 11, 12, 13, 14]):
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
		if p == Vector2.INF:   # the road turns away right below the gate: between its arms
			p = _beside_road(s, Vector2(b[0], 3.6), -b[1], BANNER_BOX, taken)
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
	var fire := 1.15 if Looks.night(look) else 0.4   # how strong a glow is by night and by day
	var now := Time.get_ticks_msec() / 1000.0
	for g in _lights:
		if g[5]:
			Fire.light(l, _view.to_screen(g[0], g[1]), float(g[2]) * _view.sc, 0.85 * float(g[4]) * fire, now, g[0] * 0.13)
			continue
		var c: Color = g[3]
		c.a = 0.42 * float(g[4]) * fire
		Art.draw_prop(l, "glow", _view.to_screen(g[0], g[1]), float(g[2]) * 0.74 * _view.sc, c)


## The light of the day and of the weather over the whole picture.
func _draw_tint(l: Control) -> void:
	if look == "":
		return
	var place := Looks.place(look)
	var sky := Looks.sky(look)
	var night := Looks.night(look)
	var w := l.size.x
	var h := l.size.y
	var c := Color(0, 0, 0, 0)
	match sky:
		"rain":
			c = Color(0.15, 0.2, 0.27, 0.0 if night else 0.26)
		"snow":
			c = Color(0.47, 0.59, 0.73, 0.0 if night else 0.1)
		"fog":
			c = Color(0.47, 0.53, 0.63, 0.16) if night else Color(0.84, 0.87, 0.88, 0.24)
		"sand":
			c = Color(0.47, 0.35, 0.24, 0.22) if night else Color(0.81, 0.6, 0.33, 0.3)
		"ash":
			c = Color(0.235, 0.2, 0.22, 0.2)
		"clear", "leaves":
			if place == "floresta" and not night:
				c = Color(0.03, 0.06, 0.04, 0.1)
	if c.a > 0.0:
		l.draw_rect(Rect2(Vector2.ZERO, l.size), c)
	if sky != "clear" or night:
		return
	if place in ["campos", "deserto", "praia", "ruinas", "montanha", "siege"]:   # the sun comes from the upper left
		var on := Color(1.0, 0.93, 0.75, 0.24)
		var no := Color(on, 0.0)
		l.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.85, 0), Vector2(0, h * 0.75)]), PackedColorArray([on, no, no]))
	elif place == "floresta":   # sunbeams between the crowns
		var sc: float = _view.sc
		var on := Color(1.0, 0.94, 0.7, 0.16)
		var no := Color(on, 0.0)
		for i in 6:
			var x: float = _view.origin.x + (2.0 + i * 6.4) * sc
			l.draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 1.5 * sc, 0), Vector2(x + 9.0 * sc, h * 0.75), Vector2(x + 5.6 * sc, h * 0.75)]), PackedColorArray([on, on, no, no]))
