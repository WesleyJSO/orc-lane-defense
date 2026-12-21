class_name EventView
extends BattleView
## Draws the event battle (Events.sim_battle) with the event extras: the Outpost Siege camp,
## the Warlord's health, the Supply Run wagon. Events.battle_step runs the sim.

const CAMP := Color(0.69, 0.54, 0.35)
const WAGON := Color(0.55, 0.4, 0.27)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	sim = Events.sim_battle
	if sim != null:
		Events.battle_step(delta)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		_layout_empty()
		return
	super._draw()
	if sim.mode == "siege":
		var y := sim.camp_y
		var a := to_screen(sim.row(y)[0], y)
		var b := to_screen(sim.row(y)[1], y)
		draw_line(a, b, CAMP, max(3.0, sc * 0.35))
		for i in 7:
			var p := a.lerp(b, (i + 0.5) / 7.0)
			draw_rect(Rect2(p - Vector2(sc * 0.2, sc * 0.6), Vector2(sc * 0.4, sc * 0.6)), CAMP.darkened(0.2))
	var bo: Variant = sim.boss() if sim.mode == "hunt" else null
	if bo != null:
		var w := sim.W * sc * 0.8
		var p0 := to_screen(sim.W * 0.1, 0.4)
		draw_rect(Rect2(p0, Vector2(w, 10)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(p0, Vector2(w * float(bo.hp) / max(1.0, float(bo.maxhp)), 10)), Art.ORC_EYE)


func _layout_empty() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), HIGH)


func _draw_unit(u: Dictionary) -> void:
	if u.get("wagon", false):
		var c := to_screen(u.x, u.y)
		var r: float = float(u.r) * sc
		draw_rect(Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), WAGON)
		draw_rect(Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), EDGE, false, 2.0)
		for dx in [-r * 0.8, r * 0.8]:
			draw_circle(c + Vector2(dx, r * 0.75), r * 0.3, EDGE)
		if u.hp < u.maxhp:
			var p := Vector2(c.x - r, c.y - r - 8)
			draw_rect(Rect2(p, Vector2(r * 2, 4)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(p, Vector2(r * 2 * u.hp / u.maxhp, 4)), Color(0.4, 0.85, 0.4))
		return
	super._draw_unit(u)
