class_name UnitIcon
extends Control
## Draws one troop, hero, tower or orc (Art) centred in the control, scaled to fit.

var def: Dictionary = {}
var tower := false
var hero := false
var team := 1
var locked := false


static func make(d: Dictionary, px: float, is_tower := false, is_hero := false) -> UnitIcon:
	var i := UnitIcon.new()
	i.def = d
	i.tower = is_tower
	i.hero = is_hero
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	if def.is_empty():
		return
	draw_circle(size / 2, min(size.x, size.y) * 0.48, Color(0.12, 0.13, 0.15))
	# fit: unit drawings reach about 2.5 r forward, towers about 1.3 r
	var reach := 1.4 if tower else 2.6
	var sc: float = min(size.x, size.y) / (2.0 * reach * float(def.r))
	var c := size / 2
	if tower:
		Art.draw_tower(self, def, c, sc)
	else:
		Art.draw_unit(self, def, team, c + Vector2(0, float(def.r) * sc * 0.5), sc, hero)
	if locked:
		draw_circle(size / 2, min(size.x, size.y) * 0.48, Color(0, 0, 0, 0.55))
