extends Node
## Autoload "Game": player state, economy, save/load and offline earnings.

signal changed
signal offline_ready   # offline gold was worked out (after the clock check on Android)

const SAVE_PATH := "user://save.json"
## Trusted time: the Date header of this URL (Android only). Changing the phone's clock then gives
## nothing: offline gold, daily rewards and missions use server time + the time since the check.
const TIME_URL := "https://www.google.com/generate_204"
const CLOCK_TIMEOUT := 6.0

var B: Dictionary = {}
var gold := 0.0
var diamonds := 0
var map := 1
var best_map := 1
var places: Array = []     # the nine places of the maps in the order of this run, see Looks.draw_places
var troop_levels: Dictionary = {}
var owned_troops: Array = []    # troop ids in the army this campaign
var troop_slots := 2              # army size; slots are bought with diamonds and kept on New Campaign
var troop_offer: Array = []     # 3 troop ids to pick from after buying a slot (empty = none)
var troops_seen: Array = []     # every troop ever owned, also before a Prestige
var paid_picks := 0            # slots bought with diamonds whose troop is not chosen yet
var hero_owned: Array = []
var hero_levels: Dictionary = {}
var tower_levels: Dictionary = {}
var tower_unlocked: Array = []  # tower types bought with diamonds
var hero_selected: Array = []   # heroes in the battle squad (max 3)
var tower_selected: Array = []  # towers on the map (max 3, random spots)
var boost_until := 0.0          # unix time; gold x2 while now() < boost_until
var bought_once: Array = []     # one-time shop items already bought
var glory_ups := {}            # Glory upgrades of the Prestige tab: id -> level, kept forever
var prestige_told := false     # the "Prestige is open" card was shown
var offer_turn := 0             # which shop items the Welcome back card offers next
var name_tickets := 0           # chat name changes bought in the Shop (the first change is free)
var points := 0                 # reset points: level up heroes and towers
var resets := 0                 # how many resets the player did
var troop_ranks: Dictionary = {}  # diamond ranks per troop, 0..50 (kept on reset)
var daily_next := 0                # daily reward streak: index of the next reward (0..6)
var daily_last_day := -1           # local day number of the last claim
var daily_ads := 0                 # ads watched toward today's "watch 3 ads" reward
var day_shift := 0                 # tests: pretend it is N days later
var missions_day := -1             # local day the missions below belong to
var missions: Array = []           # [{id, goal, done, claimed}], 5 a day; "ads" is always first
var missions_bonus := false        # bonus for claiming all missions taken today
var weekly_week := -1              # week number the weekly missions belong to (weeks start Monday)
var weekly: Array = []             # [{id, goal, done, claimed}], 4 a week
var weekly_bonus := false
var hero_pass := HeroPass.new()     # season pass of the main game
var offers := Offers.new()          # paid offer packs, one at a time
var sigils := 0                    # Hero Sigils: from events and the Hero Pass; they buy hero stars and the Warden
var hero_stars: Dictionary = {}     # stars per hero id, 0..5 (HeroPowers)
var tower_stars: Dictionary = {}    # stars per tower id, 0..5 (TowerPowers)
var spend_log: Array = []          # [[unix seconds, usd]] of store purchases: event rooms group payers
var wiped := false            # set by wipe_all_data: nothing may be saved after it
const DEV_TOOLS := true          # test-build tools (Settings > Test event); set false before the store
var debug_lines := true         # draw target and movement lines on the lane (menu toggle)
var gold_rate := 0.0            # smoothed gold per second, used for offline earnings
var income_avg := 0.0           # the same over about gold_chest.avg_minutes, without the ups and downs of a wave
var chest_rate := 0.0           # record of income_avg in this run: what gold chests pay by, so they only rise
var last_seen := 0.0
var tutorial_step := 0
var pending_offline := 0.0      # offline gold waiting to be collected
var consent := -1               # analytics + crash reports: -1 not asked, 0 no, 1 yes
var time_offset := 0.0          # trusted time - phone time (0 until the clock check worked)
var clock_trusted := false
var ui_tab := "army"             # tab on screen (for analytics: where players stop)
var clock_jumps := 0            # times the phone clock was found off (sent to analytics)
var _clock_req: HTTPRequest = null

var _save_timer := 0.0


func _ready() -> void:
	B = load_balance()
	load_game()
	Art.stage_fn = stage_of


static func load_balance() -> Dictionary:
	var f := FileAccess.open("res://data/balance.json", FileAccess.READ)
	var b: Dictionary = JSON.parse_string(f.get_as_text())
	# Firebase Remote Config overrides, downloaded on the previous run (see remote_config.gd)
	var rc := FileAccess.open(REMOTE_BALANCE_PATH, FileAccess.READ)
	if rc:
		var o = JSON.parse_string(rc.get_as_text())
		if typeof(o) == TYPE_DICTIONARY:
			merge_overrides(b, o)
	return b


const REMOTE_BALANCE_PATH := "user://remote_balance.json"


## Deep-merges `o` into `base`. Only keys that exist in `base` with the same kind of value change,
## so a typo in the console can't break the game. Arrays of {"id": ..} merge by id; other arrays
## are replaced. Returns how many values changed.
static func merge_overrides(base: Dictionary, o: Dictionary) -> int:
	var n := 0
	for k in o:
		if not base.has(k) or k == "id":
			continue
		var a = base[k]
		var v = o[k]
		if typeof(a) == TYPE_DICTIONARY and typeof(v) == TYPE_DICTIONARY:
			n += merge_overrides(a, v)
		elif typeof(a) == TYPE_ARRAY and typeof(v) == TYPE_ARRAY:
			var by_id: bool = not a.is_empty() and typeof(a[0]) == TYPE_DICTIONARY and a[0].has("id")
			if by_id:
				for item in v:
					if typeof(item) != TYPE_DICTIONARY or not item.has("id"):
						continue
					for target in a:
						if target.id == item.id:
							n += merge_overrides(target, item)
			elif v.is_empty() or a.is_empty() or typeof(v[0]) == typeof(a[0]) or (typeof(a[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(v[0]) in [TYPE_INT, TYPE_FLOAT]):
				base[k] = v
				n += 1
		elif typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(v) in [TYPE_INT, TYPE_FLOAT]:
			base[k] = float(v)
			n += 1
		elif typeof(a) == typeof(v):
			base[k] = v
			n += 1
	return n


func now() -> float:
	return Time.get_unix_time_from_system() + time_offset


# ---------- trusted clock ----------
# Only phones check the clock (tests and the editor use the computer's clock).

func _check_clock() -> void:
	if OS.get_name() != "Android" or _clock_req != null:
		_apply_offline()
		return
	_clock_req = HTTPRequest.new()
	_clock_req.timeout = CLOCK_TIMEOUT
	add_child(_clock_req)
	_clock_req.request_completed.connect(_on_clock, CONNECT_ONE_SHOT)
	if _clock_req.request(TIME_URL, [], HTTPClient.METHOD_HEAD) != OK:
		_on_clock(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _on_clock(result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	_clock_req.queue_free()
	_clock_req = null
	var t := -1.0
	if result == HTTPRequest.RESULT_SUCCESS:
		for h in headers:
			if h.to_lower().begins_with("date:"):
				t = parse_http_date(h.substr(5).strip_edges())
	if t > 0.0:
		set_trusted_time(t)
	_apply_offline()


## Server time `t` (unix seconds) is the truth from now on.
func set_trusted_time(t: float) -> void:
	var off := t - Time.get_unix_time_from_system()
	if absf(off) > 300.0:
		clock_jumps += 1
		Analytics.event("clock_off", {"minutes": int(off / 60.0)})
	time_offset = off if absf(off) > 60.0 else 0.0
	clock_trusted = true
	# A save from a phone clock that ran ahead would block offline gold and daily rewards for that
	# long: bring those dates back to now (the player gets no gold for the skipped time).
	if last_seen > now() + 300.0:
		last_seen = now()
	if daily_last_day > today():
		daily_last_day = today() - 1
	if missions_day > today():
		missions_day = -1
	if weekly_week > week():
		weekly_week = -1
	hero_pass.fix_dates()
	offers.fix_dates()


## "Sun, 20 Dec 2026 19:11:30 GMT" -> unix seconds, or -1.
static func parse_http_date(s: String) -> float:
	var p := s.replace(",", "").split(" ", false)
	if p.size() < 5:
		return -1.0
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var m := months.find(p[2])
	var hms := p[4].split(":")
	if m < 0 or hms.size() != 3 or not p[1].is_valid_int() or not p[3].is_valid_int():
		return -1.0
	return float(Time.get_unix_time_from_datetime_dict({"year": int(p[3]), "month": m + 1, "day": int(p[1]),
		"hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])}))


func level() -> int:
	return int((map - 1) / 10) + 1


# ---------- troops ----------

func troop_def(id: String) -> Dictionary:
	for t in B.troops:
		if t.id == id:
			return t
	return {}


func troop_unlocked(t: Dictionary) -> bool:
	return owned_troops.has(t.id)


func unlocked_troop_ids() -> Array:
	return owned_troops.duplicate()


## Diamond cost of the next army slot, or -1 when every troop is owned.
func troop_slot_cost() -> int:
	var costs: Array = B.diamonds.troop_slots
	var i: int = troop_slots - B.start_troops.size()
	if i < 0 or i >= costs.size() or troop_slots >= B.troops.size():
		return -1
	return int(costs[i])


## Pay diamonds for a new army slot and roll up to 3 random troops to choose from.
func buy_troop_slot() -> bool:
	var c := troop_slot_cost()
	if c < 0 or diamonds < c or not troop_offer.is_empty():
		return false
	diamonds -= c
	troop_slots += 1
	paid_picks += 1
	troop_offer = roll_troop_offer()
	save_game()
	changed.emit()
	return true


func roll_troop_offer() -> Array:
	var pool: Array = []
	for t in B.troops:
		if not owned_troops.has(t.id):
			pool.append(t.id)
	pool.shuffle()
	return pool.slice(0, int(B.diamonds.troop_choices))


## Empty army slots (after a New Campaign, or a bought slot not chosen yet).
func empty_slots() -> int:
	return max(0, troop_slots - owned_troops.size())


## "Add" on an empty slot: roll 3 troops to choose from (kept until one is picked).
func open_slot_offer() -> bool:
	if empty_slots() <= 0:
		return false
	if troop_offer.is_empty():
		troop_offer = roll_troop_offer()
		save_game()
	return not troop_offer.is_empty()


## Choosing this troop now is its first purchase: a slot just paid with diamonds and a troop never owned.
## Filling the slots again after a Prestige is not (Wesley, 2026-12-29).
func first_purchase(id: String) -> bool:
	return paid_picks > 0 and not troops_seen.has(id)


func pick_troop(id: String) -> bool:
	if not troop_offer.has(id):
		return false
	owned_troops.append(id)
	paid_picks = maxi(0, paid_picks - 1)
	if not troops_seen.has(id):
		troops_seen.append(id)
	troop_offer = []
	save_game()
	changed.emit()
	return true


func troop_level(id: String) -> int:
	return int(troop_levels.get(id, 0))


func troop_cost(t: Dictionary) -> float:
	return float(t.cost) * pow(B.upgrade.cost_growth, troop_level(t.id))


func buy_troop_level(t: Dictionary) -> bool:
	var c := troop_cost(t)
	if gold < c or not troop_unlocked(t):
		return false
	gold -= c
	troop_levels[t.id] = troop_level(t.id) + 1
	mission_add("buy_levels")
	changed.emit()
	return true


func troop_stars(id: String) -> int:
	var n := 0
	for lv in B.upgrade.evolve_levels:
		if troop_level(id) >= int(lv):
			n += 1
	return n


# ---------- heroes and towers ----------
## Both are bought with diamonds, levelled with diamonds, and up to MAX_SQUAD of each join
## the battle. A change in the selection starts on the next map.

const MAX_SQUAD := 3


func hero_def(id: String) -> Dictionary:
	for h in B.heroes:
		if h.id == id:
			return h
	if id == "warden":
		return B.stars.warden
	return {}


## Heroes in the Heroes tab: the nine, then the Warden (event hero, unlocked with Sigils).
func all_heroes() -> Array:
	return B.heroes + [B.stars.warden]


func is_warden(d: Dictionary) -> bool:
	return d.get("id", "") == "warden"


func tower_def(id: String) -> Dictionary:
	for t in B.towers:
		if t.id == id:
			return t
	return {}


func is_hero(d: Dictionary) -> bool:
	return B.heroes.has(d) or is_warden(d)


func owns(d: Dictionary) -> bool:
	return hero_owned.has(d.id) if is_hero(d) else tower_unlocked.has(d.id)


func squad_level(d: Dictionary) -> int:
	return int((hero_levels if is_hero(d) else tower_levels).get(d.id, 0))


## Reset points for the next level of a hero or tower (tier x next level).
func level_cost(d: Dictionary) -> int:
	return BattleSim.squad_level_price(B, int(d.tier), squad_level(d))


func buy_squad(d: Dictionary) -> bool:
	if is_warden(d):
		return unlock_warden()
	if owns(d) or diamonds < int(d.diamonds):
		return false
	diamonds -= int(d.diamonds)
	grant_squad(d)
	save_game()
	changed.emit()
	return true


## Unlocks a hero or tower and sends it to battle if there is a free spot.
func grant_squad(d: Dictionary) -> void:
	(hero_owned if is_hero(d) else tower_unlocked).append(d.id)
	var sel := selection(d)
	if sel.size() < MAX_SQUAD:
		sel.append(d.id)


func level_squad(d: Dictionary) -> bool:
	var c := level_cost(d)
	if not owns(d) or points < c or squad_level(d) >= level_cap(d):
		return false
	points -= c
	var lv := hero_levels if is_hero(d) else tower_levels
	lv[d.id] = squad_level(d) + 1
	save_game()
	changed.emit()
	return true


## How evolved a unit looks, 0..5: a troop's diamond rank / 10, a hero's or tower's stars (Wesley, 2026-12-24).
func stage_of(id: String) -> int:
	for s in [hero_stars, tower_stars]:
		if s.has(id):
			return int(s[id])
	return troop_rank(id) / 10


# ---------- hero and tower stars ----------

func stars(d: Dictionary) -> int:
	return int((hero_stars if is_hero(d) else tower_stars).get(d.id, 0))


## Highest level Glory can buy, from the stars.
func level_cap(d: Dictionary) -> int:
	return HeroPowers.level_cap(B, is_hero(d), stars(d))


## Sigils for the next star, -1 when maxed.
func star_cost(d: Dictionary) -> int:
	return HeroPowers.star_cost(B, int(d.tier), stars(d))


func star_up(d: Dictionary) -> bool:
	var c := star_cost(d)
	if not owns(d) or c < 0 or sigils < c:
		return false
	sigils -= c
	(hero_stars if is_hero(d) else tower_stars)[d.id] = stars(d) + 1
	Events.star_changed()
	save_game()
	changed.emit()
	return true


func unlock_warden() -> bool:
	var c := int(B.stars.warden_sigils)
	if hero_owned.has("warden") or sigils < c:
		return false
	sigils -= c
	hero_owned.append("warden")
	save_game()
	changed.emit()
	return true


## Army damage and life from every hero owned (in battle or not), by their stars.
func owned_bonus() -> float:
	var out := 0.0
	for id in hero_owned:
		out += HeroPowers.owned_bonus(B, int(hero_stars.get(id, 0)))
	return out


## Damage of all towers from every tower owned (in battle or not), by their stars.
func tower_owned_bonus() -> float:
	var out := 0.0
	for id in tower_unlocked:
		out += HeroPowers.tower_owned(B, int(tower_stars.get(id, 0)))
	return out


## Heroes on the lane: the chosen squad (max 3) plus the Warden in a 4th spot once unlocked.
func heroes_in_battle() -> Array:
	var out: Array = hero_selected.duplicate()
	if hero_owned.has("warden"):
		out.append("warden")
	return out


func selection(d: Dictionary) -> Array:
	return hero_selected if is_hero(d) else tower_selected


func is_selected(d: Dictionary) -> bool:
	if is_warden(d):
		return owns(d)
	return selection(d).has(d.id)


## Join or leave the squad. Returns false when the squad is already full.
func toggle_select(d: Dictionary) -> bool:
	if is_warden(d):
		return false  # always in battle once unlocked (its own spot)
	var sel := selection(d)
	if sel.has(d.id):
		sel.erase(d.id)
	elif not owns(d) or sel.size() >= MAX_SQUAD:
		return false
	else:
		sel.append(d.id)
	save_game()
	changed.emit()
	return true


# ---------- troop diamond ranks (50 per troop) ----------

func troop_rank(id: String) -> int:
	return int(troop_ranks.get(id, 0))


## Diamonds for the next rank, or -1 at the maximum.
func rank_cost(id: String) -> int:
	var g: Dictionary = B.gem_upgrade
	var r := troop_rank(id)
	if r >= int(g.max):
		return -1
	return BattleSim.rank_price(B, r)


func buy_rank(id: String) -> bool:
	var c := rank_cost(id)
	if c < 0 or diamonds < c or not owned_troops.has(id):
		return false
	diamonds -= c
	troop_ranks[id] = troop_rank(id) + 1
	mission_add("buy_rank")
	save_game()
	changed.emit()
	return true


# ---------- reset (prestige) ----------

## Points a reset gives now (0 before map min_map).
func reset_gain() -> int:
	var p: Dictionary = B.prestige
	if map < int(p.min_map):
		return 0
	return int(pow(map - 1, float(p.points_pow)) / float(p.points_div))


## Troop levels (to the Head start upgrade), gold and map go back to 0 / map 1; the player keeps diamonds, troops owned,
## diamond ranks, heroes, towers and their levels, and gains reset points.
func do_reset() -> bool:
	var g := reset_gain()
	if g <= 0:
		return false
	points += g
	resets += 1
	gold = 20.0
	places = Looks.draw_places("", BattleSim.place_of(places, map))
	map = 1
	troop_levels = _head_start()
	gold_rate = 0.0
	income_avg = 0.0
	chest_rate = 0.0
	# the army starts empty: pick each slot again from 3 random troops (ranks stay per troop type)
	owned_troops = []
	troop_offer = []
	paid_picks = 0
	Analytics.event("reset", {"points": g, "resets": resets})
	mission_add("new_campaign")
	save_game()
	changed.emit()
	return true


## Troop levels at the start of a run: 0, or the Head start upgrade for every troop type.
func _head_start() -> Dictionary:
	var out := {}
	var lv := int(glory_up_value("start"))
	if lv > 0:
		for t in B.troops:
			out[t.id] = lv
	return out


# ---------- Glory upgrades (Prestige tab, kept forever) ----------

func glory_up_def(id: String) -> Dictionary:
	for u in B.prestige.upgrades:
		if u.id == id:
			return u
	return {}


func glory_up_level(id: String) -> int:
	return int(glory_ups.get(id, 0))


## What the levels bought give together (0.3 = +30%, hours or troop levels).
func glory_up_value(id: String) -> float:
	return up_total(glory_up_def(id), glory_up_level(id))


## What the next level adds.
func glory_up_next(id: String) -> float:
	return up_total(glory_up_def(id), glory_up_level(id) + 1) - glory_up_value(id)


## Total of an upgrade at level n, here and in the events: `first` (default step) for level 1, then `step` each.
func up_total(u: Dictionary, n: int) -> float:
	if n <= 0:
		return 0.0
	var step := float(u.get("step", 0.0))
	return float(u.get("first", step)) + step * (n - 1)


## Glory for the next level, -1 at the top.
func glory_up_cost(id: String) -> int:
	var u := glory_up_def(id)
	var n := glory_up_level(id)
	if u.is_empty() or (u.has("max") and n >= int(u.max)):
		return -1
	return int(ceil(float(u.cost) * pow(float(u.growth), n) - 0.000001))


func buy_glory_up(id: String) -> bool:
	var c := glory_up_cost(id)
	if c < 0 or points < c:
		return false
	points -= c
	var gain := int(glory_up_next(id))
	glory_ups[id] = glory_up_level(id) + 1
	if id == "start":   # Head start works at once, on top of the levels already bought (Wesley, 2026-12-25)
		for t in B.troops:
			troop_levels[t.id] = troop_level(t.id) + gain
	Analytics.event("glory_up", {"id": id, "level": glory_up_level(id)})
	save_game()
	changed.emit()
	return true


func can_buy_glory_up() -> bool:
	return B.prestige.upgrades.any(func(u): return glory_up_cost(u.id) >= 0 and glory_up_cost(u.id) <= points)


## How fast the main battle runs (1 = normal).
func battle_speed() -> float:
	return 1.0 + glory_up_value("speed")


## Hours of gold kept while the game is closed.
func away_cap_h() -> float:
	return float(B.offline.cap_hours) + glory_up_value("away")


# ---------- local prices ----------

## Player's currency code from the phone locale (country first, then language), USD otherwise.
func currency_code() -> String:
	var c: Dictionary = B.currency
	var loc := OS.get_locale()  # e.g. "pt_BR"
	var parts := loc.split("_")
	if parts.size() > 1 and c.countries.has(parts[1].to_upper()):
		return c.countries[parts[1].to_upper()]
	var lang := I18n.lang.split("_")[0]
	return c.languages.get(lang, "USD")


## A USD price shown in the player's currency (converted with the rates in balance.json), rounded up
## to end in .99, or in 9 / 99 where the currency has no cents.
## At launch Google Play returns the real local price instead.
func local_price(usd: float, code := "") -> String:
	if code == "":
		code = currency_code()
	return money_text(local_value(usd, code), code)


## An amount already in the player's currency, written like a price.
func money_text(v: float, code := "") -> String:
	if code == "":
		code = currency_code()
	var f: Array = B.currency.format.get(code, ["$", 2])
	var txt := ""
	if int(f[1]) == 0:
		txt = _group(str(int(v)))
	else:
		txt = "%.2f" % v
		if code in ["BRL", "EUR"]:
			txt = txt.replace(".", ",")
	return str(f[0]) + txt


## The number in local_price.
func local_value(usd: float, code := "") -> float:
	if code == "":
		code = currency_code()
	var c: Dictionary = B.currency
	var v: float = usd * float(c.usd_rates.get(code, 1.0))
	if int(c.format.get(code, ["$", 2])[1]) == 0:
		var step := 10 if v < 1000.0 else 100
		return ceil((round(v) + 1.0) / step) * step - 1
	return ceil(snappedf(v, 0.01) - 0.99 - 0.001) + 0.99


static func _group(digits: String) -> String:
	var out := ""
	var n := digits.length()
	for i in n:
		out += digits[i]
		if (n - i - 1) % 3 == 0 and i < n - 1:
			out += ","
	return out


# kept for older callers/tests
func recruit_hero(h: Dictionary) -> bool:
	return buy_squad(h)


func unlock_tower(t: Dictionary) -> bool:
	return buy_squad(t)


# ---------- battle hooks ----------

## Copy troop state into the battle (any time: troop upgrades apply at once).
func setup_sim(sim: BattleSim) -> void:
	sim.troop_levels = troop_levels
	sim.troop_ranks = troop_ranks
	sim.unlocked_troops = unlocked_troop_ids()
	sim.hero_levels = hero_levels
	sim.tower_levels = tower_levels
	sim.hero_stars = hero_stars
	sim.tower_stars = tower_stars
	sim.tower_owned = tower_owned_bonus()
	sim.glory_up = {}
	for id in ["atk", "hp", "rate", "heroes", "walls"]:
		sim.glory_up[id] = glory_up_value(id)


## Heroes and towers only change when a map starts.
func setup_map(sim: BattleSim) -> void:
	setup_sim(sim)
	sim.places = places
	sim.heroes = []
	for id in heroes_in_battle():
		var h := hero_def(id)
		if not h.is_empty():
			sim.heroes.append(h)
	sim.tower_defs = []
	for id in tower_selected:
		var t := tower_def(id)
		if not t.is_empty():
			sim.tower_defs.append(t)
	sim.army_bonus = BattleSim.army_bonus_for(B, squad_levels_in_battle()) + owned_bonus()
	sim.army_hp_bonus = HeroPowers.army_hp(B, hero_stars, sim.heroes)


## Summed levels of the heroes and towers in battle (each gives the army +3% damage and life).
func squad_levels_in_battle() -> int:
	var n := 0
	for id in heroes_in_battle():
		n += int(hero_levels.get(id, 0))
	for id in tower_selected:
		n += int(tower_levels.get(id, 0))
	return n


func boost_left() -> float:
	return max(0.0, boost_until - now())


func gold_mult() -> float:
	var m := float(B.boost.mult) if boost_left() > 0 else 1.0
	return m


## Add boost time (rewarded ad: 1 hour), capped at boost.max_seconds.
func add_boost(seconds: float) -> void:
	mission_add("boost")
	# never shortens time over the limit (Hero Pass boosts are kept in full)
	boost_until = maxf(boost_until, minf(maxf(now(), boost_until) + seconds, now() + float(B.boost.max_seconds)))
	save_game()
	changed.emit()


## Mock store for test builds: grants the item without payment. Real Google Play Billing at launch.
func shop_buy(item: Dictionary) -> bool:
	if item.get("once", false) and bought_once.has(item.id):
		return false
	if item.get("hero_pass", false):
		hero_pass.roll()
		if hero_pass.bought:
			return false
		hero_pass.bought = true
	if item.has("cost_diamonds"):
		if diamonds < int(item.cost_diamonds):
			return false
		diamonds -= int(item.cost_diamonds)
	diamonds += int(item.get("diamonds", 0))
	if item.has("gold_minutes"):
		gold += gold_chest_amount(item)
	if item.has("boost_hours"):
		add_boost(float(item.boost_hours) * 3600.0)
	name_tickets += int(item.get("name_tickets", 0))
	record_spend(float(item.get("usd", 0.0)))
	if item.get("once", false):
		bought_once.append(item.id)
	Analytics.event("shop_buy", {"item": item.id})
	save_game()
	changed.emit()
	return true


## Remember a real-money purchase (event rooms put payers and big spenders in their own groups).
func record_spend(usd: float) -> void:
	if usd <= 0.0:
		return
	spend_log.append([now(), usd])
	while spend_log.size() > 200:
		spend_log.pop_front()


## Dollars spent in the last `days` days.
func spent_since(days: float) -> float:
	var t := 0.0
	for e in spend_log:
		if float(e[0]) >= now() - days * 86400.0:
			t += float(e[1])
	return t


func no_ads() -> bool:
	return bought_once.has("no_ads")


# ---------- daily rewards ----------
# A 7-day streak. One claim per local day; missing a day starts over at day 1.

func today() -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	return int(floor((now() + bias * 60.0) / 86400.0)) + day_shift


func daily_ready() -> bool:
	return today() > daily_last_day   # a clock set back never re-opens a claimed day


## Index (0..6) of the reward that can be claimed today, or would be next.
func daily_index() -> int:
	if daily_last_day >= 0 and daily_last_day < today() - 1:
		return 0
	return daily_next % B.daily.size()


func daily_ads_needed() -> int:
	if no_ads():
		return 0
	return int(B.daily[daily_index()].get("ads", 0))


func daily_ad_watched() -> void:
	if daily_ready() and daily_ads < daily_ads_needed():
		daily_ads += 1
		save_game()
		changed.emit()


func claim_daily() -> bool:
	if not daily_ready() or daily_ads < daily_ads_needed():
		return false
	var i := daily_index()
	var r: Dictionary = B.daily[i]
	if r.has("gold_minutes"):
		gold += gold_chest_amount(r)
	diamonds += int(r.get("diamonds", 0))
	daily_next = (i + 1) % B.daily.size()
	daily_last_day = today()
	daily_ads = 0
	mission_add("daily")
	Analytics.event("daily_claim", {"day": i + 1})
	if r.has("boost_seconds"):
		add_boost(float(r.boost_seconds))  # saves and emits
	else:
		save_game()
		changed.emit()
	return true


# ---------- daily missions ----------
# 5 a day: "watch 3 ads" is always there, the other 4 change every day (picked by the date).

## Today's missions; makes a new set when the day changed.
func daily_missions() -> Array:
	var day := today()
	if day > missions_day or missions.is_empty():   # only a later day makes new missions
		var m: Dictionary = B.missions
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(day)
		var pool: Array = m.pool.duplicate()
		missions = [{"id": m.fixed.id, "goal": int(m.fixed.goal), "done": 0, "claimed": false}]
		var used := {}
		while missions.size() < int(m.per_day) and not pool.is_empty():
			var p: Dictionary = pool.pop_at(rng.randi() % pool.size())
			if used.has(p.id):
				continue
			used[p.id] = true
			missions.append({"id": p.id, "goal": int(p.goal), "done": 0, "claimed": false})
		missions_day = day
		missions_bonus = false
	return missions


func mission_add(id: String, n: int = 1) -> void:
	for ms in daily_missions() + weekly_missions():
		if ms.id == id and int(ms.done) < int(ms.goal):
			ms.done = min(int(ms.goal), int(ms.done) + n)
			changed.emit()


# ---------- weekly missions ----------
# 4 a week from their own pool, bigger goals; weeks start on Monday (local time).

func week() -> int:
	return int(floor((today() + 3) / 7.0))   # unix day 0 was a Thursday


## Days left in this week, counting today (1 on Sunday).
func week_days_left() -> int:
	return 7 - posmod(today() + 3, 7)


func weekly_missions() -> Array:
	var w := week()
	if w > weekly_week or weekly.is_empty():
		var m: Dictionary = B.weekly
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(w * 31 + 7)
		var pool: Array = m.pool.duplicate()
		weekly = []
		var used := {}
		while weekly.size() < int(m.per_week) and not pool.is_empty():
			var p: Dictionary = pool.pop_at(rng.randi() % pool.size())
			if used.has(p.id):
				continue
			used[p.id] = true
			weekly.append({"id": p.id, "goal": int(p.goal), "done": 0, "claimed": false})
		weekly_week = w
		weekly_bonus = false
	return weekly


func claim_weekly(i: int) -> bool:
	var list := weekly_missions()
	if i < 0 or i >= list.size():
		return false
	var ms: Dictionary = list[i]
	if ms.claimed or int(ms.done) < int(ms.goal):
		return false
	ms.claimed = true
	diamonds += int(B.weekly.reward)
	Analytics.event("weekly_claim", {"id": ms.id})
	save_game()
	changed.emit()
	return true


func weekly_all_claimed() -> bool:
	for ms in weekly_missions():
		if not ms.claimed:
			return false
	return true


func claim_weekly_bonus() -> bool:
	if weekly_bonus or not weekly_all_claimed():
		return false
	weekly_bonus = true
	diamonds += int(B.weekly.bonus)
	save_game()
	changed.emit()
	return true


func weekly_ready() -> bool:
	for ms in weekly_missions():
		if not ms.claimed and int(ms.done) >= int(ms.goal):
			return true
	return weekly_all_claimed() and not weekly_bonus


func claim_mission(i: int) -> bool:
	var list := daily_missions()
	if i < 0 or i >= list.size():
		return false
	var ms: Dictionary = list[i]
	if ms.claimed or int(ms.done) < int(ms.goal):
		return false
	ms.claimed = true
	diamonds += int(B.missions.reward)
	Analytics.event("mission_claim", {"id": ms.id})
	save_game()
	changed.emit()
	return true


func missions_all_claimed() -> bool:
	for ms in daily_missions():
		if not ms.claimed:
			return false
	return true


func claim_missions_bonus() -> bool:
	if missions_bonus or not missions_all_claimed():
		return false
	missions_bonus = true
	diamonds += int(B.missions.bonus)
	save_game()
	changed.emit()
	return true


## Something to collect in the missions popup (red dot).
func missions_ready() -> bool:
	for ms in daily_missions():
		if not ms.claimed and int(ms.done) >= int(ms.goal):
			return true
	return missions_all_claimed() and not missions_bonus


## Every gold chest (shop, daily reward, Hero Pass). Never falls within a run (Wesley, 2026-12-27).
func gold_chest_amount(item: Dictionary) -> float:
	return max(500.0, chest_rate * 60.0 * float(item.gold_minutes))


func earn(amount: float, dt: float) -> void:
	gold += amount
	if dt > 0:
		var now_rate := amount / gold_mult() / dt
		gold_rate = lerp(gold_rate, now_rate, clampf(dt / 30.0, 0.0, 1.0))
		# half the minutes: a smoothed average lags as much as a plain one over twice that time
		income_avg = lerp(income_avg, now_rate, clampf(dt / (float(B.gold_chest.avg_minutes) * 30.0), 0.0, 1.0))
		chest_rate = maxf(chest_rate, income_avg)


## Does winning map n pay diamonds? 10, 20, 30... (Wesley, 2026-12-28), in every run.
func pays_diamonds(n: int) -> bool:
	return n % int(B.diamonds.pay_every) == 0


## Diamonds for winning map n, new or not: more while gold x2 runs.
func map_diamonds(n: int, boosted: bool) -> int:
	return int(B.diamonds.pay) * (int(B.diamonds.pay_boost) if boosted else 1) if pays_diamonds(n) else 0


func map_cleared() -> void:
	mission_add("clear_maps")
	hero_pass.add_map()
	diamonds += map_diamonds(map, boost_left() > 0)
	map += 1
	if map > best_map:
		best_map = map
		if (map - 1) % 10 == 0:
			diamonds += int(B.diamonds.level_up)  # fixed: never scaled by level
	save_game()
	changed.emit()


# ---------- offline ----------

func compute_offline(elapsed: float) -> float:
	var cap: float = away_cap_h() * 3600.0
	return gold_rate * B.offline.efficiency * clampf(elapsed, 0.0, cap)


## The least gold worth a Welcome back card: card_min_minutes of the current income.
func away_card_min() -> float:
	return gold_rate * 60.0 * float(B.offline.get("card_min_minutes", 5))


func collect_offline(mult: float) -> void:
	Analytics.event("offline_collect", {"x2": mult > 1.0, "gold": int(pending_offline * mult)})
	gold += pending_offline * mult
	pending_offline = 0.0
	save_game()
	changed.emit()


# ---------- save ----------

func _process(delta: float) -> void:
	_save_timer += delta
	if _save_timer > 10.0:
		_save_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_check_clock()


func save_game() -> void:
	if wiped:
		return
	last_seen = maxf(last_seen, now())
	var d := {
		"gold": gold, "diamonds": diamonds, "map": map, "best_map": best_map, "places": places,
		"troop_levels": troop_levels, "owned_troops": owned_troops, "troop_offer": troop_offer, "troop_slots": troop_slots, "troops_seen": troops_seen, "paid_picks": paid_picks,
		"tower_unlocked": tower_unlocked, "hero_selected": hero_selected, "tower_selected": tower_selected,
		"boost_until": boost_until, "bought_once": bought_once, "offer_turn": offer_turn, "prestige_told": prestige_told, "name_tickets": name_tickets, "debug_lines": debug_lines, "points": points, "resets": resets, "glory_ups": glory_ups, "troop_ranks": troop_ranks, "hero_owned": hero_owned, "hero_levels": hero_levels,
		"tower_levels": tower_levels, "missions_day": missions_day, "missions": missions, "missions_bonus": missions_bonus, "weekly_week": weekly_week, "weekly": weekly, "weekly_bonus": weekly_bonus, "sigils": sigils, "hero_stars": hero_stars, "tower_stars": tower_stars, "hero_pass": hero_pass.to_dict(), "offers": offers.to_dict(), "spend_log": spend_log, "daily_next": daily_next, "daily_last_day": daily_last_day, "daily_ads": daily_ads,
		"gold_rate": gold_rate, "income_avg": income_avg, "chest_rate": chest_rate, "last_seen": last_seen, "tutorial_step": tutorial_step, "consent": consent,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_new_game()
		return
	var d: Variant = JSON.parse_string(FileAccess.open(SAVE_PATH, FileAccess.READ).get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	gold = float(d.get("gold", 0))
	diamonds = int(d.get("diamonds", 0))
	map = int(d.get("map", 1))
	best_map = int(d.get("best_map", map))
	places = d.places if Looks.places_ok(d.get("places")) else Looks.draw_places()
	troop_levels = d.get("troop_levels", {})
	hero_owned = d.get("hero_owned", [])
	hero_levels = d.get("hero_levels", {})
	tower_levels = d.get("tower_levels", {})
	var placed: Array = d.get("placed_towers", [])
	gold_rate = float(d.get("gold_rate", 0))
	chest_rate = float(d.get("chest_rate", gold_rate))   # saves from before 0.19.36: the chest starts at what it showed
	income_avg = float(d.get("income_avg", chest_rate))
	last_seen = float(d.get("last_seen", now()))
	tutorial_step = int(d.get("tutorial_step", 0))
	consent = int(d.get("consent", -1))
	troop_offer = d.get("troop_offer", [])
	tower_unlocked = d.get("tower_unlocked", [])
	hero_selected = d.get("hero_selected", [])
	tower_selected = d.get("tower_selected", [])
	boost_until = float(d.get("boost_until", 0))
	bought_once = d.get("bought_once", [])
	offer_turn = int(d.get("offer_turn", 0))
	prestige_told = bool(d.get("prestige_told", false))
	name_tickets = int(d.get("name_tickets", 0))
	debug_lines = bool(d.get("debug_lines", true))
	points = int(d.get("points", 0))
	resets = int(d.get("resets", 0))
	glory_ups = d.get("glory_ups", {})
	troop_ranks = d.get("troop_ranks", {})
	daily_next = int(d.get("daily_next", 0))
	daily_last_day = int(d.get("daily_last_day", -1))
	daily_ads = int(d.get("daily_ads", 0))
	missions_day = int(d.get("missions_day", -1))
	missions = d.get("missions", [])
	missions_bonus = bool(d.get("missions_bonus", false))
	weekly_week = int(d.get("weekly_week", -1))
	weekly = d.get("weekly", [])
	weekly_bonus = bool(d.get("weekly_bonus", false))
	sigils = int(d.get("sigils", 0))
	hero_stars = d.get("hero_stars", {})
	tower_stars = d.get("tower_stars", {})   # not in saves before 0.20.0: every tower starts at 0
	hero_pass.from_dict(d.get("hero_pass", {}))
	offers.from_dict(d.get("offers", {}))
	spend_log = d.get("spend_log", [])
	if d.has("owned_troops"):
		owned_troops = d.owned_troops
	else:
		_migrate_v02(placed)
	if not d.has("hero_selected"):
		_migrate_v03(placed)
	troop_slots = int(d.get("troop_slots", owned_troops.size() + (1 if not troop_offer.is_empty() else 0)))
	# saves up to 0.20.7: known are the troops in the army and those with a rank; before the first
	# Prestige every empty slot was just bought
	troops_seen = d.get("troops_seen", troop_ranks.keys()).duplicate()
	for id in owned_troops:
		if not troops_seen.has(id):
			troops_seen.append(id)
	paid_picks = int(d.get("paid_picks", maxi(0, troop_slots - owned_troops.size()) if resets == 0 else 0))
	_check_clock.call_deferred()


## Saves from 0.1/0.2 unlocked troops, heroes and towers by map: keep what the player had.
func _migrate_v02(placed: Array) -> void:
	var old_troop_maps := [1, 1, 3, 5, 8, 12, 16, 21, 26, 31]
	owned_troops = []
	for i in B.troops.size():
		if best_map >= old_troop_maps[i] or troop_levels.has(B.troops[i].id):
			owned_troops.append(B.troops[i].id)
	for p in placed:
		if not tower_unlocked.has(p.id):
			tower_unlocked.append(p.id)
	for id in tower_levels:
		if not tower_unlocked.has(id):
			tower_unlocked.append(id)


## 0.3 placed towers by hand and fielded every hero: select up to 3 of each instead.
func _migrate_v03(placed: Array) -> void:
	hero_selected = hero_owned.slice(0, MAX_SQUAD)
	tower_selected = []
	for p in placed:
		if not tower_selected.has(p.id) and tower_selected.size() < MAX_SQUAD:
			tower_selected.append(p.id)
	for id in tower_unlocked:
		if not tower_selected.has(id) and tower_selected.size() < MAX_SQUAD:
			tower_selected.append(id)


func _apply_offline() -> void:
	var elapsed := now() - last_seen
	if elapsed > 60.0:
		pending_offline += compute_offline(elapsed)
	elif elapsed < -300.0:
		# clock went back: no gold, and the time already counted is not counted again
		clock_jumps += 1
		Analytics.event("clock_back", {"minutes": int(-elapsed / 60.0)})
	last_seen = maxf(last_seen, now())
	changed.emit()
	offline_ready.emit()


func _new_game() -> void:
	gold = 20.0
	diamonds = int(B.diamonds.start)
	map = 1
	best_map = 1
	places = Looks.draw_places(Looks.ORDER[0])
	troop_levels = {}
	owned_troops = B.start_troops.duplicate()
	troop_slots = owned_troops.size()
	troops_seen = owned_troops.duplicate()
	paid_picks = 0
	troop_offer = []
	hero_owned = []
	hero_levels = {}
	tower_levels = {}
	tower_unlocked = []
	hero_selected = []
	tower_selected = []
	points = 0
	resets = 0
	glory_ups = {}
	troop_ranks = {}
	daily_next = 0
	daily_last_day = -1
	daily_ads = 0
	missions_day = -1
	missions = []
	missions_bonus = false
	weekly_week = -1
	weekly = []
	weekly_bonus = false
	sigils = 0
	hero_stars = {}
	tower_stars = {}
	hero_pass.from_dict({})
	offers.from_dict({})
	spend_log = []
	boost_until = 0.0
	bought_once = []
	name_tickets = 0
	gold_rate = 0.0
	income_avg = 0.0
	chest_rate = 0.0
	tutorial_step = 0
	pending_offline = 0.0
	last_seen = now()


func reset() -> void:
	_new_game()
	save_game()
	changed.emit()


## Short number format: 1.2K, 3.4M, 5.6B, 7.8T ...
## Whole number with thousands separators: 1.234.567 (pt, es) or 1,234,567.
static func grouped(n: int) -> String:
	var sep := "." if TranslationServer.get_locale().substr(0, 2) in ["pt", "es"] else ","
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = sep + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return ("-" if n < 0 else "") + t + out


static func fmt(v: float) -> String:
	var units := ["", "K", "M", "B", "T", "aa", "ab", "ac", "ad", "ae"]
	var i := 0
	while abs(v) >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	if i == 0:
		return str(int(v))
	# three digits at most: 1.35K, 13.5K, 135K
	return ("%.2f" % v if v < 10.0 else "%.1f" % v if v < 100.0 else "%d" % int(v)) + units[i]


## A fraction as a percent, with one decimal when it isn't whole, so small level gains show: 0.255 -> "25.5%".
static func pct(v: float) -> String:
	return num(v * 100.0, 1) + "%"


## A plain number with up to `dec` decimals, trailing zeros dropped: 6.0 -> "6", 2.03 -> "2.03".
static func num(v: float, dec: int = 2) -> String:
	var t := ("%." + str(dec) + "f") % v
	if t.contains("."):
		t = t.rstrip("0").rstrip(".")
	return t


## Development only (Settings > Reset all data): erase every file the game keeps on this phone
## (save, events, chat name, settings, remote config) and close, so the next start is a first launch.
## Online entries (old chat messages, this event's ranking row) stay under the old anonymous id.
func wipe_all_data() -> void:
	wiped = true
	_wipe_dir("user://")
	get_tree().quit()


func _wipe_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_wipe_dir(path.path_join(sub))
		d.remove(sub)
