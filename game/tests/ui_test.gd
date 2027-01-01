extends Node
## UI flow test (CI, headless): opens every tab, popup and menu of the real main scene and
## drives the new 0.3.0 flows. Any script error fails CI (the log is grepped for SCRIPT ERROR).
##   godot --headless res://tests/ui_test.tscn

var fails := 0


func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)
	else:
		print("ok: ", what)


func _ready() -> void:
	Game.reset()
	Game.prestige_told = true   # the one-time Prestige card is tested on its own below
	Game.consent = -1
	Game.pending_offline = 0.0
	var main: Control = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	# first launch: ask about statistics before anything else
	ok(Game.consent == -1 and main.popup != null, "first launch asks about statistics and crash reports")
	Analytics.set_consent(true)
	main._close_popup()
	ok(Game.consent == 1, "consent saved")
	ok(not main._ads_offer_due, "no Remove ads offer on the very first launch")
	main._no_ads_offer()
	ok(main.popup != null, "the Remove ads offer opens")
	main._close_popup()
	main._menu_popup()
	await get_tree().process_frame
	main._close_popup()
	ok(Game.owned_troops.size() == 2, "new game starts with 2 troops")
	ok(Game.diamonds == int(Game.B.diamonds.start), "start diamonds")
	# gold level-up buttons on the army rows: disabled without gold
	Game.gold = 0
	main._update_dynamic()
	var disabled := 0
	for b in _buttons(main.list):
		if b.has_meta("gold_buy") and b.disabled:
			disabled += 1
	ok(disabled >= 2, "gold buttons on the rows disabled without gold (%d)" % disabled)
	# hold to buy: gold, press and hold
	Game.gold = 1e6
	main._update_dynamic()
	var buy: Button = null
	for b in _buttons(main.list):
		if b.has_meta("gold_buy"):
			buy = b
			break
	ok(buy != null and not buy.disabled, "gold button on the row")
	# pressing the level button buys, never opens the troop card
	main._close_popup()
	buy.emit_signal("pressed")
	await get_tree().process_frame
	ok(main.popup == null, "level button does not open the troop card")
	# troop card: ranks and every stat
	main._troop_popup(Game.troop_def(Game.owned_troops[0]))
	await get_tree().process_frame
	ok(main.popup != null, "troop card opens")
	var gold_in_card := 0
	for b in _buttons(main.popup):
		if b.has_meta("gold_buy"):
			gold_in_card += 1
	ok(gold_in_card == 0, "no gold button in the card")
	var before := Game.troop_level("militia") + Game.troop_level("archer")
	main._on_hold_start(buy, func(): return Game.buy_troop_level(Game.troop_def(Game.owned_troops[0])))
	# headless has no real touch: drive the hold timer directly
	for i in 40:
		main._hold_tick(0.1)
	main._on_hold_end()
	ok(Game.troop_level("militia") + Game.troop_level("archer") > before + 10, "holding buys many levels")
	ok(main._hold_gap <= 0.051, "hold speeds up to the limit")
	# out of gold under a held finger: it waits at the speed it reached and buys again when gold comes
	var act := func(): return Game.buy_troop_level(Game.troop_def(Game.owned_troops[0]))
	main._on_hold_start(buy, act)
	main._hold_gap = main.HOLD_GAP_MIN
	main._hold_t = 0.0
	var gold_hold := Game.gold
	Game.gold = 0.0
	for i in 5:
		main._hold_tick(0.1)
	ok(main._hold_btn == buy and is_equal_approx(main._hold_gap, main.HOLD_GAP_MIN), "out of gold: the hold waits, keeping its speed")
	Game.gold = 1e15
	var lv_wait := Game.troop_level(Game.owned_troops[0])
	main._hold_tick(0.001)
	ok(Game.troop_level(Game.owned_troops[0]) > lv_wait, "gold back: the held button buys again at once")
	main._on_hold_end()
	# the same through the frame loop, with a finger that stays down while the button goes disabled
	# and the list is rebuilt under it (Wesley 2026-12-25: buying did not resume on his phone)
	main.ptr_down = true
	main.ptr_pos = buy.get_canvas_transform() * buy.get_global_rect().get_center()
	main._on_hold_start(buy, act)
	main._hold_gap = main.HOLD_GAP_MIN
	Game.gold = 0.0
	main._update_dynamic()
	for i in 5:
		main._process_hold(0.1)
	ok(main._holding, "finger down on a disabled button: the hold goes on")
	main._refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	Game.gold = 1e15
	main._update_dynamic()
	var lv_twin := 0
	for t in Game.owned_troops:
		lv_twin += Game.troop_level(t)
	for i in 5:
		main._process_hold(0.1)
	var lv_after := 0
	for t in Game.owned_troops:
		lv_after += Game.troop_level(t)
	ok(lv_after > lv_twin + 2, "list rebuilt under the finger: the hold moves to the new button and buys")
	main.ptr_down = false
	main._process_hold(0.1)
	ok(not main._holding, "finger up: the hold ends")
	Game.gold = gold_hold
	await _saver_test(main)
	# maxed rank shows Max, never a negative price
	Game.troop_ranks[Game.owned_troops[0]] = int(Game.B.gem_upgrade.max)
	main._update_dynamic()
	var maxed := false
	for b in _buttons(main.popup):
		ok(not b.text.contains("-1"), "no -1 price: " + b.text)
		if b.text.ends_with(tr("Max")) and b.disabled:
			maxed = true
	ok(maxed, "maxed rank shows Max")
	Game.troop_ranks.erase(Game.owned_troops[0])
	main._close_popup()
	main._update_dynamic()
	# new troop slot: pick 1 of 3
	Game.diamonds = 1000
	ok(Game.buy_troop_slot(), "buy troop slot with diamonds")
	ok(Game.troop_offer.size() == 3, "3 troop choices")
	main._troop_choice_popup()
	await get_tree().process_frame
	var bought: String = Game.troop_offer[0]
	ok(Game.first_purchase(bought), "a troop bought with diamonds for the first time gets its celebration")
	ok(Game.pick_troop(bought), "pick a troop")
	ok(Game.troops_seen.has(bought) and not Game.first_purchase(bought), "and only that once")
	ok(Game.owned_troops.size() == 3, "army has 3 troops")
	# the diamonds tip (nothing to do) goes away by itself (Wesley 2026-12-24: it stayed on screen)
	var keep_step: int = Game.tutorial_step
	Game.tutorial_step = main.TIPS.size() - 1
	main._show_tip()
	ok(main.tip_lbl.visible, "diamonds tip shows")
	await get_tree().create_timer(main.TIP_INFO_S + 0.5).timeout
	ok(not main.tip_lbl.visible and Game.tutorial_step == main.TIPS.size(), "diamonds tip goes away by itself")
	Game.tutorial_step = maxi(keep_step, main.TIPS.size())
	main._close_popup()
	# buy a slot from its row, close the choice without picking (tap outside): the Add stays usable
	Game.diamonds = 100000
	main._refresh()
	await get_tree().process_frame
	var slot_btn: Array = main.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and b.has_meta("add_slot"))
	if not slot_btn.is_empty():
		slot_btn[0].pressed.emit()
		await get_tree().process_frame
		var first_open: bool = main.popup != null and not Game.troop_offer.is_empty()
		main._close_popup()
		await get_tree().process_frame
		var again: Array = main.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and (b.text == tr("Add") or b.has_meta("add_slot")))
		if not again.is_empty():
			again[0].pressed.emit()
		await get_tree().process_frame
		ok(first_open and main.popup != null, "closing the troop choice without picking: Add opens it again")
		if not Game.troop_offer.is_empty():
			Game.pick_troop(Game.troop_offer[0])
		main._close_popup()
		main._refresh()
	else:
		ok(false, "new troop slot row found")
	# too few diamonds: the button opens the shop at the diamond packs
	Game.diamonds = 0
	main._on_tab("heroes")
	main._squad_popup(Game.B.heroes[0])
	ok(main.need_gems(int(Game.B.heroes[0].diamonds)) and main.tab == "shop" and main.popup == null, "no diamonds leads to the shop")
	for i in 4:
		await get_tree().process_frame
	ok(is_instance_valid(main._packs), "the shop shows the diamond packs")
	ok(main.list.find_children("*", "Button", true, false).filter(func(b): return b.text == Game.local_price(0.99)).size() == 1 and main._packs.get_child_count() == 3, "three diamond tiles with their price")
	main._on_tab("army")
	# heroes and towers with diamonds
	Game.diamonds = 100000
	ok(not main.need_gems(100), "enough diamonds: no shop")
	for i in 4:
		ok(Game.buy_squad(Game.B.heroes[i]), "buy hero %d with diamonds" % i)
		ok(Game.buy_squad(Game.B.towers[i]), "buy tower %d with diamonds" % i)
	ok(Game.hero_selected.size() == 3 and Game.tower_selected.size() == 3, "max 3 heroes and 3 towers in battle")
	ok(not Game.toggle_select(Game.B.heroes[3]), "4th hero cannot join")
	Game.points = 100
	var lv := Game.squad_level(Game.B.heroes[0])
	ok(Game.level_squad(Game.B.heroes[0]) and Game.squad_level(Game.B.heroes[0]) == lv + 1, "hero levels up with reset points")
	ok(main.battle.sim.heroes.size() == 0, "new heroes wait for the next map")
	main._on_tab("heroes")
	await get_tree().process_frame
	main._squad_popup(Game.B.heroes[0])
	await get_tree().process_frame
	main._squad_popup(Game.B.towers[5])
	await get_tree().process_frame
	main._close_popup()
	# hero stars: level cap, Sigils, star up, owned bonus, the Warden
	var cap_h: Dictionary = Game.B.heroes[0]
	Game.hero_levels[cap_h.id] = 10
	Game.points = 100000
	ok(Game.level_cap(cap_h) == 10 and not Game.level_squad(cap_h), "0 stars: level cap 10")
	Game.sigils = 4
	ok(not Game.star_up(cap_h), "star needs 5 Sigils")
	Game.sigils = 5
	ok(Game.star_up(cap_h) and Game.stars(cap_h) == 1 and Game.sigils == 0 and Game.level_cap(cap_h) == 18, "star 1 raises the cap to 18")
	ok(Game.level_squad(cap_h), "levels again after a star")
	ok(not Game.star_up(Game.B.heroes[8]), "no star for a hero you do not own")
	# tower stars: the same Sigils, a higher cap, damage for every tower; kept in the save
	var tw: Dictionary = Game.B.towers.filter(func(d): return Game.owns(d))[0]
	var walls := Game.tower_owned_bonus()
	ok(Game.stars(tw) == 0 and Game.level_cap(tw) == 30 and is_equal_approx(walls, 0.02 * Game.tower_unlocked.size()), "a tower starts with no star, cap 30")
	Game.sigils = Game.star_cost(tw)
	ok(Game.star_up(tw) and Game.stars(tw) == 1 and Game.sigils == 0 and Game.level_cap(tw) == 34 and Game.stage_of(tw.id) == 1, "a tower star raises the cap to 34 and changes the look")
	ok(is_equal_approx(Game.tower_owned_bonus(), walls + 0.02), "and all towers do 2% more damage")
	ok(not Game.star_up(Game.B.towers.filter(func(d): return not Game.owns(d))[0]), "no star for a tower you do not own")
	Game.save_game()
	Game.tower_stars = {}
	Game.load_game()
	ok(int(Game.tower_stars.get(tw.id, 0)) == 1, "tower stars are saved")
	Game.sigils = 500
	main._on_tab("towers")
	await get_tree().process_frame
	main._squad_popup(tw)
	await get_tree().process_frame
	var tower_party: StarParty = main._star_up(tw, main.popup)
	ok(tower_party != null and Game.stars(tw) == 2 and tower_party._rows.size() == 3, "a tower star is celebrated like a hero star")
	tower_party.t = 4.5
	for i in 2:
		await get_tree().process_frame
	ok(main.popup.find_children("*", "HeroStar", true, false).slice(0, 5).filter(func(q): return q.on).size() == 2, "the tower card shows two stars")
	tower_party.queue_free()
	main._close_popup()
	Game.tower_stars = {}
	Game.sigils = 0
	main._on_tab("heroes")
	await get_tree().process_frame
	var bonus_before := Game.owned_bonus()
	var warden: Dictionary = Game.hero_def("warden")
	ok(not warden.is_empty() and Game.is_hero(warden) and not Game.owns(warden), "Warden is a hero, locked")
	Game.sigils = 39
	main._squad_popup(warden)
	ok(_buttons(main.popup).any(func(b): return b.disabled and b.find_children("*", "Label", true, false).any(func(l): return l.text == "40")), "the Warden's button is off with 39 Sigils and says 40")
	main._close_popup()
	ok(not Game.unlock_warden() and Game.sigils == 39, "Warden needs 40 Sigils")
	Game.sigils = 40
	ok(Game.buy_squad(warden) and Game.owns(warden) and Game.sigils == 0, "Warden unlocked with Sigils, not diamonds")
	ok(Game.owned_bonus() > bonus_before, "owning a hero raises the owned bonus")
	ok(Game.heroes_in_battle().size() == 4 and not Game.toggle_select(warden), "Warden takes a 4th spot")
	main._on_tab("heroes")
	await get_tree().process_frame
	main._squad_popup(cap_h)
	await get_tree().process_frame
	ok(main.popup.find_children("*", "StatTiles", true, false).size() == 1, "hero card shows its numbers in tiles")
	ok(main.popup != null, "hero card with stars opens")
	main._squad_popup(warden)
	await get_tree().process_frame
	main._close_popup()
	main.battle.start()
	ok(main.battle.sim.heroes.size() == 4, "3 heroes + the Warden on the next map")
	ok(main.battle.sim.towers.size() == 3, "3 towers placed at random")
	for t in main.battle.sim.towers:
		ok(main.battle.sim.is_high(t.x, t.y), "tower on high ground")
	ok(main.boost_btn.visible or Game.boost_left() > 0, "boost button shows after opening")
	await _hud_test(main)
	for t in ["army", "heroes", "prestige", "towers", "shop"]:
		main._on_tab(t)
		await get_tree().process_frame
		ok(main.list.get_child_count() > 1, "tab %s has rows" % t)
	for t in ["heroes", "towers"]:
		main._on_tab(t)
		await get_tree().process_frame
		var rows: Array = main.list.get_children().filter(func(c): return c is UnitRow and not c.is_queued_for_deletion())
		ok(rows.size() == (10 if t == "heroes" else 9), "%s: a row each" % t)
		ok(rows.all(func(u): return u._chips.get_child_count() == 3), "%s: three stats on every row" % t)
		# the next level's gain sits under each number it raises; a locked unit shows none
		ok(rows.all(func(u): return u.gains().all(func(g): return g == "") != Game.owns(u.def) or Game.squad_level(u.def) >= Game.level_cap(u.def)), "%s: gains only on owned units" % t)
	main._on_tab("army")
	await get_tree().process_frame
	var troop_rows: Array = main.list.get_children().filter(func(c): return c is UnitRow and not c.is_queued_for_deletion())
	ok(not troop_rows.is_empty() and troop_rows.all(func(u): return u.gains().all(func(g): return g.begins_with("+") and g != "+0")), "troops: attack, life and troops per second each show their gain")
	ok(troop_rows.all(func(u): return u.size.y <= UnitRow.PIC + 16.0), "a row is as tall as its picture, so three fit (%d px)" % int(troop_rows[0].size.y))
	ok(main.tab_btns.keys()[-1] == "shop", "shop is the rightmost tab")
	# shop: mock purchase
	var gems := Game.diamonds
	var pack: Dictionary = {}
	for it in Game.B.shop:
		if it.id == "d_small":
			pack = it
	ok(Game.shop_buy(pack) and Game.diamonds > gems, "shop pack adds diamonds")
	# boost
	main._boost_popup()
	await get_tree().process_frame
	Game.add_boost(3600)
	ok(Game.boost_left() > 3500 and Game.gold_mult() == 2.0, "boost lasts 1 hour, gold x2")
	main._boost_popup()
	main._close_popup()
	# menu
	main._menu_popup()
	await get_tree().process_frame
	ok(main.popup != null, "menu opens")
	# icon glossary: every icon drawn in the game's screens has a name and a meaning
	main._glossary_popup()
	await get_tree().process_frame
	ok(main.popup != null, "glossary opens")
	var icon_names := Glossary.new().by_id()
	var places := Glossary.new().places()
	ok(places.values().all(func(w): return w[0] != "" and w[1] != "") and places.keys().all(func(k): return not icon_names.has(k)), "places have their own label")
	for t in main.find_children("*", "Control", true, false):
		var hint := str(t.get_meta("hint", ""))
		ok(hint == "" or icon_names.has(hint) or places.has(hint), "icon has a name: " + hint)
	for k in icon_names:
		ok(Art.meta().icons.ids.has(k) and icon_names[k][0] != "" and icon_names[k][1] != "", "glossary icon is drawn: " + k)
	main._show_hint(main.level_lbl, "level")
	ok(main.hint_box != null, "a tap on an icon shows its name")
	I18n.set_volume(0.3)
	ok(is_equal_approx(I18n.volume, 0.3), "volume saved")
	ok(not PlayGames.sign_in() or PlayGames.available(), "play games sign-in without plugin is a no-op")
	main._close_popup()
	# languages: every language builds the UI
	for l in I18n.LANGS:
		I18n.set_choice(l)
		ok(tr("Army") != "" and (l == "en" or tr("Army") != "Army"), "translated: " + l)
	I18n.set_choice("auto")
	# troop ranks with diamonds
	var id: String = Game.owned_troops[0]
	ok(Game.buy_rank(id) and Game.troop_rank(id) == 1, "troop rank bought with diamonds")
	ok(BattleSim.gem_bonus(Game.B, 1).atk > 0.0, "rank 1 raises damage")
	ok(BattleSim.gem_bonus(Game.B, 5).area > 0.0, "rank 5 raises damage area")
	# an arrow or a bullet has no area: the area rank gives attack speed to single shooters (Wesley, 2026-12-23)
	var archer: Dictionary = Game.troop_def("archer")
	var ga := BattleSim.gem_bonus(Game.B, 5, archer)
	var gmage := BattleSim.gem_bonus(Game.B, 5, Game.troop_def("mage"))
	ok(ga.area == 0.0 and ga.atk_speed > BattleSim.gem_bonus(Game.B, 5, Game.troop_def("militia")).atk_speed and gmage.area > 0.0, "area rank: archer gets attack speed, mage keeps area %s %s" % [ga, gmage])
	ok(BattleSim.single_shot(Game.troop_def("archer")) and not BattleSim.single_shot(Game.troop_def("mage")) and not BattleSim.single_shot(Game.troop_def("militia")), "single shots: archer yes, mage and militia no")
	# daily rewards: one claim a day, streak, 3-ad day, reset after a missed day
	Game.daily_next = 0
	Game.daily_last_day = -1
	Game.day_shift = 0
	ok(Game.daily_ready() and Game.daily_index() == 0, "daily reward ready on day 1")
	main._daily_popup()
	await get_tree().process_frame
	var g0 := Game.diamonds
	ok(Game.claim_daily() and not Game.daily_ready(), "claim day 1, then wait for tomorrow")
	ok(not Game.claim_daily(), "no second claim the same day")
	Game.day_shift = 1
	ok(Game.daily_ready() and Game.daily_index() == 1 and Game.claim_daily() and Game.diamonds == g0 + 10, "day 2 gives diamonds")
	Game.day_shift = 2
	ok(Game.claim_daily(), "day 3 claim")
	Game.day_shift = 3
	ok(Game.daily_ads_needed() == 3 and not Game.claim_daily(), "day 4 needs 3 ads")
	for k in 3:
		Game.daily_ad_watched()
	ok(Game.claim_daily(), "day 4 claimed after 3 ads")
	main._daily_popup()
	await get_tree().process_frame
	Game.day_shift = 6
	ok(Game.daily_index() == 0, "missed a day: back to day 1")
	main._close_popup()
	# remove ads: rewards at once, no banner, bonus diamonds
	var g1 := Game.diamonds
	var no_ads: Dictionary = {}
	for it in Game.B.shop:
		if it.id == "no_ads":
			no_ads = it
	ok(Game.shop_buy(no_ads) and Game.no_ads() and Game.diamonds == g1 + int(no_ads.diamonds), "remove ads bought with bonus")
	var got := [false]
	Ads.show_rewarded("test", func(okk): got[0] = okk)
	ok(got[0], "no ads: reward comes at once")
	Game.day_shift = 7
	ok(Game.daily_ads_needed() == 0, "no ads: ad day needs no ads")
	await get_tree().process_frame
	main._process(0.3)
	ok(not main.banner.visible, "no ads: banner hidden")
	Game.bought_once.erase("no_ads")
	Game.day_shift = 0
	# daily missions: 5, ad one first, claim each, then the bonus
	Game.day_shift = 10
	var ms := Game.daily_missions()
	ok(ms.size() == 5 and ms[0].id == "ads", "5 daily missions, watch ads first")
	var ids := {}
	for m in ms:
		ids[m.id] = true
	ok(ids.size() == 5, "missions are all different")
	main._missions_popup()
	await get_tree().process_frame
	var g2 := Game.diamonds
	for m in ms:
		Game.mission_add(m.id, int(m.goal))
	ok(Game.missions_ready(), "missions ready to claim")
	for k in 5:
		ok(Game.claim_mission(k), "claim mission %d" % k)
	ok(not Game.claim_mission(0), "no double claim")
	ok(Game.claim_missions_bonus() and Game.diamonds == g2 + 5 * 5 + int(Game.B.missions.bonus), "all missions bonus")
	main._missions_popup()
	await get_tree().process_frame
	main._close_popup()
	Game.day_shift = 11
	var ms2 := Game.daily_missions()
	ok(ms2[0].id == "ads" and int(ms2[0].done) == 0 and not Game.missions_bonus, "missions reset the next day")
	# phone clock set back: nothing comes back
	Game.daily_last_day = Game.today()
	Game.mission_add("ads", 1)
	Game.day_shift = 10
	ok(not Game.daily_ready() and not Game.claim_daily(), "clock set back: daily reward stays claimed")
	ok(Game.daily_missions()[0].done == 1 and Game.missions_day == Game.today() + 1, "clock set back: missions are not renewed")
	Game.day_shift = 0
	Game.pending_offline = 0.0
	Game.last_seen = Game.now() + 7200.0
	Game._apply_offline()
	ok(Game.pending_offline == 0.0 and Game.last_seen > Game.now() + 7000.0, "clock set back: no offline gold, time not counted twice")
	Game.last_seen = Game.now() + 3 * 86400.0
	Game.daily_last_day = Game.today() + 3
	Game.set_trusted_time(Time.get_unix_time_from_system())
	ok(Game.last_seen <= Game.now() + 1.0 and Game.daily_ready(), "server time fixes dates saved from a clock that ran ahead")
	ok(Game.parse_http_date("Sun, 20 Dec 2026 19:11:30 GMT") == float(Time.get_unix_time_from_datetime_string("2026-12-20T19:11:30")), "server Date header parsed")
	ok(Game.parse_http_date("garbage") < 0.0, "bad Date header ignored")
	Game.time_offset = 0.0
	# weekly missions: 4, new set only on a later Monday
	var wk := Game.weekly_missions()
	ok(wk.size() == 4, "4 weekly missions")
	var gw := Game.diamonds
	for m in wk:
		Game.mission_add(m.id, int(m.goal))
	for k in 4:
		ok(Game.claim_weekly(k), "claim weekly %d" % k)
	ok(not Game.claim_weekly(0) and Game.claim_weekly_bonus() and Game.diamonds == gw + 4 * int(Game.B.weekly.reward) + int(Game.B.weekly.bonus), "weekly rewards and bonus")
	main._missions_popup(true)
	await get_tree().process_frame
	main._close_popup()
	var w0 := Game.week()
	Game.day_shift = 7
	ok(Game.week() == w0 + 1 and not Game.weekly_missions()[0].claimed and not Game.weekly_bonus, "new weekly missions next week")
	Game.day_shift = 0
	ok(Game.weekly_week == w0 + 1, "clock set back: weekly missions are not renewed")
	await _hero_pass_test(main)
	await _offers_test(main)
	await _celebrations_test(main)
	# 3-day events: Tuesday-Thursday and Friday-Sunday (UTC), Monday rest
	Events.reset_for_tests()
	var t_now := Game.now()
	var uday := int(floor(t_now / 86400.0))
	var tue := uday + posmod(5 - posmod(uday, 7), 7)   # unix day 0 was a Thursday: Tuesday = 5
	Events.time_shift = tue * 86400.0 + 43200.0 - t_now + 7 * 86400.0
	Events.tick()
	ok(Events.info().phase == "play" and Events.playing() and not Events.st.is_empty(), "an event runs on Tuesday")
	var cc: Dictionary = Game.B.events.castle
	ok(Events.st.pads.is_empty() and Events.st.heroes.is_empty(), "castle starts with no tower and no hero")
	Events.castle_step(0.1)
	ok(float(Events.st.secs) == 0.0, "the castle waits for the first pick")
	ok(Events.build_cost("tower") == 0.0 and Events.build("tower"), "first tower is free and offers a choice")
	# the first picks always fight: never a healer or an aura tower alone (Wesley's stuck castle, 2026-12-23)
	ok(Events.st.offer.ids.all(func(id): return Events.fighter(Events.def_of(id))), "first tower choices all fight %s" % [Events.st.offer.ids])
	var fight_ok := true
	for i in 30:
		var keep_offer: Dictionary = Events.st.offer
		Events.st.offer = {}
		for kind in ["tower", "hero"]:
			Events.st.offer = {}
			Events.build(kind)
			fight_ok = fight_ok and Events.st.offer.ids.all(func(id): return Events.fighter(Events.def_of(id)))
		Events.st.offer = keep_offer
	ok(fight_ok, "every first tower and hero choice fights (30 tries)")
	# with a tower that fights already built, the first hero still fights (first_hero_fights)
	var hero_fights := true
	var keep_heroes: Array = Events.st.heroes
	var keep_pads: Array = Events.st.pads
	var keep_off: Dictionary = Events.st.offer
	var keep_gold: float = float(Events.st.gold)
	Events.st.pads = ["arrow"]
	Events.st.heroes = []
	for i in 20:
		Events.st.gold = 1e9
		Events.st.offer = {}
		Events.build("hero")
		hero_fights = hero_fights and Events.st.offer.ids.all(func(id): return Events.fighter(Events.def_of(id)))
	Events.st.pads = keep_pads
	Events.st.heroes = keep_heroes
	Events.st.offer = keep_off
	Events.st.gold = keep_gold
	ok(hero_fights, "first hero always fights, also after a tower (20 tries)")
	main.open_events()
	await get_tree().process_frame
	# the free spots glow on the field; Back keeps the choice and the gold; a tap near a spot places it
	var eui = main.event_ui
	ok(eui.chat != null and eui.chat.bar.visible == Chat.show_chat, "event battle shows the chat bar too")
	var ev_sb: StyleBoxFlat = eui.plate.get_theme_stylebox("panel")
	ok(ev_sb.bg_color.a <= 0.45, "event top boxes are see-through")
	var gold_before: float = float(Events.st.gold)
	eui._pad_popup(Events.st.offer.ids[0])
	await get_tree().process_frame
	await get_tree().process_frame
	ok(eui.picker != null and is_instance_valid(eui.picker) and eui.picker.spots.size() == Events.cfg().castle.pads.size(), "choosing a tower shows the wall spots on the field")
	var back_b: Array = _buttons(eui.picker).filter(func(b): return b.text == tr("Back"))
	if not back_b.is_empty():
		back_b[0].pressed.emit()
	await get_tree().process_frame
	ok(not Events.st.offer.is_empty() and Events.st.pads.is_empty() and float(Events.st.gold) == gold_before and main.popup != null, "Back: the choice is still there and no gold is lost")
	main._close_popup()
	eui._pad_popup(Events.st.offer.ids[0])
	await get_tree().process_frame
	var pk: SpotPicker = eui.picker
	var at3: Vector2 = pk.spot_pos(pk.spot_ids.find(3)) + Vector2(pk.view.sc * 0.4, -pk.view.sc * 0.3)
	pk.tap(at3)
	await get_tree().process_frame
	ok(Events.pad_of_all() == [3] and not Events.free_pads().has(3), "the tower goes on the spot closest to the tap")
	ok(SpotPicker.nearest([Vector2(2, 30), Vector2(9, 30), Vector2(16, 30)], Vector2(14, 25)) == 2 and SpotPicker.nearest([], Vector2.ZERO) == -1, "nearest spot")
	ok(Events.build_cost("hero") == 0.0 and Events.build("hero"), "first hero is free")
	# the hero choice left open, then the towers tab: its build button brings the open choice back
	main._close_popup()
	Events.st.gold = 1e9
	eui.tab = "towers"
	eui.refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	var gold_b: Array = main.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and b.has_meta("build"))
	var open_ok := false
	for b in gold_b:
		if not b.disabled:
			b.pressed.emit()
			await get_tree().process_frame
			open_ok = main.popup != null and Events.st.offer.kind == "hero"
			break
	ok(open_ok, "a choice left open: the other build button is not stuck and shows that choice")
	main._close_popup()
	Events.pick_offer(Events.st.offer.ids[0])
	var t0: String = Events.st.pads[0]
	ok(Events.level(t0) == 0, "first picks start at Lv 0")
	for i in 20:
		Events.castle_step(0.1)
	ok(Events.sim != null and Events.sim.mode == "castle" and Events.sim.towers.size() == 1, "the castle runs")
	# a save already stuck with only a Chaplain and a War Drum: the next tower is free and fights
	var kept := {"pads": Events.st.pads.duplicate(), "heroes": Events.st.heroes.duplicate(), "slots": Events.st.get("slots", {}).duplicate(), "gold": Events.st.gold}
	Events.st.pads = ["drum"]
	Events.st.heroes = ["chaplain"]
	Events.st.slots = {"drum": 0}
	Events.st.gold = 0.0
	Events.st.offer = {}
	ok(not Events.has_fighter() and Events.build_cost("tower") == 0.0 and Events.build("tower") and Events.st.offer.ids.all(func(id): return Events.fighter(Events.def_of(id))), "stuck castle (Chaplain + War Drum): a free tower that fights")
	Events.st.offer = {}
	for k in kept:
		Events.st[k] = kept[k]
	ok(Events.has_fighter() and Events.build_cost("tower") > 0.0, "with a fighter the next tower costs gold again")
	# healers now have a small attack of their own
	ok(float(Events.def_of("chaplain").atk) > 0.0 and float(Events.def_of("oracle").atk) > 0.0 and not Events.fighter(Events.def_of("chaplain")), "Chaplain and Oracle hit a little, but are not counted as fighters")
	Events.st.gold = 1e9
	ok(Events.buy_level(t0) and Events.level(t0) == 1, "tower level bought with event gold")
	ok(Events.build("tower") and Events.st.offer.ids.size() == 3, "new pad offers 3 different towers")
	main.open_events()
	await get_tree().process_frame
	main.event_ui._show_offer()
	await get_tree().process_frame
	ok(main.popup != null and _buttons(main.popup).size() >= Events.st.offer.ids.size(), "offer shows as cards with Choose buttons")
	for d in Game.B.towers:   # damage or help, attack speed, range
		var nums: Array = main.event_ui._choice_stats(d, "tower").map(func(s): return s[0])
		var need := ["haste", "range"] if d.id == "drum" else ["slow" if d.id == "frost" else "damage", "attackspeed", "range"]
		ok(nums == (need.filter(func(k): return k != "range") if Events.is_hunt() else need), "choice card of %s: %s" % [d.id, nums])
	for d in Game.B.heroes:
		var n: int = main.event_ui._choice_stats(d, "hero").size()
		ok(n == 3, "choice card of %s: %d numbers" % [d.id, n])
	ok(Game.B.towers.filter(func(d): return d.id == "lightning")[0].role == "r", "the Tesla coil is not a support tower")
	main._close_popup()
	# a real press on a unit's picture in the event's Heroes and Towers lists opens its card
	for t in ["heroes", "towers"]:
		main.event_ui.tab = t
		main.event_ui.refresh()
		var pics: Array = main.event_ui.list.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("unit_pic"))
		ok(not pics.is_empty(), "event %s list has picture buttons" % t)
		if not pics.is_empty():
			pics[0].pressed.emit()
			ok(main.popup != null, "pressing a picture in the event %s list opens its card" % t)
			main._close_popup()
	await _event_shop_test(main)
	ok(Game.pct(0.255) == "25.5%" and Game.pct(0.25) == "25%" and Game.num(6.0) == "6" and Game.num(2.03) == "2.03", "small gains keep a decimal")
	# drum and frost: Max once effect and reach are at their cap
	var lv0: Dictionary = Events.st.levels.duplicate()
	Events.st.levels["drum"] = 50
	ok(Events.level_maxed("drum") and not Events.buy_level("drum"), "War Drum at its cap is Max, no gold spent")
	Events.st.levels = lv0
	main.event_ui.close()
	await get_tree().process_frame
	Events.st.offer.ids[0] = "ballista" if t0 != "ballista" else "arrow"  # never the first pick again; fixed picks: with a random weak pair the climb below can take longer
	Events.pick_offer(Events.st.offer.ids[0])
	ok(Events.st.pads.size() == 2 and Events.st.offer.is_empty() and Events.sim.towers.size() == 2, "tower built on pad 2")
	ok(Events.build("hero") and Events.st.offer.kind == "hero", "new hero spot offers heroes")
	Events.st.offer.ids[0] = "ranger" if not Events.st.heroes.has("ranger") else "captain"
	Events.pick_offer(Events.st.offer.ids[0])
	ok(Events.st.heroes.size() == 2, "hero hired")
	for uid in Events.st.pads + Events.st.heroes:
		for i in 40:
			Events.buy_level(uid)
	for i in 600:
		Events.castle_step(0.1)
	ok(float(Events.st.secs) > 50.0 and int(Events.st.level) >= 2, "castle climbs levels (level %d)" % int(Events.st.level))
	Events.st.best = 2500
	Events.st.top = 25
	var gm := Game.diamonds
	ok(Events.milestone_ready(0) and Events.claim_milestone(0) and Game.diamonds == gm + int(Game.B.events.milestone_rewards[0].diamonds), "milestone 1 claimed")
	ok(not Events.claim_milestone(0), "no double milestone claim")
	var top_was: int = Events.st.top
	var gains: Array = [9, 10, 20, 38, 50, 100].map(func(l):
		Events.st.top = l
		return Events.rebuild_gain())
	Events.st.top = top_was
	ok(gains == [0, 3, 18, 77, 129, 429], "Prestige of the events gives more per level the higher you get (%s)" % [gains])
	var ks_gain := Events.rebuild_gain()
	ok(ks_gain > 0 and Events.rebuild() and int(Events.st.keystones) == ks_gain and int(Events.st.level) == 1 and Events.level(t0) == 0 and Events.score() == 2500, "Rebuild gives Keystones, best score stays")
	ok(Events.buy_up("walls") and Events.up_level("walls") == 1, "Keystone upgrade bought")
	Events.st.keystones = 1000
	if Events.sim == null:
		Events._start_sim()
	var gate0: float = Events.sim.gate_max
	var gate_hp0: float = Events.sim.gate_hp
	ok(Events.buy_up("gate") and Events.sim.gate_max > gate0 and Events.sim.gate_hp > gate_hp0, "Iron gate raises the gate's life at once (%s -> %s)" % [gate0, Events.sim.gate_max])
	var big := Game.grouped(1234567)
	ok((big == "1,234,567" or big == "1.234.567") and Game.grouped(999) == "999", "diamonds and Glory get separators (%s)" % big)
	if main.event_ui != null:
		main.event_ui._activities_popup()
		main._close_popup()
		main.event_ui.tab = "ranking"
		main.event_ui.refresh()
		ok(main.popup == null and main.event_ui.list.get_child_count() > 0, "ranking shows in its tab, no popup")
		main.event_ui._prizes_popup()
		ok(main.popup != null, "prizes popup opens")
		main._close_popup()
	var hs_lv0: int = Events.level(t0)
	ok(Events.buy_up("start") and Events.head_start() == 4 and Events.level(t0) == hs_lv0 + 4, "Head start: +4 levels at once")
	ok(Events.up_next("start") == 5.0 and Events.buy_up("start") and Events.level(t0) == hs_lv0 + 9, "Head start: then +5 levels at once")
	for i in 3:
		Events.buy_up("start")
	ok(Events.head_start() == 24 and Events.level(t0) == hs_lv0 + 24, "Head start bought")
	var cap0: float = Events.away_cap_h()
	Events.st.keystones = int(Events.st.keystones) + 100
	ok(Events.buy_up("away") and Events.away_cap_h() == cap0 + float(Events.up_def("away").step), "Offline time adds hours of gold while away")
	Events.st.top = 30
	ok(Events.rebuild() and Events.level(t0) == Events.head_start(), "Rebuild with Head start levels")
	Game.diamonds = 1000
	var drums: Dictionary = {}
	for it in Events.shop_items():
		if it.id == "ev_drums":
			drums = it
	ok(Events.buy(drums) and Events.drums_left() > 3000 and Game.diamonds == 1000 - int(drums.cost_diamonds), "War Drums bought with diamonds")
	var gems_full := Game.diamonds
	ok(Events.drums_full(drums) and not Events.buy(drums) and Game.diamonds == gems_full, "War Drums at the 4 h limit: refused, no diamonds taken (Wesley 2026-12-28)")
	# first castle visit after the app was away: the gold paid meanwhile shows on the card, never +0
	# (Wesley saw "+0" on 0.19.11)
	var away_g: float = maxf(5000.0, Events.away_card_min() * 2.0)
	Events.gold_on_leave = -1.0
	Events.st.gold = float(Events.st.gold) + away_g
	Events.away_pending = away_g
	main.open_events()
	await get_tree().process_frame
	await get_tree().process_frame
	var away_txt: Array = main.popup.find_children("*", "Label", true, false).map(func(l): return l.text) if main.popup != null else []
	ok(away_txt.has("+" + Game.fmt(away_g)), "event Welcome back shows the away gold, not 0 %s" % [away_txt.slice(0, 3)])
	main._close_popup()
	ok(main.event_ui != null and main.battle.paused and Events.viewing, "castle screen opens and the main lane pauses")
	var panel_y: float = main.event_ui.gate_bar.global_position.y
	ok(absf(panel_y - main.hp_bar.global_position.y) < 2.0, "castle panel starts as low as the main game's (%.0f vs %.0f)" % [panel_y, main.hp_bar.global_position.y])
	var ev: EventView = main.event_ui.view
	ok(ev.to_screen(0.0, 0.0).y >= 0.0 and ev.to_screen(ev.sim.W, 0.0).x <= ev.size.x, "the whole road is in view, orc gate included")
	ok(main.event_ui.size.x >= main.size.x - 1.0 and main.event_ui.size.y >= main.size.y - 1.0, "castle screen covers the whole game (%s vs %s)" % [main.event_ui.size, main.size])
	for tname in ["towers", "heroes", "rebuild", "shop", "ranking"]:
		main.event_ui.tab = tname
		main.event_ui.refresh()
		await get_tree().process_frame
	main._process(0.3)
	ok(main.event_btn.visible, "castle button on the lane")
	ok(main.event_pic.texture == Art.icon(main.event_icon(str(Events.st.type))), "event button shows the event's own icon")
	ok(main.event_icon("hunt") == "hunt" and main.event_icon("horde") == "horde" and main.event_icon("siege") == "castle", "icons per event type")
	Events.board = [{"n": "A", "s": 900, "me": false}, {"n": "Me", "s": 500, "me": true}]
	main.event_ui.tab = "ranking"
	main.event_ui.refresh()
	var rel_left: bool = main.event_ui.list.find_children("*", "CheckButton", true, false).is_empty()
	ok(rel_left and main.event_ui.list.find_children("*", "PanelContainer", true, false).size() >= 2, "live ranking rows are in the ranking tab, no Relaxed switch")
	# the list opens with the own row in view and in the middle, at any place
	var ev_ui = main.event_ui
	for mine in [1, 14]:
		Events.board = []
		for k in 30:
			Events.board.append({"n": "P%d" % k, "s": 9000 - k * 100, "me": k == mine})
		ev_ui.tab = "heroes"
		ev_ui.refresh()
		ev_ui.tab = "ranking"
		ev_ui.refresh()
		for k in 5:
			await get_tree().process_frame
		var tag: Array = ev_ui.list.find_children("*", "Label", true, false).filter(func(l): return l.text == tr("You"))
		var box: Rect2 = ev_ui.scroll.get_global_rect()
		var tag_y: float = tag[0].get_global_rect().get_center().y if tag.size() == 1 else -1.0
		ok(tag.size() == 1 and box.has_point(tag[0].get_global_rect().get_center()), "ranking opens with the own row in view (place %d)" % (mine + 1))
		if mine > 2:
			ok(absf(tag_y - box.get_center().y) < 24.0, "own row in the middle of the list (%.0f vs %.0f)" % [tag_y, box.get_center().y])
	Events.board = []
	await _live_ranking_test(main)
	main.event_ui._prizes_popup()
	ok(main.popup != null, "prizes open from the ranking")
	for kind in ["tower", "hero"]:
		var uid: String = Events.st.pads[0] if kind == "tower" else Events.st.heroes[0]
		var row: Array = main.event_ui._row_stats(Events.def_of(uid), kind)
		var lead: String = "damage" if m_buff(uid) == "" else m_buff(uid)
		ok((row.size() >= 3 if kind == "tower" else row.size() == 4) and row[0][0] == "levelup" and row[1][0] == lead, "event %s row shows level and three stats, attack or help first %s" % [kind, row])
		main.event_ui._unit_popup(Events.def_of(uid), kind)
		ok(main.popup != null, "tapping an event %s opens its stat card" % kind)
	main._close_popup()
	await _event_thanks_test(main)
	_pack_buy_test(main)
	main.event_ui.close()
	await get_tree().process_frame
	ok(main.event_ui == null and not main.battle.paused and not Events.viewing, "back to the main game, main lane runs again")
	# Monday: rest day, the event ends and its result waits
	var score0 := Events.score()
	Events.time_shift += 6 * 86400.0
	Events.tick()
	ok(Events.info().phase == "rest" and not Events.playing() and Events.st.archived, "Monday is a rest day")
	ok(Events.results.size() == 1 and int(Events.results[0].score) == score0, "the result is kept")
	main._process(0.3)
	await get_tree().process_frame
	ok(main.ev_result_popup != null, "results popup shows after the event")
	main.ev_result_popup.queue_free()
	# the event button now opens the pop-up about the next event, with the result to claim
	main.open_events()
	await get_tree().process_frame
	ok(main.event_ui == null and main.popup != null, "between events the button opens the next event's pop-up")
	var texts: Array = main.popup.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok(texts.has(Events.type_name(Events.next_info().type)) and [0.0, 60.0].any(func(late): return texts.has(main._days_clock(float(Events.next_info().start) - Events.now() + late))), "it names the next event and the time left")
	var claims: Array = _buttons(main.popup).filter(func(b): return b.text == tr("Claim"))
	ok(claims.size() == 1, "the past result can be claimed there")
	claims[0].pressed.emit()
	ok(Events.results[0].claimed and not main.next_event_ui.when_text(0.0, 7200.0).is_empty(), "result claimed (no room offline)")
	Events.time_shift += 86400.0
	Events.tick()
	for i in 2:
		main._update_dynamic()
		await get_tree().process_frame
	ok(main.popup == null, "the pop-up closes when the event starts")
	ok(Events.playing() and Events.st.levels.is_empty() and Events.st.pads.is_empty() and int(Events.st.keystones) == 0, "next event: fresh castle")
	Events.test_event("horde")
	ok(Events.playing() and Events.st.type == "horde" and Events.st.test, "dev test event starts now")
	# Horde Night: the bonfire tab buys its upgrades with event gold; Prestige starts them over
	main.open_events()
	await get_tree().process_frame
	ok(not main.event_ui.tab_btns.fire.visible, "Horde Night: no bonfire tab of its own")
	main.event_ui.tab = "heroes"
	main.event_ui.refresh()
	await get_tree().process_frame
	var fire_btns: Array = main.event_ui.list.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("fire_up"))
	ok(fire_btns.size() == Events.fire_ups().size(), "bonfire upgrades sit above the heroes, like the Hunt's")
	ok(_ups_at(main.event_ui, 0) == Events.fire_ups().size(), "bonfire upgrades start at Lv 0 on the screen")
	Events.st.gold = 1e6
	for u in Events.fire_ups():
		ok(Events.buy_fire(str(u.id)) and Events.level(str(u.id)) == 1, "bonfire upgrade bought: " + str(u.id))
	ok(float(Events.st.gold) < 1e6, "bonfire upgrades cost event gold")
	main.event_ui._update()
	await get_tree().process_frame
	ok(_ups_at(main.event_ui, 1) == Events.fire_ups().size(), "bonfire upgrades show Lv 1 after the first purchase")
	Events.st.top = 40
	ok(Events.rebuild() and Events.level("fire_reach") == 0, "Prestige starts the bonfire upgrades over")
	main.event_ui.close()
	await get_tree().process_frame
	Events.test_event("siege")
	main.open_events()
	await get_tree().process_frame
	ok(not main.event_ui.tab_btns.fire.visible, "Castle Siege has no bonfire tab")
	ok(main.event_ui.chips.size() == 4 and main.event_ui.chips[3].get_child_count() > 0, "event top shows gold, diamonds, Prestige currency and Sigils")
	main.event_ui.close()
	await get_tree().process_frame
	Events.test_event("horde")
	Events.tick()
	ok(Events.st.id == "test", "test event is not replaced by the schedule")
	ok(Events.board.size() == 30 and Events.my_rank > 0, "test event: made-up ranking with the player in it (%d rows)" % Events.board.size())
	Events.st.bought["ev_x5"] = 1
	Events._test_board_at = -INF
	Events.tick()
	var mine_row: Dictionary = Events.board[Events.my_rank - 1]
	ok(mine_row.get("crown", false) and Events.board.filter(func(e): return e.crown).size() == 2, "x5 crown on the own row of the test ranking, and on one made-up player")
	Events.st.bought.erase("ev_x5")
	# Warlord Hunt: its three upgrades sit above the rows, cost event gold and go back with a Prestige
	Events.test_event("hunt")
	main.open_events()
	await get_tree().process_frame
	var hui: EventUI = main.event_ui
	Events.st.gold = 1e6
	for kd in ["tower", "hero"]:
		if Events.build(kd):
			Events.pick_offer(Events.st.offer.ids[0])
	Events.castle_step(0.03)
	ok(Events.st.pads.size() == 1 and Events.st.heroes.size() == 1 and Events.sim.is_hunt(), "hunt: a tower and a hero")
	for ht in ["towers", "heroes"]:
		hui.tab = ht
		hui.refresh()
		await get_tree().process_frame
		ok(_buttons(hui.list).filter(func(b): return b.has_meta("hunt_up")).size() == 3, "hunt: three upgrades on the %s tab" % ht)
	ok(_ups_at(hui, 0) == 3, "hunt: the three upgrades start at Lv 0 on the screen")
	_buttons(hui.list).filter(func(b): return b.get_meta("hunt_up", "") == "break")[0].pressed.emit()
	hui._update()
	await get_tree().process_frame
	ok(_ups_at(hui, 0) == 2 and _ups_at(hui, 1) == 1, "hunt: Break shows Lv 1 after one purchase")
	ok(Events.hunt_up_level("break") == 1 and float(Events.st.gold) < 1e6, "hunt: Break bought with event gold")
	for i in 400:
		Events.st.gold = 1e300
		Events.buy_hunt_up("dodge")
	hui._update()
	var dodge_b: Button = _buttons(hui.list).filter(func(b): return b.get_meta("hunt_up", "") == "dodge")[0]
	ok(dodge_b.disabled and dodge_b.text == tr("Max") and Events.hunt_up_cost("break") > 0.0, "hunt: Dodge ends at Max, Break goes on")
	ok(hui.hunt_clock.visible and hui.armour.visible and hui.hunt_lbl.text.begins_with(tr("Rock Breaker")) and not hui.orcs_lbl.get_parent().visible, "hunt: clock, armour and the boss's name on screen")
	# one number per blow: together they are the life the boss lost
	var hs: BattleSim = Events.sim
	var hv := HuntView.new()
	var bf := BattleFx.new()
	hs.hunt.boss.maxhp = 1e9
	hs.hunt.boss.hp = 1e9
	hs.hunt.seen_hp = 1e9
	hs.fx.clear()
	hs.fx_on = true
	hv.sync(hs, 0.0)
	bf.sync(hs, 0.0)
	var shown := 0.0
	var blows := 0
	for i in 900:
		hs.hunt.clock = 30.0
		hs.step(BattleSim.STEP)
		hv.sync(hs, BattleSim.STEP)
		bf.sync(hs, BattleSim.STEP)
		for h in bf.landed():
			shown += float(h.lost)
			blows += 1
	for h in bf.hits:
		shown += float(h.lost)
	var took := 1e9 - float(hs.hunt.boss.hp)
	ok(blows > 5 and absf(shown - took) < took * 0.02, "hunt: %d numbers show %.1f of %.1f damage" % [blows, shown, took])
	Events.st.run_level = 60
	Events.sim.map_index = 60
	Events.st.level = 60
	Events.st.top = 60
	ok(Events.rebuild() and Events.hunt_up_level("dodge") == 0 and Events.sim.is_hunt(), "hunt: a Prestige resets the hunt upgrades")
	main.event_ui.close()
	await get_tree().process_frame
	for ty in ["siege", "hunt", "horde"]:
		await _coin_test(main, ty)
	Events.test_event("")
	ok(Events.st.get("id", "") != "test", "test event stopped")
	Events.time_shift = 0.0
	Events.reset_for_tests()
	Game.day_shift = 0
	Game.weekly_week = -1
	# Remote Config overrides: only known keys with the same kind of value
	var bb := {"boost": {"mult": 2.0, "seconds": 3600}, "troops": [{"id": "militia", "cost": 10}], "name": "x"}
	var n := Game.merge_overrides(bb, {"boost": {"mult": 3, "nope": 1}, "troops": [{"id": "militia", "cost": 12}, {"id": "ghost", "cost": 1}], "name": 5})
	ok(n == 2 and bb.boost.mult == 3.0 and not bb.boost.has("nope") and bb.troops[0].cost == 12.0 and bb.name == "x", "remote overrides merged safely (%d)" % n)
	Game.day_shift = 0
	# a tap outside a card closes it, unless the card needs an answer
	var tap := func():
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			main.popup.get_child(1).gui_input.emit(e)
	main._troop_popup(Game.B.troops[0])
	tap.call()
	ok(main.popup == null, "a tap outside closes the troop card")
	# below card_min_minutes of income: no card, the gold just comes in (Wesley, 2026-12-23)
	Game.gold_rate = 1.0   # 60 a minute: the card needs 300
	var gs: float = Game.gold
	Game.pending_offline = 50.0
	main._offline_popup()
	ok((main.popup == null or main.popup.find_children("*", "Label", true, false).all(func(l): return l.text != tr("Welcome back"))) and Game.gold >= gs + 50.0 and Game.pending_offline == 0.0, "small offline gold: no Welcome back card, gold added")
	main._close_popup()
	Game.gold_rate = 0.0
	var gold0: float = Game.gold
	Game.pending_offline = 50.0
	main._offline_popup()
	tap.call()
	ok(main.popup == null and Game.gold >= gold0 + 50.0, "a tap outside Welcome back collects the gold")
	await get_tree().process_frame
	main._close_popup()   # the offer card that follows the collect
	# Welcome back holds only the gold; after collecting, ONE shop offer on its own card,
	# a different one next time (Wesley, 2026-12-23)
	var offered := func() -> Array:
		Game.pending_offline = 50.0
		main._offline_popup()
		var on_welcome := 0
		for l in main.popup.find_children("*", "Label", true, false):
			for it in Game.B.shop:
				if l.text == tr(str(it.get("name", ""))):
					on_welcome += 1
		main._close_popup()
		Game.collect_offline(1.0)
		main._offer_card()
		var names: Array = []
		if main.popup != null:
			for l in main.popup.find_children("*", "Label", true, false):
				for it in Game.B.shop:
					if l.text == tr(str(it.get("name", ""))):
						names.append(it.id)
		main._close_popup()
		return [on_welcome, names]
	var first: Array = offered.call()
	var second: Array = offered.call()
	ok(first[0] == 0 and first[1].size() == 1 and second[1].size() == 1 and first[1] != second[1], "Welcome back has no offers; one offer card follows, a different one next time %s %s" % [first, second])
	# Remove ads bought: one Collect x2 button, the big number already doubled, a tap outside doubles too
	Game.bought_once.append("no_ads")
	Game.gold_rate = 0.0
	var gold_na: float = Game.gold
	Game.pending_offline = 50.0
	main._offline_popup()
	var btns: Array = main.popup.find_children("*", "Button", true, false).filter(func(b): return b.text != "")
	var shows_double: bool = main.popup.find_children("*", "Label", true, false).any(func(l): return l.text.contains(Game.fmt(100.0)))
	ok(btns.size() == 1 and btns[0].text == tr("Collect x2") and shows_double, "no ads: Welcome back has one Collect x2 with the doubled gold %s" % [btns.map(func(b): return b.text)])
	tap.call()
	ok(Game.gold >= gold_na + 100.0, "no ads: a tap outside Welcome back gives the double")
	await get_tree().process_frame
	main._close_popup()
	Game.bought_once.erase("no_ads")
	main._consent_popup()
	tap.call()
	ok(main.popup != null, "the privacy question waits for an answer")
	main._close_popup()
	var went := [false]
	main._alerts_popup(func(): went[0] = true)
	tap.call()
	ok(main.popup == null and went[0] and Alerts.offered, "the event notification card closes and goes on to the event")
	Alerts.offered = false
	Alerts._save()
	# local prices
	ok(Game.local_price(0.99, "USD") == "$0.99", "USD price")
	ok(Game.local_price(0.99, "BRL") == "R$ 5,99", "BRL price " + Game.local_price(0.99, "BRL"))
	ok(Game.local_price(0.99, "JPY") == "¥169", "JPY price " + Game.local_price(0.99, "JPY"))
	for code in Game.B.currency.format:
		for usd in [0.99, 1.99, 4.99, 7.99, 9.99]:
			var txt: String = Game.local_price(usd, code)
			var cents: bool = int(Game.B.currency.format[code][1]) == 2
			ok(txt.ends_with("99") if cents else txt.ends_with("9"), "price ends in 9: " + txt)
			ok(code != "USD" or txt == "$%.2f" % usd, "USD price stays " + txt)
	# Prestige tab: in the middle, the banner and nine Glory upgrades
	ok(main.tab_btns.keys() == ["army", "heroes", "prestige", "towers", "shop"], "Prestige is the middle tab")
	var glory_was := Game.points
	var map_was := Game.map
	Game.map = 5
	Game.points = 0
	main._on_tab("prestige")
	await get_tree().process_frame
	var pres: Array = _buttons(main.list).filter(func(b): return b.has_meta("prestige"))
	var ups: Array = _buttons(main.list).filter(func(b): return b.has_meta("up"))
	ok(pres.size() == 1 and pres[0].disabled and ups.size() == 9 and ups.all(func(b): return b.disabled), "Prestige tab before map 11: banner and 9 upgrades, all off")
	Game.points = 10000
	main._update_dynamic()
	var dmg0: float = main._troop_dmg(Game.B.troops[0])
	var rate0: float = main.battle.sim.troop_rate(Game.B.troops[0].id)
	var away0 := Game.compute_offline(1e9)
	var lvs := Game.troop_levels.duplicate()
	# a tap anywhere on a card shows its own label, a tap on its button only buys; icon beside the price
	await get_tree().process_frame
	var speed_btn: Button = ups.filter(func(b): return b.get_meta("up") == "speed")[0]
	var speed_card: Control = speed_btn.get_parent()
	while not speed_card.has_meta("hint"):
		speed_card = speed_card.get_parent()
	for k in [[speed_btn.get_global_rect().get_center(), false], [speed_card.get_global_rect().position + Vector2(20, 20), true]]:
		if main.hint_box != null and is_instance_valid(main.hint_box):
			main.hint_box.free()
		main.hint_box = null
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.global_position = k[0]
			speed_card.gui_input.emit(e)
		ok((main.hint_box != null) == k[1], "Game speed card: label %s" % ("on the card" if k[1] else "not on its button"))
	ok(main.hint_box != null and main.hint_box.find_children("*", "Label", true, false)[0].text == tr("Game speed"), "Game speed card shows its own label")
	var side: Rect2 = main.side_icon_rect(speed_btn)
	var text_w := speed_btn.get_theme_font("font").get_string_size(speed_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, speed_btn.get_theme_font_size("font_size")).x
	ok(absf((side.position.x + side.end.x + 8.0 + text_w) / 2.0 - speed_btn.size.x / 2.0) < 2.0, "icon and price stand together in the middle of the button")
	for b in ups:
		ok(not b.disabled, "upgrade %s can be bought" % b.get_meta("up"))
		b.pressed.emit()
		ok(Game.glory_up_level(b.get_meta("up")) == 1, "upgrade %s bought" % b.get_meta("up"))
	ok(Game.B.troops.all(func(t): return Game.troop_level(t.id) == int(lvs.get(t.id, 0)) + 4), "Head start: +4 levels at once for every troop")
	Game.troop_levels = lvs   # the checks below look at the other upgrades alone
	Game.setup_sim(main.battle.sim)
	ok(Game.points == 10000 - 36, "first levels cost 5x2 + 4 + 10 + 6 + 6 Glory (%d left)" % Game.points)
	ok(is_equal_approx(main._troop_dmg(Game.B.troops[0]), dmg0 * 1.1), "Sharp weapons: +10%% damage on the card")
	ok(is_equal_approx(main.battle.sim.troop_rate(Game.B.troops[0].id), rate0 * 1.05), "Reinforcements: +5%% troops per second at once")
	ok(is_equal_approx(Game.battle_speed(), 1.02) and is_equal_approx(Game.away_cap_h(), float(Game.B.offline.cap_hours) + 1.0) and Game.compute_offline(1e9) >= away0, "game speed and offline time")
	Game.glory_ups.speed = 10
	ok(Game.glory_up_cost("speed") == -1 and not Game.buy_glory_up("speed"), "game speed stops at level 10")
	Game.save_game()
	var ups_kept: Dictionary = Game.glory_ups.duplicate()
	Game.glory_ups = {}
	Game.load_game()
	ok(int(Game.glory_ups.get("speed", 0)) == 10 and Game.glory_ups.size() == ups_kept.size(), "Glory upgrades are saved")
	Game.map = 21
	Game.troop_levels = {}
	ok(Game._head_start().values().all(func(l): return l == 4) and Game._head_start().size() == Game.B.troops.size(), "Head start: every troop type starts 4 levels up")
	Game.points = 1000
	Game.troop_levels = {Game.B.troops[0].id: 12}
	ok(Game.buy_glory_up("start") and Game.troop_level(Game.B.troops[0].id) == 17 and Game.troop_level(Game.B.troops[1].id) == 5 and Game.glory_up_value("start") == 9.0, "Head start: +5 levels at once, on top of the bought ones")
	Game.troop_levels = {}
	Game.glory_ups = {}
	Game.points = glory_was
	Game.map = map_was
	Game.setup_sim(main.battle.sim)
	main._on_tab("army")
	await get_tree().process_frame
	# diamonds: maps 10, 20, 30... pay 5 in every run, 10 while gold x2 runs; 25 more the first time
	var gems_was := Game.diamonds
	var best_was := Game.best_map
	var boost_was := Game.boost_until
	var map_now := Game.map
	Game.best_map = 40
	Game.map = 9
	Game.boost_until = 0.0
	Game.map_cleared()
	ok(Game.diamonds == gems_was and Game.pays_diamonds(Game.map), "map 9 pays no diamonds, 10 does")
	Game.map_cleared()
	ok(Game.diamonds == gems_was + 5 and Game.map == 11 and Game.best_map == 40, "map 10 pays 5 diamonds again after a Prestige")
	Game.map = 20
	Game.boost_until = Game.now() + 600.0
	Game.map_cleared()
	ok(Game.diamonds == gems_was + 15, "10 diamonds while gold x2 runs")
	main.boost_ui.open()
	ok(main.popup.find_children("*", "Label", true, false).any(func(l): return l.text == tr("While it runs, maps 10, 20, 30... give %d diamonds instead of %d.") % [10, 5]), "the gold x2 card says so")
	main._close_popup()
	Game.map = 40
	Game.map_cleared()
	ok(Game.diamonds == gems_was + 25 + int(Game.B.diamonds.level_up) and Game.best_map == 41, "a new map 40: 25 more, not doubled")
	Game.diamonds = gems_was
	Game.best_map = best_was
	Game.boost_until = boost_was
	Game.map = map_now
	# gold chests: the record of the average income, so they only rise until a Prestige
	var chest := {"gold_minutes": 60}
	var gold_was := Game.gold
	Game.gold_rate = 0.0
	Game.income_avg = 0.0
	Game.chest_rate = 0.0
	ok(Game.gold_chest_amount(chest) == 500.0, "gold chest with no income yet pays the least amount")
	var fell := false
	var chest_last := 0.0
	for i in 1200:   # 20 minutes of waves: 20 s of gold, 20 s without
		Game.earn(200.0 * Game.gold_mult() if i % 40 < 20 else 0.0, 1.0)
		fell = fell or Game.gold_chest_amount(chest) < chest_last
		chest_last = Game.gold_chest_amount(chest)
	ok(not fell and absf(chest_last / 360000.0 - 1.0) < 0.1, "gold chest rises to an hour of the average income (%d)" % chest_last)
	for i in 600:
		Game.earn(0.0, 1.0)
	ok(Game.gold_chest_amount(chest) == chest_last and Game.gold_rate < 1.0, "gold chest stays when the income falls")
	Game.save_game()
	Game.chest_rate = 0.0
	Game.load_game()
	ok(absf(Game.gold_chest_amount(chest) - chest_last) < 1.0, "the gold chest record is saved")
	Game.gold = gold_was
	# reset
	Game.map = 21
	var pts := Game.points
	var glories: Array = [10, 21, 41, 61, 101].map(func(mp):
		Game.map = mp
		return Game.reset_gain())
	Game.map = 21
	ok(glories == [0, 24, 73, 139, 316], "Prestige of the main game: Glory per map (%s)" % [glories])
	Game.glory_ups = {"atk": 10}
	ok(Game.glory_up_cost("atk") == 161, "Glory upgrade at level 10 costs 161")
	Game.glory_ups = {}
	var gain := Game.reset_gain()
	ok(gain > 0 and Game.do_reset() and Game.map == 1 and Game.troop_levels.is_empty() and Game.points == pts + gain, "new campaign gives glory, map 1, troop levels 0")
	ok(Game.gold_chest_amount(chest) == 500.0, "Prestige starts the gold chest over")
	ok(Game.troop_rank(id) == 1 and Game.hero_owned.size() == 5 and Game.stars(Game.B.heroes[0]) == 1, "reset keeps ranks, heroes (4 + the Warden) and stars")
	var slots := Game.troop_slots
	ok(Game.owned_troops.is_empty() and Game.troop_offer.is_empty() and Game.empty_slots() == slots, "new campaign: army empty, no forced choice")
	main._on_tab("army")
	await get_tree().process_frame
	var adds := 0
	for b in _buttons(main.list):
		if b.text == tr("Add"):
			adds += 1
	ok(adds == 1, "a single Add card for the empty slots (%d)" % adds)
	var picks := 0
	while Game.empty_slots() > 0 and picks < 20:
		ok(Game.open_slot_offer() and Game.troop_offer.size() == 3, "Add offers 3 troops")
		ok(not Game.troop_offer.any(func(x): return Game.first_purchase(x)), "no new troop celebration when the army is filled again after a Prestige")
		main._troop_choice_popup()
		await get_tree().process_frame
		ok(Game.pick_troop(Game.troop_offer[0]) and Game.troop_offer.is_empty(), "pick troop for slot %d, one at a time" % (picks + 1))
		main._close_popup()
		picks += 1
	ok(Game.owned_troops.size() == slots and Game.troop_slots == slots, "new campaign: every slot filled again")
	ok(Game.troop_level(Game.owned_troops[0]) == 0, "new campaign troops start at level 0")
	main._close_popup()
	main.battle.start()
	main._on_tab("army")
	await get_tree().process_frame
	main._reset_popup()
	ok(main.popup != null and _buttons(main.popup).size() == 3, "Prestige card: X, Cancel and Confirm")
	main._close_popup()
	var map0: int = Game.map
	Game.prestige_told = false
	Game.map = int(Game.B.prestige.min_map)
	main._process(0.016)
	ok(main.popup != null and Game.prestige_told, "Prestige is open card shows once when it opens")
	main._close_popup()
	main._process(0.016)
	ok(main.popup == null, "and not again")
	Game.map = map0
	# map end by kill target
	main.battle.sim.kills = main.battle.sim.kill_target
	main.battle.sim.level_gold = 1e6
	var gold1: float = Game.gold
	for i in 200:   # the sim steps 30 times a second, and frames without a screen can be much shorter
		await get_tree().process_frame
		if Game.map == 2:
			break
	await get_tree().process_frame
	ok(Game.map == 2, "map cleared by kill target")
	ok(Game.gold >= gold1 + 1e5 and Game.gold_rate < 1e4 and Game.chest_rate < 1e4, "victory gold is paid and stays out of offline gold and chests (%.0f)" % Game.gold_rate)
	var bands := func(c: Control) -> Array: return c.get_children().filter(func(n): return n is ResultBand and not n.is_queued_for_deletion())
	ok(bands.call(main.battle).size() == 1 and bands.call(main.battle)[0].won, "green band when a map is cleared")
	await get_tree().create_timer(2.5).timeout
	ok(bands.call(main.battle).is_empty() and main.battle.sim.state == "running", "the band goes away by itself and the next map runs")
	# defeat: the red band with Retry and Revive
	main.battle.sim.state = "failed"
	main._on_map_ended(false)
	await get_tree().process_frame
	ok(main.popup != null and _buttons(main.popup).size() == 2, "defeat: Retry and Revive under the band")
	_buttons(main.popup)[0].emit_signal("pressed")
	ok(main.popup == null and main.battle.sim.state == "running", "Retry starts the map again")
	# every layout runs and draws in the real scene
	for i in BattleSim.layouts().size():
		main.battle.sim.force_layout = i
		main.battle.start()
		for k in 4:
			await get_tree().process_frame
		ok(main.battle.sim.layout.id == BattleSim.layouts()[i].id and main.battle.sim.units.size() > 0, "layout %s runs" % BattleSim.layouts()[i].id)
	var looks: Array = []
	for place in Looks.ORDER:
		for sky in ["clear"] + Looks.SKIES[place]:
			looks.append_array(["%s-day-%s" % [place, sky], "%s-night-%s" % [place, sky]])
	for lk in looks:
		main.battle.force_look = lk
		for k in 3:
			await get_tree().process_frame
		ok(main.battle.ground.look == lk, "look %s draws" % lk)
	main.battle.force_look = ""
	main.battle.sim.force_layout = -1
	main.battle.start()
	ok(main.battle.sim.layout.get("id", "") == main.battle.sim.layout_for(main.battle.sim.map_index).get("id", ""), "back to the map's own layout")
	# the next map is drawn during the battle: it opens complete, without the dark of an unfinished one
	var gr: Ground = main.battle.ground
	for k in 600:
		await get_tree().process_frame
		if gr._ahead <= 0.0 and gr._next.ready_now() and gr._next_sheet == "" and not gr._veil.visible:
			break
	var ahead := gr._next
	Game.map += 1
	main.battle.start()
	main.battle._sync_ground()
	ok(gr._ground == ahead and gr._ground.ready_now() and not gr._veil.visible, "the next map opens complete")
	Game.map -= 1
	main.battle.start()
	await test_chat(main)
	Game.reset()
	print("UI TEST %s (%d failed)" % ["PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


## Global chat (offline in headless runs): filter, names, rooms, rules, and every screen.
func test_chat(main: Control) -> void:
	Chat.reset_for_tests()
	ok(not Chat.online, "chat makes no network calls in headless runs")
	ok(Chat.mask("you are a shit player") == "you are a *** player", "bad word masked: " + Chat.mask("you are a shit player"))
	ok(Chat.mask("sh1t happens") == "*** happens" and Chat.mask("shiiit") == "***", "l33t and stretched words masked")
	ok(Chat.mask("great class, nice grape") == "great class, nice grape", "no false matches inside normal words")
	ok(Chat.mask("[b]hi[/b] friends") == "[b]hi[/b] friends", "other text unchanged")
	ok(Chat.name_error("GreyWolf_7341") == "", "random-style name ok")
	ok(Chat.name_error("ab") != "" and Chat.name_error("way_too_long_name_x") != "" and Chat.name_error("bad name") != "", "name length and characters checked")
	ok(Chat.name_error("FuckWolf") == "That name is not allowed" and Chat.name_error("B1tch_99") == "That name is not allowed", "bad names refused")
	for i in 30:
		var rn := Chat.random_name()
		if rn.length() > 16 or Chat.name_error(rn) != "":
			ok(false, "random name fits the rules: " + rn)
			break
	var id1 := Chat.push_id(1700000000000)
	var id2 := Chat.push_id(1700000000001)
	ok(id1.length() == 20 and id1 < id2, "push ids are 20 chars and sort by time")
	I18n.set_choice("pt")
	ok(Chat.room() == "pt-1", "room follows the game language")
	I18n.set_choice("zh_TW")
	ok(Chat.room() == "zh-1", "Chinese room")
	Chat.set_room("ja")
	ok(Chat.room() == "ja-1", "room picked by hand")
	Chat.set_room("")
	I18n.set_choice("auto")
	# posting needs Level 3 (best map 21+)
	Game.best_map = 1
	ok(not Chat.can_post(), "below Level 3: read only")
	Game.best_map = 21
	ok(Chat.can_post(), "Level 3: can post")
	Chat.uid = "me"
	Chat.my_name = "OrcBreaker"
	Chat.msgs = [{"id": "a", "u": "p1", "n": "IronTusk_482", "l": 12, "t": "anyone past map 9?", "ts": 1.7e12, "r": 0},
		{"id": "b", "u": "p2", "n": "Spammer", "l": 3, "t": "buy gold", "ts": 1.7e12, "r": 3},
		{"id": "c", "u": "me", "n": "OrcBreaker", "l": 3, "t": "hi [all]", "ts": 1.7e12, "r": 0},
		{"id": "d", "u": "p3", "n": "Rude", "l": 3, "t": "shit", "ts": 1.7e12, "r": 0}]
	ok(Chat.visible_msgs().size() == 4 and Chat.visible_msgs()[1].get("hidden", false), "message with 3 reports hidden")
	Chat.block("p3", "Rude")
	ok(Chat.visible_msgs().size() == 3, "blocked player hidden")
	Chat.mute("p1", "IronTusk_482")
	ok(Chat.visible_msgs().size() == 2 and Chat.muted_list().size() == 1, "muted player hidden")
	Chat.unmute("p1")
	Chat.unblock("p3")
	ok(Chat.visible_msgs().size() == 4, "unmute and unblock")
	var sent: String = await Chat.post("hello")
	ok(sent == "Connecting...", "offline: nothing sent")
	# screens
	main._update_chat_bar()
	ok(main.chat_bar.visible and main.chat_bar_text.text.contains("Rude"), "chat bar shows the last messages")
	# minimise: bar -> bubble with a red dot and an @ count, remembered
	var dock: ChatDock = main.chat_dock
	dock.min_btn.pressed.emit()
	ok(Chat.minimized and not dock.bar.visible and dock.bubble.visible and main.chat_ui == null, "minimise button leaves only the bubble")
	Chat.unread = 3
	Chat.mentions = 0
	dock._sync()
	ok(dock.dot.visible and dock.at_lbl.text == "", "bubble: red dot for new messages")
	Chat.my_name = "IronTusk_482"
	ok(Chat.mentions_me("hi @irontusk_482 help") and not Chat.mentions_me("hi IronTusk"), "mention = @name, any case")
	Chat.mentions = 2
	dock._sync()
	ok(dock.dot.visible and dock.at_lbl.text == "@2", "bubble: @ count for mentions")
	Chat.unread = 0
	Chat.mentions = 0
	dock._sync()
	ok(not dock.dot.visible, "bubble: no dot without news")
	var plate_sb: StyleBoxFlat = main.gold_lbl.get_parent().get_parent().get_theme_stylebox("panel")   # also while gold is x2
	ok(plate_sb.bg_color.a <= 0.45, "top boxes are see-through")
	Chat.set_minimized(false)
	ok(dock.bar.visible and not dock.bubble.visible, "un-minimised shows the bar again")
	main.open_chat()
	await get_tree().process_frame
	ok(main.chat_ui != null and main.chat_ui.sheet != null, "chat opens with the chat name card the first time")
	ok(Chat.intro_seen, "name card shown once")
	main.chat_ui._close_sheet()
	ok(main.chat_ui.list.get_child_count() >= 4, "messages listed")
	main.chat_ui.player_sheet(Chat.msgs[0])
	main.chat_ui.report_sheet(Chat.msgs[0])
	main.chat_ui._room_sheet()
	main.chat_ui.settings_sheet()
	main.chat_ui.name_card()
	main.chat_ui.set_process(false)
	main.chat_ui._lift(500.0)  # as if the phone keyboard were open
	await get_tree().process_frame
	var name_box: Control = main.chat_ui.sheet.get_child(1)
	ok(name_box.get_global_rect().end.y <= main.size.y - 499.0, "name card sits above the keyboard (%.0f of %.0f)" % [name_box.get_global_rect().end.y, main.size.y])
	main.chat_ui.set_process(true)
	main.chat_ui.ticket_sheet()
	await get_tree().process_frame
	ok(main.chat_ui.sheet != null, "chat sheets open")
	# names: one free change, then tickets from the Shop
	Chat.free_change_used = true
	Game.name_tickets = 0
	var changed: String = await Chat.change_name("NewName")
	ok(changed == "need_ticket", "second change needs a ticket")
	var tk: Dictionary = {}
	for it in Game.B.shop:
		if it.id == "name_ticket":
			tk = it
	ok(tk.has("usd") and not tk.has("cost_diamonds"), "name ticket is a real-money item")
	ok(Game.shop_buy(tk) and Game.name_tickets == 1, "name ticket bought")
	main.chat_ui.close()
	main.chat_ui.close()
	await get_tree().process_frame
	ok(main.chat_ui == null, "chat closes")
	Chat.set_show(false)
	main._process(0.1)
	ok(not main.chat_bar.visible, "hide chat setting hides the bar")
	main._menu_popup()
	await get_tree().process_frame
	main._close_popup()
	Chat.reset_for_tests()
	Game.best_map = 1


## How many upgrade cards of the Hunt or the bonfire show this level.
func _ups_at(ui: EventUI, level: int) -> int:
	return _buttons(ui.list).filter(func(b): return (b.has_meta("hunt_up") or b.has_meta("fire_up")) \
		and b.get_parent().find_children("*", "Label", true, false).any(func(l): return l.text == tr("Lv %d") % level)).size()


func _buttons(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_buttons(c))
	return out


func _shop_item(id: String) -> Dictionary:
	for it in Events.shop_items():
		if it.id == id:
			return it
	return {}


## Each event has its own Prestige currency (name and picture), and each upgrade bought with it works there.
func _coin_test(main: Control, ty: String) -> void:
	var coin: Array = {"siege": ["crest", "prestige_ev", "Crests"], "hunt": ["crest_hunt", "prestige_hunt", "Souls"], "horde": ["crest_horde", "prestige_horde", "Ears"]}[ty]
	Events.test_event(ty)
	main.open_events()
	await get_tree().process_frame
	var ui: EventUI = main.event_ui
	ok(Art.icon("coin") == Art.icon(coin[0]) and ui.ks_lbl.get_parent().get_child(0).texture == Art.icon(coin[0]), ty + ": own currency picture in the battle")
	ok(Art.icon("coin_again") == Art.icon(coin[1]) and I18n.coin_tr("Crests") == tr(coin[2]), ty + ": own Prestige picture and currency name")
	Events.st.gold = 1e6
	for kd in ["tower", "hero"]:
		if Events.build(kd):
			Events.pick_offer(Events.st.offer.ids[0])
	Events.st.keystones = 100000
	ui.tab = "rebuild"
	ui.refresh()
	await get_tree().process_frame
	var pics := {}
	for u in Events.cfg().castle.upgrades:
		pics[ui._up_name(str(u.id))] = true
	ok(pics.size() == 6, ty + ": six upgrades, six names")
	var now := func(): return {"walls": Events.sim.tower_bonus, "heroes": Events.sim.units.filter(func(x): return x.team == 1 and x.hero)[0].maxhp, "chest": Events.gold_mult(),
		"gate": float(Events.make_sim().cc.hunt.clock) if ty == "hunt" else Events.make_sim().gate_max, "start": Events.head_start(), "away": Events.away_cap_h()}
	for u in Events.cfg().castle.upgrades:
		var was: Dictionary = now.call()
		ok(Events.buy_up(str(u.id)) and now.call()[u.id] > was[u.id], "%s: upgrade %s does something" % [ty, u.id])
	ui.close()
	await get_tree().process_frame


## The event shop (Wesley, 2026-12-23): offers x2/x3/x5, time skips, diamond boosts.
func _event_shop_test(main: Control) -> void:
	var keep: Dictionary = Events.st.duplicate(true)
	var sig0 := Game.sigils
	var gem0 := Game.diamonds
	main._close_popup()
	Events.st.bought = {}
	# promotion: the first x2 for less, once per player; no dearer gold offer beside it
	var x2 := _shop_item("ev_x2")
	Events.st.start = Events.now() - 23.0 * 3600.0
	var log0: Array = Game.spend_log.duplicate()
	Game.bought_once.erase("ev_x2_first")
	ok(Events.promo(x2) and Events.price(x2) == 2.99 and not Events.can_buy(_shop_item("ev_x2g")), "first x2 on promotion, the gold offer waits")
	main.event_ui._offer_card(x2)
	ok(main.popup.find_children("*", "Label", true, false).any(func(l): return l.text == tr("Only in the first %d hours of the event.") % 24), "the promotion says it is for the first 24 hours")
	main._close_popup()
	Events.st.start = Events.now() - 25.0 * 3600.0
	ok(not Events.promo(x2) and Events.price(x2) == 9.99 and Events.can_buy(_shop_item("ev_x2g")), "after 24 hours: normal price, the gold offer is back")
	main.event_ui._bought_offer(x2, 2.99)
	ok(Events.bought("ev_x2") == 0, "a card with the old promotion price buys nothing")
	Events.st.start = Events.now() - 23.0 * 3600.0
	ok(Events.buy(x2) and is_equal_approx(float(Game.spend_log[-1][1]), 2.99) and Events.offer_x("sigil_x") == 2.0, "the promotion gives the whole x2 offer")
	ok(Events.price(_shop_item("ev_x3")) == 29.99 and Events.price(_shop_item("ev_x5")) == 69.99 and Events.upgrade_from(_shop_item("ev_x3")).is_empty(), "no discount after an x2 from the promotion")
	Events.st.bought = {}
	ok(not Events.promo(x2) and Events.price(x2) == 9.99 and Events.can_buy(_shop_item("ev_x2g")), "the next event has the full price again")
	Game.spend_log = log0
	Game.diamonds = gem0
	Game.sigils = sig0
	Events.st.boosts = {}
	Events.st.claimed = []
	var seen := {}
	for i in 4:
		main.event_ui._offer_popup()
		ok(main.popup != null, "offer card shows")
		for l in main.popup.find_children("*", "Label", true, false):
			seen[l.text] = true
		main._close_popup()
	ok(["ev_x2g", "ev_x2", "ev_x3", "ev_x5"].all(func(id): return seen.has(main.event_ui._offer_name(_shop_item(id)))), "offer card takes turns between the four offers")
	var g := Events.gold_mult()
	ok(Events.buy(_shop_item("ev_x2g")) and is_equal_approx(Events.gold_mult(), g * 2.0) and Game.diamonds == gem0 + 100, "Gold offer: gold x2 and diamonds")
	Events.st.top = 30
	Events.st.best = 3000
	var crests := Events.rebuild_gain()
	ok(_prices(["ev_x2", "ev_x3", "ev_x5"], [6.99, 25.99, 65.99]), "discounts for the gold offer")
	ok(Events.offer_x("crest_x") == 1.0 and not Events.buy(_shop_item("ev_x2g")), "Gold offer: once, no Crests")
	Events.st.claimed = [2]   # an activity with Sigils claimed before the offer
	var s1 := Game.sigils
	ok(Events.buy(_shop_item("ev_x3")) and is_equal_approx(Events.gold_mult(), g * 3.0) and Events.rebuild_gain() == crests * 3, "Deluxe offer replaces the x2, no adding up")
	ok(Game.sigils == s1 + 2 * int(Events.cfg().milestone_rewards[2].sigils), "activities claimed before get the missing Sigils")
	ok(not Events.can_buy(_shop_item("ev_x2")) and Events.can_buy(_shop_item("ev_x5")), "smaller offers leave the shop, the bigger one stays")
	main.event_ui._offer_card(_shop_item("ev_x5"))
	var txt := ""
	for l in main.popup.find_children("*", "Label", true, false):
		txt += l.text + "\n"
	ok(txt.contains(tr("The %s takes the place of the %s. They do not add up.") % ["x5", "x3"]) and txt.contains(tr("Discount for having the %s") % "x3") and txt.contains("-%d%%" % roundi((1.0 - Events.price(_shop_item("ev_x5")) / 69.99) * 100.0)), "the card says why it is cheaper and that offers do not add up")
	main._close_popup()
	# every way of buying (prices approved by Wesley, 2026-12-28): never more off than was paid before, and
	# steps always cost more than the bigger offer at once. [offers owned, paid for them, x3, x5]
	for w in [[["ev_x2"], 9.99, 20.99, 60.99], [["ev_x2g"], 4.99, 25.99, 65.99], [["ev_x2g", "ev_x2"], 11.98, 20.99, 60.99], [["ev_x2", "ev_x2_first"], 2.99, 29.99, 69.99],
			[["ev_x3"], 29.99, 0.0, 41.99], [["ev_x2", "ev_x3"], 30.98, 0.0, 41.99], [["ev_x2g", "ev_x3"], 30.98, 0.0, 41.99], [["ev_x2", "ev_x2_first", "ev_x3"], 32.98, 0.0, 41.99]]:
		Events.st.bought = {}
		for id in w[0]:
			Events.st.bought[id] = 1
		for k in 2:
			var big := _shop_item(["ev_x3", "ev_x5"][k])
			if w[2 + k] > 0.0:
				var now_usd := Events.price(big)
				ok(is_equal_approx(now_usd, w[2 + k]) and float(big.usd) - now_usd < w[1] and w[1] + now_usd > float(big.usd), "%s after %s costs %.2f" % [big.id, w[0], w[2 + k]])
	Events.st.bought = {"ev_x2g": 1, "ev_x3": 1}
	ok(not Events.has_crown() and Events.buy(_shop_item("ev_x5")) and Events.has_crown() and Events._tag().ends_with("+"), "Supreme offer gives the crown")
	ok(Events.result_reward({"rank": 1, "score": 3000, "sigil_x": 5.0}).sigils == 100 and Events.result_reward({"rank": 1, "score": 3000}).sigils == 20, "first place: 100 Sigils with x5, 20 without")
	# time skips
	Events.st.rate = 10.0
	Events.st.best_rate = 0.0
	Events.st.best = 900
	ok(not Events.skips_open() and not Events.can_buy(_shop_item("ev_skip2")), "no time skips below the skip level")
	Events.st.best = 1000
	Events.st.best_rate = 20.0
	Events.st.gold = 0.0
	ok(Events.skips_open() and Events.buy(_shop_item("ev_skip2")) and is_equal_approx(float(Events.st.gold), 20.0 * 7200.0 * Events.lasting_gold_mult()), "2 h skip pays 2 h of the best rate")
	# away: War chest and the offer count, the short boosts do not
	var ups0: Dictionary = Events.st.ups.duplicate()
	Events.st.ups["chest"] = 2
	Events.st.gold = 0.0
	Events.st.last = Events.now() - 3600.0
	var away_g := Events.apply_offline()
	var away_x := (1.0 + Events.up_value("chest")) * Events.offer_x("gold_x")
	ok(Events.up_value("chest") > 0.0 and Events.offer_x("gold_x") == 5.0 and absf(away_g / (10.0 * float(Events.cfg().offline_eff) * 3600.0 * away_x) - 1.0) < 0.01, "gold while away counts War chest and the offer (%.0f)" % away_g)
	Events.st.ups = ups0
	# boosts: the bigger one runs first, no paid minute is lost
	Game.diamonds = 1000
	var lasting := Events.lasting_gold_mult()
	ok(Events.buy(_shop_item("ev_boost2")) and Events.buy(_shop_item("ev_boost5")) and is_equal_approx(Events.gold_mult(), lasting * 5.0), "x5 boost on top of the offer")
	ok(absf(Events.boost_left(5) - 600.0) < 2.0 and absf(Events.boost_left(2) - 2400.0) < 2.0 and Game.diamonds == 850, "the x2 boost waits for the x5")
	main.event_ui.tab = "shop"
	main.event_ui.refresh()
	await get_tree().process_frame
	ok(main.event_ui.list.find_children("*", "GridContainer", true, false).size() >= 2, "shop shows time skips and boosts")
	Events.st = keep
	Game.sigils = sig0
	Game.diamonds = gem0
	main.event_ui.refresh()
	await get_tree().process_frame


## Hero Pass: steps, daily limit, both sides, buying late, the next season, saving.
func _offers_test(main: Control) -> void:
	var o := Game.offers
	var keep := {"heroes": Game.hero_owned.duplicate(), "towers": Game.tower_unlocked.duplicate(), "hsel": Game.hero_selected.duplicate(), "tsel": Game.tower_selected.duplicate(), "best": Game.best_map}
	Game.hero_owned.assign(["captain"])
	Game.tower_unlocked.assign(["arrow"])
	o.from_dict({})
	Game.day_shift = 0
	Game.best_map = 1
	o.roll()
	ok(not o.active(), "no offers before map %d" % int(o.cfg().min_map))
	Game.best_map = 30
	# start at the first day of a hero turn
	while posmod(o.current_turn(), 3) != 0:
		Game.day_shift += 1
	o.roll()
	ok(o.active() and o.kind == "hero" and o.unit == "champion" and o.time_left() <= 2 * 86400.0, "a hero pack first, at most 2 days")
	main.offers_ui.update()
	ok(main.offers_ui.btn.visible, "one offer button on the battle")
	main.offers_ui.open()
	await get_tree().process_frame
	ok(main.popup != null, "the button opens the offer")
	main._on_tab("shop")
	await get_tree().process_frame
	# what the hero pack gives
	var g0 := Game.diamonds
	var s0 := Game.sigils
	var p0 := Game.points
	var usd0 := Game.spent_since(100.0)
	var it := o.item()
	ok(o.buy() and Game.hero_owned.has("champion") and not o.buy(), "the pack unlocks the hero and is bought once")
	ok(Game.diamonds == g0 + int(it.diamonds) and Game.sigils == s0 + int(it.sigils) and Game.points == p0, "the pack's diamonds and Sigils, no Glory")
	ok(absf(Game.spent_since(100.0) - usd0 - float(it.usd)) < 0.001, "the payment is recorded once")
	main.offers_ui.update()
	ok(not main.offers_ui.btn.visible, "a bought pack leaves the screen")
	# saving keeps it bought
	o.from_dict(JSON.parse_string(JSON.stringify(o.to_dict())))
	o.roll()
	ok(o.bought and not o.active(), "save and load keep the pack bought")
	# next turns: tower, Sigils, another hero
	Game.day_shift += 2
	o.roll()
	ok(o.active() and o.kind == "tower" and o.unit == "cannon", "2 days later: a tower pack")
	main.offers_ui.update()
	main.offers_ui.open()
	await get_tree().process_frame
	Game.tower_unlocked.append("cannon")
	o.roll()
	ok(o.unit == "ballista", "unlocked with diamonds meanwhile: another tower")
	Game.boost_until = Game.now()
	ok(o.buy() and Game.tower_unlocked.has("ballista") and absf(Game.boost_left() - 2 * 3600.0) < 5.0, "the tower pack gives the tower and the boost")
	Game.day_shift += 2
	o.roll()
	ok(o.active() and o.kind == "sigils" and o.unit == "", "then the Sigil pack")
	ok(not o.item().has("glory") and int(o.item().sigils) == HeroPowers.star_cost(Game.B, 3, 0), "the Sigil pack pays the first star of any hero")
	for k in ["hero", "tower"]:
		for tier in [2, 3]:
			ok(int(o.cfg().packs[k][str(tier)].sigils) == HeroPowers.star_cost(Game.B, tier, 0), "%s pack of tier %d has the Sigils of a first star" % [k, tier])
	main.offers_ui.update()
	main.offers_ui.open()
	await get_tree().process_frame
	Game.day_shift += 2
	ok(not o.active() and not o.buy(), "an old offer can't be bought")
	o.roll()
	ok(o.kind == "hero" and o.unit == "warlord", "the next round has another hero")
	Game.hero_owned.assign(o.cfg().units.hero)
	o.roll()
	ok(o.active() and o.kind == "sigils", "all heroes owned: the Sigil pack instead")
	main._close_popup()
	main._on_tab("army")
	Game.day_shift = 0
	Game.hero_owned.assign(keep.heroes)
	Game.tower_unlocked.assign(keep.towers)
	Game.hero_selected.assign(keep.hsel)
	Game.tower_selected.assign(keep.tsel)
	Game.best_map = keep.best
	o.from_dict({})


func _xs(on: Node) -> Array:
	return on.find_children("*", "Label", true, false).filter(func(l): return l.has_meta("glow_x") and not l.is_queued_for_deletion()).map(func(l): return l.text)


## The visible xN of the event's counters. The victory band of a level won meanwhile has its own.
func _hud_xs(ui: Control) -> Array:
	var bands: Array = ui.stage.find_children("*", "ResultBand", true, false)
	return (ui.stage.find_children("*", "Label", true, false) + ui.money_row.find_children("*", "Label", true, false)).filter(func(l):
		return l.has_meta("glow_x") and l.visible and not l.is_queued_for_deletion() and not bands.any(func(b): return b.is_ancestor_of(l))).map(func(l): return l.text)


## Goes through the card of a purchase: its texts, then Continue; back when the card is gone.
func _through_card(main: Control, what: String) -> Array:
	await get_tree().process_frame
	var card = main.popup
	ok(card is ThanksCard, "%s: the card opens after the purchase" % what)
	if not card is ThanksCard:
		return []
	var texts: Array = card.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok(texts.has(tr("It's yours!")), "%s: the card says it is the player's" % what)
	card.t = 2.0
	_buttons(card).filter(func(b): return b.has_meta("continue"))[0].pressed.emit()
	for i in 2000:
		await get_tree().process_frame
		if not is_instance_valid(card):   # a freed card compares equal to null, so ask for it itself
			break
	ok(not is_instance_valid(card), "%s: Continue closes the card" % what)
	return texts


## Closes the full-screen celebration.
func _end_party(main: Control) -> void:
	main._party.leave()
	main._party.t = 99.0
	for i in 2:
		await get_tree().process_frame


## Lets every effect on the screen run out.
func _end_fx(main: Control) -> void:
	for i in 3:
		for c in main.get_children():
			if c is Sparkle:
				c.t = 99.0
		await get_tree().process_frame


## Celebrations of 0.19.40: a new hero star, the shine of Glory upgrades, purchases (approved by Wesley 2026-12-27).
func _celebrations_test(main: Control) -> void:
	var was := {"gems": Game.diamonds, "sig": Game.sigils, "pts": Game.points, "stars": Game.hero_stars.duplicate(), "lv": Game.hero_levels.duplicate(),
		"once": Game.bought_once.duplicate(), "boost": Game.boost_until, "ups": Game.glory_ups.duplicate(), "log": Game.spend_log.duplicate(), "tickets": Game.name_tickets,
		"pass": Game.hero_pass.bought}
	# a star: bought at once, celebrated over everything, then the card with the new star
	var cap: Dictionary = Game.B.heroes[0]
	Game.hero_stars[cap.id] = 1
	Game.sigils = 500
	main._on_tab("heroes")
	main._squad_popup(cap)
	await get_tree().process_frame
	await get_tree().process_frame
	var old_card: Control = main.popup
	var party: StarParty = main._star_up(cap, main.popup)
	ok(party != null and Game.stars(cap) == 2 and Game.sigils == 500 - 10, "the star is bought before the celebration")
	ok(party._rows.size() == 3 and party._rows[0][2] == 19 and party._rows[0][3] == 27 and party._rows[1][2] == 14 and party._rows[1][3] == 23, "the gains: level 19 to 27, owned bonus 14% to 23%")
	ok(main.popup == old_card, "the card with the old look stays until the screen is dark")
	party.t = 4.5
	await get_tree().process_frame
	ok(main.popup != old_card and main.get_child(-1) == party, "the card is drawn again under the celebration")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	party._gui_input(tap)
	party.t += 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	ok(not is_instance_valid(party) and main.popup != null, "a tap ends it, back on the hero's card")
	for n in [3, 4, 5]:
		var p: StarParty = main._star_up(cap, main.popup)
		ok(p != null and p._rows.size() == 3, "star %d is celebrated too" % n)
		p.t = 0.7
		p.leave()   # skipped early: the card behind must still be the new one
		p.t = 5.0
		await get_tree().process_frame
		await get_tree().process_frame
		ok(main.popup.find_children("*", "HeroStar", true, false).slice(0, 5).filter(func(s): return s.on).size() == n, "the card shows %d stars" % n)
	ok(main._star_up(cap, main.popup) == null, "no sixth star")
	# the shine never takes a tap, and quick taps do not pile up
	Game.points = 1000000
	main._on_tab("prestige")
	await get_tree().process_frame
	var up: Button = _buttons(main.list).filter(func(b): return b.has_meta("up"))[0]
	var lv := Game.glory_up_level(up.get_meta("up"))
	for i in 4:
		up.pressed.emit()
		await get_tree().process_frame
	ok(Game.glory_up_level(up.get_meta("up")) == lv + 4, "four quick taps buy four upgrades while it shines")
	ok(main.list.find_children("*", "ColorRect", true, false).filter(func(c): return c.has_meta("light")).size() == 1, "one light per card, however many taps")
	# purchases: each item its card, then the screen reacts
	main._on_tab("shop")
	for id in ["d_small", "starter", "no_ads", "name_ticket"]:
		var item: Dictionary = Game.B.shop.filter(func(x): return x.id == id)[0]
		Game.bought_once.erase(id)
		var g0 := Game.diamonds
		main.counters.still()   # the tests before set amounts by hand
		main._buy_item(item)
		main._process(0.0)
		if id == "d_small":
			ok(main.gem_lbl.text == Game.grouped(g0) and Game.diamonds == g0 + 100, "the counter waits for the diamonds to fly in")
		if id == "no_ads":
			ok(main.banner.visible and Game.no_ads(), "the banner stays until it dissolves")
		await _through_card(main, id)
		await _end_fx(main)
		if id == "d_small":
			await get_tree().create_timer(1.8).timeout
			main._process(0.0)
			ok(main.gem_lbl.text == Game.grouped(Game.diamonds), "then it shows them all")
		if id == "starter":
			main._process(0.3)
			ok(_xs(main.gold_lbl.get_parent()) == ["x2"], "gold plate with x2 while gold is doubled")
		if id == "no_ads":
			main._process(0.0)
			ok(not main.banner.visible, "then the banner is gone")
	Game.boost_until = 0.0
	main._process(0.3)
	ok(_xs(main.gold_lbl.get_parent()).is_empty(), "no x2 once the boost ends")
	# a card closed by something else leaves nothing waiting
	main._buy_item(Game.B.shop.filter(func(x): return x.id == "d_small")[0])
	main._close_popup()
	await get_tree().create_timer(1.8).timeout
	ok(main.gem_lbl.text == Game.grouped(Game.diamonds), "card closed early: the counter is right")
	await _counters_test(main)
	# offer packs: hero, tower and Sigils
	for k in ["hero", "tower", ""]:
		main.thanks.pack({"name": "Test", "look": "lux", "unit": {"hero": "oracle", "tower": "cannon", "": ""}[k], "kind": k, "gets": [["sigil", "+5"], ["diamond", "+200", ["a", "b"]]], "sigils": 5})
		await _through_card(main, "pack " + k)
		if k != "":
			ok(main.celebrating() and main._party._rows.size() == 3, "pack %s: the unit is shown over the whole screen" % k)
			await _end_party(main)
		ok(main.thanks.new_tab == {"hero": "heroes", "tower": "towers", "": "heroes"}[k], "the tab of what was bought shines")
		await _end_fx(main)
	main._on_tab("heroes")
	ok(main.thanks.new_tab == "" and not main.tab_btns.heroes.has_meta("glow_lit"), "until it is opened")
	# Hero Pass: the card, then the track with its locks falling
	Game.hero_pass.bought = false
	main.pass_ui.buy_popup()
	await get_tree().process_frame
	_buttons(main.popup)[-1].pressed.emit()
	ok(Game.hero_pass.bought, "pass bought")
	await _through_card(main, "Hero Pass")
	for i in 8:
		await get_tree().process_frame
	ok(main.popup != null and not main.popup is ThanksCard, "the track opens after the card")
	await _end_fx(main)
	main._process(0.3)
	ok(main.pass_dot.get_parent().has_meta("glow_rim"), "the pass icon has a golden rim while the pass is valid")
	ok(main.pass_dot.get_index() == main.pass_dot.get_parent().get_child_count() - 1, "with the red dot above the gold")
	Game.hero_pass.bought = was.pass
	main._process(0.3)
	ok(main.pass_dot.get_parent().has_meta("glow_rim") == was.pass, "and stops with it")
	main._close_popup()
	Game.diamonds = was.gems
	Game.sigils = was.sig
	Game.points = was.pts
	Game.hero_stars = was.stars
	Game.hero_levels = was.lv
	Game.bought_once = was.once
	Game.boost_until = was.boost
	Game.glory_ups = was.ups
	Game.spend_log = was.log
	Game.name_tickets = was.tickets
	main._on_tab("army")


## Earned: flies to the counter and is counted when it lands. Spent: runs down with "-N". Any resource.
func _counters_test(main: Control) -> void:
	var c: Counters = main.counters
	for r in [["diamond", main.gem_lbl, "diamonds"], ["sigil", main.sigil_lbl, "sigils"], ["glory", main.glory_lbl, "points"]]:
		var had: int = Game.get(r[2])
		c.still()
		await _end_fx(main)
		Game.set(r[2], had + 40)
		main._process(0.0)
		ok(r[1].text == Game.grouped(had) and main.get_children().any(func(x): return x is Sparkle), "%s earned: icons on their way, the counter waits" % r[0])
		for i in 15:
			main._process(0.05)
		ok(r[1].material is ShaderMaterial, "%s: icon and number beat when it lands" % r[0])
		for i in 40:
			main._process(0.05)
		ok(r[1].material == null and r[1].get_parent().get_child(0).material == null, "%s: and rest again" % r[0])
		ok(r[1].text == Game.grouped(had + 40), "%s: counted when they land" % r[0])
		Game.set(r[2], had)
		main._process(0.0)
		ok(r[1].text == Game.grouped(had + 40) and c._row(r[0]).minus == 40.0, "%s spent: the counter starts to run down" % r[0])
		for i in 40:
			main._process(0.05)
		ok(r[1].text == Game.grouped(had) and c._row(r[0]).minus == 0.0 and r[1].self_modulate == Color.WHITE, "%s: down to the new amount" % r[0])
	await _end_fx(main)
	# gold: a hold on a buy button pays many times a second, with one "-N" and no new nodes
	var gold := Game.gold
	Game.gold = 100000.0
	c.still()
	var nodes := main.get_child_count()
	for i in 30:
		Game.gold -= 100.0
		main._process(0.03)
	ok(main.get_child_count() == nodes and c._row("gold").minus > 2500.0, "gold by holding: one running total, nothing piles up")
	Game.gold += 50000.0
	main._process(0.0)
	ok(main.get_child_count() == nodes, "gold coming in has no effect of its own")
	Game.gold = 816.0   # shorter than before: the chip stays wide, the "-N" goes with the number
	c.still()
	main._process(0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.gold -= 27.0
	main._process(0.0)
	ok(absf(c._row("gold").edge - main.thanks._rect(main.gold_lbl).end.x) < 6.0, "the spent gold shows right beside the number")
	Game.gold = gold
	c.still()
	# a troop's tenth diamond level and a new troop: the whole screen, like a star
	var t: Dictionary = Game.troop_def(Game.owned_troops[0])
	var ranks: Dictionary = Game.troop_ranks.duplicate()
	var gems := Game.diamonds
	Game.diamonds = 100000
	Game.troop_ranks[t.id] = 8
	main._on_tab("army")
	main._troop_popup(t)
	await get_tree().process_frame
	var buy: Button = _buttons(main.popup).filter(func(b): return b.find_children("*", "Label", true, false).any(func(l): return l.text == str(Game.rank_cost(t.id))))[0]
	buy.pressed.emit()
	ok(Game.troop_rank(t.id) == 9 and not main.get_children().any(func(x): return x is StarParty), "diamond level 9: only the short shine")
	buy.pressed.emit()
	var parties: Array = main.get_children().filter(func(x): return x is StarParty)
	ok(Game.troop_rank(t.id) == 10 and parties.size() == 1 and parties[0]._rows.size() == 3 and parties[0]._rows[0][3] == 20, "diamond level 10: the whole screen, damage +20%")
	parties[0].t = 4.5
	await get_tree().process_frame
	parties[0].leave()
	parties[0].t = 9.0
	await get_tree().process_frame
	await get_tree().process_frame
	ok(main.popup != null and not main.get_children().any(func(x): return x is StarParty), "then back on the troop's card")
	main._close_popup()
	var fresh: StarParty = main._celebrate(StarParty.for_new_troop(main, t))
	ok(fresh._rows.size() == 3 and fresh.mark == "", "a new troop: its numbers, no stars")
	fresh.queue_free()
	# a hero, a tower and the Warden: bought in their card, shown over the whole screen, then the card
	var had := [Game.hero_owned.duplicate(), Game.tower_unlocked.duplicate(), Game.hero_selected.duplicate(), Game.tower_selected.duplicate(), Game.sigils]
	Game.sigils = 1000
	for d in [Game.hero_def("oracle"), Game.B.towers.filter(func(x): return x.id == "drum")[0], Game.hero_def("warden")]:
		Game.hero_owned.erase(d.id)
		Game.tower_unlocked.erase(d.id)
		main._squad_popup(d)
		main._unlock_button(d).pressed.emit()
		ok(Game.owns(d) and main.celebrating() and main._party._rows.size() >= 2, "%s unlocked: the whole screen, with its numbers" % d.id)
		await _end_party(main)
		ok(not main.celebrating() and main.popup != null and not (main.popup.find_children("*", "UnitIcon", true, false)[0] as UnitIcon).locked, "%s: then its card, unlocked" % d.id)
		main._close_popup()
	Game.hero_owned = had[0]
	Game.tower_unlocked = had[1]
	Game.hero_selected = had[2]
	Game.tower_selected = had[3]
	Game.sigils = had[4]
	Game.troop_ranks = ranks
	Game.diamonds = gems
	Game.setup_sim(main.battle.sim)
	main._on_tab("shop")
	c.still()
	await _end_fx(main)


## The golden xN of the event offers, on all that is multiplied and only there.
func _event_thanks_test(main: Control) -> void:
	var ui = main.event_ui
	var bought: Dictionary = Events.st.bought.duplicate()
	var log: Array = Game.spend_log.duplicate()
	var once: Array = Game.bought_once.duplicate()
	var gems := Game.diamonds
	var sig := Game.sigils
	Events.st.boosts = {}
	Events.st.bought = {}
	Events.board = []
	for k in 8:
		Events.board.append({"n": "P%d" % k, "s": 900 - k * 50, "me": k == 5, "crown": false})
	ui._update()
	ok(_hud_xs(ui).is_empty(), "no xN without an offer")
	for id in ["ev_x2g", "ev_x2", "ev_x3", "ev_x5"]:
		var it: Dictionary = Events.shop_items().filter(func(x): return x.id == id)[0]
		var before := _hud_xs(ui)
		var x := "x%d" % int(it.gold_x)
		ui._bought_offer(it)
		ui._update()
		ok(_hud_xs(ui) == before, "%s: the counters wait for the xN to land" % id)
		var texts: Array = await _through_card(main, id)
		ok(texts.count(x) == (2 if id == "ev_x2g" else 4), "%s: the card shows %s on each gain" % [id, x])
		for i in 8:
			await get_tree().process_frame
		await _end_fx(main)
		ui._update()
		var shown := _hud_xs(ui)
		ok(ui.chips.all(func(c): return (c.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a <= 0.45), "%s: the golden boxes stay see-through" % id)
		ok(shown == ([x] if id == "ev_x2g" else [x, x, x, x]), "%s: golden %s where it multiplies %s" % [id, x, shown])
		ui.tab = "ranking"
		ui.refresh()
		await get_tree().process_frame
		ok(_xs(ui.list) == [x], "%s: only the player's own row shows %s" % [id, x])
	ok(ui.tab == "ranking", "x5 ends on the ranking, with the crown")
	main.event_ui._prizes_popup()
	await get_tree().process_frame
	ok(_xs(main.popup).size() == Events.cfg().ranks.size() and main.popup.find_children("*", "Label", true, false).any(func(l): return l.text == Game.grouped(int(Events.cfg().ranks[0].sigils) * 5)), "prizes: the Hero Sigils already times 5, golden")
	ui._activities_popup()
	await get_tree().process_frame
	ok(not _xs(main.popup).is_empty(), "activities: Hero Sigils with x5")
	Events.st.top = maxi(int(Events.st.top), 40)
	main.prestige_ui.open_event(func(): pass)
	await get_tree().process_frame
	ok(_xs(main.popup) == ["x5"], "Prestige: the gain with x5")
	main._close_popup()
	ui._on_level_ended(true, "Test", 1000.0)
	await get_tree().process_frame
	ok(ui.stage.get_children().any(func(c): return c is ResultBand and _xs(c) == ["x5"]), "victory plate with x5")
	var skip: Dictionary = Events.shop_items().filter(func(x): return x.id == "ev_skip2")[0]
	main.thanks.event_item(ui, skip, 5000.0)
	await _through_card(main, "time skip")
	await _end_fx(main)
	await get_tree().create_timer(1.2).timeout
	ok(main.thanks.event_gold_lag == 0.0, "time skip: the gold has landed")
	Events.results.append({"id": 77, "type": "siege", "score": 3248, "room": "r1", "rank": 2, "claimed": true, "until": 4e9, "relaxed": false, "sigil_x": 2.0})
	var res := EventUI.results_popup(main, Events.results.size() - 1)
	main.add_child(res)
	await get_tree().process_frame
	ok(_xs(res) == ["x2"] and res.find_children("*", "Label", true, false).any(func(l): return l.text.contains("+%d" % int(Events.cfg().ranks[1].sigils))), "results: golden Sigils and how many the offer gave")
	res.free()
	Events.results.pop_back()
	Events.st.bought = bought
	Events.board = []
	Game.spend_log = log
	Game.bought_once = once
	Game.diamonds = gems
	Game.sigils = sig
	ui._update()
	ok(_hud_xs(ui).is_empty(), "the gold goes when the offer is over")


## The battle screen (Wesley, 2026-12-28): the order of the buttons, the moneys on every tab, the orcs
## still to come, and no tower behind a button.
func _hud_test(main: Control) -> void:
	var right: Array = [main.missions_dot.get_parent(), main.daily_dot.get_parent(), main.pass_dot.get_parent(), main.offers_ui.btn]
	for i in right.size() - 1:
		ok(right[i].get_rect().end.y <= right[i + 1].position.y, "right side, button %d above the next" % i)
	ok(main.boost_btn.get_rect().end.y <= main.event_btn.position.y and is_equal_approx(main.event_btn.position.y, main.offers_ui.btn.position.y), "boost above the event button, which is level with the offer")
	main.event_btn.set_time("21:00:27")
	ok(main.event_btn.size.y > main.event_btn.size.x and main.event_btn.time_lbl.is_visible_in_tree(), "with a time: taller than wide, the time in it")
	main.event_btn.set_time("")
	ok(main.event_btn.size.y == main.event_btn.size.x, "without a time: a square")
	for t in ["army", "heroes", "prestige", "towers", "shop"]:
		main._on_tab(t)
		await get_tree().process_frame
		await get_tree().process_frame
		ok([main.gem_lbl, main.glory_lbl, main.sigil_lbl].all(func(l): return l.is_visible_in_tree()), "tab %s: diamonds, Glory and Sigils in view" % t)
		ok(main.head_box.get_combined_minimum_size().x <= main.size.x, "tab %s: the row fits" % t)
	main._on_tab("army")
	var s: BattleSim = main.battle.sim
	s.spawned = 5
	s.escaped = 2
	ok(s.orcs_to_come() == s.kill_target - 3, "orcs to come: one that reached the base is replaced")
	s.spawned = s.kill_target + 2
	main._process(0.0)
	ok(main.orcs_lbl.text == "0", "0 when all are in the battle")
	main.battle.start()
	ok(s.covered.size() == main.battle.hud.size(), "the battle knows where the buttons are")
	for m in range(1, 61):
		s.start_map(m)
		for t in s.towers:
			var hid := s.covered.any(func(c: Rect2) -> bool: return c.has_point(Vector2(t.x, t.y)))
			if hid:
				ok(false, "map %d: a tower behind a button" % m)
	main.battle.start()


func _hero_pass_test(main: Control) -> void:
	var hp := Game.hero_pass
	hp.from_dict({})
	var c: Dictionary = Game.B.hero_pass
	ok(c.free.size() == 30 and c.paid.size() == 30, "30 steps on both sides")
	var free_sum := 0
	for r in c.free:
		free_sum += int(r.diamonds)
	var t := hp.totals()
	ok(free_sum == 200 and t.diamonds == 1200 and t.sigils == 30 and t.glory == 50 and t.chests == 6 and t.boost_hours == 12, "season totals as approved")
	for i in 9:
		hp.add_map()
	ok(hp.steps_done() == 0 and hp.step_progress() == 9 and not hp.any_ready(), "9 maps: no step yet")
	hp.add_map()
	ok(hp.steps_done() == 1 and hp.any_ready(), "10 maps: step 1")
	for i in 30:
		hp.add_map()
	ok(hp.maps == 20 and hp.steps_done() == 2, "at most 20 maps a day count")
	Game.day_shift = 1
	if hp.current_season() == hp.season:
		hp.add_map()
		ok(hp.maps == 21 and hp.maps_today() == 1, "the next day counts again")
	Game.day_shift = 0
	hp.maps = 100
	var g0 := Game.diamonds
	ok(not hp.claim("paid", 1) and not hp.claim("free", 11), "paid side and unfinished steps stay locked")
	ok(hp.claim("free", 1) and Game.diamonds == g0 + 5 and not hp.claim("free", 1), "a free reward is claimed once")
	main.pass_ui.open()
	await get_tree().process_frame
	await get_tree().process_frame
	var cells := _buttons(main.popup).filter(func(b): return b.has_meta("pass_cell"))
	ok(cells.size() == 60, "60 rewards on the track (%d)" % cells.size())
	main.pass_ui.buy_popup()
	await get_tree().process_frame
	var s0 := Game.sigils
	var p0 := Game.points
	var usd0 := Game.spent_since(1.0)
	Game.boost_until = Game.now()
	ok(Game.shop_buy(main.pass_ui.item()) and hp.bought and not Game.shop_buy(main.pass_ui.item()), "the pass is bought once per season")
	ok(absf(Game.spent_since(1.0) - usd0 - 9.99) < 0.001, "the purchase is recorded once")
	g0 = Game.diamonds
	ok(hp.claim_all() == 19, "buying late pays the finished steps too")
	ok(Game.diamonds == g0 + 7 * 5 + 2 * 10 + 4 * 70 and Game.sigils == s0 + 5 and Game.points == p0 + 50, "diamonds, Sigils and Glory of steps 1-10")
	ok(absf(Game.boost_left() - 4 * 3600.0) < 5.0, "two boosts of 2 h")
	hp.maps = 300
	hp.claim_all()
	var left := Game.boost_left()
	ok(left > 11.9 * 3600.0, "pass boosts are kept over the ad limit")
	Game.add_boost(3600.0)
	ok(Game.boost_left() >= left - 5.0, "an ad never shortens the boost")
	hp.day = Game.today() - 1
	hp.add_map()
	ok(hp.maps == 300 and hp.steps_done() == 30, "the season ends at 30 steps")
	# saving keeps claims as whole numbers
	hp.from_dict(JSON.parse_string(JSON.stringify(hp.to_dict())))
	ok(hp.bought and hp.is_claimed("paid", 30) and hp.claim_all() == 0, "save and load keep what was claimed")
	# the next month: unclaimed rewards are added, everything starts over
	hp.claimed.free.erase(30)
	g0 = Game.diamonds
	Game.day_shift = 31
	hp.roll()
	ok(Game.diamonds == g0 + 30 and hp.rolled and hp.maps == 0 and not hp.bought and not hp.is_claimed("free", 1), "new season: leftovers added, steps start over")
	var s1 := hp.season
	Game.day_shift = 0
	hp.roll()
	ok(hp.season == s1, "clock set back: the season does not start again")
	hp.fix_dates()
	ok(hp.season == hp.current_season() and hp.season_left() > 0.0 and hp.season_left() <= 31 * 86400.0, "server time fixes the season")
	main.pass_ui.open()
	await get_tree().process_frame
	main._close_popup()
	Game.boost_until = 0.0
	hp.from_dict({})


## The live ranking against a local stand-in for the database: other players' scores arrive without
## asking, the own score goes up over one kept connection, and it recovers from lost and refused lines.
func _live_ranking_test(main) -> void:
	for won in [true, false]:
		Events.level_ended.emit(won, "x", 50.0 if won else 0.0)
	var shown: Array = main.event_ui.stage.get_children().filter(func(n): return n is ResultBand and not n.is_queued_for_deletion())
	ok(shown.size() == 1 and not shown[0].won, "event: one band at a time, the newest")
	var db = load("res://tests/fake_db.gd").new()
	if not db.start():
		ok(false, "local database for the live ranking test")
		return
	var chat0 := [Chat.token, Chat.token_exp, Chat.uid, Chat.my_name]
	var st0 := [Events.st.room, Events.st.group, Events.st.relaxed, Events.st.best]
	Chat.token = "t"
	Chat.token_exp = Time.get_unix_time_from_system() + 9999.0
	Chat.uid = "me"
	Chat.my_name = "Me"
	Events.st.room = Events.test_room()
	Events.st.group = "casual"
	Events.st.relaxed = false
	Events.st.best = 90000   # above what the castle reaches meanwhile, so the score holds still
	Events._last_up = 90000 - 100
	Events._up_ms = Time.get_ticks_msec()
	Events.db_url = "http://127.0.0.1:%d" % db.port
	db.rows = {"a": {"g": "casual+", "n": "Ana", "s": 95000, "t": 1}, "b": {"g": "casual", "n": "Bia", "s": 100, "t": 2}}
	main.event_ui.tab = "ranking"
	main.event_ui.refresh()
	Events.online = true
	Events._poll_t = 0.0
	var until := func(cond: Callable, secs: float) -> bool:
		var end := Time.get_ticks_msec() + int(secs * 1000.0)
		while not cond.call() and Time.get_ticks_msec() < end:
			db.poll()
			await get_tree().process_frame
		return cond.call()
	ok(await until.call(func(): return Events.board.size() == 3 and Events.my_rank == 2, 5.0), "live ranking: the room and my own score arrive")
	ok(Events.board.size() == 3 and Events.board[0].crown, "live ranking keeps the crown")
	db.set_row("b", "Bia", 92000)
	ok(await until.call(func(): return Events.my_rank == 3 and Events.board[1].n == "Bia", 3.0), "live ranking: a rival's new score shows within 3 s, without asking")
	await get_tree().process_frame
	main.event_ui._update()
	var names: Array = main.event_ui.list.find_children("*", "Label", true, false).map(func(l): return l.text).filter(func(t): return t in ["Ana", "Bia", "Me"])
	ok(names == ["Ana", "Bia", "Me"], "live rows are redrawn in order %s" % [names])
	# the next score goes over the same connection
	var c0: int = db.conns
	Events.st.best = 90050
	Events._poll_t = 0.0
	ok(await until.call(func(): return int(db.rows.me.s) == 90050, 3.0) and db.conns == c0, "scores share one kept connection")
	# the line drops: open again after a few seconds
	db.drop_streams()
	ok(await until.call(func(): return db.streams() == 1, 8.0), "a lost live line opens again")
	# refused (free plan full): ask instead
	db.refuse = true
	db.drop_streams()
	db.rows["c"] = {"g": "casual", "n": "Caio", "s": 5, "t": 3}
	await until.call(func(): return not Events._stream.is_open(), 3.0)
	Events._board_age = 999.0
	Events._poll_t = 0.0
	ok(await until.call(func(): return Events.board.size() == 4, 12.0), "without the live line the ranking is asked for")
	db.refuse = false
	Events._stream_wait = 0.0
	Events._poll_t = 0.0
	ok(await until.call(func(): return db.streams() == 1, 5.0), "live again when there is room")
	# a phone that sits in another room moves to the testers' room; its score climbs there in steps
	await until.call(func(): return not Events._busy, 5.0)
	Events.st.room = "Lr2"
	Events._poll_t = 0.0
	ok(await until.call(func(): return Events.st.room == Events.test_room() and not Events._busy, 5.0) and db.last_put.contains("/rooms/r9999/me"), "test builds move to the one testers' room (%s)" % db.last_put)
	ok(int(db.rows.me.s) > 0 and int(db.rows.me.s) <= 270 and Events.score() == 90050, "the score stays and climbs again in the new room")
	ok(await until.call(func(): return db.streams() == 1 and Events.my_rank > 0, 5.0), "live in the new room")
	Events.viewing = false
	ok(await until.call(func(): return db.streams() == 0, 3.0), "leaving the event closes the live line")
	await until.call(func(): return not Events._busy, 5.0)
	Events.online = false
	Events.viewing = true
	db.stop()
	Events.db_url = Events.DB_URL
	Events._forget_room()
	Events._last_up = -1
	Events.board = []
	Events.my_rank = -1
	Events.st.room = st0[0]
	Events.st.group = st0[1]
	Events.st.relaxed = st0[2]
	Events.st.best = st0[3]
	Chat.token = chat0[0]
	Chat.token_exp = chat0[1]
	Chat.uid = chat0[2]
	Chat.my_name = chat0[3]


## Battery saver: dims, goes black, and the first touch only wakes the screen.
func _saver_test(main: Control) -> void:
	var sv: BatterySaver = main.saver
	var b: Dictionary = Game.B.battery
	var fps := Engine.max_fps
	ok(sv.enabled() and sv.stage == BatterySaver.AWAKE, "battery saver is on by default and awake")
	sv.idle = float(b.dim_s) - 60.0
	await get_tree().process_frame
	ok(sv.stage == BatterySaver.AWAKE, "a minute early: still bright")
	sv.idle = float(b.dim_s)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(sv.stage == BatterySaver.DIM and main.visible and Engine.max_fps == int(b.fps), "dims, the battle in view, fewer frames")
	Game.gold += 500.0
	sv._update()
	ok(sv._gold.text == "+" + Game.fmt(500.0), "gold earned since it dimmed (%s)" % sv._gold.text)
	sv.idle = float(b.black_s)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(sv.stage == BatterySaver.BLACK and not main.visible, "goes black, the game is not drawn")
	var pressed := [0]
	var btn := Button.new()
	btn.position = Vector2(300, 600)
	btn.size = Vector2(200, 200)
	btn.pressed.connect(func(): pressed[0] += 1)
	main.add_child(btn)
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = Vector2(400, 700)
		get_tree().root.push_input(tap, true)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = Vector2(400, 700)
		get_tree().root.push_input(click, true)
		await get_tree().process_frame
	ok(sv.stage == BatterySaver.AWAKE and main.visible and Engine.max_fps == fps, "a touch wakes the screen")
	ok(pressed[0] == 0, "the waking touch presses nothing")
	btn.queue_free()
	Game.gold -= 500.0
	sv.set_enabled(false)
	sv.idle = float(b.black_s)
	await get_tree().process_frame
	ok(sv.stage == BatterySaver.AWAKE, "switched off: stays bright")
	ok(I18n._read_settings().get("battery_saver") == false, "the switch is saved")
	sv.set_enabled(true)


## Icon of what a support unit does (balance level_gains), "" for the ones that attack.
func m_buff(id: String) -> String:
	for stat in Game.B.level_gains.get(id, {}):
		if ["heal", "haste", "slow", "shield"].has(stat):
			return "guard" if stat == "shield" else stat
	return ""


## Where the shop and the celebrations meet (0.19.40): each offer pack gives its items once,
## and the purchase card lists the same items as the pack.
func _pack_buy_test(main: Control) -> void:
	var keep: Offers = Game.offers
	var best0: int = Game.best_map
	# what the packs grant is put back afterwards, so later checks see the same player
	var kept := {"ho": Game.hero_owned.duplicate(), "tu": Game.tower_unlocked.duplicate(), "hs": Game.hero_selected.duplicate(),
		"ts": Game.tower_selected.duplicate(), "sg": Game.sigils, "dm": Game.diamonds, "bu": Game.boost_until, "bo": Game.bought_once.duplicate()}
	Game.best_map = maxi(Game.best_map, 99)
	for k in ["hero", "tower", "sigils"]:
		var o := Offers.new()
		o.turn = o.current_turn()
		o.kind = k
		if k != "sigils":
			for d in (Game.B.heroes if k == "hero" else Game.B.towers):
				if not Game.owns(d):
					o.unit = str(d.id)
					break
		Game.offers = o
		var it: Dictionary = o.item()
		var s0: int = Game.sigils
		var g0: int = Game.diamonds
		var b0: float = maxf(Game.now(), Game.boost_until)
		var gets: Array = main.offers_ui._gets()
		ok(o.buy(), "%s pack: bought" % k)
		ok(Game.sigils - s0 == int(it.get("sigils", 0)) and Game.diamonds - g0 == int(it.get("diamonds", 0)), "%s pack: Sigils and diamonds given once (%d, %d)" % [k, Game.sigils - s0, Game.diamonds - g0])
		ok(absf(Game.boost_until - b0 - float(it.get("boost_hours", 0)) * 3600.0) < 5.0, "%s pack: gold x2 hours given" % k)
		ok(o.unit == "" or Game.owns(o.def()), "%s pack: the unit is yours" % k)
		var s1: int = Game.sigils
		ok(not o.buy() and Game.sigils == s1, "%s pack: a second buy gives nothing" % k)
		var want: Array = []
		for key in ["sigils", "boost_hours", "diamonds"]:
			if it.has(key):
				want.append({"sigils": "sigil", "boost_hours": "boost", "diamonds": "diamond"}[key])
		ok(gets.map(func(x): return x[0]) == want, "%s pack: the purchase card shows the same items %s" % [k, gets])
	Game.offers = keep
	Game.best_map = best0
	Game.hero_owned = kept.ho
	Game.tower_unlocked = kept.tu
	Game.hero_selected = kept.hs
	Game.tower_selected = kept.ts
	Game.sigils = kept.sg
	Game.diamonds = kept.dm
	Game.boost_until = kept.bu
	Game.bought_once = kept.bo


func _prices(ids: Array, usd: Array) -> bool:
	return range(ids.size()).all(func(i): return is_equal_approx(Events.price(_shop_item(ids[i])), usd[i]))
