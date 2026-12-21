extends Node
## Screenshots of the real game for a visual check (CI, virtual display): every map, look and screen.
##   godot --path game res://tests/shots.tscn -- <output folder>

var out := "user://"
var main: Control


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	print("unit sprites have mipmaps: ", Art.UNITS.get_image().has_mipmaps())
	Game.reset()
	Game.consent = 0
	Game.debug_lines = false
	Game.tutorial_step = 9
	Game.pending_offline = 0.0
	Game.daily_last_day = 999999
	Game.gold = 432100.0
	Game.diamonds = 418
	Game.points = 60
	Game.troop_slots = 10
	Game.owned_troops = Game.B.troops.map(func(t): return t.id)
	for id in Game.owned_troops:
		Game.troop_levels[id] = 40
	Game.hero_owned = ["captain", "ranger", "champion", "stormcaller"]
	Game.hero_selected = ["captain", "ranger", "champion"]
	Game.tower_unlocked = ["arrow", "ballista", "fire", "lightning", "frost"]
	Game.tower_selected = ["ballista", "fire", "lightning"]
	Game.map = 27
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(4)
	main._close_popup()
	await _shot("army")
	for t in ["heroes", "towers", "shop"]:
		main._on_tab(t)
		await _shot(t)
	main._on_tab("army")
	main._troop_popup(Game.troop_def("knight"))
	await _shot("troop_card")
	main._squad_popup(Game.hero_def("champion"))
	await _shot("hero_card")
	main._menu_popup()
	await _shot("settings")
	Game.daily_last_day = -1
	main._daily_popup()
	await _shot("daily")
	main._missions_popup()
	await _shot("missions")
	Game.troop_offer = ["mage", "knight", "shield"]
	main._troop_choice_popup()
	await _shot("choose")
	main._close_popup()
	main.open_chat()
	await _shot("chat")
	main.chat_ui.queue_free()
	# castle events
	for ty in ["siege", "hunt", "horde"]:
		Events.test_event(ty)
		main.open_events()
		await _frames(3)
		Events.st.gold = 1e7
		if ty == "siege":
			for i in 3:
				if Events.build("tower"):
					Events.pick_offer(Events.st.offer.ids[0])
			if Events.build("hero"):
				Events.pick_offer(Events.st.offer.ids[0])
		for i in 250:
			Events.castle_step(0.08)
		await _shot("event_" + ty)
		if ty == "siege":
			for t in ["heroes", "rebuild", "shop", "ranking"]:
				main.event_ui.tab = t
				main.event_ui.refresh()
				await _shot("event_" + t)
		main.event_ui.close()
		await _frames(2)
	# every map, each in another look, then every look on the Fork
	main.battle.paused = true
	var n := 0
	for i in Game.B.layouts.size() + 1:
		main.battle.sim.force_layout = i - 1
		if i == 0:
			Game.map = 1
		main.battle.force_look = Looks.ORDER[i % 6]
		_fight()
		await _shot("map_%02d" % i)
		if i > 0 and Game.B.layouts[i - 1].id == "fork":
			for lk in Looks.ORDER:
				main.battle.force_look = lk
				await _shot("look_" + lk)
		Game.map = 55
	Game.reset()
	print("SHOTS DONE")
	get_tree().quit()


func _fight() -> void:
	main.battle.start()
	for k in 260:
		main.battle.sim.step(0.08)


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(shot_name + ".jpg"), 0.88)
	print("shot ", shot_name)
