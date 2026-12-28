class_name Life
extends Control
## The few living things of a place: birds with their shadows, butterflies, a duck with ducklings, and the shadows of
## clouds. Pictures: art/places/life.webp (tools/art/places/page.js). Only a handful, so they are drawn every frame.

const SHEET := preload("res://art/places/life.webp")
## Flocks per place: [row (S) where they cross, birds in it] ...
const FLOCKS := {"campos": [[14.0, 3]], "floresta": [[19.0, 5], [33.0, 4]], "pantano": [[14.0, 3]], "deserto": [[14.0, 1], [31.0, 1]],
	"montanha": [[14.0, 1], [31.0, 1]], "ruinas": [[14.0, 3]], "cemiterio": [[14.0, 3], [31.0, 3]], "praia": [[14.0, 3], [31.0, 2]], "siege": [[12.0, 3]]}
const FEATHERS := {"floresta": [0, 1, 2], "deserto": [3], "montanha": [4], "cemiterio": [5], "praia": [6], "pantano": [7]}
const SHADE := Color(0.04, 0.055, 0.047, 0.28)

static var _meta := {}
var under := Control.new()   # below the units: ducks, shadows of clouds
var _place := ""
var _flocks: Array = []
var _flies := 0
var _clouds := false
var _duck := Vector2.INF
var _area := Rect2()
var _sc := 20.0
var _origin := Vector2.ZERO


static func meta() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/places/life.json"))
	return _meta


func _init() -> void:
	for c in [self, under]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	under.draw.connect(_draw_under)


func start(look: String, scene: Dictionary, area: Rect2) -> void:
	_place = Looks.place(look)
	_area = area
	var sky := Looks.sky(look)
	var night := Looks.night(look)
	_flocks = FLOCKS.get(_place, []) if sky in ["clear", "leaves"] and (not night or _place == "cemiterio") else []
	_flies = 9 if _place == "campos" and sky == "clear" and not night else 0
	_clouds = _place in ["campos", "montanha", "praia"] and sky == "clear" and not night
	_duck = Vector2(scene.duck[0], scene.duck[1]) if scene.get("duck") != null and sky != "snow" else Vector2.INF
	visible = not _flocks.is_empty() or _flies > 0
	under.visible = _clouds or _duck != Vector2.INF
	queue_redraw()
	under.queue_redraw()


func step(sc: float, origin: Vector2) -> void:
	_sc = sc
	_origin = origin
	if visible:
		queue_redraw()
	if under.visible:
		under.queue_redraw()


func _at(x: float, y: float) -> Vector2:
	return _origin + Vector2(x, y) * _sc


func _picture(ci: Control, id: String, frame: int, at: Vector2, s: float, turn := 0.0, tint := Color.WHITE) -> void:
	var m: Dictionary = meta().life
	var cell := float(m.size)
	var k: float = s * _sc / float(m.duck_k if id == "duck" else m.k)
	var c: Array = m.ids[id][frame]
	ci.draw_set_transform(at, turn, Vector2(k, k))
	ci.draw_texture_rect_region(SHEET, Rect2(-cell / 2.0, -cell / 2.0, cell, cell), Rect2(float(c[0]), float(c[1]), cell, cell), tint)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_under() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if _duck != Vector2.INF:
		for d in [[-0.7, 0.1, 1.0], [0.3, 0.5, 0.55], [0.8, 0.2, 0.55]]:
			_picture(under, "duck", 0, _at(_duck.x + d[0] + sin(t * 0.4) * 0.5, _duck.y + d[1]), 0.42 * d[2], 0.0 if cos(t * 0.4) > 0.0 else PI)
	if _clouds:
		for i in 3:
			var x := _area.position.x - 6.0 + fposmod(i * 15.0 + t * 0.5, _area.size.x + 12.0)
			for q in [[0.0, 0.0, 3.4], [2.8, 0.5, 2.6], [-2.9, 0.4, 2.4]]:
				Art.draw_prop(under, "dot", _at(x + q[0], 8.0 + i * 13.0 + q[1]), q[2] * _sc, Color(0.08, 0.13, 0.09, 0.08), 0.6)


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in _flies:
		var x := _area.position.x + _area.size.x * fposmod(i * 0.618, 1.0) + sin(t * 0.9 + i) * 1.2
		_picture(self, "fly%d" % (i % 3), int(absf(sin(t * 9.0 + i)) * 3.99), _at(x, 6.0 + fposmod(i * 0.382 + 0.1, 1.0) * 34.0 + cos(t * 1.1 + i) * 0.7), 0.32)
	var glide := _place in ["deserto", "montanha"]   # big birds that hardly beat their wings
	var size := 1.25 if glide else 0.8
	var birds: Array = []
	for f in _flocks.size():
		for i in int(_flocks[f][1]):
			var run := _area.position.x - 5.0 + fposmod(t * 3.2 + f * 21.0 + 7.0, _area.size.x + 12.0)
			var at := Vector2(run - (1.4 if i % 2 == 1 else 0.0) - i * 0.7, float(_flocks[f][0]) - run * 0.22 + (1.0 if i % 2 == 1 else -1.0) * i * 0.62 + 3.0)
			var frame := int(absf(sin(t * (2.0 if glide else 9.0) + i * 1.3 + 0.9)) * 5.99)
			var kinds: Array = FEATHERS.get(_place, [8])
			birds.append(["bird%d" % kinds[(i + f) % kinds.size()], frame, at])
	for b in birds:
		_picture(self, b[0], b[1], _at(b[2].x + 1.1, b[2].y + 1.9), size, -0.21, SHADE)
	for b in birds:
		_picture(self, b[0], b[1], _at(b[2].x, b[2].y), size, -0.21)
