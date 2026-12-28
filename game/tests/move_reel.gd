extends Node
## Temporary: films a crowded fight in real time and takes stills of the gates and the castle.

var out := "user://"
var view: BattleView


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
	view.size = Vector2(1200, 2225)   # 50 px per S; the window shows a part of it
	await _run(14.0)
	await _film("fight", 7.0, false)
	view.size = Vector2(700, 1298)
	await _frames(2)
	view.position = Vector2(0, 720 - 1298)
	await _film("castle", 3.5, true)
	view.position = Vector2.ZERO
	await _film("gate", 3.5, true)
	var i := 0
	for m in [3, 8, 14, 19, 26, 33, 41, 52]:
		Game.map = m
		view.force_look = ["day", "night", "lava", "snow", "swamp", "desert"][i % 6]
		view.size = Vector2(720, 1335)
		view.position = Vector2.ZERO
		view.start()
		view.sim.start_map(m)
		await _run(9.0 + i)
		if view.sim.gates_taken.size() > 1:
			view.sim.gates_taken[0] = true
		await _still("top_%d" % i)
		view.position = Vector2(0, 720 - 1335)
		await _still("low_%d" % i)
		i += 1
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
				if u.team > 0 and u.tg != null:
					c += view.to_screen(u.x, u.y)
					n += 1
			if n > 0:
				var want: Vector2 = Vector2(360, 360) - c / n
				at = want if pics.is_empty() else at.lerp(want, 0.03)
			view.position = at.round()
		await RenderingServer.frame_post_draw
		pics.append([get_viewport().get_texture().get_image(), Time.get_ticks_msec() - t0])
	var log := ""
	for i in pics.size():
		pics[i][0].save_jpg("%s/%s_%04d.jpg" % [out, id, i], 0.85)
		log += "file '%s_%04d.jpg'\nduration %.3f\n" % [id, i, ((pics[i + 1][1] if i + 1 < pics.size() else pics[i][1] + 40) - pics[i][1]) / 1000.0]
	FileAccess.open("%s/%s.txt" % [out, id], FileAccess.WRITE).store_string(log)
	print(id, " pictures ", pics.size(), " in ", s)
