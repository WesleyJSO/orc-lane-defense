extends BattleView
## BattleView with a stopwatch on drawing.
## Only for measuring (tools/perf/perf.gd).

const PerfSim := preload("res://tools/perf/perf_sim.gd")
var ms := {}
var frames := 0
var _t0 := 0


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
	var items := _by_depth()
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
