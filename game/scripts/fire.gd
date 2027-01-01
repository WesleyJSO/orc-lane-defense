class_name Fire
extends RefCounted
## Every flame of the game: one soft fire seen from above (picked by Wesley, 2026-12-27), a loop of 16
## pictures in art/fire.png (tools/art/units.js, softFire). Callers say where and how big: positions
## and radii in px, now in seconds; seed keeps two fires from moving alike.

const SHEET := preload("res://art/fire.png")
const BLUE := preload("res://art/fire_blue.png")   # the Fire catapult with five stars
const FPS := 14.0
const FRAMES := 16
const WARM := Color(1.0, 0.47, 0.18)    # the wide light around a fire
const HEART := Color(1.0, 0.77, 0.35)   # the small bright light in its middle


## Pictures shown since the start: a layer that only shows fires needs to redraw when this changes.
static func beat() -> int:
	return int(Time.get_ticks_msec() * FPS / 1000.0)


## One flame with a body of radius r.
static func draw(ci: CanvasItem, at: Vector2, r: float, now: float, seed := 0.0, tint := Color.WHITE, blue := false) -> void:
	var m: Dictionary = Art.meta().fire
	var cell := float(m.size)
	var i := posmod(int(floor(now * FPS + seed * 37.0)), FRAMES)
	var s := cell * r / float(m.k)
	ci.draw_texture_rect_region(BLUE if blue else SHEET, Rect2(at - Vector2(s, s) / 2.0, Vector2(s, s)), Rect2((i % 4) * cell, (i / 4) * cell, cell, cell), tint)


## How strong the light of a fire is now, around 1: it trembles with the flame.
static func flicker(now: float, seed := 0.0) -> float:
	var p := floorf(now * FPS) / FRAMES + seed
	return 1.0 + 0.1 * sin(TAU * p * 2.0) + 0.07 * sin(TAU * (p * 3.0 + 0.3))


## The light of a fire: a wide warm pool of radius r and a small bright heart, both trembling.
## ci should add its colours to what is below (a layer with BLEND_MODE_ADD).
static func light(ci: CanvasItem, at: Vector2, r: float, strength: float, now: float, seed := 0.0) -> void:
	var f := flicker(now, seed)
	Art.draw_prop(ci, "glow", at, r * 0.74 * (0.7 + 0.3 * f), Color(WARM, 0.5 * strength * f))
	Art.draw_prop(ci, "glow", at, r * 0.31 * f, Color(HEART, 0.55 * strength * f))


## The fire of the bonfire, over its stones and logs (prop "campfire"). life 0..1 makes it smaller.
static func bonfire(ci: CanvasItem, at: Vector2, r: float, now: float, life := 1.0) -> void:
	var size := r * lerpf(0.4, 1.1, life)
	Art.draw_prop(ci, "glow", at, size, Color(WARM, 0.7))
	draw(ci, at, size * 0.95, now, 0.3)


## A thrown torch: a stick with a fire at its end, flying or on the ground.
static func brand(ci: CanvasItem, at: Vector2, r: float, ang: float, now: float, seed := 0.0) -> void:
	Art.draw_turned(ci, "brand", at, r, ang)
	draw(ci, at, r, now, seed)


## The Great Flame: a ring of fires, radius px from the centre. sc = px per S.
static func ring(ci: CanvasItem, centre: Vector2, radius: float, sc: float, now: float, alpha := 1.0) -> void:
	ci.draw_arc(centre, radius, 0.0, TAU, 72, Color(WARM, 0.28 * alpha), 2.6 * sc)
	ci.draw_arc(centre, radius, 0.0, TAU, 72, Color(HEART, 0.3 * alpha), 1.1 * sc)
	var n := 14 + int(radius / sc * 1.6)
	for i in n:
		draw(ci, centre + Vector2.from_angle(i * TAU / n) * radius, (1.1 + 0.25 * (i % 3)) * sc, now, i * 0.29, Color(1, 1, 1, alpha))
