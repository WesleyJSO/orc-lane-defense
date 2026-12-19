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
	Game.pending_offline = 0.0
	var main: Control = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(Game.owned_troops.size() == 2, "new game starts with 2 troops")
	ok(Game.diamonds == int(Game.B.diamonds.start), "start diamonds")
	# army rows hold no buy buttons: tapping a troop opens its card
	var row_buys := 0
	for b in _buttons(main.list):
		if b.text.begins_with("$") or b.text.contains("◆ -"):
			row_buys += 1
	ok(row_buys == 0, "army rows have no upgrade buttons")
	main._troop_popup(Game.troop_def(Game.owned_troops[0]))
	await get_tree().process_frame
	ok(main.popup != null, "troop card opens")
	# buy button disabled without gold
	Game.gold = 0
	main._update_dynamic()
	var disabled := 0
	for b in _buttons(main.popup):
		if b.text.begins_with("$") and b.disabled:
			disabled += 1
	ok(disabled == 1, "gold button in the card disabled without gold")
	# hold to buy: gold, press and hold
	Game.gold = 1e6
	main._update_dynamic()
	var buy: Button = null
	for b in _buttons(main.popup):
		if b.text.begins_with("$"):
			buy = b
			break
	ok(buy != null and not buy.disabled, "gold button in the card")
	var before := Game.troop_level("militia") + Game.troop_level("archer")
	main._on_hold_start(buy, func(): return Game.buy_troop_level(Game.troop_def(Game.owned_troops[0])))
	# headless has no real touch: drive the hold timer directly
	for i in 40:
		main._hold_tick(0.1)
	main._on_hold_end()
	ok(Game.troop_level("militia") + Game.troop_level("archer") > before + 10, "holding buys many levels")
	ok(main._hold_gap <= 0.051, "hold speeds up to the limit")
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
	ok(Game.pick_troop(Game.troop_offer[0]), "pick a troop")
	ok(Game.owned_troops.size() == 3, "army has 3 troops")
	main._close_popup()
	# heroes and towers with diamonds
	Game.diamonds = 100000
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
	main.battle.start()
	ok(main.battle.sim.heroes.size() == 3, "3 heroes on the next map")
	ok(main.battle.sim.towers.size() == 3, "3 towers placed at random")
	for t in main.battle.sim.towers:
		ok(main.battle.sim.is_high(t.x, t.y), "tower on high ground")
	ok(main.boost_btn.visible or Game.boost_left() > 0, "boost button shows after opening")
	for t in ["army", "heroes", "towers", "shop"]:
		main._on_tab(t)
		await get_tree().process_frame
		ok(main.list.get_child_count() > 1, "tab %s has rows" % t)
	ok(main.tab_btns.keys()[-1] == "shop", "shop is the rightmost tab")
	# shop: mock purchase
	var gems := Game.diamonds
	ok(Game.shop_buy(Game.B.shop[1]) and Game.diamonds > gems, "shop pack adds diamonds")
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
	# local prices
	ok(Game.local_price(0.99, "USD") == "$0.99", "USD price")
	ok(Game.local_price(0.99, "BRL").begins_with("R$ 5,"), "BRL price " + Game.local_price(0.99, "BRL"))
	ok(Game.local_price(0.99, "JPY") == "¥160", "JPY price " + Game.local_price(0.99, "JPY"))
	# reset
	Game.map = 21
	var pts := Game.points
	var gain := Game.reset_gain()
	ok(gain > 0 and Game.do_reset() and Game.map == 1 and Game.troop_levels.is_empty() and Game.points == pts + gain, "reset gives points, map 1, troop levels 0")
	ok(Game.troop_rank(id) == 1 and Game.hero_owned.size() == 4, "reset keeps ranks and heroes")
	main.battle.start()
	main._on_tab("army")
	await get_tree().process_frame
	main._reset_popup()
	main._close_popup()
	# map end by kill target
	main.battle.sim.kills = main.battle.sim.kill_target
	for i in 5:
		await get_tree().process_frame
	ok(Game.map == 2, "map cleared by kill target")
	await get_tree().create_timer(1.5).timeout
	Game.reset()
	print("UI TEST %s (%d failed)" % ["PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


func _buttons(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_buttons(c))
	return out
