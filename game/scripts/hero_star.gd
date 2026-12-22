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
	var c := size / 2.0
	var r: float = minf(size.x, size.y) * 0.48
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
	if on:
		draw_colored_polygon(pts, Color("ffd84a"))
		var shine := PackedVector2Array()
		for p in pts:
			shine.append(c + (p - c) * 0.45 + Vector2(-r * 0.08, -r * 0.1))
		draw_colored_polygon(shine, Color("fff3b0"))
	else:
		draw_colored_polygon(pts, Color("2b3037"))
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, Art.INK if on else Color("59616b"), maxf(2.0, r * 0.12), true)
