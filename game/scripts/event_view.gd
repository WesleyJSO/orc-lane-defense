class_name EventView
extends BattleView
## Draws the castle event (Events.sim): the road, the wall with its tower pads and gate, the
## gate's health, event towers and heroes, orcs. Events runs the sim (it keeps going in the main game).


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_ground()


func _process(_delta: float) -> void:
	sim = Events.sim
	_sync_ground()
	queue_redraw()


func look() -> String:
	return force_look if force_look != "" else Looks.for_event(str(Events.st.get("type", "")))


func wall_row() -> float:
	return float(sim.cc.gate_y) + 0.4


## The big wooden gate and the empty tower pads on the wall.
func draw_wall_extra(l: Control) -> void:
	var c: Dictionary = sim.cc
	var wall := wall_row()
	var g := Rect2(to_screen(sim.W / 2.0 - 2.0, wall - 0.5), Vector2(4.0, 3.6) * sc)
	l.draw_rect(g, Art.INK)
	for i in 5:
		l.draw_rect(Rect2(g.position + Vector2(0.2 + i * 0.74, 0.2) * sc, Vector2(0.64, 3.2) * sc), Color("8a6a4b"))
	for y in [0.7, 2.4]:
		l.draw_rect(Rect2(g.position + Vector2(0.2, y) * sc, Vector2(3.6, 0.35) * sc), Color("5a6069"))
	for i in range(sim.towers.size(), c.pads.size()):
		var p: Array = c.pads[i]
		Art.draw_prop(l, "emptypad", to_screen(float(p[0]), float(p[1])), 0.95 * sc)


func _draw() -> void:
	super()
	if sim == null:
		return
	# the gate's health
	var hb := Rect2(to_screen(0.4, sim.H - 1.2), Vector2(sim.W - 0.8, 0.55) * sc)
	draw_rect(hb.grow(2.0), Art.INK)
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * clampf(sim.gate_hp / maxf(1.0, sim.gate_max), 0.0, 1.0), hb.size.y)), Art.HP_TROOP)


## Fill the width; when the view is short the top of the field (where orcs come in) is cut off.
func _layout() -> void:
	sc = size.x / sim.W
	origin = Vector2(0, minf(0.0, size.y - sim.H * sc))
