class_name EventView
extends BattleView
## Draws the castle event (Events.sim): the road, the wall with its tower pads and gate, the
## gate's health, event towers and heroes, orcs. Events runs the sim (it keeps going in the main game).

const WALL := Color(0.42, 0.44, 0.47)
const WALL_TOP := Color(0.5, 0.52, 0.55)
const GATE := Color(0.16, 0.17, 0.18)
const PAD := Color(0.6, 0.62, 0.65, 0.5)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	sim = Events.sim
	queue_redraw()


func _draw() -> void:
	if sim == null:
		draw_rect(Rect2(Vector2.ZERO, size), HIGH)
		return
	_layout()
	draw_rect(Rect2(Vector2.ZERO, size), HIGH)
	var c: Dictionary = sim.cc
	var wall_y := float(c.gate_y) + 0.4
	for y in int(ceil(wall_y)):
		var r: Array = sim.row(y)
		draw_rect(Rect2(to_screen(r[0], y), Vector2((r[1] - r[0]) * sc, sc + 1)), LOW)
		draw_rect(Rect2(to_screen(r[0] - 0.15, y), Vector2(0.15 * sc, sc + 1)), EDGE)
		draw_rect(Rect2(to_screen(r[1], y), Vector2(0.15 * sc, sc + 1)), EDGE)
	draw_rect(Rect2(to_screen(0, 0), Vector2(sim.W * sc, 3 * sc)), Color(0.91, 0.15, 0.1, 0.12))
	# the wall: battlements, the gate in the middle, the gate's health below
	draw_rect(Rect2(to_screen(0, wall_y), Vector2(sim.W * sc, (sim.H - wall_y) * sc)), WALL)
	var x := 0.2
	while x < sim.W:
		draw_rect(Rect2(to_screen(x, wall_y - 0.5), Vector2(0.6 * sc, 0.5 * sc)), WALL_TOP)
		x += 1.2
	var gw := 2.6
	var g0 := to_screen(sim.W / 2.0 - gw / 2.0, wall_y + 0.2)
	draw_rect(Rect2(g0, Vector2(gw * sc, 2.4 * sc)), GATE)
	draw_circle(g0 + Vector2(gw * sc / 2.0, 0), gw * sc / 2.0, GATE)
	var hb := to_screen(0.4, sim.H - 1.2)
	var hw := (sim.W - 0.8) * sc
	draw_rect(Rect2(hb, Vector2(hw, 0.5 * sc)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(hb, Vector2(hw * clampf(sim.gate_hp / maxf(1.0, sim.gate_max), 0.0, 1.0), 0.5 * sc)), Color(0.37, 0.75, 0.45))
	# empty pads
	for i in range(sim.towers.size(), c.pads.size()):
		var p: Array = c.pads[i]
		var pc := to_screen(float(p[0]), float(p[1]))
		var s := 1.4 * sc
		draw_rect(Rect2(pc - Vector2(s, s) / 2.0, Vector2(s, s)), PAD, false, 2.0)
	var items: Array = sim.units.duplicate()
	for t in sim.towers:
		items.append(t)
	items.sort_custom(func(a, b): return a.y < b.y)
	for u in items:
		if u.has("team"):
			_draw_unit(u)
		else:
			_draw_tower(u)
	if Game.debug_lines:
		_draw_debug()


## Fill the width; when the view is short the top of the field (where orcs come in) is cut off.
func _layout() -> void:
	sc = size.x / sim.W
	origin = Vector2(0, minf(0.0, size.y - sim.H * sc))
