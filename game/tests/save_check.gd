extends Node
## Save compatibility, step 2 (run on the NEW version after save_make on the old one): the save
## loads with its values, then the main screen and the event run a while without errors.

var fails := 0


func ok(c: bool, what: String) -> void:
	print(("ok: " if c else "FAIL: ") + what)
	if not c:
		fails += 1


func _ready() -> void:
	await get_tree().process_frame
	ok(Game.diamonds == 4321 and Game.points == 77 and Game.sigils == 33, "old save: diamonds, Glory and Sigils")
	ok(Game.map == 12 and Game.best_map == 14, "old save: map and best map")
	ok(Game.owned_troops.all(func(x): return Game.troops_seen.has(x)), "old save: troops in the army count as already owned")
	var h: Dictionary = Game.B.heroes[1]
	var t: Dictionary = Game.B.towers[1]
	ok(Game.owns(h) and Game.owns(t) and int(Game.hero_stars.get(str(h.id), 0)) == 2, "old save: owned hero with stars and tower")
	ok(int(Game.hero_levels.get(str(h.id), 0)) == 7 and int(Game.tower_levels.get(str(t.id), 0)) == 5, "old save: hero and tower levels")
	ok(int(Game.tower_stars.get(str(t.id), 0)) == 0, "old save: towers start with no stars")
	ok(int(Game.troop_levels.get(str(Game.owned_troops[0]), 0)) == 23, "old save: troop level")
	ok(Events.st.get("pads", []).size() == 2 and Events.st.get("heroes", []).size() == 1, "old save: event towers and hero")
	var x3: Dictionary = Events.shop_items().filter(func(it): return str(it.id) == "ev_x3")[0]
	ok(Events.offer_x("gold_x") == 2.0 and Events.price(x3) < float(x3.usd), "old save: the event x2 stays, and the x3 costs less (%s)" % Events.price(x3))
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in 300:
		await get_tree().process_frame
	main.open_events()
	for i in 300:
		Events.castle_step(0.05)
		await get_tree().process_frame
	ok(Events.sim != null, "old save: the event runs")
	ok(Looks.places_ok(Game.places) and main.battle.sim.map_index == 12, "old save: goes on at its map, with an order of the nine places %s" % [Game.places])
	ok(main.battle.sim.layout.place == BattleSim.place_of(Game.places, 12), "old save: the map is one of its place (%s)" % main.battle.sim.layout.id)
	var order: Array = Game.places.duplicate()
	Game.save_game()
	Game.load_game()
	ok(Game.places == order, "the order stays after a restart")
	print("SAVE CHECK %s (%d failed)" % ["PASSED" if fails == 0 else "FAILED", fails])
	get_tree().quit()
