extends Node
## Temporary: films a crowded fight in real time and takes stills of the gates and the castle.

var out := "user://"
var view: BattleView
var speeds: Array = []


func _ready() -> void:
	Events.online = false
	Chat.online = false
	Events.set_process(false)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	Game.reset()
	Game.debug_lines = false
	Game.troop_slots = 10
	Game.owned_troops = ["militia", "spearman", "swordsman", "shield", "berserker", "knight"]
	for id in Game.owned_troops:
		Game.troop_levels[id] = 40
	Game.hero_owned = ["captain", "warlord", "champion"]
	Game.hero_selected = ["captain", "warlord", "champion"]
	Game.tower_unlocked = ["arrow", "ballista"]
	Game.tower_selected = ["arrow", "ballista"]
	Game.map = 27
	Game.best_map = 27
	view = BattleView.new()
	view.theme = Theme.new()
	view.theme.default_font = I18n.ui_font()
	add_child(view)
	await _frames(2)
	view.force_look = "day"
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	view.size = Vector2(1680, 3115)   # 70 px per S; the window shows a part of it
	await _run(8.0)
	await _film("fight", 6.0, false)
	Game.troop_levels = {}
	for id in Game.owned_troops:
		Game.troop_levels[id] = 0
	Game.map = 4
	view.start()
	view.sim.start_map(4)
	await _run(12.0)
	await _film("castle", 6.0, false)
	get_tree().quit()
	return
	view.queue_free()
	for kind in ["siege", "horde", "hunt"]:
		Events.test_event(kind)
		Events.st.heroes = ["captain", "warlord", "champion"]
		for id in Events.st.heroes:
			Events.st.levels[id] = 12
		Events._start_sim()
		var ev := EventView.new()
		ev.theme = Theme.new()
		ev.theme.default_font = I18n.ui_font()
		add_child(ev)
		ev.size = Vector2(720, 1100)
		for k in 420:
			Events.sim.fx_on = true
			Events.sim.advance(1.0 / 30.0)
			if k % 15 == 0:
				await get_tree().process_frame
		await _still("ev_%s_a" % kind)
		ev.position = Vector2(0, 720 - 1100)
		await _still("ev_%s_b" % kind)
		ev.queue_free()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run(s: float) -> void:
	for k in int(s * 30.0):
		if view.sim.state == "running":
			view.sim.advance(1.0 / 30.0)
		if k % 15 == 0:
			await get_tree().process_frame
	await _frames(3)


func _still(id: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, id], 0.9)


## Real time: pictures go to memory first and to the disk after.
func _film(id: String, s: float, still: bool) -> void:
	var pics: Array = []
	var t0 := Time.get_ticks_msec()
	var at := view.position
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		if not still:
			var c := Vector2.ZERO
			var n := 0
			for u in view.sim.units:
				if u.team > 0 and u.tg != null and (n == 0 or view.to_screen(u.x, u.y).distance_to(c / n) < 350.0):
					c += view.to_screen(u.x, u.y)
					n += 1
			if n > 0:
				var want: Vector2 = Vector2(360, 360) - c / n
				at = want if pics.is_empty() else at.lerp(want, 0.03)
			view.position = at.round()
		for u in view.sim.units:   # how far the feet of a fighter go on the ground in a blow
			if u.team > 0 and Melee.has(u.def) and u.tg != null:
				var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0))).length()
				speeds.append(v)
		await RenderingServer.frame_post_draw
		pics.append([get_viewport().get_texture().get_image(), Time.get_ticks_msec() - t0])
	var log := ""
	for i in pics.size():
		pics[i][0].save_jpg("%s/%s_%04d.jpg" % [out, id, i], 0.85)
		log += "file '%s_%04d.jpg'\nduration %.3f\n" % [id, i, ((pics[i + 1][1] if i + 1 < pics.size() else pics[i][1] + 40) - pics[i][1]) / 1000.0]
	FileAccess.open("%s/%s.txt" % [out, id], FileAccess.WRITE).store_string(log)
	speeds.sort()
	print("speed of fighters, S/s: half under %.2f, 80%% under %.2f, 95%% under %.2f" % [speeds[speeds.size() / 2], speeds[speeds.size() * 4 / 5], speeds[speeds.size() * 19 / 20]])
	speeds.clear()
	print(id, " pictures ", pics.size(), " in ", s)
