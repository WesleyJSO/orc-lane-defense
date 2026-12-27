extends BattleView
var draw_us := 0.0

func _ready() -> void:
	super()
	set_process(false)

func frame(dt: float) -> void:
	_sync_ground()
	var t := Time.get_ticks_usec()
	fx.sync(sim, dt)
	draw_us += Time.get_ticks_usec() - t
	queue_redraw()

func _draw() -> void:
	var t := Time.get_ticks_usec()
	super()
	draw_us += Time.get_ticks_usec() - t
