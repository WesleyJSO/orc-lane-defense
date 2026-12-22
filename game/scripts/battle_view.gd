class_name BattleView
extends Control
## Runs the BattleSim and draws it. The still map (ground, trees, gates, wall), the darkness and the
## weather are in Ground; this node draws what moves: units, towers, health bars and hit flashes.

signal map_ended(cleared: bool)

const HIT_TIME := 0.12     # s a hit flash stays
const MAX_FLASHES := 14
const BAR_TIME := 2.0      # s a life bar stays after the last hit

var ground: Ground
var force_look := ""       # development: always use this look
var sim: BattleSim
var sc := 20.0
var origin := Vector2.ZERO
var paused := false
var fx := BattleFx.new()


func _ready() -> void:
	sim = BattleSim.new(Game.B)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_ground()
	start()


func _add_ground() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground = Ground.new(self)
	add_child(ground)
	add_child(ground.cover)  # first children: the HUD added later stays above the darkness


## Look of the current map: it changes with every level.
func look() -> String:
	return force_look if force_look != "" else Looks.for_level(sim.level_of_map(sim.map_index))


## Row (S) of the top edge of the castle wall.
func wall_row() -> float:
	return float(Game.B.lane.base_row) + 0.4


## Drawn over the castle wall (the castle event adds its gate and tower pads).
func draw_wall_extra(_l: Control) -> void:
	pass


func start() -> void:
	fx.clear()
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
	_sync_ground()
	fx.sync(sim, delta)
	queue_redraw()


func _exit_tree() -> void:
	if sim != null:
		sim.fx_on = false
		sim.fx.clear()


func _sync_ground() -> void:
	if sim != null and size.x > 0.0:
		_layout()
		ground.sync(look())


func _layout() -> void:
	sc = min(size.x / sim.W, size.y / sim.H)
	origin = Vector2((size.x - sim.W * sc) / 2.0, size.y - sim.H * sc)


func to_screen(x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * sc


func _draw() -> void:
	if sim == null:
		return
	_layout()
	# depth-sorted units and towers
	var items: Array = sim.units.duplicate()
	for t in sim.towers:
		items.append(t)
	items.sort_custom(func(a, b): return a.y < b.y)
	var now := Time.get_ticks_msec() / 1000.0
	fx.draw_bodies(self)
	for u in items:
		if u.has("team"):
			_draw_unit(u, now)
		else:
			Art.draw_tower(self, u.def, to_screen(u.x, u.y), sc)
	fx.draw_shots(self)
	_draw_marks(now)
	if Game.debug_lines:
		_draw_debug()


## Units turn toward where they walk and waddle a little; "ang" and "seen_hp" are only for drawing.
func _draw_unit(u: Dictionary, now: float) -> void:
	var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0)))
	var up := Vector2.UP if u.team > 0 else Vector2.DOWN
	var walking := v.length() > 0.35
	var want := clampf(up.angle_to(v), -1.2, 1.2) if walking else 0.0
	u.ang = lerp_angle(float(u.get("ang", 0.0)), want, 0.12)
	var sway := sin(now * 9.0 + float(u.x) * 3.0) * 0.07 if walking else 0.0
	Art.draw_unit(self, u.def, u.team, to_screen(u.x, u.y), sc, u.ang + sway)
	if float(u.hp) < float(u.get("seen_hp", u.hp)) - 0.01:
		u.hurt_at = now
		if now - float(u.get("hit_at", -9.0)) > HIT_TIME:
			u.hit_at = now + fx.wait_for(u)  # flash when the arrow lands
	u.seen_hp = u.hp


## Hit flashes, and a life bar for every unit under attack: green = player, red = orcs.
func _draw_marks(now: float) -> void:
	var flashes := 0
	for u in sim.units:
		var c := to_screen(u.x, u.y)
		var since := now - float(u.get("hit_at", -9.0))
		if flashes < MAX_FLASHES and since >= 0.0 and since < HIT_TIME:
			flashes += 1
			Art.draw_prop(self, "star", c, maxf(0.42, float(u.def.r)) * sc)
		if u.hp < u.maxhp and now - float(u.get("hurt_at", -9.0)) < BAR_TIME:
			var big: bool = u.hero or u.def.r >= 0.6
			var w := maxf(float(u.def.r) * 2.4, 1.0) * sc
			var h := 5.0 if big else 3.0
			var p := Vector2(c.x - w / 2, c.y - float(u.def.r) * sc * 1.5 - h - 2.0)
			var edge := 2.0 if big else 1.5
			draw_rect(Rect2(p, Vector2(w, h)).grow(edge), Art.INK)
			draw_rect(Rect2(p, Vector2(w * clampf(u.hp / u.maxhp, 0.0, 1.0), h)), Art.HP_ORC if u.team < 0 else Art.HP_TROOP)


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
