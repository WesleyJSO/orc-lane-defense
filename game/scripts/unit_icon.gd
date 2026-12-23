class_name UnitIcon
extends Control
## A framed picture of one troop, hero or tower; the frame colour shows the tier (heroes, towers).

const FRAMES := {
	0: [Color("4a5058"), Color("747c86")],
	1: [Color("5f6871"), Color("a9b3bd")],
	2: [Color("6d5ba6"), Color("b3a0f2")],
	3: [Color("a87420"), Color("f0b03a")],
}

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


func _draw() -> void:
	if def.is_empty():
		return
	var s: float = min(size.x, size.y)
	var r := Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s))
	var f: Array = FRAMES[clampi(int(def.get("tier", 0)), 0, 3) if tower or hero else 0]
	var box := StyleBoxFlat.new()
	box.bg_color = f[0]
	box.set_corner_radius_all(int(s * 0.1))
	box.set_border_width_all(maxi(2, int(s * 0.035)))
	box.border_color = Art.INK
	draw_style_box(box, r)
	var rim := box.duplicate()
	rim.draw_center = false
	rim.border_color = f[1]
	draw_style_box(rim, r.grow(-maxf(2.0, s * 0.035)))
	Art.draw_fitted(self, def.id, r.grow(-s * 0.11))
	var role := role_id()
	if show_role and role != "" and s >= 60.0:
		# no plate behind it, only a thin dark outline, so the unit stays in view
		var k := s * ROLE_K
		var rr := Rect2(r.position + Vector2(s * 0.05, s - k - s * 0.05), Vector2(k, k))
		var tex := Art.icon(role)
		var o := maxf(1.5, s * 0.014)
		for d in [Vector2(-o, 0), Vector2(o, 0), Vector2(0, -o), Vector2(0, o), Vector2(-o, -o), Vector2(o, o), Vector2(-o, o), Vector2(o, -o)]:
			draw_texture_rect(tex, Rect2(rr.position + d, rr.size), false, Art.INK)
		draw_texture_rect(tex, rr, false)
	if locked:
		box.bg_color = Color(0.05, 0.06, 0.07, 0.6)
		draw_style_box(box, r)
		var k := s * 0.36
		draw_texture_rect(Art.icon("lock"), Rect2(r.end - Vector2(k, k) * 1.12, Vector2(k, k)), false)


func role_id() -> String:
	return str(ROLE.get(str(def.get("role", "")), ""))


## Where the role icon sits, for a tap target that shows its name.
func role_rect() -> Rect2:
	var s: float = minf(custom_minimum_size.x, custom_minimum_size.y)
	var k := s * ROLE_K
	return Rect2(Vector2(s * 0.05, s - k - s * 0.05), Vector2(k, k))
