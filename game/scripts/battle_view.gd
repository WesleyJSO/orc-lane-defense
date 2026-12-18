class_name BattleView
extends Control
## Runs the BattleSim and draws it: terrain tiles, simple grey figures, towers.

signal map_ended(cleared: bool)
signal tower_tapped(x: float, y: float)

const INK := Color(0.9, 0.92, 0.93)
const ORC := Color(0.32, 0.36, 0.33)
const ORC_EYE := Color(0.91, 0.15, 0.1)
const LOW := Color(0.33, 0.35, 0.37)
const HIGH := Color(0.18, 0.2, 0.22)
const EDGE := Color(0.1, 0.11, 0.12)
const BASE := Color(0.4, 0.42, 0.44)

var sim: BattleSim
var sc := 20.0
var origin := Vector2.ZERO
var paused := false
var placing: Dictionary = {}   # tower def being placed, empty when not placing


func _ready() -> void:
	sim = BattleSim.new(Game.B)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	start()


func start() -> void:
	Game.setup_sim(sim)
	sim.start_map(Game.map)
	Analytics.event("level_start", {"map": Game.map})


func _process(delta: float) -> void:
	sim.gold_mult = Game.gold_mult()
	if not paused and sim.state == "running":
		# fixed sub-steps keep collisions stable on slow frames
		var steps := clampi(int(ceil(delta / 0.034)), 1, 3)
		for i in steps:
			sim.step(min(delta, 0.1) / steps)
		Game.earn(sim.take_gold(), delta)
		if sim.state == "cleared":
			Game.earn(sim.take_gold(), 0.0)
			Analytics.event("level_complete", {"map": Game.map})
			map_ended.emit(true)
		elif sim.state == "failed":
			Analytics.event("level_fail", {"map": Game.map, "kills": sim.kills})
			map_ended.emit(false)
	queue_redraw()


func _layout() -> void:
	sc = min(size.x / sim.W, size.y / sim.H)
	origin = Vector2((size.x - sim.W * sc) / 2.0, size.y - sim.H * sc)


func to_screen(x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * sc


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position - origin) / sc
		tower_tapped.emit(p.x, p.y)


func _draw() -> void:
	_layout()
	draw_rect(Rect2(Vector2.ZERO, size), HIGH)
	# terrain
	for y in int(sim.H):
		var r: Array = sim.row(y)
		var col := BASE if y >= int(Game.B.lane.base_row) else LOW
		draw_rect(Rect2(to_screen(r[0], y), Vector2((r[1] - r[0]) * sc, sc + 1)), col)
		draw_rect(Rect2(to_screen(r[0] - 0.15, y), Vector2(0.15 * sc, sc + 1)), EDGE)
		draw_rect(Rect2(to_screen(r[1], y), Vector2(0.15 * sc, sc + 1)), EDGE)
	# orc spawn tint
	draw_rect(Rect2(to_screen(0, 0), Vector2(sim.W * sc, 3 * sc)), Color(0.91, 0.15, 0.1, 0.12))
	if not placing.is_empty():
		_draw_place_hint()
	# depth-sorted units and towers
	var items: Array = sim.units.duplicate()
	for t in sim.towers:
		items.append(t)
	items.sort_custom(func(a, b): return a.y < b.y)
	for u in items:
		if u.has("team"):
			_draw_unit(u)
		else:
			_draw_tower(u)


func _draw_place_hint() -> void:
	var rad := float(placing.r) * 0.9
	for y in int(sim.H):
		for x in int(sim.W):
			if sim.tower_fits(x + 0.5, y + 0.5, rad):
				draw_rect(Rect2(to_screen(x + 0.3, y + 0.3), Vector2(0.4, 0.4) * sc), Color(1, 1, 1, 0.25))


func _draw_unit(u: Dictionary) -> void:
	var d: Dictionary = u.def
	var foot := to_screen(u.x, u.y)
	var h: float = float(d.h) * sc
	var orc: bool = u.team < 0
	var col := ORC if orc else INK
	var lw: float = max(1.5, sc * (0.13 if orc else 0.09))
	var face := -1.0 if orc else 1.0
	var hr := h * 0.15
	var hip := foot.y - h * 0.42
	var neck := foot.y - h + hr * 2.0
	var leg: float = float(d.r) * sc * 0.55
	# body and legs
	draw_line(Vector2(foot.x, neck), Vector2(foot.x, hip), col, lw)
	draw_line(Vector2(foot.x - leg, foot.y), Vector2(foot.x, hip), col, lw)
	draw_line(Vector2(foot.x + leg, foot.y), Vector2(foot.x, hip), col, lw)
	# head
	draw_circle(Vector2(foot.x, foot.y - h + hr), hr, col)
	if orc:
		draw_circle(Vector2(foot.x + face * hr * 0.4, foot.y - h + hr * 0.9), max(1.0, hr * 0.25), ORC_EYE)
	# weapon by role
	var sh := neck + h * 0.08
	var hand := Vector2(foot.x + face * h * 0.24, sh + h * 0.1)
	draw_line(Vector2(foot.x, sh), hand, col, lw)
	match d.role:
		"m":
			draw_line(hand, hand + Vector2(face * h * 0.1, -h * (0.25 + float(d.range) * 0.2)), col, lw)
		"r":
			draw_arc(hand, h * 0.16, -PI / 2, PI / 2, 6, col, lw * 0.8)
		_:
			draw_line(hand + Vector2(0, h * 0.25), hand + Vector2(0, -h * 0.45), col, lw)
	if u.hero:
		draw_circle(Vector2(foot.x, foot.y - h - hr * 0.5), hr * 0.5, Color(0.95, 0.75, 0.2))
	# health bar for big units when hurt
	if (u.hero or d.r >= 0.6) and u.hp < u.maxhp:
		var w := float(d.r) * 2.0 * sc
		var p := Vector2(foot.x - w / 2, foot.y - h - hr * 1.5)
		draw_rect(Rect2(p, Vector2(w, 3)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(p, Vector2(w * u.hp / u.maxhp, 3)), ORC_EYE if orc else Color(0.4, 0.85, 0.4))


func _draw_tower(t: Dictionary) -> void:
	var d: Dictionary = t.def
	var p := to_screen(t.x, t.y)
	var w := float(d.r) * 1.3 * sc
	var h := float(d.h) * sc
	draw_rect(Rect2(p.x - w / 2, p.y - h * 0.75, w, h * 0.75), Color(0.55, 0.57, 0.6))
	draw_rect(Rect2(p.x - w / 2, p.y - h * 0.75, w, h * 0.75), EDGE, false, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.65, p.y - h * 0.75), Vector2(p.x, p.y - h), Vector2(p.x + w * 0.65, p.y - h * 0.75)]), Color(0.7, 0.72, 0.75))
	if t.tg != null:
		var tg: Dictionary = t.tg
		draw_line(Vector2(p.x, p.y - h * 0.9), to_screen(tg.x, tg.y - float(tg.def.h) * 0.5), Color(1, 1, 1, 0.5), 1.5)
