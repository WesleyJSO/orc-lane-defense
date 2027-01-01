class_name HeroStar
extends Control
## A hero star (bought with Hero Sigils): bright gold when earned, a dark outline when not.
## Drawn on its own so it never looks like the Glory icon (an orange star that is spent).

var on := false


static func make(is_on: bool, px: float) -> HeroStar:
	var s := HeroStar.new()
	s.on = is_on
	s.custom_minimum_size = Vector2(px, px)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _draw() -> void:
	draw_star(self, size / 2.0, minf(size.x, size.y), on)


## Also for the celebration of a new star (star_party.gd).
static func draw_star(ci: CanvasItem, c: Vector2, px: float, is_on: bool, a := 1.0) -> void:
	if a <= 0.0:
		return
	var r := px * 0.48
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.45))
	if is_on:
		ci.draw_colored_polygon(pts, Color("ffd84a", a))
		var shine := PackedVector2Array()
		for p in pts:
			shine.append(c + (p - c) * 0.45 + Vector2(-r * 0.08, -r * 0.1))
		ci.draw_colored_polygon(shine, Color("fff3b0", a))
	else:
		ci.draw_colored_polygon(pts, Color("2b3037", a))
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, Color(Art.INK if is_on else Color("59616b"), a), maxf(2.0, r * 0.12), true)
