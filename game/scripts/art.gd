class_name Art
extends RefCounted
## Sprites of the game, seen from ABOVE: units and towers, map props, the castle wall and UI icons.
## All pictures are drawn from code by tools/art/bake.js into res://art/*.png + data/atlas.json.
## Unit sprites face up (troops); orcs are drawn turned around.

const UNITS := preload("res://art/units.png")
const POSES := preload("res://art/poses.png")  # every unit: standing, two steps, pull back, strike, fall, lie
const TOWERS := preload("res://art/towers.png")  # every tower: base, then the top in each pose up to HIT
enum { STAND, STEP_A, STEP_B, WIND, HIT, FALL, DEAD }
const PROPS := preload("res://art/props.png")
const WALLS := preload("res://art/base.png")
const ICONS := preload("res://art/icons.png")
const INK := Color(0.051, 0.059, 0.071)
const TOWER_SCALE := 1.05
const HP_ORC := Color(0.94, 0.29, 0.22)
const HP_TROOP := Color(0.42, 0.86, 0.34)

static var _meta: Dictionary = {}
static var _icons: Dictionary = {}
static var _sizes: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/atlas.json"))
	return _meta


## Drawn body radius of a unit in S, from the size map (data/unit_sizes.json). Collisions use def.r.
static func body(id: String) -> float:
	if _sizes.is_empty():
		_sizes = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_sizes.json"))
	return float(_sizes.base) * float(_sizes.pct.get(id, 100)) / 100.0


## Drawn body radius of a unit in battle: heroes on the main lane are a bit bigger.
static func body_of(u: Dictionary, castle: bool) -> float:
	var b := body(u.def.id)
	if u.get("hero", false) and not castle and int(u.get("team", 1)) > 0:
		b += float(_sizes.base) * float(_sizes.get("main_hero_plus", 0)) / 100.0
	return b


static func has_unit(id: String) -> bool:
	return meta().units.ids.has(id)


## Draw a unit or tower sprite whose centre is c. r = its radius in px, ang = turn from "up".
static func _sprite(ci: CanvasItem, id: String, c: Vector2, r: float, ang := 0.0, tint := Color.WHITE) -> void:
	var u: Dictionary = meta().units
	var e: Dictionary = u.ids.get(id, u.ids.militia)
	var cell := float(u.size)
	var s := cell * r / float(e.k)
	var src := Rect2(float(e.at[0]), float(e.at[1]), cell, cell)
	if ang == 0.0:
		ci.draw_texture_rect_region(UNITS, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), src, tint)
	else:
		ci.draw_set_transform(c, ang)
		ci.draw_texture_rect_region(UNITS, Rect2(-Vector2(s, s) / 2.0, Vector2(s, s)), src, tint)
		ci.draw_set_transform(Vector2.ZERO)


## Draw a unit whose ground centre is c (screen px). team > 0 = player, < 0 = orc (turned around).
static func draw_unit(ci: CanvasItem, def: Dictionary, team: int, c: Vector2, sc: float, turn := 0.0, tint := Color.WHITE, pose := STAND) -> void:
	var m: Dictionary = meta().poses
	var e: Dictionary = m.ids.get(def.id, m.ids.militia)
	var cell := float(m.size)
	var s := cell * body(def.id) * sc / float(e.k[pose])
	ci.draw_set_transform(c, turn + (PI if team < 0 else 0.0))
	ci.draw_texture_rect_region(POSES, Rect2(-Vector2(s, s) / 2.0, Vector2(s, s)), Rect2(float(e.at[pose][0]), float(e.at[pose][1]), cell, cell), tint)
	ci.draw_set_transform(Vector2.ZERO)


## Draw a tower centred on p (screen px): the base stays put, its top has a pose and turns by ang.
static func draw_tower(ci: CanvasItem, def: Dictionary, p: Vector2, sc: float, pose := STAND, ang := 0.0) -> void:
	var r := float(def.r) * sc * TOWER_SCALE
	draw_prop(ci, "pad", p, r * 1.05)
	var m: Dictionary = meta().towers
	var e: Dictionary = m.ids[def.id]
	var cell := float(m.size)
	var s := cell * r / float(e.k)
	var box := Rect2(-Vector2(s, s) / 2.0, Vector2(s, s))
	for i in [0, pose + 1]:
		ci.draw_set_transform(p, ang if i > 0 and int(e.turn) == 1 else 0.0)
		ci.draw_texture_rect_region(TOWERS, box, Rect2(float(e.at[i][0]), float(e.at[i][1]), cell, cell))
	ci.draw_set_transform(Vector2.ZERO)


## Draw a sprite so that its picture (not its cell) fills the rect: icons in lists and cards.
static func draw_fitted(ci: CanvasItem, id: String, rect: Rect2, tint := Color.WHITE) -> void:
	var u: Dictionary = meta().units
	var e: Dictionary = u.ids.get(id, u.ids.militia)
	var b: Array = e.box
	var k := minf(rect.size.x / float(b[2]), rect.size.y / float(b[3]))
	var sz := Vector2(b[2], b[3]) * k
	ci.draw_texture_rect_region(UNITS, Rect2(rect.position + (rect.size - sz) / 2.0, sz),
		Rect2(float(e.at[0]) + float(b[0]), float(e.at[1]) + float(b[1]), float(b[2]), float(b[3])), tint)


## Draw a map prop (tree, torch, flag ...) with radius r px; squash flattens it (fog).
static func draw_prop(ci: CanvasItem, id: String, c: Vector2, r: float, tint := Color.WHITE, squash := 1.0) -> void:
	var p: Dictionary = meta().props
	var at: Array = p.ids[id]
	var cell := float(p.size)
	var s := Vector2(1.0, squash) * cell * r / float(p.k)
	ci.draw_texture_rect_region(PROPS, Rect2(c - s / 2.0, s), Rect2(float(at[0]), float(at[1]), cell, cell), tint)


## Draw a prop turned by ang from "up" (projectiles).
static func draw_turned(ci: CanvasItem, id: String, c: Vector2, r: float, ang: float) -> void:
	ci.draw_set_transform(c, ang)
	draw_prop(ci, id, Vector2.ZERO, r)
	ci.draw_set_transform(Vector2.ZERO)


## The castle wall strip (40 S x 5.5 S) in the colours of a look.
static func draw_wall(ci: CanvasItem, look: String, rect: Rect2) -> void:
	var h := float(meta().base.h)
	var i: int = ["day", "night", "lava", "snow", "swamp", "desert"].find(look)  # order in base.png
	ci.draw_texture_rect_region(WALLS, rect, Rect2(0, h * i + 0.5, WALLS.get_width(), h - 1.0))


## UI icon by name (gold, diamond, glory, settings ... see tools/art/icons.js).
static func icon(id: String) -> AtlasTexture:
	if not _icons.has(id):
		var m: Dictionary = meta().icons
		var a := AtlasTexture.new()
		a.atlas = ICONS
		var at: Array = m.ids[id]
		a.region = Rect2(float(at[0]), float(at[1]), float(m.size), float(m.size))
		_icons[id] = a
	return _icons[id]
