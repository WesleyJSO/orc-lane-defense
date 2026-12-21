class_name BattleView
extends Control
## Runs the BattleSim and draws it: terrain tiles, simple grey figures, towers.

signal map_ended(cleared: bool)

const LOW := Color(0.33, 0.35, 0.37)
const HIGH := Color(0.18, 0.2, 0.22)
const EDGE := Color(0.1, 0.11, 0.12)
const GATE_ORC := Color(0.7, 0.23, 0.17)
const GATE_TAKEN := Color(0.25, 0.44, 0.69)
const TRAIL := Color(0.55, 0.57, 0.6, 0.55)
const BASE := Color(0.4, 0.42, 0.44)

## Ground colours per map theme. A theme only changes the look: any theme fits any layout.
const THEMES := {
	"grey": {"low": LOW, "high": HIGH, "edge": EDGE, "base": BASE, "trail": TRAIL},
}

var theme_id := "grey"
var sim: BattleSim
var sc := 20.0
var origin := Vector2.ZERO
var paused := false
var _trail_id := ""
var _trail: Array = []  # chevrons along the paths of the current layout, in S units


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
	var pal: Dictionary = THEMES[theme_id]
	draw_rect(Rect2(Vector2.ZERO, size), pal.high)
	if sim.routes.is_empty():
		_draw_lane()
	else:
		_draw_layout()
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


## Maps with several paths: tiles, arrows along the paths, and the orc gates (blue once taken).
func _draw_layout() -> void:
	var pal: Dictionary = THEMES[theme_id]
	for r in sim.runs:
		draw_rect(Rect2(to_screen(r[1] - 0.2, r[0] - 0.2), Vector2(r[2] - r[1] + 0.4, 1.4) * sc), pal.edge)
	var base_row := int(Game.B.lane.base_row)
	for r in sim.runs:
		draw_rect(Rect2(to_screen(r[1], r[0]), Vector2((r[2] - r[1]) * sc, sc + 1)), pal.base if r[0] >= base_row else pal.low)
	if _trail_id != sim.layout.id:
		_trail_id = sim.layout.id
		_build_trail()
	for c in _trail:
		draw_polyline(PackedVector2Array([to_screen(c[0].x, c[0].y), to_screen(c[1].x, c[1].y), to_screen(c[2].x, c[2].y)]), pal.trail, maxf(1.5, 0.14 * sc))
	for i in sim.gates_taken.size():
		var g: Array = sim.layout.gates[i]
		var taken: bool = sim.gates_taken[i]
		var x0 := float(g[0]) - float(g[1]) / 2.0
		draw_rect(Rect2(to_screen(x0, 0), Vector2(float(g[1]), 1.3) * sc), GATE_TAKEN if taken else GATE_ORC)
		if taken:  # flag
			var p := to_screen(float(g[0]) - 0.3, 1.1)
			draw_line(p, p - Vector2(0, 0.95 * sc), Color.WHITE, maxf(1.5, 0.12 * sc))
			draw_rect(Rect2(p - Vector2(0, 0.95 * sc), Vector2(0.8, 0.5) * sc), Color.WHITE)
		else:  # bars
			var x := x0 + 0.5
			while x < x0 + float(g[1]):
				draw_line(to_screen(x, 0.1), to_screen(x, 1.2), pal.edge, maxf(1.5, 0.12 * sc))
				x += 0.8


func _build_trail() -> void:
	_trail.clear()
	var seen: Array = []
	for r in sim.routes:
		for i in r.pts.size() - 1:
			var a := Vector2(r.pts[i][0], r.pts[i][1])
			var b := Vector2(r.pts[i + 1][0], r.pts[i + 1][1])
			var fw := (a - b).normalized()  # troops walk from the base to the gate
			var n := int(a.distance_to(b) / 3.0)
			for k in n:
				var c := a.lerp(b, (k + 0.5) / n)
				if c.y < 3.0 or c.y > 30.0 or seen.any(func(s): return s.distance_to(c) < 1.6):
					continue
				seen.append(c)
				var sd := Vector2(-fw.y, fw.x)
				_trail.append([c - fw * 0.5 + sd * 0.5, c, c - fw * 0.5 - sd * 0.5])


func _draw_lane() -> void:
	var pal: Dictionary = THEMES[theme_id]
	for y in int(sim.H):
		var r: Array = sim.row(y)
		var col: Color = pal.base if y >= int(Game.B.lane.base_row) else pal.low
		draw_rect(Rect2(to_screen(r[0], y), Vector2((r[1] - r[0]) * sc, sc + 1)), col)
		draw_rect(Rect2(to_screen(r[0] - 0.15, y), Vector2(0.15 * sc, sc + 1)), pal.edge)
		draw_rect(Rect2(to_screen(r[1], y), Vector2(0.15 * sc, sc + 1)), pal.edge)
	# orc spawn tint
	draw_rect(Rect2(to_screen(0, 0), Vector2(sim.W * sc, 3 * sc)), Color(0.91, 0.15, 0.1, 0.12))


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
