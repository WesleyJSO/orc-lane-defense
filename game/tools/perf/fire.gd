extends Node
## Temporary: time of a whole battle frame, to compare two versions. -- <name>

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Events.online = false
	Chat.online = false
	Game.reset()
	Game.consent = 0
	Game.owned_troops = Game.B.troops.map(func(t): return t.id)
	for id in Game.owned_troops:
		Game.troop_levels[id] = 40
	Game.tower_unlocked = ["ballista", "fire", "lightning"]
	Game.tower_selected = Game.tower_unlocked.duplicate()
	Game.map = 60
	for look in ["night", "day", "snow", "lava"]:
		await _measure(look)
	get_tree().quit()


func _measure(look: String) -> void:
	seed(5)
	var view := BattleView.new()
	view.size = Vector2(720, 900)
	add_child(view)
	view.set_process(false)
	view.force_look = look
	var s: BattleSim = view.sim
	s.force_layout = 9
	s.start_map(60)
	for i in 100:
		s._spawn_troop(Game.B.troops[i % Game.B.troops.size()].id)
		s._spawn_orc()
	for i in 200:
		_step(s)
	var total := 0
	var script := 0
	var n := 240
	for f in n + 20:
		_step(s)
		var t := Time.get_ticks_usec()
		view._sync_ground()
		view.fx.sync(s, 1.0 / 60.0)
		view.queue_redraw()
		var t1 := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if f >= 20:
			total += Time.get_ticks_usec() - t
			script += t1 - t
		await get_tree().process_frame
	print("PERF %s %-6s units %d  frame %.2f ms  sync %.3f ms  draw calls %d" % [OS.get_cmdline_user_args()[0], look, s.units.size(), total / 1000.0 / n, script / 1000.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	view.queue_free()
	await get_tree().process_frame


func _step(s: BattleSim) -> void:
	s.advance(1.0 / 60.0, 1.0, true)
	for u in s.units:
		u.hp = u.maxhp * 0.7
