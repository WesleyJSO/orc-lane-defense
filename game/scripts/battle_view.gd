class_name BattleView
extends Control
## Runs the BattleSim and draws it: terrain tiles, simple grey figures, towers.

signal map_ended(cleared: bool)

const LOW := Color(0.33, 0.35, 0.37)
const HIGH := Color(0.18, 0.2, 0.22)
const EDGE := Color(0.1, 0.11, 0.12)
const BASE := Color(0.4, 0.42, 0.44)

var sim: BattleSim
var sc := 20.0
var origin := Vector2.ZERO
var paused := false


func _ready() -> void:
	sim = BattleSim.new(Game.B)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	start()


func start() -> void:
	Game.setup_map(sim)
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
	if Game.debug_lines:
		_draw_debug()


func _draw_unit(u: Dictionary) -> void:
	var d: Dictionary = u.def
	var c := to_screen(u.x, u.y)
	Art.draw_unit(self, d, u.team, c, sc, u.hero)
	# health bar for big units when hurt
	if (u.hero or d.r >= 0.6) and u.hp < u.maxhp:
		var w := float(d.r) * 2.0 * sc
		var p := Vector2(c.x - w / 2, c.y - float(d.r) * sc - 6)
		draw_rect(Rect2(p, Vector2(w, 3)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(p, Vector2(w * u.hp / u.maxhp, 3)), Art.ORC_EYE if u.team < 0 else Color(0.4, 0.85, 0.4))


func _draw_tower(t: Dictionary) -> void:
	Art.draw_tower(self, t.def, to_screen(t.x, t.y), sc)


## Debug overlay (menu toggle): target lines and movement arrows for every unit and tower.
func _draw_debug() -> void:
	for u in sim.units:
		var c := to_screen(u.x, u.y)
		if u.tg != null and is_instance_valid_dict(u.tg):
			var tg: Dictionary = u.tg
			draw_line(c, to_screen(tg.x, tg.y), Color(1, 0.3, 0.2, 0.55) if u.team < 0 else Color(0.4, 0.8, 1.0, 0.55), 1.0)
		var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0)))
		if v.length() > 0.05:
			draw_line(c, c + v * sc * 0.5, Color(1, 1, 0.3, 0.8) if u.hero else Color(1, 1, 1, 0.45), 2.0 if u.hero else 1.0)
	for t in sim.towers:
		var p := to_screen(t.x, t.y)
		draw_arc(p, float(t.def.range) * sc, 0, TAU, 40, Color(1, 1, 1, 0.15), 1.0)
		if t.tg != null:
			var tg: Dictionary = t.tg
			draw_line(p, to_screen(tg.x, tg.y), Color(1, 0.9, 0.4, 0.7), 1.5)


static func is_instance_valid_dict(d: Variant) -> bool:
	return typeof(d) == TYPE_DICTIONARY and float(d.get("hp", 0.0)) > 0
