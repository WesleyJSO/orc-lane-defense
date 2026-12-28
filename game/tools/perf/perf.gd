extends Node
## Temporary: drawing cost of a full battle, run on two versions of the game.
const FRAMES := 1200   # 20 s: every ability comes at least once
const DT := 1.0 / 60.0

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Events.online = false
	Chat.online = false
	Game.reset()
	Game.consent = 0
	Game.debug_lines = false
	Game.owned_troops = Game.B.troops.map(func(t): return t.id)
	for id in Game.owned_troops:
		Game.troop_levels[id] = 40
	var ver := OS.get_cmdline_user_args()[0]
	for id in Game.owned_troops:
		Game.troop_ranks[id] = 30
	for team in [["captain", "ranger", "warlord", "arrow", "spike", "ballista"], ["sharpshooter", "champion", "sage", "catapult", "cannon", "frost"], ["stormcaller", "oracle", "chaplain", "fire", "lightning", "drum"]]:
		for st in ([0] if ver == "old" else [0, 5]):
			Game.hero_owned = team.slice(0, 3)
			Game.hero_selected = team.slice(0, 3)
			Game.tower_unlocked = team.slice(3)
			Game.tower_selected = team.slice(3)
			for id in team:
				Game.hero_stars[id] = st
				if "tower_stars" in Game:
					Game.tower_stars[id] = st
			await _measure(300, ver, st, team[3])
	get_tree().quit()

func _measure(n: int, ver: String, st: int, team: String) -> void:
	seed(5)
	var view = load("res://tools/perf/perf_view.gd").new()
	view.size = Vector2(720, 900)
	add_child(view)
	Game.map = 60
	view.start()
	var s = view.sim
	s.start_map(60)
	var tr: Array = Game.B.troops
	for i in n / 2 - 3:
		s._spawn_troop(tr[i % tr.size()].id)
		s._spawn_orc()
	for u in s.units:
		u.maxhp = 1e12
		u.hp = 1e12
		u.x = randf_range(3.0, s.W - 3.0)
		u.y = 22.0 + (1.0 if u.team > 0 else -1.0) * (0.3 + 7.0 * randf())
	for k in 120:
		s.step(1.0 / 30.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	view.draw_us = 0.0
	var calls := 0.0
	var render := 0.0
	var step := 0.0
	var worst := 0.0
	var left := 0.0
	for f in FRAMES:
		var t := Time.get_ticks_usec()
		s.advance(DT)
		t = Time.get_ticks_usec() - t
		step += t
		worst = maxf(worst, t)
		left += s.units.size()
		view.frame(DT)
		await get_tree().process_frame
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		render += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	print("PERF %s stars %d team %s units %d  battle %.2f ms (worst %.1f)  draw %.2f ms  render cpu %.2f ms  draw calls %d" % [ver, st, team, left / FRAMES, step / FRAMES / 1000.0, worst / 1000.0, view.draw_us / FRAMES / 1000.0, render / FRAMES, calls / FRAMES])
	view.queue_free()
	await get_tree().process_frame
