extends Node
## Screenshots of the real game for a visual check (CI, virtual display): every map, look and screen.
##   godot --path game res://tests/shots.tscn -- <output folder>

var out := "user://"
var main: Control


func _ready() -> void:
	# these runs have a screen, so the game thinks it is a phone: stay off the real database, or
	# every run takes a seat in the live event room and makes a new account
	Events.online = false
	Chat.online = false
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	print("unit sprites have mipmaps: ", Art.UNITS.get_image().has_mipmaps())
	Game.reset()
	Game.prestige_told = true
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
	Game.best_map = 27
	var opening: Control = load("res://scenes/loading.tscn").instantiate()
	opening.hold = true
	add_child(opening)
	opening.bar.value = 0.6
	await _shot("loading")
	opening.queue_free()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(4)
	main._ads_offer_due = false
	main._close_popup()
	main.counters.quiet = true   # money is set by hand here: no icons flying over every picture
	main.saver.hold = true   # these runs never touch the screen
	await _shot("army")
	await _saver_shots()
	# event button alarm: 10 minutes before the next start or end, time blinks and the button beats
	var ei := Events.info()
	if not ei.is_empty():
		main.battle.force_look = "montanha-day-snow"   # the lightest look: the time must stay readable, with no box behind it
		await _fight()
		var at := (float(ei.play_end) if ei.phase == "play" else float(ei.start)) - 600.0
		Events.time_shift = at - Game.now()
		main.alarm_at = 2.05   # an even second, just after the beat: red time, button swelled
		await _frames(2)
		await _shot("event_alarm_beat")
		main.alarm_at = 3.7    # odd second, late in the beat: white time, button at rest
		await _frames(2)
		await _shot("event_alarm_calm")
		main.alarm_at = -1.0
		Events.time_shift = 0.0
		main.battle.force_look = ""
		await _frames(2)
	for t in ["heroes", "towers", "shop"]:
		main._on_tab(t)
		await _shot(t)
		await _bottom(t)
	main._on_tab("army")
	await _bottom("army")
	# evolved looks: troops by diamond rank, heroes by stars
	var nth := 0
	for id in Game.owned_troops:
		Game.troop_ranks[id] = [10, 20, 30, 40, 50][nth % 5]
		nth += 1
	Game.hero_stars = {"captain": 3, "ranger": 5, "champion": 5, "stormcaller": 2}
	Game.changed.emit()
	await _shot("army_stages")
	for i in 70:
		await get_tree().process_frame
	await _shot("battle_stages")
	await _held_shots(main.battle, "battle_held")
	await _ring_shots()
	await _power_shots()
	await _tower_power_shots()
	await _catapult_shots()
	await _melee_shots()
	await _axe_shots()
	main._on_tab("heroes")
	await _shot("heroes_stages")
	main._troop_popup(Game.troop_def("mage"))
	await _shot("troop_card_stage")
	main._squad_popup(Game.hero_def("champion"))
	await _shot("hero_card_stage")
	Game.tower_stars = {"arrow": 1, "ballista": 4, "fire": 3, "lightning": 5, "frost": 2}
	Game.sigils = 200
	main._on_tab("towers")
	await _shot("towers_stages")
	for id in ["frost", "lightning"]:
		main._squad_popup(Game.B.towers.filter(func(d): return d.id == id)[0])
		await _shot("tower_card_" + id)
	var tower_party: StarParty = main._star_up(Game.B.towers.filter(func(d): return d.id == "ballista")[0], main.popup)
	for at in [1.6, 4.0]:
		tower_party.t = at
		await _shot("tower_star_%d" % int(at))
	tower_party.queue_free()
	Game.tower_stars = {}
	Game.sigils = 0
	main._close_popup()
	Game.troop_ranks = {}
	Game.hero_stars = {}
	main._on_tab("army")
	main._troop_popup(Game.troop_def("knight"))
	await _shot("troop_card")
	main._show_hint(main.popup.find_children("*", "PanelContainer", true, false).filter(func(h): return h.get_meta("hint", "") == "attackspeed")[0], "attackspeed")
	await _shot("icon_hint")
	main._squad_popup(Game.hero_def("champion"))
	await _shot("hero_card")
	main.counters.quiet = false
	await _celebration_shots()
	await _counter_shots()
	main.counters.quiet = true
	main._squad_popup(Game.hero_def("chaplain"))
	await _shot("hero_locked")
	main._squad_popup(Game.B.towers.filter(func(d): return d.id == "fire")[0])
	await _shot("tower_card")
	main._menu_popup()
	await _shot("settings")
	main._glossary_popup()
	await _shot("glossary")
	Game.daily_last_day = -1
	main._daily_popup()
	await _shot("daily")
	for e in [["daily_day2", 1, 1], ["daily_taken", 2, 0], ["daily_ads", 3, 1], ["daily_last", 6, 1], ["daily_all_taken", 0, 0]]:
		Game.daily_next = e[1]
		Game.daily_last_day = Game.today() - e[2]
		main._daily_popup()
		await _shot(e[0])
	Game.daily_next = 0
	Game.daily_last_day = -1
	for k in 2:  # one taken, one ready to take
		var mi: Dictionary = Game.daily_missions()[k]
		Game.mission_add(mi.id, int(mi.goal))
	Game.claim_mission(0)
	main._missions_popup()
	await _shot("missions")
	main._missions_popup(true)
	await _shot("missions_weekly")
	# offer packs: one of each kind, and the Shop with the offer on top
	for k in ["tower", "sigils", "hero"]:
		Game.offers.bought = false
		Game.offers.kind = k
		Game.offers.unit = {"hero": "oracle", "tower": "cannon", "sigils": ""}[k]
		main.offers_ui.update()
		main._close_popup()
		await _shot("offer_button_" + k)
		main.offers_ui.open()
		await _shot("offer_" + k)
	main._close_popup()
	main._on_tab("shop")
	await _shot("offer_shop")
	for k in [["offer_shop_2", 430], ["offer_shop_3", 5000]]:
		main.scroll.scroll_vertical = k[1]
		await _shot(k[0])
	main._on_tab("army")
	Game.hero_pass.roll()
	Game.hero_pass.day = Game.today()
	Game.hero_pass.day_maps = 17
	Game.hero_pass.maps = 127
	for n in range(1, 11):
		Game.hero_pass.claimed.free.append(n)
	main.pass_ui.open()
	await _shot("hero_pass")
	main.pass_ui.buy_popup()
	await _shot("hero_pass_buy")
	Game.hero_pass.bought = true
	for n in range(1, 11):
		Game.hero_pass.claimed.paid.append(n)
	main.pass_ui.open()
	await _shot("hero_pass_paid")
	main.pass_ui.open(99999)
	await _shot("hero_pass_end")
	Game.hero_pass.bought = false
	Game.pending_offline = 84200.0
	main._offline_popup()
	await _shot("welcome_back")
	# one offer per card after Welcome back (Wesley approved the pictures, 2026-12-23)
	var offers: Array = Game.B.offline_offers
	for id in ["no_ads", "d_small", "d_medium", "d_large", "starter", "hero_pass"]:
		main._close_popup()
		Game.B.offline_offers = [id]
		main._offer_card()
		await _shot("offer_card_" + id)
	Game.B.offline_offers = offers
	main._close_popup()
	Game.bought_once.append("no_ads")
	Game.pending_offline = 84200.0
	main._offline_popup()
	await _shot("welcome_back_no_ads")
	Game.bought_once.erase("no_ads")
	main._close_popup()
	Game.pending_offline = 84200.0
	Game.pending_offline = 0.0
	main._boost_popup()
	await _shot("boost")
	var boost_was := Game.boost_until
	for e in [["boost_on", 5400.0], ["boost_full", 14300.0]]:
		Game.boost_until = Game.now() + float(e[1])
		main._boost_popup()
		await _shot(e[0])
	Game.boost_until = boost_was
	main._consent_popup()
	await _shot("consent")
	main._alerts_popup(func(): pass)
	await _shot("event_alerts")
	main._close_popup()
	var ups_was := Game.glory_ups
	main._on_tab("prestige")
	await _shot("prestige_tab")
	Game.glory_ups = {"atk": 5, "hp": 5, "gold": 5, "heroes": 5, "walls": 5, "rate": 10, "start": 1, "away": 1, "speed": 2}
	Game.changed.emit()
	main._refresh()
	await _shot("prestige_tab_bought")
	var ui_lang := TranslationServer.get_locale()
	TranslationServer.set_locale("pt")
	main._names.clear()
	main._refresh()
	await _frames(3)
	var speed: Array = main.list.find_children("*", "PanelContainer", true, false).filter(func(p): return p.get_meta("hint", "") == "main_speed")
	main.scroll.scroll_vertical = 5000
	await _frames(2)
	main._show_hint(speed[0], "main_speed")
	await _shot("prestige_tab_label")
	TranslationServer.set_locale(ui_lang)
	main._names.clear()
	main._refresh()
	main.scroll.scroll_vertical = 5000
	await _shot("prestige_tab_end")
	Game.glory_ups = ups_was
	main._on_tab("army")
	main._reset_popup()
	await _shot("new_campaign")
	main._prestige_intro()
	await _shot("prestige_open")
	main._on_map_ended(false)
	await _shot("defeat")
	main._close_popup()
	Game.map = 30
	await _shot("map_with_diamond")
	# win bands; the map's end starts the next battle 1.2 s later, so wait before going on
	for k in [["map_cleared", 27], ["level_up", 30]]:
		Game.map = k[1]
		Game.best_map = k[1] - (1 if k[1] == 27 else 0)
		main.battle.won_gold = 3700.0
		main._on_map_ended(true)
		await get_tree().create_timer(0.5).timeout
		await _shot(k[0])
		await get_tree().create_timer(2.0).timeout
	Game.map = 27
	Game.best_map = 27
	main.battle.start()
	Game.troop_offer = ["mage", "knight", "shield"]
	main._troop_choice_popup()
	await _shot("choose")
	main._squad_popup(Game.hero_def("sage"))
	await _shot("hero_powers")
	main._close_popup()
	main.open_chat()
	await _chat_shots()
	main.chat_ui._close_sheet()
	main.chat_ui.close()
	# between two events: the pop-up about the next one, for each type, then with results of past events
	var lang := TranslationServer.get_locale()
	var from := Events.now()
	for ty in ["siege", "hunt", "horde"]:
		Events.time_shift = _rest_before(ty, from) - Game.now()
		main.open_events()
		await _shot("event_next_" + ty)
	Events.results = [{"id": 1, "type": "horde", "score": 3248, "room": "r1", "rank": 3, "claimed": false, "until": 4e9, "relaxed": false},
		{"id": 2, "type": "siege", "score": 3248, "room": "r1", "rank": -1, "claimed": false, "until": 4e9, "relaxed": false}]
	main._shown_results["1"] = true
	for l in ["pt", "ja"]:
		TranslationServer.set_locale(l)
		main.open_events()
		await _shot("event_next_results_" + l)
	TranslationServer.set_locale(lang)
	Events.results = []
	Events.time_shift = 0.0
	main._close_popup()
	# castle events, with the stars of the main game
	for i in 9:
		Game.hero_stars[Game.B.heroes[i].id] = [5, 3, 0][i % 3]
		Game.tower_stars[Game.B.towers[i].id] = [5, 3, 0][i % 3]
	for ty in ["siege", "hunt", "horde"]:
		Events.test_event(ty)
		main.open_events()
		await _frames(3)
		Events.st.gold = 1e7
		if ty == "siege":
			if Events.build("tower"):
				main.event_ui._show_offer()
				await _shot("event_choose")
				var ids: Array = Events.st.offer.ids
				var lang0 := TranslationServer.get_locale()
				TranslationServer.set_locale("pt")
				for k in [["tower", ["lightning", "fire", "cannon"]], ["tower", ["drum", "frost", "ballista"]], ["hero", ["chaplain", "captain", "ranger"]]]:
					Events.st.offer = {"kind": k[0], "ids": k[1]}
					main.event_ui._show_offer()
					await _shot("event_choose_" + str(k[1][0]))
				TranslationServer.set_locale(lang0)
				Events.st.offer = {"kind": "tower", "ids": ids}
				main._close_popup()
				Events.pick_offer(Events.st.offer.ids[0])
				main._close_popup()
			# placing a tower: the free wall spots glow on the field (SpotPicker)
			if Events.build("tower"):
				main.event_ui._pad_popup(Events.st.offer.ids[0])
				await _frames(4)
				await _shot("event_place_tower")
				main.event_ui.picker.queue_free()
				Events.pick_offer(Events.st.offer.ids[0])
			if Events.build("tower"):
				Events.pick_offer(Events.st.offer.ids[0])
			if Events.build("hero"):
				Events.pick_offer(Events.st.offer.ids[0])
		if ty == "hunt":
			await _hunt_shots()
			# the Hunt's upgrades in the same frame, in Portuguese
			var loc1 := TranslationServer.get_locale()
			TranslationServer.set_locale("pt")
			main.event_ui.tab = "heroes"
			main.event_ui.refresh()
			for lp in [0]:
				EventUI.lv_pos = lp
				main.event_ui.refresh()
				await _frames(6)
				await _shot("event_hunt_lv_%d" % lp)
			EventUI.lv_pos = 0
			TranslationServer.set_locale(loc1)
			main.event_ui.refresh()
			main.event_ui.close()
			await _frames(2)
			continue
		if ty == "horde":
			for i in 4:
				if Events.build("tower"):
					Events.pick_offer(Events.st.offer.ids[0])
			for i in 2:
				if Events.build("hero"):
					Events.pick_offer(Events.st.offer.ids[0])
			Events.st.gold = 1e7
			for id in Events.st.pads + Events.st.heroes:
				for i in 12:
					Events.buy_level(id)
			for i in 8:
				Events.buy_fire("fire_reach")
			for i in 12:
				Events.buy_fire("fire_torches")
			Events._start_sim()
			if Events.build("tower"):  # the free spots around the bonfire (SpotPicker)
				for i in 60:
					Events.castle_step(0.08)
				main.event_ui._pad_popup(Events.st.offer.ids[0])
				await _frames(4)
				await _shot("event_horde_place")
				main.event_ui.picker.queue_free()
				Events.st.offer = {}
				Events._start_sim()
			main.event_ui.tab = "heroes"
			for cols in [4]:   # the bonfire upgrades above the heroes (Wesley picked 4 in a row)
				EventUI.fire_cols = cols
				main.event_ui.refresh()
				for i in 40:
					Events.castle_step(0.08)
				await _frames(6)
				await _shot("event_horde_ups_%d" % cols)
				var loc0 := TranslationServer.get_locale()
				TranslationServer.set_locale("pt")   # the longest names: they must stay on one line
				for lp in [0]:   # the upgrades' Lv on the icon's corner (Wesley picked it)
					EventUI.lv_pos = lp
					main.event_ui.refresh()
					await _frames(6)
					await _shot("event_horde_lv_%d" % lp)
				EventUI.lv_pos = 0
				TranslationServer.set_locale(loc0)
				main.event_ui.refresh()
			EventUI.fire_cols = 4
			main.event_ui.refresh()
		for i in (110 if ty == "horde" else 250):
			Events.castle_step(0.08)
		Events.sim.fx.clear()  # too many at once: show only what flies now
		await _frames(25)
		await _shot("event_" + ty)
		for won in [true, false]:
			Events.level_ended.emit(won, Events._won_text(Events.sim, 12) if won else Events._lost_text(Events.sim), 1240.0 if won else 0.0)
			await get_tree().create_timer(0.4).timeout
			await _shot("event_%s_%s" % [ty, "won" if won else "lost"])
		await get_tree().create_timer(2.0).timeout
		if ty == "horde":
			var s: BattleSim = Events.sim
			s.gate_hp = s.gate_max * 0.25   # hurt: the light is small
			s.camp.quiet = 0.0
			await _frames(3)
			await _shot("event_horde_hurt")
			s.gate_hp = s.gate_max
			s.camp.charge = 1.0
			for i in 90:
				Events.castle_step(0.03)
				if s.camp.ring > 6.0:
					break
			await _shot("event_horde_flame")
			for t in ["towers", "rebuild"]:
				main.event_ui.tab = t
				main.event_ui.refresh()
				await _shot("event_horde_" + t)
		if ty == "siege":
			# Castle Siege: orc drummers on the earth between the roads, berserk orcs (claw circles)
			await _frames(3)
			await _shot("event_drummers_on")
			await _event_ring_shots()
			for t in ["towers", "heroes", "rebuild", "shop", "ranking"]:
				main.event_ui.tab = t
				main.event_ui.refresh()
				await _shot("event_" + t)
			main.event_ui._unit_popup(Events.def_of(Events.st.pads[-1]), "tower")
			await _shot("event_tower_card")
			main._close_popup()
			Events.st.best = 1200
			Events.st.best_rate = 11.0
			main.event_ui.tab = "shop"
			var start_was: float = Events.st.start
			Events.st.start = Events.now() - 5.0 * 3600.0   # the promotion of the x2 is on
			main.event_ui.refresh()
			main.event_ui.scroll.scroll_vertical = 0
			await _shot("event_shop")
			for k in [["event_shop_2", 430], ["event_shop_time", 870], ["event_shop_3", 5000]]:
				main.event_ui.scroll.scroll_vertical = k[1]
				await _shot(k[0])
			var shop_lang := TranslationServer.get_locale()
			TranslationServer.set_locale("pt")
			main.event_ui.refresh()
			await get_tree().process_frame
			main.event_ui.scroll.scroll_vertical = 5000
			var boost_card: Array = main.event_ui.list.find_children("*", "PanelContainer", true, false).filter(func(p): return str(p.get_meta("hint_words", [""])[0]).begins_with(tr("Battle gold")))
			main._show_hint(boost_card[0], "gold")
			await _shot("event_shop_boost_hint")
			TranslationServer.set_locale(shop_lang)
			main.event_ui.refresh()
			for it in Events.shop_items():
				if it.has("gold_x"):
					main.event_ui._offer_card(it)
					await _shot("event_offer_" + str(it.id))
					main._close_popup()
			Events.st.start = start_was - 86400.0
			main.event_ui.scroll.scroll_vertical = 0
			main.event_ui.refresh()
			await _shot("event_shop_no_promo")
			main.event_ui._away_popup(76500.0)
			await _shot("event_welcome_back")
			main._close_popup()
			for it in Events.shop_items():
				if it.id == "ev_x2":
					Events.buy(it)
			main.event_ui.refresh()
			main.event_ui.scroll.scroll_vertical = 0
			await _shot("event_shop_x2")
			for it in Events.shop_items():
				if it.id == "ev_x3":
					main.event_ui._offer_card(it)
					await _shot("event_offer_replace")
					main._close_popup()
			Events.st.start = start_was
			Events.st.bought["ev_x3"] = 1
			main.event_ui.refresh()
			await _shot("event_shop_x3")
			main.event_ui._offer_card(Events.shop_items()[3])
			await _shot("event_offer_x3_x5")
			main._close_popup()
			Events.st.bought.erase("ev_x3")
			main.event_ui.refresh()
			main.event_ui._activities_popup()
			await _shot("event_activities")
			var best_was: int = Events.st.best
			var claimed_was: Array = Events.st.claimed.duplicate()
			Events.st.best = 2340
			Events.st.claimed = [0, 1]
			main.event_ui._activities_popup()
			await _shot("event_activities_ready")
			Events.st.best = best_was
			Events.st.claimed = claimed_was
			main._close_popup()
			# a made-up room for the ranking
			var names := ["IronOwl_2207", "DarkBoar_1348", "GreyWolf_5120", "Tobi_77", "Marina", "StoneFox", "StormTusk_4861", "Lena", "OrcEater", "Kenji", "Bruno_R"]
			Events.board = []
			for k in names.size():
				Events.board.append({"n": names[k], "s": 6240 - k * 437, "me": k == 6, "crown": k in [0, 6]})
			Events.my_rank = 7
			var lang_was := TranslationServer.get_locale()
			TranslationServer.set_locale("pt")   # as Wesley sees it
			main.event_ui.tab = "ranking"
			main.event_ui.refresh()
			await _frames(4)
			await _shot("event_live_ranking")
			main.counters.quiet = false
			await _event_thanks_shots()
			main.counters.quiet = true
			_hide_test_note(main.event_ui)
			main.event_ui.scroll.scroll_vertical = 0
			await _shot("event_live_ranking_top")
			for k in names.size():   # the player second
				Events.board[k].me = k == 1
			Events.my_rank = 2
			main.event_ui._shown_tab = ""
			main.event_ui.refresh()
			_hide_test_note(main.event_ui)
			await _shot("event_live_ranking_2nd")
			Events.my_rank = -1
			TranslationServer.set_locale(lang_was)
			main.event_ui._prizes_popup()
			await _shot("event_prizes")
			Events.board = []
			main._close_popup()
		main.event_ui.close()
		await _frames(2)
	main._shown_results["1"] = true  # no second popup from main
	for rank in [3, 1, 2, 7]:
		Events.results = [{"id": 1, "type": "siege", "score": 3248, "room": "r1", "rank": rank, "claimed": false, "until": 4e9, "relaxed": false, "sigil_x": 2.0 if rank == 2 else 1.0}]
		var res := EventUI.results_popup(main, 0)
		main.add_child(res)
		await _shot("event_results" if rank == 3 else "event_results_%d" % rank)
		res.queue_free()
	Events.results = []
	# every place in every light and weather, each picture on another of its ten maps
	main.battle.paused = true
	Game.map = 55
	for place in Looks.ORDER:
		var n := 0
		for sky in ["clear"] + Looks.SKIES[place]:
			for time in ["day", "night"]:
				main.battle.sim.force_layout = Looks.ORDER.find(place) * 10 + n % 10
				main.battle.force_look = "%s-%s-%s" % [place, time, sky]
				n += 3
				await _fight()
				await _shot("place_%s_%s_%s" % [place, time, sky])
	main.battle.sim.force_layout = 0
	main.battle.force_look = "campos-day-clear"
	await _fight()
	main.battle.sim.gates_taken[0] = true   # blue shield and cloth on the gate
	await _shot("gate_taken")
	Game.reset()
	Game.prestige_told = true
	print("SHOTS DONE")
	get_tree().quit()


## Warlord Hunt: towers on the lava rocks, three heroes, each boss, his big blow, the fury.
func _hunt_shots() -> void:
	var ui: Control = main.event_ui
	await _shot("hunt_empty")
	Events.st.gold = 1e12
	for i in 6:
		if Events.build("tower"):
			if i == 0:
				ui._pad_popup(Events.st.offer.ids[0])
				await _shot("hunt_place_tower")
				ui.picker.queue_free()
			Events.pick_offer(Events.st.offer.ids[0])
	for i in 3:
		if Events.build("hero"):
			if i == 0:
				ui._show_offer()
				await _shot("hunt_choose_hero")
				main._close_popup()
			Events.pick_offer(Events.st.offer.ids[0])
	for id in Events.st.pads:
		Events.st.levels[id] = 14
	for id in Events.st.heroes:
		Events.st.levels[id] = 48
	for i in 6:
		Events.buy_hunt_up("break")
		Events.buy_hunt_up("dodge")
		Events.buy_hunt_up("time")
	Events.st.gold = 184000.0
	Events._refresh_sim()
	ui.tab = "heroes"
	ui.refresh()
	var s := Events.sim
	for lv in [46, 47, 48, 49, 50]:   # one of each kind
		s.start_castle(s.cc, lv)
		var kind := int(s.hunt.kind)
		await _hunt_until(func(): return int(s.hunt.phase) == HuntBattle.FIGHT, 5.0)
		await _hunt_until(func(): return false, 2.0)
		await _shot("hunt_boss_%d" % kind)
		await _hunt_until(func(): return false, 0.35)
		await _shot("hunt_numbers_%d" % kind)
		if kind == 1:
			main.saver.show_stage(BatterySaver.DIM)
			await _shot("saver_hunt")
			main.saver.show_stage(BatterySaver.BLACK)
			await _shot("saver_hunt_black")
			main.saver.wake()
		await _hunt_until(func(): return not s.hunt.blow.is_empty() and float(s.hunt.blow.t) < 0.7, 12.0)
		await _shot("hunt_blow_%d" % kind)
		await _hunt_until(func(): return s.hunt.blow.is_empty(), 3.0)
		await _shot("hunt_land_%d" % kind)
		s.hunt.boss.hp = float(s.hunt.boss.maxhp) * 0.25
		s.hunt.seen_hp = s.hunt.boss.hp
		for p in ["helm", "shoulder"]:
			s.hunt.parts[p].hp = 0.0
		s.hunt.focus = "weapon"
		await _hunt_until(func(): return false, 1.0)
		await _shot("hunt_fury_%d" % kind)
	# no hero standing: the jump, the lava wave, the slowed towers, the crust breaking when one is back
	s.start_castle(s.cc, 46)
	await _hunt_until(func(): return int(s.hunt.phase) == HuntBattle.FIGHT, 5.0)
	for u in s.units:
		if u.team > 0:
			u.hp = 0.0
	await _hunt_until(func(): return HuntBattle.jumping(s) and float(s.hunt.stomp_t) < 0.25, 5.0)
	await _shot("hunt_stomp_0")
	await _hunt_until(func(): return float(s.hunt.crust) > 0.0, 5.0)
	await _hunt_until(func(): return false, 0.25)
	await _shot("hunt_stomp_1")
	await _hunt_until(func(): return false, 0.6)
	await _shot("hunt_stomp_2")
	await _hunt_until(func(): return false, 2.2)
	await _shot("hunt_stomp_3")
	await _hunt_until(func(): return not s._hero_dead.is_empty() and float(s.hunt.crust) <= 0.0, 8.0)
	await _hunt_until(func(): return false, 0.15)
	await _shot("hunt_stomp_4")
	# the Ice Tower: its three shards fly to the boss
	if not Events.st.pads.has("frost"):
		Events.st.pads[2] = "frost"
	Events.st.levels["frost"] = 14
	Events._refresh_sim()
	s.start_castle(s.cc, 46)
	await _hunt_until(func(): return int(s.hunt.phase) == HuntBattle.FIGHT, 5.0)
	for i in 4:
		await _hunt_until(func(): return false, 0.36)
		await _shot("hunt_ice_%d" % i)
	s.start_castle(s.cc, 52)
	await _hunt_until(func(): return int(s.hunt.phase) == HuntBattle.FIGHT, 5.0)
	s.hunt.parts.helm.hp = 0.01
	await _hunt_until(func(): return float(s.hunt.stun) > 0.0, 5.0)
	await _hunt_until(func(): return false, 0.2)
	await _shot("hunt_stun")
	s.hunt.boss.hp = 0.01
	await _hunt_until(func(): return int(s.hunt.phase) == HuntBattle.FALL and float(s.hunt.t) < 0.5, 5.0)
	await _shot("hunt_fall")
	for t in ["towers", "rebuild"]:
		ui.tab = t
		ui.refresh()
		await _shot("hunt_" + t)
	main.prestige_ui.open_event(func(): pass)
	await _shot("prestige_event")
	main._close_popup()


## Plays the hunt in small steps, with the pictures following, until cond or max_s of battle time.
## A time in the pause before the next event of this type, 11:24:08 before its start.
func _rest_before(type: String, from: float) -> float:
	var t := from
	for i in 12:
		var ev := EventSchedule.info_at(Events.cfg(), t)
		if ev.type == type and float(ev.start) - 41048.0 > from and EventSchedule.info_at(Events.cfg(), float(ev.start) - 41048.0).phase == "rest":
			return float(ev.start) - 41048.0
		t = float(ev.end) + 1.0
	return from


func _hunt_until(cond: Callable, max_s: float) -> void:
	var t := 0.0
	while t < max_s and not cond.call():
		for i in 2:
			Events.castle_step(0.03)
			t += 0.03
		await get_tree().process_frame


## The open chat with sample messages, then its sheets.
func _chat_shots() -> void:
	var ui: Control = main.chat_ui
	var now := Time.get_unix_time_from_system()
	Chat.set_process(false)  # no polling: it would replace the sample messages
	Chat.online = true
	Chat.connected = true
	Chat.uid = "me"
	Chat.my_name = "GreyOwl42"
	Chat.free_change_used = false
	Chat.intro_seen = true
	Chat.msgs = []
	var lines := [["a", "IronBoar17", 9, "Map 40 with the ballista is so much easier"],
		["b", "MossKnight", 5, "Which hero first, Captain or Ranger?"],
		["c", "TorchFox88", 12, "Captain. He keeps the front line alive"],
		["me", "GreyOwl42", 6, "Same here, then Ranger"],
		["b", "MossKnight", 5, "Thanks! Saving diamonds now"],
		["d", "CastleCrow", 7, "Horde Night starts tomorrow, who is ready?"],
		["me", "GreyOwl42", 6, "Ready!"]]
	for i in lines.size():
		var ln: Array = lines[i]
		Chat.msgs.append({"id": str(i), "u": ln[0], "n": ln[1], "l": ln[2], "t": ln[3], "ts": (now - 60.0 * (12 - i)) * 1000.0, "r": 0})
	ui._close_sheet()
	ui._rebuild()
	await _shot("chat")
	ui.player_sheet(Chat.msgs[1])
	await _shot("chat_player")
	ui.report_sheet(Chat.msgs[1])
	await _shot("chat_report")
	ui._room_sheet()
	await _shot("chat_rooms")
	ui.settings_sheet()
	await _shot("chat_settings")
	ui.name_card()
	await _shot("chat_name")
	ui.ticket_sheet()
	await _shot("chat_ticket")
	Chat.online = false


## The open tab scrolled to its end.
func _bottom(tab_name: String) -> void:
	await _frames(2)
	main.scroll.scroll_vertical = 99999
	await _shot(tab_name + "_end")


func _fight() -> void:
	main.battle.start()
	for k in 260:
		main.battle.sim.step(0.08)
	main.battle.sim.fx.clear()
	main.battle.fx.clear()
	main.battle.paused = false  # a moment of real time, for shots in the air and falling bodies
	await _frames(15)


## Heal and buff circles from the real rules: a hurt army with a Chaplain and a Sage, then in the
## event the same two with a Warlord and an Oracle.
func _ring_shots() -> void:
	var was: Array = Game.hero_selected.duplicate()
	Game.hero_owned.append_array(["chaplain", "sage"])
	Game.hero_selected = ["chaplain", "sage", "captain"]
	main.battle.start()
	var sim: BattleSim = main.battle.sim
	for k in 200:
		sim.step(0.05)
	await _hurt_and_heal(main.battle, "battle_rings")
	await _buff_shots()
	Game.hero_owned = Game.hero_owned.filter(func(id): return not id in ["chaplain", "sage"])
	Game.hero_selected = was
	main.battle.start()


## Every hero ability at 1 star by day and at 5 stars by night: a small fight in the middle of the
## single lane, played by the real rules on a clock of its own. [hero, seconds after the cast for each picture].
func _power_shots() -> void:
	var view: BattleView = main.battle
	var sim: BattleSim = view.sim
	var stars: Dictionary = Game.hero_stars
	view.set_process(false)
	for h in [["captain", 0.15, 0.45], ["ranger", 0.3, 0.45, 1.4], ["chaplain", 0.35, 0.8], ["warlord", 0.2, 0.55, 1.0], ["sharpshooter", 0.0, 0.12],
			["sage", 0.4, 1.3], ["champion", 0.6, 1.5], ["stormcaller", 0.5, 1.2], ["oracle", 0.3, 1.5, 5.15], ["warden", 0.2, 1.2]]:
		for st in [1, 5]:
			var id: String = h[0]
			view.force_look = "campos-day-clear" if st == 1 else "campos-night-clear"
			Game.hero_stars = {id: st}
			view.fx.clear()
			Game.setup_map(sim)
			sim.hero_stars = {id: st}
			sim.heroes = []
			sim.force_layout = 1   # one wide road
			sim.start_map(1)
			sim.units.clear()
			var mid := sim.W / 2.0
			var row := sim.H * 0.5
			for i in 16:
				var tr_def: Dictionary = Game.B.troops[i % 10]
				var t := sim._make_unit(tr_def, 1, mid + (i % 8 - 3.5) * 1.9, row + 1.5 + 2.2 * (i / 8) + 0.5 * (i % 3), 400.0)
				t.hp = t.maxhp * 0.6
				sim.units.append(t)
			for i in 20:
				var o := sim._make_unit(sim._orc_def(["grunt", "goblin", "brute", "orc_archer", "grunt"][i % 5]), -1, mid + (i % 7 - 3.0) * 1.7 + 0.4 * (i % 2), row - 2.2 - 1.7 * (i / 7), 40.0)
				o.gold = 1.0
				sim.units.append(o)
			var hero := sim._make_unit(Game.hero_def(id), 1, mid, row, 400.0)
			hero.hero = true
			hero.share = 0.0
			hero.own_hp = hero.maxhp
			sim.units.append(hero)
			HeroPowers.on_spawn(sim, hero)
			hero.pcd = 0.3
			hero.shots = 9
			for k in 200:
				if h[1] == 0.0 and hero.tg != null and hero.t > 0.0 and hero.t < 0.12:
					await _power_shot(view, "%s_%d_1" % [id, st])
					hero.t = 0.0
				_step(view, 0.033)
				if int(hero.get("casts", 0)) > 0:
					break
			if int(hero.get("casts", 0)) == 0:
				print("NO CAST: ", id, " ", st)
			var at := 0.0
			for i in range(1, h.size()):
				while at < h[i]:
					_step(view, 0.033)
					at += 0.033
				if h[i] > 0.0:
					await _power_shot(view, "%s_%d_%d" % [id, st, i])
	view.force_look = ""
	view.sim.force_layout = -1
	Game.hero_stars = stars
	view.set_process(true)
	view.start()


## Every tower ability at 1 star by day and at 5 stars by night. [tower, seconds after the cast for each picture].
func _tower_power_shots() -> void:
	var view: BattleView = main.battle
	var sim: BattleSim = view.sim
	view.set_process(false)
	for h in [["arrow", 0.12, 0.35], ["spike", 0.3, 1.5], ["drum", 0.2, 0.5], ["ballista", 0.2, 0.7], ["catapult", 0.25, 1.0],
			["frost", 0.25, 1.0], ["cannon", 0.2, 0.55, 1.0], ["fire", 0.4, 1.8], ["lightning", 0.25, 0.55]]:
		for st in [1, 5]:
			var id: String = h[0]
			view.force_look = "campos-day-clear" if st == 1 else "campos-night-clear"
			Game.tower_stars = {id: st}
			view.fx.clear()
			Game.setup_map(sim)
			sim.tower_stars = {id: st}
			sim.tower_defs = Game.B.towers.filter(func(d): return d.id == id)
			sim.heroes = []
			sim.force_layout = 1   # one wide road
			sim.start_map(1)
			sim.units.clear()
			var t: Dictionary = sim.towers[0]
			var road := sim.W / 2.0   # the road beside the tower
			for x in int(sim.W):
				if not sim.is_high(x + 0.5, t.y) and (sim.is_high(road, t.y) or absf(x + 0.5 - t.x) < absf(road - t.x)):
					road = x + 0.5
			road += signf(road - t.x) * 2.5
			for i in 24:
				var o := sim._make_unit(sim._orc_def(["grunt", "goblin", "brute", "orc_archer", "grunt"][i % 5]), -1, road + (i % 6 - 2.5) * 1.2 + 0.4 * (i % 2), t.y + 1.0 - 1.7 * (i / 6), 400.0)
				o.gold = 1.0
				sim.units.append(o)
			for i in 8:
				sim.units.append(sim._make_unit(Game.B.troops[i], 1, t.x + signf(sim.W / 2.0 - t.x) * (4.0 + i % 4), t.y + 1.0 + i / 4, 400.0))
			t.pcd = 0.3
			var cast := false
			for k in 60:
				_step(view, 0.033)
				if t.pcd > 1.0:
					cast = true
					break
			if not cast:
				print("NO CAST: ", id, " ", st)
			var at := 0.0
			for i in range(1, h.size()):
				while at < h[i]:
					_step(view, 0.033)
					at += 0.033
				await _power_shot(view, "tower_%s_%d_%d" % [id, st, i])
	view.force_look = ""
	view.sim.force_layout = -1
	Game.tower_stars = {}
	view.set_process(true)
	view.start()


## Every melee fighter at the same moment of its blow: pulled back, forward, hit, follow-through; first and
## second blow (Captain, Champion and Berserker have two), first and last look.
func _melee_shots() -> void:
	var view: BattleView = main.battle
	var sim: BattleSim = view.sim
	var ranks: Dictionary = Game.troop_ranks
	var stars: Dictionary = Game.hero_stars
	view.set_process(false)
	view.force_look = "campos-day-clear"
	var ids := ["militia", "spearman", "swordsman", "shield", "berserker", "knight", "captain", "warlord", "champion"]
	for st in [0, 5]:
		Game.troop_ranks = {}
		Game.hero_stars = {}
		for id in ids:
			if Game.hero_def(id).is_empty():
				Game.troop_ranks[id] = st * 10
			else:
				Game.hero_stars[id] = maxi(1, st)
		view.fx.clear()
		Game.setup_map(sim)
		sim.heroes = []
		sim.force_layout = 1   # one wide road
		sim.start_map(1)
		sim.units.clear()
		sim.lag = 0.0
		for i in ids.size():
			var hero: bool = i >= 6
			var def: Dictionary = Game.hero_def(ids[i]) if hero else Game.troop_def(ids[i])
			var at := Vector2(sim.W / 2.0 + (i % 3 - 1) * 5.0, sim.H * 0.4 + i / 3 * 6.0)
			var o := sim._make_unit(sim._orc_def("brute" if hero else "grunt"), -1, at.x, at.y, 4000.0)
			o.gold = 1.0
			var u := sim._make_unit(def, 1, at.x, at.y + float(o.r) + float(def.r) + float(def.range) * 0.7, 4000.0)
			u.hero = hero
			u.tg = o
			sim.units.append(u)
			sim.units.append(o)
		var k := 0
		for turn in 2:
			for x in [-0.12, -0.05, 0.02, 0.14]:
				for u in sim.units:
					if u.team > 0:
						u.swing = turn if x < 0.0 else turn + 1
						u.swung = Time.get_ticks_msec() / 1000.0
						u.t = -x if x < 0.0 else float(u.cd) - x
						u.last_t = u.t
						u.vx = 0.0
						u.vy = 0.0
				await _power_shot(view, "melee_%d_%d" % [st, k])
				k += 1
	view.force_look = ""
	view.sim.force_layout = -1
	Game.troop_ranks = ranks
	Game.hero_stars = stars
	view.set_process(true)
	view.start()


## Axes up close (blade toward the enemy, 2026-12-24): Berserkers and the Warlord against the warboss,
## with the first and the last look. A few moments of the fight, so every arm move shows.
func _axe_shots() -> void:
	var view: BattleView = main.battle
	var sim: BattleSim = view.sim
	var ranks: Dictionary = Game.troop_ranks
	var stars: Dictionary = Game.hero_stars
	view.set_process(false)
	view.force_look = "campos-day-clear"
	for st in [0, 5]:
		Game.troop_ranks = {"berserker": st * 10}
		Game.hero_stars = {"warlord": st}
		view.fx.clear()
		Game.setup_map(sim)
		sim.heroes = []
		sim.force_layout = 1   # one wide road
		sim.start_map(1)
		sim.units.clear()
		var mid := sim.W / 2.0
		var row := sim.H * 0.5
		var axe_def: Dictionary = Game.B.troops.filter(func(d): return d.id == "berserker")[0]
		for i in 5:
			sim.units.append(sim._make_unit(axe_def, 1, mid + (i - 2) * 1.8, row + 2.0, 4000.0))
		var hero := sim._make_unit(Game.hero_def("warlord"), 1, mid + 5.5, row + 2.2, 4000.0)
		hero.hero = true
		hero.share = 0.0
		hero.own_hp = hero.maxhp
		sim.units.append(hero)
		var big := sim._make_unit(sim._orc_def("warboss"), -1, mid, row - 2.0, 4000.0)
		big.gold = 1.0
		sim.units.append(big)
		for i in 4:
			var o := sim._make_unit(sim._orc_def("grunt"), -1, mid + [-4.5, -2.6, 2.8, 5.0][i], row - 1.0, 4000.0)
			o.gold = 1.0
			sim.units.append(o)
		for i in 4:
			for k in [6, 28, 7, 9][i]:
				_step(view, 0.033)
			await _power_shot(view, "axes_%d_%d" % [st * 10, i])
	view.force_look = ""
	view.sim.force_layout = -1
	Game.troop_ranks = ranks
	Game.hero_stars = stars
	view.set_process(true)
	view.start()


func _step(view: BattleView, dt: float) -> void:
	view.sim.step(dt)
	view.fx.sync(view.sim, dt)


func _power_shot(view: BattleView, shot_name: String) -> void:
	view._sync_ground()
	view.queue_redraw()
	await _shot("power_" + shot_name)


## Numbers in the colour of the buff: list and cards of an army with every buff at once.
func _buff_shots() -> void:
	main.battle.paused = true
	var sim: BattleSim = main.battle.sim
	for i in Game.owned_troops.size():   # one of each troop: none may be alive at this moment
		sim.units.append(sim._make_unit(Game.troop_def(Game.owned_troops[i]), 1, 6.0 + i % 4 * 2.0, 22.0 + i / 4 * 2.0, 1.0))
	for u in sim.units:
		if u.team > 0:
			u.haste = 0.33
			u.dmgb = 0.2
			u.shield = 0.3 if u.hero else 0.0
			u.hp = u.maxhp * (0.8 if u.hero else 1.2)
	main._on_tab("army")
	await _frames(20)
	await _shot("buff_list")
	main._troop_popup(Game.troop_def(Game.owned_troops[0]))
	await _frames(20)
	await _shot("buff_troop_card")
	main._close_popup()
	main._squad_popup(Game.hero_def("sage"))
	await _frames(20)
	await _shot("buff_hero_card")
	main._close_popup()
	main.battle.paused = false


func _event_ring_shots() -> void:
	var view: BattleView = main.event_ui.view
	var keep: Array = view.sim.units.duplicate()
	view.sim.units = keep.filter(func(u): return u.team < 0 and u.y < 19.0)
	for h in [["warlord", 7.6, 21.0], ["chaplain", 6.6, 23.6], ["sage", 11.4, 23.2], ["champion", 11.0, 20.6], ["oracle", 9.0, 26.5], ["captain", 6.6, 27.0]]:
		var u: Dictionary = view.sim._make_unit(Game.hero_def(h[0]), 1, h[1], h[2], 1.0)
		u.hero = true
		view.sim.units.append(u)
	if not view.sim.units.any(func(u): return u.team > 0 and u.def.id == Events.st.heroes[0]):   # the hero of the list
		var own: Dictionary = view.sim._make_unit(Events.def_of(Events.st.heroes[0]), 1, 9.0, 23.8, 1.0)
		own.hero = true
		view.sim.units.append(own)
	await _hurt_and_heal(view, "event_rings")
	view.paused = true
	Events.set_process(false)
	main.event_ui.tab = "heroes"
	main.event_ui.refresh()
	await _frames(20)
	await _shot("buff_event_list")
	main.event_ui._unit_popup(Events.def_of(Events.st.heroes[0]), "hero")
	await _frames(20)
	await _shot("buff_event_card")
	main._close_popup()
	view.paused = false
	Events.set_process(true)
	view.sim.units = keep


## Every unit of the player at 40% life, then one step with a heal from each healer.
func _hurt_and_heal(view: BattleView, shot_name: String) -> void:
	Events.set_process(false)
	view.paused = true
	for u in view.sim.units:
		if u.team > 0:
			u.hp = u.maxhp * 0.4
	view.sim._build_grid()
	view.sim._auras()
	for u in view.sim.units:
		if u.team > 0 and float(u.def.get("heal", 0.0)) > 0.0:
			u.t = 0.0
			view.sim._support(u, 0.05)
	view.sim.fx.clear()
	await get_tree().create_timer(0.3).timeout
	await _shot(shot_name)
	view.paused = false
	Events.set_process(true)


## Circles of what holds a unit back: stunned, frozen, slowed, and slowed with a buff.
func _held_shots(view: BattleView, shot_name: String) -> void:
	var was := view.paused
	view.paused = true
	var n := 0
	for u in view.sim.units:
		u.haste = 0.3 if n % 4 == 3 else 0.0
		u.dmgb = 0.0
		u.shield = 0.0
		u.erase("heal_at")
		u.slow = 0.4 if n % 4 >= 2 else 0.0
		u.stun = 2.0 if n % 4 < 2 else 0.0
		u.ice = 2.0 if n % 4 == 1 else 0.0
		n += 1
	await _frames(3)
	await _shot(shot_name)
	for u in view.sim.units:
		u.stun = 0.0
		u.ice = 0.0
	view.paused = was


## The line only a test event has above the ranking, so the picture is what players see.
func _hide_test_note(ui) -> void:
	for l in ui.list.find_children("*", "Label", true, false):
		if l.text == tr("Test event: made-up players on this phone only, no prizes.") and not l.is_queued_for_deletion():
			l.hide()


## The battery saver over the main game: dimmed, black, and with the battle lost.
func _saver_shots() -> void:
	await _fight()
	main.battle.sim.kill_target = 99999   # no victory in the middle
	main.saver.show_stage(BatterySaver.DIM)
	Game.gold += 18200.0
	await _frames(20)
	await _shot("saver_dim")
	main.saver.show_stage(BatterySaver.BLACK)
	await _shot("saver_black")
	main.battle.sim.state = "failed"
	main.saver._update()
	await _shot("saver_black_fell")
	main.saver.wake()
	main.battle.sim.state = "failed"
	main._defeat_popup()
	main.saver.show_stage(BatterySaver.DIM)
	await _shot("saver_dim_fell")
	main.saver.wake()
	main._close_popup()
	Game.gold -= 18200.0
	main.battle.start()


## Every effect over the screen, stopped at one moment.
func _fx_shot(shot_name: String, at: float) -> void:
	for c in main.get_children():
		if c is Sparkle:
			c.hold = true
			c.t = at
	await _shot(shot_name)


func _fx_clear() -> void:
	for c in main.get_children():
		if c is Sparkle:
			c.t = 99.0
			c.hold = false
	await _frames(4)


## The card of a purchase, then the screen's reaction at the given moments.
func _card_shot(shot_name: String, at: Array) -> void:
	await _frames(2)
	var card = main.popup
	card.stop_at(2.0)
	await _shot("thanks_" + shot_name)
	card.done.call()
	if main.celebrating():   # a pack's hero or tower: over the whole screen first
		main._party.stop_at(4.4)
		await _shot("thanks_%s_party" % shot_name)
		main._party.done.call()
		main._party.queue_free()
	await _frames(8)
	for k in at.size():
		await _fx_shot("thanks_%s_%d" % [shot_name, k + 1], at[k])
	await _fx_clear()


## Hero star, shine and purchases of 0.19.40, as Wesley sees them (Portuguese).
func _celebration_shots() -> void:
	var lang := TranslationServer.get_locale()
	TranslationServer.set_locale("pt")
	main._names.clear()
	main._on_tab("heroes")
	var cap := Game.hero_def("captain")
	Game.hero_stars = {"captain": 1}
	Game.sigils = 12
	main._refresh()
	main._squad_popup(cap)
	await _frames(4)
	var b: Array = main.popup.find_children("*", "Button", true, false).filter(func(x): return x.text == "12 / 10")
	var party: StarParty = main._star_up(cap, b[0])
	for k in [0.7, 1.65, 2.45, 4.4]:
		party.stop_at(k)
		await _shot("star_party_%d" % int(k * 100))
	party.done.call()
	party.queue_free()
	await get_tree().create_timer(0.12).timeout
	await _shot("star_party_end")
	Game.points = 60
	main._on_tab("prestige")
	await _frames(3)
	for x in main.list.find_children("*", "Button", true, false):
		if x.has_meta("up") and not x.disabled:
			x.pressed.emit()
			break
	await get_tree().create_timer(0.1).timeout
	await _shot("prestige_shine")
	main._close_popup()
	main._on_tab("shop")
	var by := func(id): return Game.B.shop.filter(func(x): return x.id == id)[0]
	for e in [["d_large", [0.55, 0.95]], ["starter", [0.3]], ["no_ads", [0.75]]]:
		main._buy_item(by.call(e[0]))
		await _card_shot(e[0], e[1])
	await _shot("boost_gold")
	main.battle.won_gold = 3700.0
	var band := ResultBand.new(main, true, tr("VICTORY!"), tr("Map %d cleared") % 27, "army")
	band.add_prize(main, 3700.0, 5, 2)
	ResultBand.show_on(main.battle, band, 9.0)
	await get_tree().create_timer(0.5).timeout
	await _shot("boost_victory")
	band.queue_free()
	Game.boost_until = 0.0
	Game.bought_once.clear()
	main._on_tab("army")
	for u in [["hero", "oracle"], ["sigils", ""]]:
		Game.sigils += 10
		Game.diamonds += 500 if u[1] != "" else 0
		main.thanks.pack({"name": tr("Oracle") if u[1] != "" else tr("Sigils"), "look": "supreme" if u[1] != "" else "lux", "unit": u[1], "kind": u[0], "gets": [["sigil", "+10"], ["boost", "4 h"], ["diamond", "+500"]], "sigils": 10})
		await _card_shot("pack_" + u[0], [0.4, 0.9])
	main._on_tab("army")
	Game.hero_pass.roll()
	Game.hero_pass.day = Game.today()
	Game.hero_pass.maps = 27
	Game.hero_pass.bought = true
	main.thanks.hero_pass()
	await _card_shot("pass", [0.95])
	main._close_popup()
	main._process(0.3)
	await _shot("pass_lit")
	Game.hero_pass.from_dict({})
	Game.hero_stars = {}
	Game.diamonds = 418
	Game.sigils = 0
	TranslationServer.set_locale(lang)
	main._names.clear()
	main._on_tab("army")


## Event offers: card, seals and crown; then the time a frame takes with and without the golden signs.
## Diamonds earned by a tap, every resource spent, a troop's tenth diamond level, a new troop (0.20.2).
func _counter_shots() -> void:
	var lang := TranslationServer.get_locale()
	TranslationServer.set_locale("pt")
	main._names.clear()
	main._on_tab("army")
	await _fx_clear()
	Game.diamonds = 5000
	Game.points = 500
	Game.sigils = 80
	main.counters.still()
	main.counters.aim(Vector2(560, 1150))
	Game.diamonds += 100
	await _frames(2)
	await _fx_shot("earn_1", 0.4)
	await _fx_shot("earn_2", 0.75)
	await _fx_clear()
	await get_tree().create_timer(1.6).timeout
	Game.diamonds += 100   # landing, in real time: every counter in the row beats
	Game.points += 50
	Game.sigils += 10
	main.counters.aim(Vector2(560, 1150))
	await get_tree().create_timer(Counters.LAND + 0.15).timeout
	await _shot("earn_land")
	await get_tree().create_timer(1.6).timeout
	Game.gold -= 52000.0
	Game.diamonds -= 450
	Game.points -= 120
	Game.sigils -= 40
	await get_tree().create_timer(0.25).timeout
	await _shot("spend")
	await get_tree().create_timer(1.3).timeout
	var t := Game.troop_def("mage")
	var had: Dictionary = Game.troop_ranks.duplicate()
	Game.troop_ranks["mage"] = 19
	main._troop_popup(t)
	await _frames(4)
	Game.troop_ranks["mage"] = 20
	var party: StarParty = main._rank_party(t, main.popup.find_children("*", "Button", true, false)[-1], main.popup.find_children("*", "UnitIcon", true, false)[0])
	for k in [0.7, 2.45, 4.4]:
		party.stop_at(k)
		await _shot("rank_party_%d" % int(k * 100))
	party.queue_free()
	Game.troop_ranks = had
	main._close_popup()
	party = main._celebrate(StarParty.for_new_troop(main, t))
	for k in [1.5, 4.4]:
		party.stop_at(k)
		await _shot("new_troop_%d" % int(k * 100))
	party.queue_free()
	for d in [Game.hero_def("chaplain"), Game.B.towers.filter(func(x): return x.id == "cannon")[0], Game.B.towers.filter(func(x): return x.id == "drum")[0], Game.hero_def("warden")]:
		party = main._celebrate(StarParty.for_new_unit(main, d))
		party.stop_at(4.4)
		await _shot("new_unit_" + d.id)
		party.queue_free()
	TranslationServer.set_locale(lang)
	main._names.clear()
	main._refresh()


func _event_thanks_shots() -> void:
	var ui = main.event_ui
	var bought: Dictionary = Events.st.bought.duplicate()
	var spent: Array = Game.spend_log.duplicate()
	for e in [["ev_x3", [0.35, 1.0]], ["ev_x5", [0.9, 2.5]]]:
		ui._bought_offer(Events.shop_items().filter(func(x): return x.id == e[0])[0])
		await _card_shot(e[0], e[1])
		await _shot(e[0] + "_on")
	Events.st.gold = float(Events.st.gold) - 1250000.0
	Game.diamonds -= 60
	await get_tree().create_timer(0.25).timeout
	await _shot("ev_spend")
	await get_tree().create_timer(1.2).timeout
	main.thanks.event_item(ui, Events.shop_items().filter(func(x): return x.id == "ev_skip12")[0], 475000.0)
	await _card_shot("skip", [0.9])
	Events.st.bought = {}
	var ms := {true: 0.0, false: 0.0}
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 8:
		var on: bool = i % 2 == 1
		Events.st.bought = {"ev_x5": 1} if on else {}
		ui._shown_tab = ""
		ui.refresh()
		ui._update()
		await _frames(20)
		var t0 := Time.get_ticks_usec()
		await _frames(60)
		ms[on] += (Time.get_ticks_usec() - t0) / 60000.0 / 4.0
	print("FRAME ms without the golden signs %.2f, with them %.2f" % [ms[false], ms[true]])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	Events.st.bought = bought
	Game.spend_log = spent
	ui.refresh()
	ui._update()


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(shot_name + ".jpg"), 0.88)
	print("shot ", shot_name)


## Both catapults: 0 to 5 stars from top to bottom; at rest, loading, the arm swinging over, just after the shot,
## and turned to one side.
func _catapult_shots() -> void:
	var c := ColorRect.new()
	c.color = Color("7ea35a")
	c.size = Vector2(720, 1280)
	c.z_index = 100
	add_child(c)
	c.draw.connect(func():
		var y := 60.0
		for id in ["catapult", "fire"]:
			var d: Dictionary = Game.B.towers.filter(func(t): return t.id == id)[0]
			for stage in 6:
				for i in 5:
					Art.draw_tower(c, d, Vector2(90 + i * 135, y), 38.0 / float(d.r) / Art.TOWER_SCALE, [Art.STAND, Art.WIND, Art.SWING, Art.HIT, Art.STAND][i], 1.2 if i == 4 else 0.0, stage)
				y += 105.0)
	await _shot("catapults")
	c.queue_free()
