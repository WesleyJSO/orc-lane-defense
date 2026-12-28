extends Node
## Competitive castle events (60 h, Tue and Fri) (balance.events, design: docs/plan/events.md).
## Schedule (UTC): Monday rest, one event Tuesday-Thursday, one Friday-Sunday; the last hour of
## each is the results hour. Types rotate: Castle Siege, Warlord Hunt, Horde Night.
## The event is its own place: a castle held by event towers (wall pads) and event heroes (gate)
## that start at Lv 0 and level up with event gold from kills. Rebuild (event prestige) resets the
## castle for Keystones, which buy upgrades kept until the event ends. The castle keeps fighting
## while the player is in the main game. Score = best castle level x 100 + % of that level.
## Players are put in rooms of 50 on the Realtime Database (same sign-in as the chat); the
## room's top 20 win diamonds, Glory and Sigils.

signal changed
signal toast(text: String)
signal level_ended(won: bool, text: String, gold: float)  # while the event is on screen: the win or lose band (ResultBand)

const STATE_PATH := "user://events.json"
const DB_URL := "https://orc-lane-defense-default-rtdb.firebaseio.com"

var online := false
var st: Dictionary = {}:      # the current event (see _new_state)
	set(v):
		st = v
		Art.coin_type = str(v.get("type", "siege"))
var results: Array = []       # past events: {id, type, score, room, rank (-1 = not known yet), claimed, until}
var history: Array = []       # last events played: {id, rank, secs} (for the competitive group)
var board: Array = []         # the room: [{u, n, s, me}], best first
var my_rank := -1
var sim: BattleSim = null      # the castle, running while the event plays (also in the main game)
var viewing := false:          # the event screen is open: the ranking is live
	set(v):
		if v != viewing:
			viewing = v
			_poll_t = 0.0   # opening: join the live ranking now; leaving: send the last score
var db_url := DB_URL           # tests: a local server
var _poll_t := 0.0             # seconds to the next _sync
var _stream := SseStream.new() # the room's changes, pushed by the database while the screen is open
var _stream_room := ""         # "event/room" of the open stream
var _stream_wait := 0.0        # seconds until the stream may be opened again
var _stream_fails := 0
var _live_s := 0.0             # how long the open stream has been live
var _up_http := KeptHttp.new()
var _rows := {}                # the room as the database has it: {uid: {n, s, g, t}}
var _rows_new := false         # _rows changed and is not in `board` yet
var _show_t := 0.0
var _board_age := INF          # seconds since the room was last known to be right
var _save_t := 0.0
var _tick_t := 0.0
var _busy := false
var _last_up := -1
var _last_tag := ""
var _last_toast := 0.0
var _up_ms := 0
var _rate_acc := 0.0           # event gold earned in the last minute (offline rate)
var _rate_t := 0.0


func _ready() -> void:
	online = DisplayServer.get_name() != "headless"
	_stream.event.connect(_on_stream_event)
	_stream.closed.connect(_on_stream_closed)
	_load()


func cfg() -> Dictionary:
	return Game.B.events


var time_shift := 0.0          # tests: pretend it is later


func now() -> float:
	return Game.now() + time_shift


# ---------- schedule (pure, tested) ----------

func info() -> Dictionary:
	return EventSchedule.info_at(cfg(), now())


## The event that is on, or the next one once play has ended (its results hour included).
func next_info() -> Dictionary:
	var i := info()
	return EventSchedule.info_at(cfg(), float(i.end) + 1.0) if i.get("phase", "") == "results" else i


func playing() -> bool:
	return not st.is_empty() and now() >= float(st.start) and now() < float(st.play_end)


## The castle settings with this event type's changes on top.
func castle_cfg() -> Dictionary:
	var c: Dictionary = cfg().castle.duplicate()
	if not st.is_empty() and cfg().has(st.type):
		c.merge(cfg()[st.type], true)
	return c


func type_name(t: String) -> String:
	match t:
		"siege":
			return tr("Castle Siege")
		"hunt":
			return tr("Warlord Hunt")
		"horde":
			return tr("Horde Night")
	return t


# ---------- state ----------

func _new_state(i: Dictionary) -> Dictionary:
	var c: Dictionary = cfg().castle   # no tower or hero yet: the player picks the first ones (free)
	return {"id": i.id, "type": i.type, "start": i.start, "play_end": i.play_end, "end": i.end,
		"level": 1, "kills": 0, "top": 1, "best": 100, "gold": float(c.start_gold), "keystones": 0,
		"ups": {}, "pads": [], "slots": {}, "heroes": [], "levels": {}, "offer": {},
		"rebuilds": 0, "falls": 0, "claimed": [], "bought": {}, "boosts": {}, "drums_until": 0.0,
		"ad_day": -1, "ads": 0, "secs": 0.0, "rate": 0.0, "best_rate": 0.0, "last": now(), "room": "", "group": "",
		"relaxed": false, "archived": false}


## Called every second or so: starts a new event, archives the one that ended.
func tick() -> void:
	var i := info()
	if i.is_empty():
		return
	if not st.is_empty() and not st.archived and now() >= float(st.play_end):
		_archive()
	var testing: bool = st.get("test", false) and not st.archived
	if i.phase != "rest" and (st.is_empty() or st.id != i.id) and not testing:
		st = _new_state(i)
		sim = null
		_forget_room()
		board = []
		my_rank = -1
		_last_up = -1
		save()
		changed.emit()
	if sim != null and not playing():
		sim = null
	if testing and playing() and now() - _test_board_at >= 2.0:
		_test_board()
	_expire_results()


var _test_board_at := -INF
var _test_made: Array = []   # the last made-up board (a board set by hand, as in tests, is kept)


## Test events only (Game.DEV_TOOLS): a made-up room of 29 "Test" players around the player's own
## score, on this phone only. Nothing goes to the live rooms and no prizes come of it.
func _test_board() -> void:
	_test_board_at = now()
	if not board.is_empty() and board != _test_made:
		return
	var mine := maxi(100, score())
	var age := maxf(0.0, now() - float(st.start))
	var rows := {}
	for k in 29:
		var pace := 0.35 + 1.5 * fposmod(sin(float(k) * 12.9898) * 43758.5453, 1.0)   # fixed per player
		var s := int(100.0 + (float(mine) - 100.0) * pace + age / 60.0 * pace)
		# one made-up player has the x5 crown, to see how others show it
		rows["test%02d" % k] = {"n": "Test %02d" % (k + 1), "s": s, "t": float(k), "g": "t+" if k == 3 else "t"}
	rows[Chat.uid] = {"n": Chat.my_name, "s": mine, "t": 1e12, "g": _tag()}   # own crown too (Wesley 2026-12-28)
	_rows = rows
	_show_rows()
	_test_made = board


func _forget_room() -> void:
	_stream.close()
	_rows = {}
	_rows_new = false
	_board_age = INF


func score() -> int:
	return 0 if st.is_empty() else int(st.best)


## "Level 21 (21%)" for a score.
func score_text(s: int) -> String:
	return tr("Level %d (%d%%)") % [s / 100, s % 100]


func _archive() -> void:
	st.archived = true
	sim = null
	if (st.room != "" or score() > 100) and not st.get("test", false):
		results.append({"id": st.id, "type": st.type, "score": score(), "room": st.room, "rank": -1 if st.room != "" else 0,
			"claimed": false, "until": float(st.end) + float(cfg().reward_days) * 86400.0, "relaxed": st.relaxed,
			"sigil_x": offer_x("sigil_x"), "crown": has_crown()})
		history.append({"id": st.id, "rank": -1, "secs": float(st.secs)})
		while history.size() > 4:
			history.pop_front()
	Analytics.event("event_end", {"event": str(st.type), "score": score(), "secs": int(st.secs)})
	save()
	changed.emit()


func _expire_results() -> void:
	var keep: Array = []
	for r in results:
		if now() < float(r.until):
			keep.append(r)
	if keep.size() != results.size():
		results = keep
		save()


## Development only (Game.DEV_TOOLS): start a local test event of `type` now, for 60 hours, with no
## room or rewards; "" stops it and goes back to the real schedule.
func test_event(type: String) -> void:
	sim = null
	_forget_room()
	board = []
	my_rank = -1
	_test_board_at = -INF
	_test_made = []
	if type == "":
		st = {}
		tick()
	else:
		var t := now()
		st = _new_state({"id": "test", "type": type, "start": t - 1.0, "play_end": t + 60.0 * 3600.0, "end": t + 61.0 * 3600.0})
		st.test = true
		st.relaxed = true
	save()
	changed.emit()


var gold_on_leave := -1.0   # event gold when the player last left the castle screen (this session)
var away_pending := 0.0     # event gold earned while the app was away, not shown yet (the card shows it)
signal away_gold(amount: float)   # the app came back while the castle screen is open


## The least event gold worth a Welcome back card: card_min_minutes of the current income.
func away_card_min() -> float:
	return float(st.get("rate", 0.0)) * 60.0 * float(Game.B.offline.get("card_min_minutes", 5))


## Event gold earned while the game was closed: offline_eff of the last rate, up to offline_cap_h.
func apply_offline() -> float:
	if st.is_empty() or not playing():
		return 0.0
	var away := clampf(now() - float(st.last), 0.0, away_cap_h() * 3600.0)
	st.last = now()
	if away < 60.0:
		return 0.0
	var got := float(st.rate) * offer_x("gold_x") * float(cfg().offline_eff) * away
	if got >= 1.0:
		st.gold = float(st.gold) + got
		save()
	return got


# ---------- towers and heroes ----------

func def_of(id: String) -> Dictionary:
	for d in Game.B.towers:
		if d.id == id:
			return d
	for d in Game.B.heroes:
		if d.id == id:
			return BattleSim.castle_def(d)
	return {}


func level(id: String) -> int:
	return int(st.levels.get(id, 0))


func level_cost(id: String) -> float:
	var c: Dictionary = cfg().castle
	var tier := int(def_of(id).get("tier", 1))
	return float(c.tier_cost[tier - 1]) * pow(float(c.cost_growth), level(id))


## A no-attack tower whose effect and reach are both at their cap: more levels would add nothing.
func level_maxed(id: String) -> bool:
	return bool(BattleSim.leveled(Game.B, def_of(id), level(id), is_hunt()).maxed)


## Warlord Hunt: every tower reaches the boss, so range means nothing there.
func is_hunt() -> bool:
	return not st.is_empty() and str(st.type) == "hunt"


func buy_level(id: String) -> bool:
	var c := level_cost(id)
	if level_maxed(id):
		return false
	if not playing() or not (st.pads.has(id) or st.heroes.has(id)) or float(st.gold) < c:
		return false
	st.gold = float(st.gold) - c
	st.levels[id] = level(id) + 1
	_refresh_sim(id)
	changed.emit()
	return true


## Horde Night's bonfire upgrades (balance events.horde.camp.ups), bought with event gold. Their levels
## are in st.levels like those of towers, so a Prestige starts them over.
func fire_ups() -> Array:
	return castle_cfg().get("camp", {}).get("ups", [])


func fire_cost(id: String) -> float:
	return Camp.cost(castle_cfg(), id, level(id))


func fire_maxed(id: String) -> bool:
	return Camp.maxed(castle_cfg(), id, level(id))


func buy_fire(id: String) -> bool:
	if not playing() or fire_ups().is_empty() or fire_maxed(id) or float(st.gold) < fire_cost(id):
		return false
	st.gold = float(st.gold) - fire_cost(id)
	st.levels[id] = level(id) + 1
	_refresh_sim()
	changed.emit()
	return true


## A unit that really fights: not a healer and not an aura tower (Chaplain, Oracle, War Drum
## only help, and the Ice Tower's shards are too weak to hold a gate alone).
## The first picks are always fighters, so a castle can never get stuck with nothing that kills
## orcs (Wesley, 2026-12-23).
static func fighter(d: Dictionary) -> bool:
	return str(d.get("role", "")) != "s" or (float(d.get("atk", 0.0)) > 0.0 and not d.has("heal") and not d.has("slow"))


func has_fighter() -> bool:
	for id in st.get("pads", []) + st.get("heroes", []):
		if fighter(def_of(str(id))):
			return true
	return false


## Event gold for the next wall pad or hero spot (-1 = all built). Free while the castle has
## no fighter yet, so a stuck save (a healer and a drum only) gets out.
func build_cost(kind: String) -> float:
	var c: Dictionary = cfg().castle
	var costs: Array = c.pad_costs if kind == "tower" else c.hero_costs
	var n: int = st.pads.size() if kind == "tower" else st.heroes.size()
	if n >= costs.size():
		return -1.0
	return 0.0 if not st.is_empty() and not has_fighter() else float(costs[n])


## Pay for a new pad or hero spot and roll 1 of 3 of its tier to choose from.
func build(kind: String) -> bool:
	var cost := build_cost(kind)
	if not playing() or cost < 0 or float(st.gold) < cost or not st.offer.is_empty():
		return false
	var c: Dictionary = cfg().castle
	var n: int = st.pads.size() if kind == "tower" else st.heroes.size()
	var tier := int((c.pad_tiers if kind == "tower" else c.hero_tiers)[n])
	# always 3 different, in random order: the spot's tier first, then the nearest tiers when
	# it has fewer than 3 left (Wesley, 2026-12-23)
	var by_tier := {}
	var need_fighter := not has_fighter()
	# the first hero always fights too, even after a tower that fights (switch first_hero_fights)
	if kind == "hero" and st.heroes.is_empty() and bool(c.get("first_hero_fights", false)):
		need_fighter = true
	for d in (Game.B.towers if kind == "tower" else Game.B.heroes):
		if need_fighter and not fighter(d):
			continue
		if not st.pads.has(d.id) and not st.heroes.has(d.id):
			var t := int(d.tier)
			if not by_tier.has(t):
				by_tier[t] = []
			by_tier[t].append(d.id)
	var pool: Array = []
	for dist in 3:
		for t in ([tier - dist, tier + dist] if dist > 0 else [tier]):
			if by_tier.has(t) and pool.size() < 3:
				var more: Array = by_tier[t].duplicate()
				more.shuffle()
				pool.append_array(more.slice(0, 3 - pool.size()))
	if pool.is_empty():
		return false
	st.gold = float(st.gold) - cost
	pool.shuffle()
	st.offer = {"kind": kind, "ids": pool}
	save()
	changed.emit()
	return true


## Wall spot of each built tower, in st.pads order. The player picks the spot (st.slots);
## towers from older saves without one take the first free spot.
func pad_of_all() -> Array:
	var slots: Dictionary = st.get("slots", {})
	var used := {}
	for id in st.pads:
		if slots.has(id):
			used[int(slots[id])] = true
	var out: Array = []
	var next := 0
	for id in st.pads:
		if slots.has(id):
			out.append(int(slots[id]))
		else:
			while used.has(next):
				next += 1
			used[next] = true
			out.append(next)
	return out


## Wall spots with no tower yet.
func free_pads() -> Array:
	var taken := pad_of_all()
	var out: Array = []
	for i in castle_cfg().pads.size():
		if not taken.has(i):
			out.append(i)
	return out


## Take the offered tower or hero. A tower goes on wall spot `pad` (-1: the first free one).
func pick_offer(id: String, pad := -1) -> void:
	if st.offer.is_empty() or not st.offer.ids.has(id):
		return
	if st.offer.kind == "tower":
		var free := free_pads()
		if free.is_empty():
			return
		if not free.has(pad):
			pad = int(free[0])
		if not st.has("slots"):
			st.slots = {}
		st.slots[id] = pad
		st.pads.append(id)
	else:
		st.heroes.append(id)
	st.levels[id] = head_start()
	st.offer = {}
	_refresh_sim()
	Analytics.event("event_build", {"event": str(st.type), "id": id})
	save()
	changed.emit()


# ---------- Keystones and Rebuild ----------

func up_def(id: String) -> Dictionary:
	for u in cfg().castle.upgrades:
		if u.id == id:
			return u
	return {}


func up_level(id: String) -> int:
	return 0 if st.is_empty() else int(st.ups.get(id, 0))


func up_cost(id: String) -> int:
	var u := up_def(id)
	if u.has("max") and up_level(id) >= int(u.max):  # no max = no limit
		return -1
	return int(ceil(float(u.cost) * pow(float(u.growth), up_level(id))))


func buy_up(id: String) -> bool:
	var c := up_cost(id)
	if not playing() or c < 0 or int(st.keystones) < c:
		return false
	st.keystones = int(st.keystones) - c
	var gain := int(up_next(id))
	st.ups[id] = up_level(id) + 1
	if id == "start":   # Head start works at once, on top of the levels already bought (Wesley, 2026-12-25)
		for u in st.pads + st.heroes:
			st.levels[u] = level(u) + gain
	_refresh_sim()
	save()
	changed.emit()
	return true


func up_value(id: String) -> float:
	return Game.up_total(up_def(id), up_level(id))


## What the next level of an upgrade adds.
func up_next(id: String) -> float:
	return Game.up_total(up_def(id), up_level(id) + 1) - up_value(id)


## Hours of event gold kept while away: offline_cap_h plus the Offline time upgrade.
func away_cap_h() -> float:
	return float(cfg().offline_cap_h) + up_value("away")


## Levels of the Head start upgrade: every tower and hero gets them when it is bought, when built and after a Rebuild.
func head_start() -> int:
	return int(up_value("start"))


## Keystones a Rebuild gives now: 0 below rebuild_min, rebuild_flat there, and more per level the higher the
## best level of this run (+2 near level 20, +3 near 30, +4 near 40; Wesley, 2026-12-27).
func rebuild_gain() -> int:
	var c: Dictionary = cfg().castle
	if st.is_empty() or int(st.top) < int(c.rebuild_min):
		return 0
	return int(int(float(c.rebuild_flat) + float(c.rebuild_base) * pow(int(st.top) - int(c.rebuild_min), float(c.rebuild_pow))) * offer_x("crest_x"))


## Event prestige: back to castle level 1, towers and heroes to Lv 0 (plus Head start), event gold
## to 0, for Keystones. Built pads, hired heroes, upgrades and the best score stay.
func rebuild() -> bool:
	var g := rebuild_gain()
	if not playing() or g <= 0:
		return false
	st.keystones = int(st.keystones) + g
	st.rebuilds = int(st.rebuilds) + 1
	st.level = 1
	st.kills = 0
	st.top = 1
	st.gold = float(cfg().castle.start_gold)
	st.offer = {}
	var hs := head_start()
	var lv := {}
	for id in st.pads + st.heroes:
		lv[id] = hs
	st.levels = lv
	st.hunt_ups = {}
	Analytics.event("event_rebuild", {"event": str(st.type), "keystones": g})
	_start_sim()
	save()
	changed.emit()
	return true


# ---------- Warlord Hunt upgrades (event gold, back to 0 with a Prestige like the levels) ----------

func hunt_up_level(id: String) -> int:
	return int(st.get("hunt_ups", {}).get(id, 0))


## -1 = at its cap.
func hunt_up_cost(id: String) -> float:
	return HuntBattle.up_cost(castle_cfg().hunt, id, hunt_up_level(id))


func hunt_up_value(id: String) -> float:
	return HuntBattle.up_value(castle_cfg().hunt, id, hunt_up_level(id))


## The boss of the hunt that runs now, in the player's language.
func boss_name(s: BattleSim, level := -1) -> String:
	var l: Array = s.cc.hunt.bosses
	return tr(str(l[((level if level > 0 else s.map_index) - 1) % l.size()].name))


func buy_hunt_up(id: String) -> bool:
	var c := hunt_up_cost(id)
	if not playing() or c < 0.0 or float(st.gold) < c:
		return false
	st.gold = float(st.gold) - c
	if not st.has("hunt_ups"):
		st.hunt_ups = {}
	st.hunt_ups[id] = hunt_up_level(id) + 1
	_refresh_sim()
	changed.emit()
	return true


func veteran_bonus() -> float:
	return minf(float(cfg().veteran_cap), float(cfg().veteran_per_level) * Game.level())


func gold_mult() -> float:
	return lasting_gold_mult() * boost_x()


## Without the short diamond boosts: War chest and the offer. Time skips and chests use this one.
func lasting_gold_mult() -> float:
	return (1.0 + up_value("chest")) * offer_x("gold_x")


## Multiplier of the offers bought in this event for "gold_x", "crest_x" or "sigil_x": the highest
## one counts, they never add up (Wesley, 2026-12-23).
func offer_x(key: String) -> float:
	var x := 1.0
	if st.is_empty():
		return x
	for it in shop_items():
		if it.has("gold_x") and bought(it.id) > 0:
			x = maxf(x, float(it.get(key, 1.0)))
	return x


## The biggest offer bought in this event ({} = none).
func top_offer() -> Dictionary:
	var top := {}
	for it in shop_items():   # in rising order
		if it.has("gold_x") and bought(it.id) > 0:
			top = it
	return top


## Crown beside the name in the ranking (Supreme offer).
func has_crown() -> bool:
	return bool(top_offer().get("crown", false))


## Short gold boosts: the highest running one counts. st.boosts = {"2": until, "5": until}.
func boost_x() -> float:
	var x := 1.0
	for k in st.get("boosts", {}):
		if float(st.boosts[k]) > now():
			x = maxf(x, float(k))
	return x


func boost_left(x: int) -> float:
	return maxf(0.0, float(st.get("boosts", {}).get(str(x), 0.0)) - now())


## No paid minute is lost: a smaller boost waits while a bigger one runs.
func _add_boost(x: int, secs: float) -> void:
	if not st.has("boosts"):
		st.boosts = {}
	var from := now()
	for k in st.boosts:
		if int(k) >= x:
			from = maxf(from, float(st.boosts[k]))
		elif float(st.boosts[k]) > now():
			st.boosts[k] = float(st.boosts[k]) + secs
	st.boosts[str(x)] = from + secs


func speed_mult() -> float:
	return float(cfg().drums_mult) if drums_left() > 0 else 1.0


## Speed boost at its limit: buying it again would pay for time that is cut off (Wesley 2026-12-28:
## refuse and say so). Like the main game's ad boost, the whole time must still fit.
func drums_full(it: Dictionary) -> bool:
	return it.has("drums_s") and not st.is_empty() and drums_left() + float(it.drums_s) > float(cfg().drums_max_s) + 1.0


func drums_left() -> float:
	return 0.0 if st.is_empty() else maxf(0.0, float(st.drums_until) - now())


# ---------- the castle battle ----------

## A BattleSim set up as this player's castle (also used by tests and tools/event_sim.gd).
func make_sim() -> BattleSim:
	var s := BattleSim.new(Game.B)
	_setup(s)
	s.start_castle(s.cc, int(st.level))
	s.kills = int(st.kills)
	return s


func _setup(s: BattleSim) -> void:
	var c := castle_cfg()
	c["gate_bonus"] = up_value("gate")
	if c.has("hunt"):   # the Crest upgrade "gate" gives hunt time instead: there is no gate
		c["hunt_ups"] = st.get("hunt_ups", {})
		c.hunt = c.hunt.duplicate()
		c.hunt.clock = float(c.hunt.clock) * (1.0 + float(c.hunt.gate_time) * up_level("gate"))
	s.cc = c
	s.tower_defs = []
	s.tower_pads = []
	var spots := pad_of_all()
	for i in st.pads.size():
		s.tower_defs.append(def_of(st.pads[i]))
		s.tower_pads.append(spots[i])
	s.heroes = []
	for id in st.heroes:
		s.heroes.append(def_of(id))
	s.hero_stars = Game.hero_stars    # stars, their abilities and looks come along (Wesley, 2026-12-25)
	s.tower_stars = Game.tower_stars
	s.tower_levels = st.levels
	s.hero_levels = st.levels
	s.tower_bonus = up_value("walls") + veteran_bonus()
	s.hero_bonus = up_value("heroes") + veteran_bonus()
	s.gold_mult = gold_mult()


func _start_sim() -> void:
	sim = make_sim() if playing() else null


## A star was bought: the event that runs has it at once.
func star_changed() -> void:
	if playing():
		_refresh_sim()


func _refresh_sim(fresh := "") -> void:
	if sim == null:
		return
	_setup(sim)
	sim.castle_refresh(fresh)


## Runs the castle: every frame while the event plays, on the event screen or not.
func castle_step(delta: float) -> void:
	if not playing():
		return
	if sim == null:
		_start_sim()
	if st.pads.is_empty() and st.heroes.is_empty():
		return   # the castle waits until the player has picked a first tower or hero (both free)
	if now() - float(st.get("last", now())) > 60.0:
		# the app was away (closed or in the background) while the event played: pay that time
		# now, before stepping moves the clock on, and keep it for the Welcome back card
		var got := apply_offline()
		if got >= 1.0:
			if viewing:
				away_gold.emit(got)
			else:
				away_pending += got
	var s := sim
	s.gold_mult = gold_mult()
	var k0 := s.kills
	var l0 := s.map_index
	s.advance(delta, speed_mult(), viewing)
	var got := s.take_gold()
	var win := s.take_win()   # a prize: not in the income that offline gold and time skips pay by
	st.gold = float(st.gold) + got + float(win[0])
	st.secs = float(st.secs) + delta
	st.last = now()
	_rate_acc += got / gold_mult()
	_rate_t += delta
	if _rate_t >= 60.0:
		st.rate = lerpf(float(st.rate), _rate_acc / _rate_t, 0.5)
		# best gold per second of the event, for the time skips: a Prestige does not lower it, and
		# time with War Drums does not raise it
		if drums_left() <= 0.0 and float(st.drums_until) < now() - 300.0:
			st.best_rate = maxf(float(st.get("best_rate", 0.0)), float(st.rate))
		_rate_acc = 0.0
		_rate_t = 0.0
	if s.map_index == l0 and s.kills > k0:
		Game.mission_add("event_points", s.kills - k0)
	elif s.is_hunt() and s.map_index > l0:
		Game.mission_add("event_points", int(s.cc.hunt.points) * (s.map_index - l0))   # a boss counts like a level of orcs
	if s.state == "failed":
		st.falls = int(st.falls) + 1
		if viewing:
			level_ended.emit(false, _lost_text(s), 0.0)
		Analytics.event("event_gate_fell", {"event": str(st.type), "level": s.map_index})
		s.start_castle(s.cc, s.map_index)
	elif s.map_index > l0 and viewing:
		level_ended.emit(true, _won_text(s, s.map_index - 1), float(win[1]))
	st.level = s.map_index
	st.kills = s.kills
	st.top = maxi(int(st.top), s.map_index)
	var sc := s.map_index * 100 + int(floor(s.progress() * 99.0))
	if sc > int(st.best):
		st.best = sc
	if s.map_index != l0:
		save()
		changed.emit()


## Words under VICTORY! and DEFEAT; an event with its own mechanic adds its own here.
func _won_text(s: BattleSim, done: int) -> String:
	if s.is_hunt():
		return tr("%s defeated!") % boss_name(s, done)
	if not s.camp.is_empty():
		return tr("Night %d cleared") % done
	return tr("Level %d cleared") % done


func _lost_text(s: BattleSim) -> String:
	if s.is_hunt():
		return tr("Out of time! Boss %d again.") % s.map_index
	if not s.camp.is_empty():
		return tr("The bonfire went out! Night %d starts again.") % s.map_index
	return tr("The gate fell! Level %d starts again.") % s.map_index


# ---------- milestones ----------

func milestones() -> Array:
	return cfg().milestones


func milestone_ready(i: int) -> bool:
	return playing() and not st.claimed.has(i) and score() >= int(milestones()[i]) * 100


func any_ready() -> bool:
	if st.is_empty():
		return results_ready()
	for i in milestones().size():
		if milestone_ready(i):
			return true
	return results_ready()


func claim_milestone(i: int) -> bool:
	if i < 0 or i >= milestones().size() or not milestone_ready(i):
		return false
	st.claimed.append(i)
	_grant(with_sigils(cfg().milestone_rewards[i], offer_x("sigil_x")))
	Analytics.event("event_milestone", {"event": str(st.type), "step": i + 1})
	save()
	Game.save_game()
	changed.emit()
	Game.changed.emit()
	return true


## A reward with its Hero Sigils multiplied by an offer.
static func with_sigils(r: Dictionary, x: float) -> Dictionary:
	if x <= 1.0 or not r.has("sigils"):
		return r
	var out := r.duplicate()
	out.sigils = int(int(r.sigils) * x)
	return out


func _grant(r: Dictionary) -> void:
	Game.diamonds += int(r.get("diamonds", 0))
	Game.points += int(r.get("glory", 0))
	Game.sigils += int(r.get("sigils", 0))
	if r.has("gold_minutes") and not st.is_empty():
		st.gold = float(st.gold) + gold_amount(r)


## Event gold for a chest: minutes of the player's own income (at least 200).
func gold_amount(r: Dictionary) -> float:
	return maxf(200.0, float(st.rate) * lasting_gold_mult() * 60.0 * float(r.gold_minutes))


## Event gold of a time skip: its hours at the best rate of this event.
func skip_gold(it: Dictionary) -> float:
	return maxf(float(st.get("best_rate", 0.0)), float(st.rate)) * lasting_gold_mult() * 3600.0 * float(it.skip_h)


## Time skips show from this level on, when there is an income worth skipping; a Prestige does not hide them.
func skips_open() -> bool:
	return playing() and score() >= int(cfg().skip_level) * 100 and maxf(float(st.get("best_rate", 0.0)), float(st.rate)) > 0.0


# ---------- shop ----------

func shop_items() -> Array:
	return cfg().shop


func bought(id: String) -> int:
	return int(st.bought.get(id, 0))


func _ad_day_sync() -> void:
	var d := int(floor(now() / 86400.0))
	if int(st.ad_day) != d:
		st.ad_day = d
		st.ads = 0


func ads_left(it: Dictionary) -> int:
	_ad_day_sync()
	return int(it.day_limit) - int(st.ads)


## Promotion: the first purchase of an offer with first_usd costs that, once per player and only in the
## first hours of the event (Wesley, 2026-12-28). The real store needs its own product for it.
func promo(it: Dictionary) -> bool:
	return it.has("first_usd") and not Game.bought_once.has(str(it.id) + "_first") and promo_left(it) > 0.0


func promo_left(it: Dictionary) -> float:
	return maxf(0.0, float(st.start) + float(it.first_hours) * 3600.0 - now())


## The smaller offer of this event that makes this one cheaper, {} = none.
func upgrade_from(it: Dictionary) -> Dictionary:
	var own := top_offer()
	if own.is_empty() or promo(it) or not it.has("gold_x") or float(it.usd) <= float(own.usd) or _credit(own) <= 0.0:
		return {}
	return own


## What an offer already bought takes off a bigger one: a part of what was paid, nothing after the promotion.
func _credit(own: Dictionary) -> float:
	return float(st.get("paid", {}).get(str(own.id), own.usd)) * float(own.get("credit", 0.0))


func price(it: Dictionary) -> float:
	var own := upgrade_from(it)
	if not own.is_empty():
		return snappedf(roundf(float(it.usd) - _credit(own) - 0.99) + 0.99, 0.01)
	return float(it.first_usd if promo(it) else it.get("usd", 0.0))


func can_buy(it: Dictionary, check_gems := true) -> bool:
	if not playing():
		return false
	if it.has("gold_x"):   # once per event, and gone when a bigger one is bought
		for o in shop_items():
			if o.has("gold_x") and bought(o.id) > 0 and float(o.usd) >= float(it.usd):
				return false
			# never sell a smaller offer that costs more than a bigger one on promotion
			if promo(o) and float(o.usd) > float(it.usd) and price(o) <= price(it):
				return false
	if it.has("skip_h") and not skips_open():
		return false
	if drums_full(it):
		return false
	if it.has("day_limit") and ads_left(it) <= 0:
		return false
	if check_gems and it.has("cost_diamonds") and Game.diamonds < int(it.cost_diamonds):
		return false
	return true


## Mock store in test builds like Game.shop_buy: real-money items are granted without payment.
## Ad items: the caller shows the ad first.
func buy(it: Dictionary) -> bool:
	if not can_buy(it):
		return false
	if it.has("cost_diamonds"):
		Game.diamonds -= int(it.cost_diamonds)
	Game.record_spend(price(it))
	if it.has("gold_x"):   # for the discount on a bigger offer
		if not st.has("paid"):
			st.paid = {}
		st.paid[it.id] = 0.0 if promo(it) else price(it)
	if promo(it):
		Game.bought_once.append(str(it.id) + "_first")
	var sigils_before := offer_x("sigil_x")
	st.bought[it.id] = bought(it.id) + 1
	if it.get("ad", false):
		st.ads = int(st.ads) + 1
	Game.diamonds += int(it.get("diamonds", 0))
	if it.has("sigil_x"):   # activities already claimed get the missing Sigils now
		for i in st.claimed:
			Game.sigils += int(int(cfg().milestone_rewards[int(i)].get("sigils", 0)) * (offer_x("sigil_x") - sigils_before))
	if it.has("skip_h"):
		st.gold = float(st.gold) + skip_gold(it)
	if it.has("boost_x"):
		_add_boost(int(it.boost_x), float(it.boost_s))
	if it.has("drums_s"):
		st.drums_until = minf(maxf(now(), float(st.drums_until)) + float(it.drums_s), now() + float(cfg().drums_max_s))
	Analytics.event("event_buy", {"item": str(it.id), "event": str(st.type)})
	save()
	Game.save_game()
	changed.emit()
	Game.changed.emit()
	return true


# ---------- results ----------

func rank_reward(rank: int, sc: int) -> Dictionary:
	if rank <= 0 or sc <= 0:
		return {}
	for r in cfg().ranks:
		if rank <= int(r.to):
			return r
	return {}


## What result r pays: its place's reward, with the Sigils multiplied by the offer of that event.
func result_reward(r: Dictionary) -> Dictionary:
	return with_sigils(rank_reward(int(r.rank), int(r.score)), float(r.get("sigil_x", 1.0)))


func results_ready() -> bool:
	return first_result() >= 0


## Index of the first result with a known rank that is not claimed yet (-1 = none).
func first_result() -> int:
	for i in results.size():
		var r: Dictionary = results[i]
		if not r.claimed and int(r.rank) >= 0:
			return i
	return -1


func claim_result(i: int) -> bool:
	if i < 0 or i >= results.size():
		return false
	var r: Dictionary = results[i]
	if r.claimed or int(r.rank) < 0:
		return false
	r.claimed = true
	if not r.get("relaxed", false):
		_grant(result_reward(r))
	Analytics.event("event_rank_final", {"event": str(r.type), "rank": int(r.rank), "score": int(r.score)})
	save()
	Game.save_game()
	changed.emit()
	Game.changed.emit()
	return true


# ---------- rooms (Realtime Database) ----------

## Which share of a room this player fills: high (big spenders, at most quotas.high per room), payer, comp (competitive) or casual.
func group() -> String:
	var c := cfg()
	var spent := Game.spent_since(float(c.spend_days))
	if spent >= float(c.high_roller_usd):
		return "high"
	if spent > 0.0:
		return "payer"
	for h in history.slice(-2):
		if (int(h.rank) > 0 and int(h.rank) <= int(c.comp_rank)) or float(h.secs) >= float(c.comp_hours) * 3600.0:
			return "comp"
	return "casual"


func _process(delta: float) -> void:
	if playing():
		castle_step(delta)
	_tick_t += delta
	if _tick_t >= 1.0:
		_tick_t = 0.0
		tick()
	_save_t += delta
	if _save_t >= 15.0:
		_save_t = 0.0
		save()
	if not online:
		return
	_stream_step(delta)
	if _busy:
		return
	_poll_t -= delta
	if _poll_t <= 0.0:
		_poll_t = float(cfg().upload_s) if viewing else float(cfg().poll_bg_s)
		_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:   # no connection is held while the app is away
		_stream.close()
		_up_http.close()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_stream_wait = 0.0
		_poll_t = 0.0


func _sync() -> void:
	_busy = true
	var ok: bool = await Chat._ensure_auth()
	if ok:
		if Chat.my_name == "":
			await Chat._ensure_name()
		await _resolve_results()
		if playing() and not st.relaxed and not st.get("test", false):
			var shared := test_room()
			if shared != "" and st.room != shared:
				await _enter(shared, group())
			elif st.room == "":
				await _join()
			if st.room != "":
				_open_stream()
				await _upload()
				# without the stream (background, or refused: the free plan takes 100 at once), ask now and then
				var opening := _stream.is_open() and _stream_fails == 0   # the first try brings the room itself
				if not _stream.live and not opening and _board_age >= float(cfg().poll_s if viewing else cfg().poll_bg_s) - 1.0:
					await _fetch_board()
	_busy = false


# ---------- live ranking: the database pushes each change of the room (server-sent events) ----------

func _room_key() -> String:
	return "%s/%s" % [st.get("id", ""), st.get("room", "")]


func _open_stream() -> void:
	if not viewing or _stream.is_open() or _stream_wait > 0.0:
		return
	_stream_room = _room_key()
	_live_s = 0.0
	_stream.open(db_url + "/ev/%s/rooms/%s.json?auth=%s" % [st.id, st.room, Chat.token])


func _stream_step(delta: float) -> void:
	_board_age += delta
	_stream_wait = maxf(0.0, _stream_wait - delta)
	if _stream.is_open():
		if not viewing or not playing() or _room_key() != _stream_room:
			_stream.close()
		else:
			_stream.poll(delta)
	if _stream.live:
		_board_age = 0.0
		_live_s += delta
		if _live_s >= 60.0:
			_stream_fails = 0
	_show_t -= delta
	if _rows_new and _show_t <= 0.0:   # a busy room changes several times a second: show it once a second
		_show_t = float(cfg().live_show_s)
		_rows_new = false
		_show_rows()


func _on_stream_event(kind: String, data: Variant) -> void:
	match kind:
		"put", "patch":
			if typeof(data) == TYPE_DICTIONARY:
				_rows = EventSchedule.apply_change(_rows, kind, str(data.get("path", "/")), data.get("data"))
				_rows_new = true
		"cancel", "auth_revoked":   # the sign-in expires after an hour: open again with the new one
			_stream.close()
			_on_stream_closed(kind)


## Lost or refused: try again after 2, 4, 8... up to 5 minutes (not all phones at the same moment).
func _on_stream_closed(reason: String) -> void:
	_stream_fails += 1
	_stream_wait = minf(300.0, pow(2.0, _stream_fails)) * randf_range(1.0, 1.5)
	_poll_t = minf(_poll_t, _stream_wait + 0.1)
	print("[events] live ranking closed (%s), again in %d s" % [reason, int(_stream_wait)])


## Test builds only (Game.DEV_TOOLS, off in the store build): every tester plays in this one room,
## so they always meet (Wesley, 2026-12-23). "" = the normal rooms.
func test_room() -> String:
	return str(cfg().get("test_room", "")) if Game.DEV_TOOLS else ""


## Take the next seat of this player's group; the seat number gives the room.
func _join() -> void:
	var g := group()
	var late := now() - float(st.start) > float(cfg().close_join_s)
	var bucket := ("L" if late else "") + g
	var path := "/ev/%s/seats/%s.json" % [st.id, bucket]
	for _a in 6:
		var r: Array = await _req(HTTPClient.METHOD_GET, db_url + path + "?auth=" + Chat.token, "", ["X-Firebase-ETag: true"])
		if r[0] != 200:
			return
		var n := int(r[1]) if r[1] != null else 0
		var w: Array = await _req(HTTPClient.METHOD_PUT, db_url + path + "?auth=" + Chat.token, str(n + 1), ["if-match: " + str(r[2])])
		if w[0] == 200:
			var q := int(cfg().quotas[g])
			if await _enter(("L" if late else "") + "r" + str(n / q), g, true):
				Analytics.event("event_join", {"event": str(st.type), "group": g, "late": late})
			return
		if w[0] != 412:
			return


## Go into a room, also from another one: progress and score stay on the phone. A new row must start
## low (the rules cap how fast a score grows), then the real score follows in steps.
## Without a connection the player stays where they were, unless the seat is already `taken`.
func _enter(room: String, g: String, taken := false) -> bool:
	var first: Array = await _req(HTTPClient.METHOD_PUT, _row_path(room),
		JSON.stringify({"n": Chat.my_name, "s": 0, "g": g + ("+" if has_crown() else ""), "t": {".sv": "timestamp"}}))
	if first[0] == 0 and not taken:
		return false
	_forget_room()
	st.room = room
	st.group = g
	save()
	_last_up = 0 if first[0] == 200 else -1   # refused: the row is there already, with a higher score
	_up_ms = Time.get_ticks_msec()
	return true


## The row's group; a "+" at the end = crown (kept in the same field, so the database rules stay).
func _tag() -> String:
	return str(st.group) + ("+" if has_crown() else "")


func _row_path(room := "") -> String:
	return db_url + "/ev/%s/rooms/%s/%s.json?auth=%s" % [st.id, st.room if room == "" else room, Chat.uid, Chat.token]


## Send the score; the rules cap how fast it may grow, so a big jump goes up in steps.
func _upload() -> void:
	var s := score()
	var tag := _tag()
	if s == _last_up and tag == _last_tag:
		return
	if _last_up >= 0:
		var tc: Dictionary = cfg()[st.type]
		var secs := (Time.get_ticks_msec() - _up_ms) / 1000.0
		s = mini(s, _last_up + int(float(tc.rate) * maxf(0.0, secs - 2.0) + float(tc.burst) * 0.9))
	var body := JSON.stringify({"n": Chat.my_name, "s": s, "g": tag, "t": {".sv": "timestamp"}})
	var code: int = await _up_http.put(get_tree(), _row_path() + "&print=silent", body)
	if code == 200 or code == 204:
		_last_up = s
		_last_tag = tag
		_up_ms = Time.get_ticks_msec()
	if not viewing:
		_up_http.close()   # the next one is minutes away


func _fetch_board() -> void:
	var r: Array = await _req(HTTPClient.METHOD_GET, db_url + "/ev/%s/rooms/%s.json?auth=%s" % [st.id, st.room, Chat.token], "")
	if r[0] != 200 or typeof(r[1]) != TYPE_DICTIONARY:
		return
	_rows = r[1]
	_rows_new = false
	_board_age = 0.0
	_show_rows()


## _rows -> board and my_rank, with a message when someone passed the player.
func _show_rows() -> void:
	var old_rank := my_rank
	var above_before: String = str(board[my_rank - 2].u) if my_rank >= 2 and my_rank - 2 < board.size() else ""
	board = EventSchedule.sort_board(_rows, Chat.uid)
	my_rank = -1
	for i in board.size():
		if board[i].me:
			my_rank = i + 1
	if old_rank > 0 and my_rank > old_rank and now() - _last_toast > float(cfg().rival_toast_s):
		var who: String = str(board[my_rank - 2].n) if my_rank >= 2 else ""
		if who != "" and str(board[my_rank - 2].u) != above_before:
			_last_toast = now()
			toast.emit(tr("%s passed you. You're #%d.") % [who, my_rank])
	changed.emit()


## After an event ends: read the final room and work out each unknown rank.
func _resolve_results() -> void:
	for r in results:
		if int(r.rank) >= 0 or r.room == "":
			continue
		var q: Array = await _req(HTTPClient.METHOD_GET, db_url + "/ev/%s/rooms/%s.json?auth=%s" % [r.id, r.room, Chat.token], "")
		if q[0] != 200:
			continue
		var b := EventSchedule.sort_board(q[1] if typeof(q[1]) == TYPE_DICTIONARY else {}, Chat.uid)
		r.rank = 0
		for i in b.size():
			if b[i].me:
				r.rank = i + 1
		for h in history:
			if h.id == r.id:
				h.rank = r.rank
		save()
		changed.emit()


## [http code (0 = no connection), parsed JSON, ETag]
func _req(method: int, url: String, body: String, extra := []) -> Array:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var headers := PackedStringArray(["X-Android-Package: com.wesleyjso.orclane", "Content-Type: application/json"])
	for h in extra:
		headers.append(h)
	if req.request(url, headers, method, body) != OK:
		req.queue_free()
		return [0, null, ""]
	var res: Array = await req.request_completed
	req.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return [0, null, ""]
	var etag := ""
	for h in res[2]:
		if h.to_lower().begins_with("etag:"):
			etag = h.substr(5).strip_edges()
	var d = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if int(res[1]) != 200:
		push_warning("[events] %s -> %d %s" % [url.get_slice("?", 0).get_slice("/", 3), int(res[1]), str(d).left(200)])
	return [int(res[1]), d, etag]


# ---------- save ----------

func save() -> void:
	if Game.wiped:
		return
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"st": st, "results": results, "history": history}))


func _load() -> void:
	var f := FileAccess.open(STATE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	st = d.get("st", {})
	if not st.is_empty() and not st.get("test", false):
		st.relaxed = false   # the Relaxed option is gone (Wesley, 2026-12-23): everyone is ranked again
	results = d.get("results", [])
	history = d.get("history", [])
	# JSON turns ints into floats: fix the arrays used as ids; drop a save from the old event format
	if st.get("pass_on", false):   # the Castle Pass became the Gold offer
		st.erase("pass_on")
		st.bought["ev_x2g"] = 1
	if not st.is_empty():
		if not st.has("pads"):
			st = {}
			return
		st.claimed = st.get("claimed", []).map(func(x): return int(x))


## Tests: forget everything.
func reset_for_tests() -> void:
	st = {}
	results = []
	history = []
	board = []
	my_rank = -1
	sim = null
	viewing = false
	_forget_room()
