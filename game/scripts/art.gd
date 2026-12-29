class_name Art
extends RefCounted
## Sprites of the game, seen from ABOVE: units and towers, map props, the castle wall and UI icons.
## All pictures are drawn from code by tools/art/bake.js into res://art/*.png + data/atlas.json.
## Unit sprites face up (troops); orcs are drawn turned around.

const UNITS := preload("res://art/units.png")
const POSES := preload("res://art/poses.png")  # every unit: standing, two steps, pull back, strike, fall, lie; then melee.gd's
const TOWERS := preload("res://art/towers.png")  # every tower: base, then the top in each pose up to HIT (catapults: SWING)
enum { STAND, STEP_A, STEP_B, WIND, HIT, FALL, DEAD }
const SWING := 5  # the two catapults only: the arm on its way over, just before the shot
const PROPS := preload("res://art/props.png")
const WALLS := preload("res://art/places/walls.webp")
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


## How evolved the player's unit is drawn: troops 0..5 = diamond rank / 10, heroes and towers 0..5 = stars
## (Wesley, 2026-12-24). Game sets it (`Game.stage_of`); without it every unit has its first look.
static var stage_fn := Callable()
## Type of the event being played: its Prestige currency has its own picture (Events.st sets this).
static var coin_type := "siege"
static var _sheets: Dictionary = {}


static func stage_of(id: String) -> int:
	if not stage_fn.is_valid() or not meta().stages.has(id):
		return 0
	return clampi(int(stage_fn.call(id)), 0, 5)


## The sheet with a unit's stages 1-5, loaded the first time one of them is shown.
static func _sheet(id: String) -> Texture2D:
	if not _sheets.has(id):
		_sheets[id] = load("res://art/stages/%s.png" % id)
	return _sheets[id]


static var _frame_stages: Dictionary = {}   # stage_of, asked once per unit kind and drawn frame
static var _stages_at := -1

static func _stage_now(id: String) -> int:
	var f := Engine.get_process_frames()
	if f != _stages_at:
		_stages_at = f
		_frame_stages.clear()
	if not _frame_stages.has(id):
		_frame_stages[id] = stage_of(id)
	return _frame_stages[id]


static var _bodies: Dictionary = {}

## Drawn body radius of a unit in S, from the size map (data/unit_sizes.json). Collisions use def.r.
static func body(id: String) -> float:
	if not _bodies.has(id):
		if _sizes.is_empty():
			_sizes = JSON.parse_string(FileAccess.get_file_as_string("res://data/unit_sizes.json"))
		_bodies[id] = float(_sizes.base) * float(_sizes.pct.get(id, 100)) / 100.0
	return _bodies[id]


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
## flip = mirrored (a blow with the left hand).
static func draw_unit(ci: CanvasItem, def: Dictionary, team: int, c: Vector2, sc: float, turn := 0.0, tint := Color.WHITE, pose := STAND, flip := false) -> void:
	var p: Array = _pictures(def.id, _stage_now(def.id) if team > 0 else 0)
	var half: float = p[2][pose] * sc
	ci.draw_set_transform(c, turn + (PI if team < 0 else 0.0), Vector2(-1.0 if flip else 1.0, 1.0))
	ci.draw_texture_rect_region(p[0], Rect2(-half, -half, half * 2.0, half * 2.0), p[1][pose], tint)
	ci.draw_set_transform(Vector2.ZERO)


static var _pics: Dictionary = {}   # unit id -> per stage [sheet, region per pose, half size in S per pose]

## Where a unit's pictures are, looked up in the atlas once: it is drawn hundreds of times a frame.
static func _pictures(id: String, stage: int) -> Array:
	if not _pics.has(id):
		_pics[id] = [[], [], [], [], [], []]
	var of_unit: Array = _pics[id]
	if of_unit[stage].is_empty():
		var m: Dictionary = meta().poses
		var e: Dictionary = m.ids.get(id, m.ids.militia)
		var ks: Array = e.k
		var ats: Array = e.at
		if stage > 0:
			m = meta().stages[id]
			ks = m.k[stage - 1]
			ats = m.at[stage - 1]
		var cell := float(m.size)
		var regions: Array[Rect2] = []
		var halves := PackedFloat32Array()
		for i in ks.size():
			regions.append(Rect2(float(ats[i][0]), float(ats[i][1]), cell, cell))
			halves.append(cell * body(id) / float(ks[i]) / 2.0)
		of_unit[stage] = [POSES if stage == 0 else _sheet(id), regions, halves]
	return of_unit[stage]


## Draw a tower centred on p (screen px): the base stays put, its top has a pose and turns by ang. Its
## stars change the look (stage; -1 = the player's own stars).
static func draw_tower(ci: CanvasItem, def: Dictionary, p: Vector2, sc: float, pose := STAND, ang := 0.0, stage := -1) -> void:
	var id: String = def.id
	var r := float(def.r) * sc * TOWER_SCALE
	draw_prop(ci, "pad", p, r * 1.05)
	if stage < 0:
		stage = _stage_now(id)
	var m: Dictionary = meta().towers
	var e: Dictionary = m.ids[id]
	var k := float(e.k)
	var at: Array = e.at
	var tex: Texture2D = TOWERS
	if stage > 0:
		m = meta().stages[id]
		k = float(m.k[stage - 1])
		at = m.at[stage - 1]
		tex = _sheet(id)
	var turn := ang if int(e.turn) == 1 else 0.0
	var cell := float(m.size) if stage > 0 else float(e.get("size", m.size))
	var s := cell * r / k
	var box := Rect2(-Vector2(s, s) / 2.0, Vector2(s, s))
	if pose + 1 >= at.size():
		pose = WIND
	for i in [0, pose + 1]:
		if i > 0 and id == "fire" and pose != SWING:
			_draw_fireball(ci, p, r * float(e.s), turn, pose, stage)
		ci.draw_set_transform(p, turn if i > 0 else 0.0)
		ci.draw_texture_rect_region(tex, box, Rect2(float(at[i][0]), float(at[i][1]), cell, cell))
	ci.draw_set_transform(Vector2.ZERO)
	if id == "fire" and pose == SWING:
		_draw_fireball(ci, p, r * float(e.s), turn, pose, stage)


## The burning ball in the iron claw of the fire catapult moves, so it isn't in the picture: it lies under the
## claw, over it while the arm swings, and is gone with the shot. Places as in tools/art/evo_towers.js.
static func _draw_fireball(ci: CanvasItem, p: Vector2, r: float, turn: float, pose: int, stage: int) -> void:
	if pose == HIT:
		return
	var y := 1.7 if pose == WIND else -0.25 if pose == SWING else 1.42
	var size := r * (0.55 + 0.02 * stage) * (1.3 if pose == SWING else 1.0)
	Fire.draw(ci, p + Vector2(0, y).rotated(turn) * r, size, Time.get_ticks_msec() / 1000.0, p.x * 0.01, Color.WHITE, stage == 5)


## Draw a sprite so that its picture (not its cell) fills the rect: icons in lists and cards.
static func draw_fitted(ci: CanvasItem, id: String, rect: Rect2, tint := Color.WHITE, look := -1) -> void:
	var u: Dictionary = meta().units
	var e: Dictionary = u.ids.get(id, u.ids.militia)
	var tex: Texture2D = UNITS
	var stage := stage_of(id) if look < 0 or not meta().stages.has(id) else look
	if stage > 0:
		e = meta().stages[id].pics[stage - 1]
		tex = _sheet(id)
	var b: Array = e.box
	var k := minf(rect.size.x / float(b[2]), rect.size.y / float(b[3]))
	var sz := Vector2(b[2], b[3]) * k
	ci.draw_texture_rect_region(tex, Rect2(rect.position + (rect.size - sz) / 2.0, sz),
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


## The castle wall strip (40 S x 5.5 S) in the stones of the place, with snow or ash on it (tools/art/places/page.js).
static func draw_wall(ci: CanvasItem, look: String, rect: Rect2) -> void:
	var rows: Dictionary = Life.meta().walls.rows
	var h := float(WALLS.get_height()) / rows.size()
	var i := float(rows.get(Looks.place(look) + "_" + Looks.sky(look), rows.get(Looks.place(look), 0)))
	ci.draw_texture_rect_region(WALLS, rect, Rect2(0, h * i + 0.5, WALLS.get_width(), h - 1.0))


## "coin" = the Prestige currency of the event being played: Crests, Warlord Souls or Orc Ears;
## "coin_again" = its Prestige. Every other icon id stays as it is.
static func coin_id(id: String) -> String:
	if id != "coin" and id != "coin_again":
		return id
	var base := "crest" if id == "coin" else "prestige"
	if coin_type in ["hunt", "horde"]:
		return base + "_" + coin_type
	return "crest" if id == "coin" else "prestige_ev"


## UI icon by name (gold, diamond, glory, settings ... see tools/art/icons.js).
static func icon(id: String) -> AtlasTexture:
	id = coin_id(id)
	if not _icons.has(id):
		var m: Dictionary = meta().icons
		var a := AtlasTexture.new()
		a.atlas = ICONS
		var at: Array = m.ids[id]
		a.region = Rect2(float(at[0]), float(at[1]), float(m.size), float(m.size))
		_icons[id] = a
	return _icons[id]
