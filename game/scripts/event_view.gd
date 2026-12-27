class_name EventView
extends BattleView
## Draws the castle event (Events.sim): the whole road from the orc gate to the wall with its tower
## pads and gate, event towers and heroes, orcs. Events runs the sim (it keeps going in the main game).

const ROWS := 34.0     # rows of the field in view: from the orc gate to the foot of the wall

var hunt := HuntView.new()   # pictures of the Warlord Hunt
var top := 0.0         # px kept free above the orc gate for the title


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_ground()


func _process(delta: float) -> void:
	if sim != Events.sim:
		fx.clear()
		hunt.clear()
	sim = Events.sim
	if is_covered():
		rest()
		return
	_sync_ground()
	if sim != null:
		if sim.is_hunt():
			hunt.sync(sim, delta)   # before fx.sync, which empties the list
		fx.sync(sim, delta)
	queue_redraw()


func look() -> String:
	return force_look if force_look != "" else Looks.for_event(str(Events.st.get("type", "")))


func wall_row() -> float:
	return float(sim.cc.gate_y) + 0.4


const FLAME := Color(1.0, 0.55, 0.16)

## Horde Night: the charge of the Great Flame as a ring around the bonfire (no button: it goes off
## by itself), and the torches lying on the ground.
func _draw_under(_now: float) -> void:
	if sim.camp.is_empty():
		return
	var c := to_screen(sim.cc.camp.x, sim.cc.camp.y)
	var r: float = float(sim.cc.camp.fire_r) * sc
	draw_arc(c, r * 1.32, 0.0, TAU, 48, Art.INK, 0.5 * sc)
	if float(sim.camp.charge) > 0.0:
		draw_arc(c, r * 1.32, -PI / 2.0, -PI / 2.0 + TAU * float(sim.camp.charge), 48, Color("ffd257"), 0.26 * sc)
	Art.draw_prop(self, "campfire", c, r * 0.95)
	for t in sim.camp.torches:
		if t.air <= 0.0:
			Art.draw_prop(self, "brand", to_screen(t.x, t.y), 0.75 * sc * minf(1.0, float(t.left) * 2.0))


## The bonfire's flame (as big as its life), torches in the air and the ring of the Great Flame.
func _draw_over(now: float) -> void:
	if sim.camp.is_empty():
		return
	var mid := Camp.centre(sim)
	var c := to_screen(mid.x, mid.y)
	var life := clampf(sim.gate_hp / maxf(1.0, sim.gate_max), 0.0, 1.0)
	var r := float(sim.cc.camp.fire_r) * sc * lerpf(0.4, 1.1, life)
	Art.draw_prop(self, "flame", c - Vector2(0, r * 0.25), r * (1.0 + 0.05 * sin(now * 9.0)), Color.WHITE, 1.0 + 0.06 * sin(now * 13.0))
	for t in sim.camp.torches:
		if t.air > 0.0:
			var k := 1.0 - minf(1.0, (float(t.air) + sim.lag) / float(t.fly))
			var p := mid.lerp(Vector2(t.x, t.y), k) - Vector2(0, 2.5 * sin(PI * k))
			Art.draw_turned(self, "brand", to_screen(p.x, p.y), 0.8 * sc, k * TAU * 1.5)
	var ring := maxf(0.0, float(sim.camp.ring) - float(sim.cc.camp.flame_speed) * sim.lag)
	if ring > 0.0:
		var a := clampf(5.0 * (1.0 - ring / float(sim.cc.camp.flame_r)), 0.0, 1.0)
		draw_arc(c, ring * sc, 0.0, TAU, 72, Color(FLAME, 0.55 * a), 2.2 * sc)
		draw_arc(c, ring * sc, 0.0, TAU, 72, Color("ffe9a0", a), 0.4 * sc)
		var n := 12 + int(ring * 2.5)
		for i in n:
			var at := c + Vector2.from_angle(i * TAU / n + 0.35 * sin(i * 7.0)) * ring * sc
			Art.draw_prop(self, "flame", at, (1.15 + 0.25 * sin(now * 11.0 + i * 2.0)) * sc, Color(1, 1, 1, a))


## The big wooden gate and the tower spots.
func draw_wall_extra(l: Control) -> void:
	var c: Dictionary = sim.cc
	if not sim.camp.is_empty():
		_draw_pads(l, c)
		return
	var wall := wall_row()
	var g := Rect2(to_screen(sim.W / 2.0 - 2.0, wall - 0.5), Vector2(4.0, 3.6) * sc)
	l.draw_rect(g, Art.INK)
	for i in 5:
		l.draw_rect(Rect2(g.position + Vector2(0.2 + i * 0.74, 0.2) * sc, Vector2(0.64, 3.2) * sc), Color("8a6a4b"))
	for y in [0.7, 2.4]:
		l.draw_rect(Rect2(g.position + Vector2(0.2, y) * sc, Vector2(3.6, 0.35) * sc), Color("5a6069"))
	_draw_pads(l, c)


func _draw_pads(l: Control, c: Dictionary) -> void:
	# every tower spot, also under the built ones: flat field stones at the camp, the round stone foot of
	# a turret at the castle (Wesley, 2026-12-27)
	var used := {}
	for i in sim.towers.size():
		used[int(sim.tower_pads[i]) if i < sim.tower_pads.size() else i] = true
	for i in c.pads.size():
		var p: Array = c.pads[i]
		var at := to_screen(float(p[0]), float(p[1]))
		if sim.camp.is_empty():
			Art.draw_prop(l, "wallspot%d" % (i % 2), at, 1.15 * sc)
		else:
			Art.draw_turned(l, "campspot%d" % (i % 2), at, (1.2 if used.has(i) else 1.1) * sc, i * 1.3)


## The Warlord Hunt has its own ground (HuntView): no road, trees, wall or darkness.
func _sync_ground() -> void:
	var crater := sim != null and sim.is_hunt()
	ground.visible = not crater
	ground.cover.visible = not crater
	if crater:
		_layout()
	else:
		super()


func _draw() -> void:
	if sim == null or not sim.is_hunt():
		super()
		return
	_layout()
	hunt.draw_under(self)
	super()
	hunt.draw_over(self)


func _draw_unit(u: Dictionary, now: float) -> void:
	if u.has("boss"):
		hunt.draw_boss(self, u)
	elif sim.is_hunt() and u.team > 0:
		if not hunt.draw_leap(self, u):
			super(u, now)
			hunt.draw_mark(self, u)
	else:
		super(u, now)


## The whole road fits below the title; trees fill the sides.
func _layout() -> void:
	if sim.is_hunt():   # the crater, in the middle of what is free
		sc = minf(size.x / sim.W, size.y / HuntView.ROWS)
		origin = Vector2((size.x - sim.W * sc) / 2.0, (size.y - HuntView.ROWS * sc) * 0.6) + hunt.shake() * sc
		return
	if not sim.camp.is_empty():  # the whole field around the bonfire
		sc = minf(size.x / sim.W, size.y / sim.H)
		origin = (size - Vector2(sim.W, sim.H) * sc) / 2.0
		return
	sc = minf(size.x / sim.W, size.y / ROWS)  # the orc gate sits at the top edge, under the title
	origin = Vector2((size.x - sim.W * sc) / 2.0, size.y - ROWS * sc)
