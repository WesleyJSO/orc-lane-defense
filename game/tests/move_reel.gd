extends Node
## Temporary: films the Champion's blows while he walks on, one film per way to end them.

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
		Game.troop_levels[id] = 8
	Game.hero_owned = ["champion"]
	Game.hero_selected = ["champion"]
	Game.hero_levels = {"champion": 60}
	Game.tower_unlocked = []
	Game.tower_selected = []
	Game.places = Looks.ORDER.duplicate()
	Game.map = 12
	Game.best_map = 12
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for st in 4:
		Melee.style = st
		await _start(12, true)
		await _film("s%d" % st, 9.0)
	# how long every fighter stays in its blow while it walks on, today
	Melee.style = 0
	Game.hero_owned = ["champion", "warlord", "captain"]
	Game.hero_selected = Game.hero_owned.duplicate()
	Game.hero_levels = {"champion": 60, "warlord": 60, "captain": 60}
	for id in Game.owned_troops:
		Game.troop_levels[id] = 40
	await _start(20)
	var slid := {}
	var blows := {}
	var last := Time.get_ticks_msec()
	var t0 := last
	view.paused = false
	while Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
		var ms := Time.get_ticks_msec()
		for u in view.sim.units:
			if u.team < 0 or not Melee.has(u.def):
				continue
			var id: String = u.def.id
			if int(u.get("swing", 0)) != int(u.get("seen_swing", 0)):
				u.seen_swing = u.swing
				blows[id] = int(blows.get(id, 0)) + 1
			var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0))).length()
			var since := ms / 1000.0 - float(u.get("swung", -9.0))
			if u.tg == null and v > 0.35 and since < 0.6 and float(u.cd) - float(u.t) < Melee.SHOWN:
				var e: Array = slid.get(id, [0.0, 0, 0.0])
				e[0] += (ms - last) / 1000.0
				e[2] += v * (ms - last) / 1000.0
				if int(u.get("slid_n", -1)) != int(u.swing):
					u.slid_n = u.swing
					e[1] += 1
				slid[id] = e
		last = ms
	for id in slid:
		print("%s: %d blows, %d end walking, %.2f s and %.2f S each" % [id, blows.get(id, 0), slid[id][1], slid[id][0] / slid[id][1], slid[id][2] / slid[id][1]])
	get_tree().quit()


func _start(map: int, chain := false) -> void:
	Game.map = map
	if view != null:
		view.queue_free()
	view = BattleView.new()
	view.paused = true
	view.theme = Theme.new()
	view.theme.default_font = I18n.ui_font()
	add_child(view)
	view.size = Vector2(1440, 2670)   # 60 px per S; the window shows a part of it
	seed(7)
	view.sim._rng.seed = 7
	view.sim.start_map(map)
	view.sim._due = 0.0
	view.force_look = "campos-day-clear"
	for k in (240 if chain else 420):
		view.sim.step(BattleSim.STEP)
	if chain:   # few orcs, one after the other, so that he walks from one to the next
		var sim := view.sim
		var hero: Dictionary = sim.units.filter(func(u): return u.hero)[0]
		sim.units = sim.units.filter(func(u): return u.team > 0)
		var x: float = hero.x
		var y: float = hero.y
		for i in 14:
			y -= 2.2
			var best := INF
			var to := x
			for c in int(sim.W):
				if not sim.is_high(c + 0.5, y) and not sim.is_high(c - 0.6, y) and not sim.is_high(c + 1.6, y) and absf(c + 0.5 - x) < best:
					best = absf(c + 0.5 - x)
					to = c + 0.5
			x = to
			if y > 1.0:
				var side: float = [-0.8, 0.8][i % 2]
				for d in [0.0, side]:
					var o := sim._make_unit(sim._orc_def("grunt"), -1, x + d, y + absf(d) * 0.4, 1.0)
					o.gold = 1.0
					sim.units.append(o)
		print("hero at ", hero.x, ",", hero.y, " atk ", hero.atk)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Real time: pictures go to memory first and to the disk after.
func _film(id: String, s: float) -> void:
	var pics: Array = []
	var at := Vector2.INF
	var t0 := Time.get_ticks_msec()
	view.paused = false
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		for u in view.sim.units:
			if u.hero:
				var want: Vector2 = Vector2(360, 380) - view.to_screen(u.x, u.y)
				at = want if at == Vector2.INF else at.lerp(want, 0.04)
				view.position = at.round()
		await RenderingServer.frame_post_draw
		pics.append([get_viewport().get_texture().get_image(), Time.get_ticks_msec() - t0])
	view.paused = true
	var log := ""
	for i in pics.size():
		pics[i][0].save_jpg("%s/%s_%04d.jpg" % [out, id, i], 0.9)
		log += "file '%s_%04d.jpg'\nduration %.3f\n" % [id, i, ((pics[i + 1][1] if i + 1 < pics.size() else pics[i][1] + 40) - pics[i][1]) / 1000.0]
	FileAccess.open("%s/%s.txt" % [out, id], FileAccess.WRITE).store_string(log)
	print(id, " pictures ", pics.size(), " in ", s)
