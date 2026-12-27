extends Node
## Temporary: drawing cost of a full battle, run on two versions of the game.
const FRAMES := 400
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
	Game.hero_owned = ["captain", "champion", "warlord"]
	Game.hero_selected = Game.hero_owned.duplicate()
	Game.hero_stars = {"captain": 3, "champion": 3, "warlord": 3}
	Game.tower_unlocked = ["ballista", "drum", "frost"]
	Game.tower_selected = Game.tower_unlocked.duplicate()
	for rank in [0, 30]:
		for only in [false, true]:
			for id in Game.owned_troops:
				Game.troop_ranks[id] = rank
			await _measure(300, only, rank)
	get_tree().quit()

func _measure(n: int, only: bool, rank: int) -> void:
	seed(5)
	var view = load("res://tools/perf/perf_view.gd").new()
	view.size = Vector2(720, 900)
	add_child(view)
	Game.map = 60
	view.start()
	var s = view.sim
	s.start_map(60)
	var tr: Array = Game.B.troops.filter(func(d): return not only or d.role == "m")
	for i in n / 2 - 3:
		s._spawn_troop(tr[i % tr.size()].id)
		s._spawn_orc()
	for u in s.units:
		u.maxhp = 1e12
		u.hp = 1e12
		u.x = randf_range(3.0, s.W - 3.0)
		u.y = 22.0 + (1.0 if u.team > 0 else -1.0) * (0.3 + 7.0 * randf())
	s.hold = true
	for k in 120:
		s.step(1.0 / 30.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	view.draw_us = 0.0
	var calls := 0.0
	var render := 0.0
	for f in FRAMES:
		s.advance(DT)
		view.frame(DT)
		await get_tree().process_frame
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		render += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	print("PERF rank %d melee-only %s units %d  draw %.2f ms  render cpu %.2f ms  draw calls %d  texture mem %.0f MB" % [rank, only, s.units.size(), view.draw_us / FRAMES / 1000.0, render / FRAMES, calls / FRAMES, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	view.queue_free()
	await get_tree().process_frame
