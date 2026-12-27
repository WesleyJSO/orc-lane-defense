extends Node
## Where a battle frame's time goes with many units on the lane, and what each speed-up gives.
##   godot --path game --resolution 720x1560 res://tools/perf/perf.tscn
## Needs a screen (xvfb) so drawing really runs. Times are of this machine, not of a phone: compare
## the lines with each other.

const View := preload("res://tools/perf/perf_view.gd")
const FRAMES := 150
const DT := 1.0 / 60.0

var view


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
	Game.hero_owned = ["captain", "ranger", "sage"]
	Game.hero_selected = Game.hero_owned.duplicate()
	Game.hero_stars = {"captain": 3, "ranger": 3, "sage": 3}
	Game.tower_unlocked = ["ballista", "drum", "frost"]
	Game.tower_selected = Game.tower_unlocked.duplicate()
	print("PERF processor: ", OS.get_processor_name(), "  ", RenderingServer.get_video_adapter_name())
	for n in [60, 120, 200, 330]:
		await _measure("today", n, {}, false, 0)
	for n in [200, 330]:
		await _measure("evolved troops", n, {}, false, 30)
		await _measure("look", n, {"look": true}, false, 0)
		await _measure("near", n, {"near": true}, false, 0)
		await _measure("sep", n, {"sep": true}, false, 0)
		await _measure("draw", n, {}, true, 0)
		await _measure("all", n, {"look": true, "near": true, "sep": true}, true, 0)
	await _main_screen()
	_same_battle()
	get_tree().quit()


## A real battle on map 60 with n units (half troops, half orcs) that never die.
func _crowd(n: int, opt: Dictionary) -> void:
	seed(5)
	Game.map = 60
	view.start()
	var s = view.sim
	s.force_layout = 3   # fork: two roads
	s.start_map(60)
	s.opt = {}
	var B: Dictionary = Game.B
	for i in n / 2 - 3:
		s._spawn_troop(B.troops[i % B.troops.size()].id)
		s._spawn_orc()
	var i := 0
	for u in s.units:   # already met in the middle of the lane
		u.route = i % s.routes.size()
		var pts: Array = s.routes[u.route].pts
		var k := randf()
		var a := Vector2(pts[pts.size() / 2][0], pts[pts.size() / 2][1])
		u.x = clampf(a.x + randf_range(-3, 3), 1.0, s.W - 1.0)
		u.y = clampf(a.y + (1.0 if u.team > 0 else -1.0) * (0.5 + 7.0 * k), 3.0, 40.0)
		i += 1
	s.hold = true
	for k in 240:
		s.step(DT)
	s.opt = opt


func _measure(title: String, n: int, opt: Dictionary, fast: bool, rank: int) -> void:
	Game.troop_ranks = {}
	for id in Game.owned_troops:
		if rank > 0:
			Game.troop_ranks[id] = rank
	view = View.new()
	view.size = Vector2(720, 900)
	add_child(view)
	_crowd(n, opt)
	view.fast = fast
	await get_tree().process_frame
	await get_tree().process_frame
	var s = view.sim
	s.ms = {}
	s.steps = 0
	view.ms = {}
	view.frames = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var calls := 0.0
	var render := 0.0
	var worst := 0.0
	for f in FRAMES:
		var t := Time.get_ticks_usec()
		s.step(DT)
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		view.frame(DT)
		await get_tree().process_frame
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		render += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var sim_ms := 0.0
	for k in s.ms:
		sim_ms += s.ms[k] / s.steps
	var draw_ms := 0.0
	for k in view.ms:
		draw_ms += view.ms[k] / view.frames
	print("PERF %-15s units %3d  sim %6.2f ms (worst %5.2f)  draw %5.2f ms  render cpu %5.2f ms  draw calls %4d" % [title, s.units.size(), sim_ms, worst, draw_ms, render / FRAMES, calls / FRAMES])
	print("PERF    sim:  ", _parts(s.ms, s.steps))
	print("PERF    draw: ", _parts(view.ms, view.frames))
	view.queue_free()
	await get_tree().process_frame


func _parts(d: Dictionary, n: int) -> String:
	var ks := d.keys()
	ks.sort_custom(func(a, b): return d[a] > d[b])
	return ", ".join(ks.map(func(k): return "%s %.2f" % [k, d[k] / n]))


## What the rest of the main screen (labels, panel, chat) costs per frame, battle paused.
func _main_screen() -> void:
	Game.map = 27
	Game.prestige_told = true
	Game.tutorial_step = 9
	Game.daily_last_day = 999999
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main._ads_offer_due = false
	main._close_popup()
	main.battle.set_process(false)
	for f in 30:
		await get_tree().process_frame
	var t := 0.0
	for f in 120:
		var a := Time.get_ticks_usec()
		main._process(DT)
		t += (Time.get_ticks_usec() - a) / 1000.0
		await get_tree().process_frame
	print("PERF main screen without the battle: %.3f ms per frame" % (t / 120))
	main.queue_free()


## The speed-ups must not change how battles end: the same maps with and without them.
func _same_battle() -> void:
	var S := preload("res://tools/perf/perf_sim.gd")
	for o in [[{}, 1.0 / 60.0, "today, 60 steps/s"], [{}, 1.0 / 30.0, "today, 30 steps/s"], [{"look": true, "near": true, "sep": true}, 1.0 / 60.0, "all, 60 steps/s"], [{"look": true, "near": true, "sep": true}, 1.0 / 30.0, "all, 30 steps/s"]]:
		var won := 0
		var time := 0.0
		var kills := 0
		var peak := 0
		var over := 0.0
		for m in [12, 24, 36]:
			for sd in 4:
				var s = S.new(Game.B, 100 + sd)
				s.opt = o[0]
				s.troop_levels = {}
				s.unlocked_troops = ["militia", "archer", "swordsman", "shield", "mage"]
				for id in s.unlocked_troops:
					s.troop_levels[id] = m
				s.start_map(m)
				var t := 0.0
				while s.state == "running" and t < 300.0:
					s.step(o[1])
					t += o[1]
					peak = maxi(peak, s.units.size())
					if s.units.size() > 200:
						over += o[1]
				time += t
				kills += s.kills
				won += 1 if s.state == "cleared" else 0
		print("PERF battles %-18s won %d/12  mean time %.1f s  kills %d  most units %d" % [o[2], won, time / 12.0, kills, peak])
