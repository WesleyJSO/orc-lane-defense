extends BattleView
## BattleView with a stopwatch on drawing and a switch for faster unit drawing (fast).
## Only for measuring (tools/perf/perf.gd).

const PerfSim := preload("res://tools/perf/perf_sim.gd")
var fast := false
var ms := {}
var frames := 0
var _t0 := 0
var _spr := {}   # def id + stage -> [texture, src rects, half sizes (S)]


func _ready() -> void:
	sim = PerfSim.new(Game.B, 7)
	clip_contents = true
	_add_ground()


func _process(_delta: float) -> void:
	pass   # perf.gd steps the battle itself


func frame(dt: float) -> void:
	var t := Time.get_ticks_usec()
	_sync_ground()
	fx.sync(sim, dt)
	ms["sync"] = float(ms.get("sync", 0.0)) + (Time.get_ticks_usec() - t) / 1000.0
	queue_redraw()


func _lap(k: String) -> void:
	var t := Time.get_ticks_usec()
	ms[k] = float(ms.get(k, 0.0)) + (t - _t0) / 1000.0
	_t0 = Time.get_ticks_usec()


func _draw() -> void:
	frames += 1
	_layout()
	_t0 = Time.get_ticks_usec()
	var items: Array = []
	if fast:
		var keys := PackedInt64Array()
		var all: Array = sim.units.duplicate()
		all.append_array(sim.towers)
		for i in all.size():
			keys.append((int((float(all[i].y) + 10.0) * 256.0) << 16) | i)
		keys.sort()
		for k in keys:
			items.append(all[k & 0xffff])
	else:
		items = sim.units.duplicate()
		for t in sim.towers:
			items.append(t)
		items.sort_custom(func(a, b): return a.y < b.y)
	_lap("sort")
	var now := Time.get_ticks_msec() / 1000.0
	fx.heroes.draw_under(fx_look(self))
	fx.draw_bodies(self)
	_lap("effects")
	for u in sim.units:
		_draw_rings(u, now)
	_lap("rings")
	for u in items:
		if u.has("team"):
			_draw_unit(u, now)
		else:
			_draw_tower(u, now)
	_lap("units")
	fx.draw_shots(self)
	_lap("effects")
	powers.queue_redraw()
	_draw_marks(now)
	_lap("life bars")


func _draw_unit(u: Dictionary, now: float) -> void:
	if not fast or u.hero:
		super(u, now)
		return
	var vx: float = u.get("vx", 0.0)
	var vy: float = u.get("vy", 0.0)
	var v2 := vx * vx + vy * vy
	var team: int = u.team
	var walking: bool = v2 > 0.1225 and float(u.get("stun", 0.0)) <= 0.0
	var up := Vector2.UP if team > 0 else Vector2.DOWN
	var want := 0.0
	if walking:
		want = up.angle_to(Vector2(vx, vy))
	elif u.tg != null:
		want = up.angle_to(Vector2(u.tg.x - u.x, u.tg.y - u.y))
	var ang: float = lerp_angle(float(u.get("ang", 0.0)), want, 0.15)
	u.ang = ang
	u.gait = float(u.get("gait", float(u.id) * 0.37)) + sqrt(v2) * get_process_delta_time() / STRIDE
	var s: Array
	var key: String = u.def.id
	if _spr.has(key):
		s = _spr[key]
	else:
		s = _make_spr(u.def, team)
		_spr[key] = s
	var pose := _pose(u, walking)
	var tint: Color = COLD if u.slow > 0.0 or _frozen(u) else Color.WHITE
	var h: float = s[2][pose] * sc
	draw_set_transform(origin + Vector2(u.x, u.y) * sc, ang + (PI if team < 0 else 0.0))
	draw_texture_rect_region(s[0], Rect2(-h, -h, h * 2.0, h * 2.0), s[1][pose], tint)
	if float(u.hp) < float(u.get("seen_hp", u.hp)) - 0.01:
		u.hurt_at = now
		if now - float(u.get("hit_at", -9.0)) > HIT_TIME:
			u.hit_at = now + fx.wait_for(u)
	u.seen_hp = u.hp


func _make_spr(def: Dictionary, team: int) -> Array:
	var m: Dictionary = Art.meta().poses
	var e: Dictionary = m.ids.get(def.id, m.ids.militia)
	var ks: Array = e.k
	var ats: Array = e.at
	var tex: Texture2D = Art.POSES
	var stage := Art.stage_of(def.id) if team > 0 else 0
	if stage > 0:
		m = Art.meta().stages[def.id]
		tex = Art._sheet(def.id)
		ks = m.k[stage - 1]
		ats = m.at[stage - 1]
	var cell := float(m.size)
	var rects: Array = []
	var half := PackedFloat32Array()
	for p in ks.size():
		rects.append(Rect2(float(ats[p][0]), float(ats[p][1]), cell, cell))
		half.append(cell * Art.body(def.id) / float(ks[p]) / 2.0)
	return [tex, rects, half]
