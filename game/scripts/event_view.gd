class_name EventView
extends BattleView
## Draws the castle event (Events.sim): the whole road from the orc gate to the wall with its tower
## pads and gate, event towers and heroes, orcs. Events runs the sim (it keeps going in the main game).

const ROWS := 34.0     # rows of the field in view: from the orc gate to the foot of the wall

var top := 0.0         # px kept free above the orc gate for the title


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_ground()


func _process(delta: float) -> void:
	if sim != Events.sim:
		fx.clear()
	sim = Events.sim
	_sync_ground()
	if sim != null:
		fx.sync(sim, delta)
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
	# every wall spot without a tower (the player picks the spot, so built ones can be anywhere)
	var used := {}
	for i in sim.towers.size():
		used[int(sim.tower_pads[i]) if i < sim.tower_pads.size() else i] = true
	for i in c.pads.size():
		if used.has(i):
			continue
		var p: Array = c.pads[i]
		Art.draw_prop(l, "emptypad", to_screen(float(p[0]), float(p[1])), 0.95 * sc)


## The whole road fits below the title; trees fill the sides.
func _layout() -> void:
	sc = minf(size.x / sim.W, size.y / ROWS)  # the orc gate sits at the top edge, under the title
	origin = Vector2((size.x - sim.W * sc) / 2.0, size.y - ROWS * sc)
