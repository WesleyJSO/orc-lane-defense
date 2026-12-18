class_name Art
extends RefCounted
## Simple procedural visuals seen from ABOVE (top-down lane). Every troop, hero, orc and tower
## has its own look: body circle (shoulders), head, headgear colour and a weapon pointing
## forward (up the lane for troops, down for orcs). Used by the battle view and UI icons.

const INK := Color(0.86, 0.88, 0.9)       # troop shoulders
const SKIN := Color(0.95, 0.82, 0.68)
const ORC := Color(0.42, 0.68, 0.3)       # orc skin, bright enough to read on the grey lane
const ORC_DARK := Color(0.3, 0.52, 0.22)
const ORC_EYE := Color(1.0, 0.2, 0.12)
const GOLD := Color(0.95, 0.75, 0.2)
const WOOD := Color(0.62, 0.43, 0.25)
const STEEL := Color(0.8, 0.82, 0.86)
const EDGE := Color(0.08, 0.09, 0.1)

# accent colour per id (headgear / cloth / cape)
const ACCENT := {
	"militia": Color(0.62, 0.45, 0.3), "archer": Color(0.35, 0.65, 0.35), "spearman": Color(0.7, 0.72, 0.76),
	"slinger": Color(0.85, 0.65, 0.3), "swordsman": Color(0.4, 0.55, 0.85), "shield": Color(0.55, 0.6, 0.72),
	"crossbow": Color(0.6, 0.42, 0.65), "berserker": Color(0.85, 0.3, 0.25), "mage": Color(0.35, 0.45, 0.95),
	"knight": Color(0.95, 0.85, 0.4),
	"captain": Color(0.85, 0.2, 0.2), "ranger": Color(0.25, 0.6, 0.3), "chaplain": Color(0.96, 0.96, 0.9),
	"warlord": Color(0.6, 0.25, 0.2), "sharpshooter": Color(0.5, 0.38, 0.25), "sage": Color(0.6, 0.35, 0.85),
	"champion": Color(0.95, 0.8, 0.25), "stormcaller": Color(0.3, 0.6, 1.0), "oracle": Color(0.3, 0.9, 0.9),
	"grunt": Color(0.5, 0.35, 0.2), "orc_archer": Color(0.4, 0.3, 0.2), "brute": Color(0.35, 0.3, 0.3),
	"warboss": Color(0.8, 0.15, 0.1),
}


## Draw a unit whose ground centre is c (screen px). team > 0 = player (faces up), < 0 = orc (faces down).
static func draw_unit(ci: CanvasItem, def: Dictionary, team: int, c: Vector2, sc: float, hero: bool) -> void:
	var id: String = def.id
	var orc := team < 0
	var fw := Vector2(0, 1) if orc else Vector2(0, -1)   # forward
	var sd := Vector2(-fw.y, fw.x)                        # weapon side
	var r: float = float(def.r) * sc
	var acc: Color = ACCENT.get(id, GOLD)
	var body: Color = INK
	if orc:
		body = ORC_DARK if id in ["brute", "warboss"] else ORC
	var lw: float = max(1.5, r * 0.22)

	if id == "knight":  # horse, long along the lane
		_ellipse(ci, c + fw * r * 0.1, Vector2(r * 0.55, r * 1.2), Color(0.55, 0.45, 0.38))
		ci.draw_circle(c + fw * r * 1.15, r * 0.3, Color(0.5, 0.4, 0.33))
		ci.draw_rect(Rect2(c - Vector2(r * 0.5, r * 0.3), Vector2(r, r * 0.6)), acc)
	if hero:  # cape behind
		_ellipse(ci, c - fw * r * 0.35, Vector2(r * 0.95, r * 0.6), acc.darkened(0.15))
	# shoulders / body
	var br := r * (0.95 if id in ["brute", "warboss", "berserker", "warlord", "champion", "shield"] else 0.78)
	if id in ["mage", "chaplain", "sage", "oracle", "stormcaller"]:
		ci.draw_circle(c, br, acc if id != "stormcaller" else body)  # robe
	else:
		_ellipse(ci, c, Vector2(br, br * 0.7), body)
	ci.draw_arc(c, br, 0, TAU, 14, EDGE, 1.0)
	_weapon(ci, id, c, fw, sd, r, lw, acc)
	# head
	var hr := r * 0.42
	var head := c + fw * r * 0.05
	ci.draw_circle(head, hr, ORC if orc else SKIN)
	_headgear(ci, id, head, hr, fw, sd, acc)
	if orc:
		ci.draw_circle(head + fw * hr * 0.55 + sd * hr * 0.35, max(1.2, hr * 0.22), ORC_EYE)
		ci.draw_circle(head + fw * hr * 0.55 - sd * hr * 0.35, max(1.2, hr * 0.22), ORC_EYE)
	if hero:
		ci.draw_arc(c, br + 2.0, 0, TAU, 16, GOLD, 1.5)


static func _ellipse(ci: CanvasItem, c: Vector2, rad: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(c + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	ci.draw_colored_polygon(pts, col)


static func _headgear(ci: CanvasItem, id: String, head: Vector2, hr: float, fw: Vector2, sd: Vector2, acc: Color) -> void:
	match id:
		"archer", "ranger":  # hood with a point at the back
			ci.draw_colored_polygon(PackedVector2Array([head + sd * hr, head - fw * hr * 1.7, head - sd * hr, head + fw * hr * 0.2]), acc)
		"spearman", "swordsman", "shield", "crossbow", "stormcaller":  # helmet
			ci.draw_circle(head, hr * 0.95, acc)
			ci.draw_line(head - fw * hr * 0.9, head + fw * hr * 0.9, acc.darkened(0.3), max(1.0, hr * 0.25))
		"slinger", "berserker":  # headband / war paint
			ci.draw_arc(head, hr * 0.8, 0, TAU, 12, acc, max(1.2, hr * 0.35))
		"mage", "sage", "sharpshooter":  # wide-brim hat
			ci.draw_circle(head, hr * 1.45, acc.darkened(0.2))
			ci.draw_circle(head, hr * 0.7, acc)
		"knight", "captain":  # helmet + plume
			ci.draw_circle(head, hr * 0.95, STEEL)
			ci.draw_line(head, head - fw * hr * 1.6, acc, max(2.0, hr * 0.5))
		"warlord", "warboss":  # horns sideways
			ci.draw_circle(head, hr * 0.9, acc)
			ci.draw_line(head + sd * hr * 0.8, head + sd * hr * 1.7 + fw * hr * 0.6, Color(0.92, 0.9, 0.8), max(1.5, hr * 0.35))
			ci.draw_line(head - sd * hr * 0.8, head - sd * hr * 1.7 + fw * hr * 0.6, Color(0.92, 0.9, 0.8), max(1.5, hr * 0.35))
		"champion":  # crown
			ci.draw_arc(head, hr * 0.8, 0, TAU, 10, GOLD, max(2.0, hr * 0.45))
		"chaplain", "oracle":  # halo
			ci.draw_arc(head, hr * 1.35, 0, TAU, 14, GOLD if id == "chaplain" else acc, max(1.2, hr * 0.25))
		"brute":  # tusks
			ci.draw_line(head + fw * hr * 0.8 + sd * hr * 0.4, head + fw * hr * 1.3 + sd * hr * 0.4, Color.WHITE, 1.5)
			ci.draw_line(head + fw * hr * 0.8 - sd * hr * 0.4, head + fw * hr * 1.3 - sd * hr * 0.4, Color.WHITE, 1.5)


## Weapons point forward; held on the weapon side (sd).
static func _weapon(ci: CanvasItem, id: String, c: Vector2, fw: Vector2, sd: Vector2, r: float, lw: float, acc: Color) -> void:
	var hand := c + sd * r * 0.75 + fw * r * 0.2
	var off := c - sd * r * 0.75 + fw * r * 0.2
	match id:
		"militia", "grunt":  # club
			ci.draw_line(hand, hand + fw * r * 0.9, WOOD, lw * 1.6)
		"brute":
			ci.draw_line(hand, hand + fw * r * 1.1, WOOD, lw * 1.4)
			ci.draw_circle(hand + fw * r * 1.1, lw * 1.5, WOOD.darkened(0.25))
		"archer", "ranger", "orc_archer":  # bow across the front
			var bc := c + fw * r * 0.45
			var a0 := fw.angle() - 1.2
			ci.draw_arc(bc, r * 0.75, a0, a0 + 2.4, 10, WOOD, lw)
			ci.draw_line(bc + Vector2.from_angle(a0) * r * 0.75, bc + Vector2.from_angle(a0 + 2.4) * r * 0.75, Color(0.95, 0.95, 0.95, 0.7), 1.0)
		"spearman":
			ci.draw_line(hand - fw * r * 0.4, hand + fw * r * 1.8, WOOD, lw)
			ci.draw_colored_polygon(PackedVector2Array([hand + fw * r * 1.8 + sd * lw, hand + fw * r * 1.8 - sd * lw, hand + fw * r * 2.2]), STEEL)
		"slinger":
			ci.draw_line(hand, hand + fw * r * 0.6 + sd * r * 0.4, Color(0.85, 0.75, 0.55), 1.2)
			ci.draw_circle(hand + fw * r * 0.6 + sd * r * 0.4, lw * 1.1, Color(0.6, 0.6, 0.62))
		"swordsman", "captain":
			ci.draw_line(hand, hand + fw * r * 1.1, STEEL, lw * 1.1)
			ci.draw_line(hand + sd * r * 0.2, hand - sd * r * 0.2, GOLD, lw * 0.8)
			if id == "swordsman":
				ci.draw_circle(off + fw * r * 0.1, r * 0.35, acc)
		"shield":  # big shield across the front
			var s0 := c + fw * r * 0.75
			ci.draw_line(s0 + sd * r * 0.85, s0 - sd * r * 0.85, acc, r * 0.4)
		"crossbow", "sharpshooter":
			ci.draw_line(hand - fw * r * 0.2, hand + fw * r * 1.0, WOOD, lw * 1.2)
			ci.draw_line(hand + fw * r * 0.8 + sd * r * 0.45, hand + fw * r * 0.8 - sd * r * 0.45, STEEL, lw * 0.9)
		"berserker":  # two axes
			for k in [1.0, -1.0]:
				var p: Vector2 = c + sd * r * 0.75 * k + fw * r * 0.2
				ci.draw_line(p, p + fw * r * 0.9, WOOD, lw)
				ci.draw_colored_polygon(PackedVector2Array([p + fw * r * 0.9, p + fw * r * 0.6 + sd * r * 0.45 * k, p + fw * r * 1.05 + sd * r * 0.4 * k]), STEEL)
		"warlord", "warboss":  # big axe
			ci.draw_line(hand - fw * r * 0.3, hand + fw * r * 1.3, WOOD, lw * 1.2)
			ci.draw_colored_polygon(PackedVector2Array([hand + fw * r * 1.3, hand + fw * r * 0.8 + sd * r * 0.6, hand + fw * r * 1.5 + sd * r * 0.55]), STEEL)
		"mage", "sage", "stormcaller", "chaplain", "oracle":  # staff with a tip
			ci.draw_line(hand - fw * r * 0.3, hand + fw * r * 1.0, WOOD, lw)
			var tip := hand + fw * r * 1.1
			match id:
				"chaplain":
					ci.draw_line(tip + sd * r * 0.3, tip - sd * r * 0.3, GOLD, lw)
					ci.draw_line(tip + fw * r * 0.35, tip - fw * r * 0.15, GOLD, lw)
				"stormcaller":
					ci.draw_polyline(PackedVector2Array([tip - sd * r * 0.3, tip + fw * r * 0.2 + sd * r * 0.15, tip + fw * r * 0.25 - sd * r * 0.15, tip + fw * r * 0.6 + sd * r * 0.2]), Color(1, 0.95, 0.3), lw)
				_:
					ci.draw_circle(tip, r * 0.25, acc.lightened(0.35))
		"knight":  # lance
			ci.draw_line(hand - fw * r * 0.5, hand + fw * r * 2.4, WOOD.lightened(0.2), lw * 1.2)
		"champion":  # great sword
			ci.draw_line(hand, hand + fw * r * 1.6, STEEL, lw * 1.5)
			ci.draw_line(hand + sd * r * 0.3, hand - sd * r * 0.3, GOLD, lw)
		_:
			ci.draw_line(hand, hand + fw * r * 0.8, INK, lw)


## Draw a tower seen from above, centred on p (screen px).
static func draw_tower(ci: CanvasItem, def: Dictionary, p: Vector2, sc: float) -> void:
	var id: String = def.id
	var r := float(def.r) * sc
	var stone := Color(0.55, 0.57, 0.6)
	match id:
		"arrow":  # square wooden tower with corner posts
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), WOOD)
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				ci.draw_rect(Rect2(p + d * r * 0.8 - Vector2(r, r) * 0.15, Vector2(r, r) * 0.3), WOOD.darkened(0.35))
			ci.draw_circle(p, r * 0.25, Color(0.85, 0.25, 0.2))
		"spike":  # ring of spikes
			ci.draw_circle(p, r * 0.55, WOOD)
			for i in 8:
				var dir := Vector2.from_angle(TAU * i / 8.0)
				ci.draw_colored_polygon(PackedVector2Array([p + dir.rotated(0.3) * r * 0.5, p + dir.rotated(-0.3) * r * 0.5, p + dir * r * 1.05]), STEEL)
		"drum":
			ci.draw_circle(p, r * 0.85, Color(0.95, 0.9, 0.8))
			ci.draw_circle(p, r * 0.7, Color(0.78, 0.3, 0.25))
			ci.draw_line(p + Vector2(-r, -r) * 0.5, p + Vector2(-r, -r) * 0.15, WOOD, 3)
			ci.draw_line(p + Vector2(r, -r) * 0.5, p + Vector2(r, -r) * 0.15, WOOD, 3)
		"ballista":
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.75, Vector2(r, r) * 1.5), stone)
			ci.draw_arc(p + Vector2(0, r * 0.2), r * 0.85, PI * 1.15, PI * 1.85, 10, WOOD, 4)
			ci.draw_line(p + Vector2(0, r * 0.4), p + Vector2(0, -r * 1.0), STEEL, 3)
		"catapult":
			ci.draw_rect(Rect2(p - Vector2(r * 0.6, r * 0.85), Vector2(r * 1.2, r * 1.7)), WOOD.darkened(0.2))
			ci.draw_line(p + Vector2(0, r * 0.5), p + Vector2(0, -r * 0.8), WOOD, 4)
			ci.draw_circle(p + Vector2(0, -r * 0.85), r * 0.28, Color(0.45, 0.45, 0.47))
		"frost":  # hexagon crystal
			var pts := PackedVector2Array()
			for i in 6:
				pts.append(p + Vector2.from_angle(TAU * i / 6.0) * r * 0.95)
			ci.draw_colored_polygon(pts, Color(0.6, 0.85, 1.0))
			ci.draw_circle(p, r * 0.4, Color(0.88, 0.97, 1.0))
		"cannon":
			ci.draw_circle(p, r * 0.85, stone.darkened(0.2))
			ci.draw_line(p, p + Vector2(0, -r * 1.25), Color(0.18, 0.18, 0.2), r * 0.4)
			ci.draw_circle(p, r * 0.35, Color(0.25, 0.25, 0.27))
		"fire":
			ci.draw_circle(p, r * 0.85, Color(0.3, 0.3, 0.32))
			ci.draw_circle(p, r * 0.62, Color(1.0, 0.5, 0.12))
			ci.draw_circle(p, r * 0.32, Color(1.0, 0.9, 0.3))
		"lightning":
			ci.draw_circle(p, r * 0.8, stone)
			ci.draw_circle(p, r * 0.3, STEEL)
			ci.draw_polyline(PackedVector2Array([p + Vector2(-r * 0.3, -r * 0.7), p + Vector2(r * 0.15, -r * 0.1), p + Vector2(-r * 0.15, r * 0.05), p + Vector2(r * 0.3, r * 0.7)]), Color(1, 0.95, 0.3), 3)
		_:
			ci.draw_circle(p, r * 0.8, stone)
	ci.draw_arc(p, r, 0, TAU, 20, EDGE, 1.5)
