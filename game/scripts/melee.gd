class_name Melee
extends RefCounted
## The attack moves of the player's melee troops and heroes (approved by Wesley, 2026-12-27): held arm
## pictures (MOVES in tools/art/units.js), while the body turns, one foot steps forward and the weapon
## leaves a trail of light. The feet are drawn apart (`feet`): the back one stays where it stands, so a
## fighter never slides on the ground (Wesley, 2026-12-28). Only pictures: BattleSim hits exactly when its clock says so, and the third
## picture of a move is on the screen at that moment. Orcs keep their simple poses.

const TEX := preload("res://art/melee.png")
const CELL := 160.0
const PX := 74.0             # pixels per radius in TEX
const FIRST := 7             # the attack pictures follow the seven poses
const BEFORE := 0.26         # s before the hit a move starts
const AFTER := 0.34          # s after it the body is back
const SHOWN := 0.45          # s after it the last dust is gone
const HURRY := 0.8           # a blow whose target is gone ends this much faster
## Four pictures each: [until (s from the hit), twist of the body, how far one foot steps forward in S].
## fx = its light.
const MOVES := {
	"slash": {"keys": [[-0.09, 0.42, -0.18], [-0.03, 0.1, 0.2], [0.06, -0.28, 0.42], [0.2, -0.5, 0.34]], "fx": "trail"},
	"back": {"keys": [[-0.09, -0.45, -0.12], [-0.03, -0.1, 0.2], [0.06, 0.25, 0.4], [0.2, 0.48, 0.3]], "fx": "trail", "left": true},
	"chop": {"keys": [[-0.09, 0.25, -0.2], [-0.03, 0.08, 0.25], [0.06, -0.16, 0.5], [0.22, -0.16, 0.42]], "fx": "ground"},
	"thrust": {"keys": [[-0.08, 0.3, -0.2], [-0.02, 0.05, 0.25], [0.08, -0.2, 0.5], [0.2, -0.1, 0.3]], "fx": "poke"},
	"push": {"keys": [[-0.08, 0.0, -0.28], [-0.02, 0.0, 0.2], [0.09, 0.0, 0.62], [0.22, 0.0, 0.35]], "fx": "wave"},
}
## Unit -> its strikes in turns: [move, its first picture, mirrored].
const UNITS := {
	"captain": [["slash", 0, false], ["thrust", 4, false]],
	"warlord": [["chop", 0, false]],
	"champion": [["slash", 0, false], ["back", 4, false]],
	"militia": [["chop", 0, false]],
	"spearman": [["thrust", 0, false]],
	"swordsman": [["slash", 0, false]],
	"shield": [["push", 0, false]],
	"berserker": [["slash", 0, false], ["slash", 0, true]],
	"knight": [["thrust", 0, false]],
}
const BASH := FIRST + 8      # the Captain's ability: three pictures with his shield
const REST := {"captain": FIRST + 11, "champion": FIRST + 8}  # standing, without feet; others: FIRST + 4
const LEAN := 0.25           # part of the step that the body follows, over its feet
const MOUNTED := ["knight"]  # the horse stands still: only a small turn and no boots
const BOOT := 2.4            # the prop `boot` is drawn this much bigger than on a unit
const NOTHING := {}
const JOLT := 0.22           # s an orc is shaken by a blow


static func has(def: Dictionary) -> bool:
	return UNITS.has(def.id)


static func rest(id: String) -> int:
	return REST.get(id, FIRST + 4)


## What a fighter does now: {x = s from the hit, pose, twist, step, flip, fx, left}; empty = nothing.
## With a target it is in reach and does not walk: if it moves, the crowd pushes it and only its feet go along.
## Its target dead, a fighter walks on: the blow ends quickly over walking feet, by its own time because the
## unit's clock stops, and the light stays where he struck (picked by Wesley, 2026-12-29).
## "swing" (blows so far), "swung" (when), "lit" and "lit_ang" (where), "left_n" and "left_at" (blow whose
## target is gone, since when), "last_t" and "reach" on the unit are only for drawing.
static func now(u: Dictionary, lag: float, time: float) -> Dictionary:
	var clock: float = u.t
	if clock > float(u.get("last_t", clock)) + 0.01:
		u.swing = int(u.get("swing", 0)) + 1
		u.swung = time
		u.lit = Vector2(u.x, u.y)
		u.lit_ang = u.get("ang", 0.0)
	u.last_t = clock
	var cd: float = u.cd
	if clock > BEFORE and cd - clock > SHOWN:  # between two blows, as most are in most frames
		return NOTHING
	var t := clock + lag * (1.0 + float(u.get("haste", 0.0)))
	var n := int(u.get("swing", 0))
	var x := cd - t
	if t < cd * 0.5:  # the next blow
		if u.tg == null or t > BEFORE:
			return NOTHING
		x = -maxf(0.0, t)
		u.reach = Vector2(u.tg.x - u.x, u.tg.y - u.y).length()
		u.foe_r = float(u.tg.get("r", 0.5))
	else:                      # the last one
		if n == 0:
			return NOTHING
		var since := time - float(u.swung)
		if u.tg == null and int(u.get("left_n", 0)) != n:
			u.left_n = n
			u.left_at = since
		var alone: bool = int(u.get("left_n", 0)) == n
		x = maxf(x, since) + ((since - float(u.left_at)) * HURRY if alone else 0.0)
		if x > (AFTER if alone else SHOWN):
			return NOTHING
		n -= 1
	var strikes: Array = UNITS[u.def.id]
	var s: Array = strikes[n % strikes.size()]
	var move: Dictionary = MOVES[s[0]]
	var keys: Array = move.keys
	var pose := rest(u.def.id)
	for i in keys.size():
		if x < float(keys[i][0]):
			pose = FIRST + int(s[1]) + i
			break
	var flip: bool = s[2]
	return {"x": x, "pose": pose, "twist": _along(keys, 1, x) * (-1.0 if flip else 1.0) * (0.3 if u.def.id in MOUNTED else 1.0), "step": _along(keys, 2, x) * minf(1.0, float(u.get("reach", 1.0)) / 1.6),
		"flip": flip, "fx": move.fx, "left": flip != move.get("left", false)}


## The body between the pictures: from rest through the middle of each one and back, without a jump.
static func _along(keys: Array, i: int, x: float) -> float:
	var at := -BEFORE
	var was := 0.0
	var from := -BEFORE
	for k in keys:
		var to := (from + float(k[0])) / 2.0
		if x < to:
			return lerpf(was, float(k[i]), smoothstep(at, to, x))
		at = to
		was = float(k[i])
		from = float(k[0])
	return lerpf(was, 0.0, smoothstep(at, AFTER, x))


## The two boots under a body in a blow. feet = where it stands (px), ang = where it looks, r = body radius
## in px, step = how far the front one goes (S). Pushed by the crowd they step along (going), in time with
## the way it goes, and more widely when it walks on without a target.
static func feet(ci: CanvasItem, u: Dictionary, feet_at: Vector2, r: float, step: float, left: bool, going: bool, sc: float) -> void:
	if u.def.id in MOUNTED:
		return
	u.shuffle = move_toward(float(u.get("shuffle", 0.0)), 1.0 if going else 0.0, 0.15)
	var go: float = u.shuffle
	var gait := cos(TAU * (float(u.get("gait", 0.0)) - 0.125)) * (0.6 if u.tg == null else 0.3) * go
	for d in [-1.0, 1.0]:
		var front: bool = (d < 0.0) == left
		var y: float = 0.1 * r + d * gait * r - (step * sc * (1.0 - go) if front else 0.0)
		Art.draw_turned(ci, "boot", feet_at + Vector2(d * 0.42 * r, y).rotated(u.ang), r / BOOT, u.ang)


## The light of a blow, over the fighter. at = where its body is drawn, feet = where it stands (px).
static func draw(ci: CanvasItem, u: Dictionary, m: Dictionary, at: Vector2, feet: Vector2, body: float, sc: float) -> void:
	var x: float = m.x
	var ang: float = u.ang
	if x >= 0.0 and u.has("lit"):   # the light stays where the blow fell
		var back: Vector2 = (u.lit - Vector2(u.x, u.y)) * sc
		at += back
		feet += back
		ang = u.lit_ang
	match String(m.fx):
		"trail":
			var i := floori((x + 0.0925) / 0.045)
			if i >= 0 and i < 6:
				var r := clampf(float(u.get("reach", 0.0)) + 0.05, 2.0 * body, 2.8 * body)
				_cell(ci, i if u.hero else 6 + i, at, r * sc, ang, m.left)
		"poke":
			var i := floori((x + 0.0525) / 0.045)
			if i >= 0 and i < 4:
				_cell(ci, 12 + i, at, 1.3 * sc, ang)
		"wave":
			if x >= 0.0 and x < 0.25:
				_cell(ci, 16 + int(x * 20.0), at, 1.65 * sc, ang)
		"ground":
			if x >= 0.0 and x < SHOWN:
				var spot := feet + Vector2.UP.rotated(ang) * (float(u.get("reach", 1.0)) - 0.5 * float(u.get("foe_r", 0.5))) * sc
				if u.hero:
					_cell(ci, 26 + int(x / SHOWN * 6.0), spot, 1.8 * sc, 0.0)
				else:
					_cell(ci, 21 + int(x / SHOWN * 5.0), spot, 1.1 * sc, 0.0)


static func _cell(ci: CanvasItem, i: int, at: Vector2, r: float, ang: float, flip := false) -> void:
	var half := r * CELL / PX / 2.0
	ci.draw_set_transform(at, ang, Vector2(-1.0 if flip else 1.0, 1.0))
	ci.draw_texture_rect_region(TEX, Rect2(-half, -half, half * 2.0, half * 2.0), Rect2(i % 8 * CELL, i / 8 * CELL, CELL, CELL))
	ci.draw_set_transform(Vector2.ZERO)


## A blow shakes the orc for a moment (only the picture); not again before the last push is over.
static func jolt(tg: Dictionary, from: Vector2, time: float) -> void:
	if not tg.has("def") or tg.has("boss") or time - float(tg.get("jolt_t", -9.0)) < 0.35:
		return
	tg.jolt_t = time
	tg.jolt = (Vector2(tg.x, tg.y) - from).normalized() * 0.08 * minf(1.0, 0.5 / maxf(0.3, float(tg.def.r)))


static func jolted(u: Dictionary, time: float) -> Vector2:
	var k := (time - float(u.get("jolt_t", -9.0))) / JOLT
	return u.jolt * sin(PI * k) if k > 0.0 and k < 1.0 else Vector2.ZERO
