class_name Glossary
extends RefCounted
## What every icon means: the glossary in Settings and the note that shows when an icon is tapped.
## Icons are drawn in tools/art/icons.js; a new icon in the game needs a line here.


## [[group title, [[icon id, name, meaning], ...]], ...]
func groups() -> Array:
	return [
		[tr("Money"), [
			["gold", tr("Gold"), tr("Earned in battle. Buys troop levels.")],
			["diamond", tr("Diamonds"), tr("Premium money. Buys ranks, slots, heroes and towers.")],
			["glory", tr("Glory"), tr("You get it from Prestige. Buys upgrades, hero and tower levels.")],
			["sigil", tr("Sigils"), tr("From events, the Hero Pass and offers. Buys hero and tower stars.")],
			["crest", tr("Crests"), tr("Event money. Buys castle upgrades.")],
			["crest_hunt", tr("Warlord Souls"), tr("Money of the Warlord Hunt. Buys event upgrades.")],
			["crest_horde", tr("Orc Ears"), tr("Money of Horde Night. Buys event upgrades.")],
			["ticket", tr("Name change ticket"), tr("Changes your chat name once.")],
		]],
		[tr("Main screen"), [
			["settings", tr("Settings"), tr("Sound, language, privacy and this glossary.")],
			["daily", tr("Daily rewards"), tr("A reward for each day you come back.")],
			["missions", tr("Missions"), tr("Daily and weekly tasks with rewards.")],
			["heropass", tr("Hero Pass"), tr("Rewards for every 10 maps you clear, new each month.")],
			["offer", tr("Special offer"), tr("A pack for real money. A new one comes every 2 days.")],
			["boost", tr("Gold x2"), tr("Doubles all gold and the diamonds of maps 10, 20, 30...")],
			["castle", tr("Castle event"), tr("A castle to defend for 60 hours, with a ranking.")],
			["activities", tr("Event activities"), tr("Rewards for reaching levels in the event.")],
			["chat", tr("Chat"), tr("Talk to other players.")],
			["back", tr("Back"), tr("Goes to the screen before.")],
			["close", tr("Close"), tr("Closes the card.")],
		]],
		[tr("Tabs"), [
			["army", tr("Army"), tr("Your troops.")],
			["heroes", tr("Heroes"), tr("Your heroes.")],
			["towers", tr("Towers"), tr("Your towers.")],
			["shop", tr("Shop"), tr("Packs, chests and boosts.")],
			["prizes", tr("Ranking"), tr("Your place in the event.")],
			["prestige", tr("Prestige"), tr("Start over from map 1 and get Glory.")],
			["prestige_ev", tr("Event Prestige"), tr("Start the event over and get Crests.")],
			["prestige_hunt", tr("Event Prestige"), tr("Start the event over and get Souls.")],
			["prestige_horde", tr("Event Prestige"), tr("Start the event over and get Ears.")],
			["ranking", tr("Prizes"), tr("What each place in the ranking wins.")],
		]],
		[tr("Battle"), [
			["orcs", tr("Orcs"), tr("Orcs still to come out. At 0, all of them are in the battle.")],
			["troops", tr("Troops"), tr("Troops in the battle now.")],
			["map", tr("Map"), tr("The map you are on.")],
			["level", tr("Level"), tr("How far you are. The main game goes up every 10 maps.")],
			["base", tr("Base health"), tr("What you defend. At 0 you lose.")],
			["campfire", tr("Bonfire"), tr("What you defend in Horde Night, and your light. At 0 the night starts again.")],
			["timer", tr("Time left"), tr("Time until it ends.")],
		]],
		[tr("Numbers on cards"), [
			["levelup", tr("Unit level"), tr("Each level makes it stronger.")],
			["rank", tr("Rank"), tr("Bought with diamonds, up to 50.")],
			["star", tr("Stars"), tr("Each star of a hero or tower adds a power.")],
			["damage", tr("Damage"), tr("How hard it hits.")],
			["life", tr("Life"), tr("How much damage it can take.")],
			["attackspeed", tr("Attack speed"), tr("Attacks per second.")],
			["movespeed", tr("Move speed"), tr("How fast it walks.")],
			["range", tr("Range"), tr("How far it can hit.")],
			["area", tr("Damage area"), tr("How wide the hit is.")],
			["single", tr("Single target"), tr("Hits one enemy at a time.")],
			["rate", tr("Troops per second"), tr("How fast new troops arrive.")],
		]],
		[tr("Roles and powers"), [
			["melee", tr("Melee"), tr("Fights up close.")],
			["ranged", tr("Ranged"), tr("Shoots from far away.")],
			["support", tr("Support"), tr("Helps the units near it.")],
			["armybonus", tr("Army bonus"), tr("Extra damage and life this unit gives the whole army while it is in battle.")],
			["heal", tr("Heal"), tr("Gives life back.")],
			["guard", tr("Protection"), tr("Troops take less damage.")],
			["haste", tr("Faster attacks"), tr("Troops and heroes nearby attack faster. Towers do not.")],
			["slow", tr("Slow"), tr("Orcs walk slower.")],
			["chain", tr("Chain hit"), tr("The hit jumps to more orcs.")],
		]],
		[tr("Shop"), [
			["starter", tr("Starter pack"), tr("Diamonds and a gold boost, once.")],
			["noads", tr("Remove ads"), tr("No more ads. Ad rewards come at once.")],
			["watchad", tr("Watch ad"), tr("Watch a short video to get it.")],
			["pouch", tr("Pouch of diamonds"), tr("A small pack of diamonds.")],
			["bag", tr("Bag of diamonds"), tr("A bigger pack of diamonds.")],
			["chest", tr("Chest of diamonds"), tr("The biggest pack of diamonds.")],
			["goldchest", tr("Gold chest"), tr("A lot of gold at once.")],
			["timeskip", tr("Time skip"), tr("The event gold of some hours, at once.")],
			["crown", tr("Crown"), tr("This player bought the x5 offer in this event.")],
		]],
		[tr("Warlord Hunt"), [
			["hunt_boss", tr("Boss"), tr("The boss of this hunt and his life.")],
			["hunt_helm", tr("Boss helmet"), tr("Broken: the boss is stunned for a moment.")],
			["hunt_shoulder", tr("Shoulder pads"), tr("Broken: every hit hurts the boss more.")],
			["hunt_weapon", tr("Boss weapon"), tr("Broken: the big blow gets smaller.")],
			["hunt_break", tr("Break"), tr("Your heroes break the armour of the boss faster.")],
			["hunt_dodge", tr("Dodge"), tr("Chance for your heroes to escape the big blow.")],
		]],
		[tr("Glory upgrades"), [
			["up_atk", tr("Sharp weapons"), tr("Troops hit harder.")],
			["up_hp", tr("Strong armor"), tr("Troops have more life.")],
			["up_start", tr("Head start"), tr("Units gain levels at once and start each Prestige with them.")],
			["up_rate", tr("Reinforcements"), tr("More troops per second.")],
			["up_speed", tr("Game speed"), tr("The whole battle runs faster.")],
		]],
		[tr("Castle upgrades"), [
			["up_walls", tr("Strong towers"), tr("Towers hit harder.")],
			["up_heroes", tr("Hero training"), tr("Heroes get more damage and life.")],
			["up_chest", tr("War chest"), tr("More event gold.")],
			["up_gate", tr("Iron gate"), tr("The gate has more life.")],
			["up_fire", tr("Dry wood"), tr("The bonfire has more life.")],
			["up_hunt", tr("Longer hunt"), tr("More time to beat each boss.")],
			["up_start_ev", tr("Head start"), tr("Units gain levels at once and start each Prestige with them.")],
		]],
		[tr("Bonfire upgrades"), [
			["up_reach", tr("Bonfire reach"), tr("The bonfire lights a bigger area.")],
			["up_torches", tr("More torches"), tr("Torches burn orcs. More damage per level, and more torches at some levels.")],
			["up_torchfast", tr("Faster torches"), tr("Less time between throws.")],
			["up_flame", tr("Great Flame"), tr("A ring of fire that goes off by itself when enough orcs fall.")],
		]],
		[tr("Chat"), [
			["send", tr("Send"), tr("Sends the message.")],
			["room", tr("Chat room"), tr("Changes the language room.")],
			["chatset", tr("Chat settings"), tr("Name, filters and blocked players.")],
			["account", tr("Account"), tr("Sign in to keep your progress.")],
			["check", tr("Done"), tr("Already done or taken.")],
			["info", tr("Icon glossary"), tr("What every icon means.")],
		]],
	]


## {icon id: [name, meaning]}
func by_id() -> Dictionary:
	var d := {}
	for g in groups():
		for it in g[1]:
			d[it[0]] = [it[1], it[2]]
	return d


## Labels of places where the icon alone says too little: the same clock ends an event, an offer or a
## boss fight, and a card of upgrades needs its own words (Wesley, 2026-12-26). {place: [name, meaning]}
func places() -> Dictionary:
	return {
		# Glory upgrades of the main game
		"main_atk": [tr("Sharp weapons"), tr("All your troops deal more damage.")],
		"main_hp": [tr("Strong armor"), tr("All your troops have more life.")],
		"main_gold": [tr("War chest"), tr("More gold for each orc beaten in the main game.")],
		"main_heroes": [tr("Hero training"), tr("Your heroes have more damage and more life.")],
		"main_walls": [tr("Strong towers"), tr("Your towers deal more damage.")],
		"main_rate": [tr("Reinforcements"), tr("All troops arrive faster.")],
		"main_start": [tr("Head start"), tr("After a Prestige, your troops start at a higher level.")],
		"main_away": [tr("Offline time"), tr("For how many hours you collect gold with the game closed.")],
		"main_speed": [tr("Game speed"), tr("The whole battle runs faster: your troops and the orcs.")],
		# Prestige upgrades of the events
		"ev_walls": [tr("Strong towers"), tr("Your event towers deal more damage.")],
		"ev_heroes": [tr("Hero training"), tr("Your event heroes have more damage and more life.")],
		"ev_chest": [tr("War chest"), tr("More event gold for each orc or boss beaten.")],
		"ev_gate": [tr("Iron gate"), tr("The castle gate takes more damage before it falls.")],
		"ev_fire": [tr("Dry wood"), tr("The bonfire takes more damage before it goes out.")],
		"ev_hunt": [tr("Longer hunt"), tr("More time on the clock of each boss.")],
		"ev_start": [tr("Head start"), tr("After a Prestige, towers and heroes start at a higher level.")],
		"ev_away": [tr("Offline time"), tr("For how many hours the event earns gold with the game closed.")],
		# What a Prestige keeps
		"keep_level": [tr("Best level"), tr("Your record in the event. It is what counts in the ranking.")],
		"keep_ranks": [tr("Slots and ranks"), tr("The troop slots and ranks you already bought.")],
		"keep_squad": [tr("Heroes and towers"), tr("The ones you bought, with their levels and stars.")],
		"keep_glory": [tr("Glory upgrades"), tr("Every upgrade bought with Glory.")],
		"keep_event": [tr("Event upgrades"), tr("They stay with you until the event ends.")],
		# Numbers of a unit (stat_place)
		"reach": [tr("Reach of the effect"), tr("How far the help of this tower goes.")],
		"spikes": [tr("Spikes"), tr("How many spikes fly at a time. Each one hits an orc.")],
		"shards": [tr("Ice shards"), tr("How many shards fly at a time. Each one hits an orc.")],
		"lightning": [tr("Chain lightning"), tr("How many orcs the lightning jumps to after the first.")],
		# Clocks and counts
		"ends_event": [tr("End of the event"), tr("How long until the event ends.")],
		"hunt_clock": [tr("Time for the boss"), tr("Beat the boss before it gets to zero.")],
		"ends_offer": [tr("End of the offer"), tr("After that this offer leaves the shop.")],
		"ends_promo": [tr("End of the promotion"), tr("After that the normal price is back.")],
		"ends_season": [tr("End of the season"), tr("Take your rewards before then.")],
		"boost_left": [tr("Gold x2 is on"), tr("How long until the bonus ends.")],
		"hunt_more_time": [tr("Time"), tr("More seconds to beat each boss.")],
		"ev_level": [tr("Event level"), tr("How far you got. The best level counts in the ranking.")],
		"heroes_on": [tr("Heroes in battle"), tr("How many are fighting and how many fit.")],
		"towers_on": [tr("Towers in battle"), tr("How many towers are fighting and how many fit.")],
		"ev_drums": [tr("Speed x%d") % int(Events.cfg().drums_mult), tr("The event battle runs x%d as fast for the time shown.") % int(Events.cfg().drums_mult)],
		"ev_gold": [tr("Event gold"), tr("Buys towers, heroes and levels. It only counts in this event.")],
		"gate": [tr("Gate health"), tr("At 0 you lose the level and try again.")],
	}


## The label of a number of a unit: its icon id, or a place where that icon means something else.
static func stat_place(id: String, def: Dictionary) -> String:
	if id == "range" and (def.has("haste") or def.has("slow")) and not def.has("hp"):
		return "reach"   # War drum, Ice tower
	if id == "chain":
		return "lightning" if not def.has("spikes") else "shards" if def.has("slow") else "spikes"
	return id


## The own label of hours of double gold in a pack or a pass.
static func boost_words(hours: int) -> Array:
	return [TranslationServer.translate("Gold x2 for %d h") % hours, TranslationServer.translate("Doubles all the gold of the main game and the diamonds of maps 10, 20, 30... for %d hours.") % hours]
