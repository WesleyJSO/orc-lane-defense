class_name UnitIcon
extends Control
## A framed picture of one troop, hero or tower. Troops: frame and background change with the stage
## (diamond rank / 10). Heroes: the colour is always the rarity's (tier), each star only adds a detail,
## so a rarer hero always looks rarer (Wesley, 2026-12-24). Towers: the colour of their tier.

# rim, light side of the rim, background, gem
const TIERS := [
	[Color("747c86"), Color("a9b3bd"), Color("4a5058"), Color("dfe6ec")],
	[Color("8f99a4"), Color("c3ccd5"), Color("5f6871"), Color("dfe6ec")],
	[Color("9a7fe6"), Color("cfc0ff"), Color("5f4d99"), Color("f1eaff")],
	[Color("f0b03a"), Color("ffe59a"), Color("a87420"), Color("ff6a55")],
]
const TROOP := [   # stages 1-5: bronze, silver, blue, purple, gold
	[Color("b87b48"), Color("e0aa76"), Color("51483f"), Color("e9dcff")],
	[Color("a3adb8"), Color("eef2f6"), Color("4f5a68"), Color("e9dcff")],
	[Color("3f86e8"), Color("9ccaff"), Color("2b4a7d"), Color("e9dcff")],
	[Color("a678f0"), Color("d9c2ff"), Color("4d3f74"), Color("e9dcff")],
	[Color("f0b03a"), Color("ffe59a"), Color("7a5520"), Color("ff6a55")],
]
const HERO_RAYS := [0.0, 0.0, 0.1, 0.2]     # by tier
const HERO_GLOW := [0.0, 0.0, 0.07, 0.13]   # by tier, at five stars
const TROOP_RAYS := [0.0, 0.0, 0.0, 0.1, 0.1, 0.2]   # by stage

var def: Dictionary = {}
var tower := false
var hero := false
var locked := false
var show_role := true   # attack type in the bottom-left corner (Wesley approved the picture, 2026-12-23)

const ROLE := {"m": "melee", "r": "ranged", "s": "support"}
const ROLE_K := 0.32   # role icon size, share of the picture


static func make(d: Dictionary, px: float, is_tower := false, is_hero := false) -> UnitIcon:
	var i := UnitIcon.new()
	i.def = d
	i.tower = is_tower
	i.hero = is_hero
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return i


## A new diamond rank or star can change the picture while it is on screen.
var _stage := 0
var hold := -1   # >= 0: keeps showing this look (a new star shows the next one at the right moment)


func _ready() -> void:
	var game := get_node_or_null("/root/Game")
	if game != null and not def.is_empty():
		game.changed.connect(func():
			if Art.stage_of(def.id) != _stage:
				queue_redraw())


func _draw() -> void:
	if def.is_empty():
		return
	var s: float = min(size.x, size.y)
	var r := Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s))
	_stage = 0 if tower else hold if hold >= 0 else Art.stage_of(def.id)
	_frame(r, s)
	Art.draw_fitted(self, def.id, r.grow(-s * 0.11), Color.WHITE, hold)
	if _stage >= 4:
		var gem: Color = _colors()[3]
		_gem(Vector2(r.get_center().x, r.position.y + s * 0.045), s * 0.065, gem)
		if _stage == 5:
			_gem(Vector2(r.get_center().x, r.end.y - s * 0.045), s * 0.065, gem)
	var role := role_id()
	if show_role and role != "" and s >= 60.0:
		var k := s * ROLE_K
		draw_role(self, role, Rect2(r.position + Vector2(s * 0.05, s - k - s * 0.05), Vector2(k, k)))
	if locked:
		draw_style_box(_round(Color(0.05, 0.06, 0.07, 0.6), s * 0.1), r)
		var k := s * 0.36
		draw_texture_rect(Art.icon("lock"), Rect2(r.end - Vector2(k, k) * 1.12, Vector2(k, k)), false)


func _colors() -> Array:
	if tower or hero:
		return TIERS[clampi(int(def.get("tier", 0)), 0, 3)]
	return TIERS[0] if _stage == 0 else TROOP[_stage - 1]


func _round(c: Color, radius: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(int(radius))
	return b


## The frame: ink edge, rim, background; stage 1 a light side on the rim, 2 rivets, 3 corners, 4 a gem
## on top, 5 a second gem and a glow.
func _frame(r: Rect2, s: float) -> void:
	var c := _colors()
	var tier := clampi(int(def.get("tier", 0)), 0, 3)
	var rays: float = HERO_RAYS[tier] if hero else TROOP_RAYS[_stage]
	var glow: float = 0.0 if _stage < 5 else (HERO_GLOW[tier] if hero else 0.12)
	var ink := _round(Art.INK, s * 0.1)
	if glow > 0.0:
		ink.shadow_color = Color(c[0], 0.55)
		ink.shadow_size = int(s * glow)
	draw_style_box(ink, r)
	var e := maxf(2.0, s * 0.035)
	var rim := r.grow(-e)
	draw_style_box(_round(c[0], s * 0.075), rim)
	var w := e
	if _stage > 0:
		w = maxf(2.5, s * 0.045)
		var k := s * 0.075
		var p := rim.position
		var q := rim.end
		# upper left half of the rim is lit
		draw_colored_polygon(PackedVector2Array([Vector2(p.x, q.y - k), Vector2(p.x, p.y + k), p + Vector2(k, k) * 0.3, Vector2(p.x + k, p.y), Vector2(q.x - k, p.y)]), c[1])
	var inner := rim.grow(-w)
	if _stage > 0:
		draw_style_box(_round(Art.INK, s * 0.06), inner.grow(maxf(1.0, s * 0.012)))
	draw_style_box(_round(c[2], s * 0.05), inner)
	if rays > 0.0:
		_rays(inner.grow(-s * 0.012), 12 if rays > 0.15 else 8, Color(c[1], rays))
	var corners := [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [r.end, -1, -1], [Vector2(r.position.x, r.end.y), 1, -1]]
	for o in corners:
		var at: Vector2 = o[0]
		var d := Vector2(o[1], o[2])
		if _stage == 2:
			draw_circle(at + d * s * 0.085, s * 0.045, Art.INK)
			draw_circle(at + d * s * 0.085, s * 0.028, c[1])
		elif _stage >= 3:
			var l: float = s * [0.17, 0.2, 0.22][_stage - 3]
			var a := e + s * 0.022   # cut so that it follows the round corner
			var pts := PackedVector2Array()
			for z in [Vector2(a, e), Vector2(l, e), Vector2(l - s * 0.05, s * 0.1), Vector2(s * 0.1, s * 0.1), Vector2(s * 0.1, l - s * 0.05), Vector2(e, l), Vector2(e, a)]:
				pts.append(at + d * z)
			draw_colored_polygon(pts, c[1])
			for i in range(1, 5):
				draw_line(pts[i], pts[i + 1], Art.INK, maxf(1.0, s * 0.018), true)


## Light rays from the middle to the edges of a square.
func _rays(r: Rect2, n: int, col: Color) -> void:
	var m := r.get_center()
	var h := r.size.x / 2.0
	for i in n:
		var pts := PackedVector2Array([m])
		var a0 := (i - 0.25) * TAU / n
		var a1 := (i + 0.25) * TAU / n
		var edge := func(a: float) -> Vector2:
			var v := Vector2.from_angle(a)
			return m + v * h / maxf(absf(v.x), absf(v.y))
		pts.append(edge.call(a0))
		for q in 4:   # a corner of the square between the two edges of the ray
			var ca := PI / 4.0 + q * PI / 2.0
			for t in [ca - TAU, ca]:
				if t > a0 + 0.001 and t < a1 - 0.001:
					pts.append(edge.call(t))
		pts.append(edge.call(a1))
		draw_colored_polygon(pts, col)


func _gem(c: Vector2, r: float, col: Color) -> void:
	for k in [[r * 1.35, Art.INK], [r, col]]:
		var q: float = k[0]
		draw_colored_polygon(PackedVector2Array([c - Vector2(0, q), c + Vector2(q * 0.8, 0), c + Vector2(0, q), c - Vector2(q * 0.8, 0)]), k[1])


## The attack type over a unit's picture: no plate behind it, only a thin dark outline, so the unit stays in view.
static func draw_role(on: CanvasItem, role: String, r: Rect2) -> void:
	var tex := Art.icon(role)
	var o := maxf(1.5, r.size.x * 0.044)
	for d in [Vector2(-o, 0), Vector2(o, 0), Vector2(0, -o), Vector2(0, o), Vector2(-o, -o), Vector2(o, o), Vector2(-o, o), Vector2(o, -o)]:
		on.draw_texture_rect(tex, Rect2(r.position + d, r.size), false, Art.INK)
	on.draw_texture_rect(tex, r, false)


func role_id() -> String:
	return str(ROLE.get(str(def.get("role", "")), ""))


## Where the role icon sits, for a tap target that shows its name.
func role_rect() -> Rect2:
	var s: float = minf(custom_minimum_size.x, custom_minimum_size.y)
	var k := s * ROLE_K
	return Rect2(Vector2(s * 0.05, s - k - s * 0.05), Vector2(k, k))
