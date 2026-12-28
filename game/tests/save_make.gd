extends Node
## Save compatibility, step 1 (run on the OLD version): plays a little, owns heroes and towers with
## stars and levels, joins a test event with towers built, then saves and quits.

func _ready() -> void:
	await get_tree().process_frame
	Game.diamonds = 4321
	Game.gold = 98765.0
	Game.points = 77
	Game.sigils = 33
	var h: Dictionary = Game.B.heroes[1]
	var t: Dictionary = Game.B.towers[1]
	if not Game.owns(h):
		Game.grant_squad(h)
	if not Game.owns(t):
		Game.grant_squad(t)
	Game.hero_stars[str(h.id)] = 2
	Game.hero_levels[str(h.id)] = 7
	Game.tower_levels[str(t.id)] = 5
	Game.troop_levels[str(Game.owned_troops[0])] = 23
	Game.map = 12
	Game.best_map = 14
	Events.test_event("siege")
	Events.st.gold = 1e7
	for i in 2:
		if Events.build("tower"):
			Events.pick_offer(Events.st.offer.ids[0])
	if Events.build("hero"):
		Events.pick_offer(Events.st.offer.ids[0])
	Game.save_game()
	Events.save()
	print("SAVE MADE map %d heroes %s towers %s event pads %s heroes %s" % [Game.map, Game.hero_owned, Game.tower_unlocked, Events.st.pads, Events.st.heroes])
	get_tree().quit()
