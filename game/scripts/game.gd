extends Node
## Autoload "Game": player state, economy, save/load and offline earnings.

signal changed

const SAVE_PATH := "user://save.json"

var B: Dictionary = {}
var gold := 0.0
var diamonds := 0
var map := 1
var best_map := 1
var troop_levels: Dictionary = {}
var owned_troops: Array = []    # troop ids in the army (slots are bought with diamonds)
var troop_offer: Array = []     # 3 troop ids to pick from after buying a slot (empty = none)
var hero_owned: Array = []
var hero_levels: Dictionary = {}
var tower_levels: Dictionary = {}
var tower_unlocked: Array = []  # tower types bought with diamonds
var tower_slots_bought := 0
var placed_towers: Array = []   # [{id, x, y}]
var boost_until := 0.0          # unix time; gold x2 while now() < boost_until
var bought_once: Array = []     # one-time shop items already bought
var gold_rate := 0.0            # smoothed gold per second, used for offline earnings
var last_seen := 0.0
var tutorial_step := 0
var pending_offline := 0.0      # offline gold waiting to be collected

var _save_timer := 0.0


func _ready() -> void:
	B = load_balance()
	load_game()


static func load_balance() -> Dictionary:
	var f := FileAccess.open("res://data/balance.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


func now() -> float:
	return Time.get_unix_time_from_system()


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
	var i: int = owned_troops.size() - B.start_troops.size()
	if i < 0 or i >= costs.size() or owned_troops.size() >= B.troops.size():
		return -1
	return int(costs[i])


## Pay diamonds for a new army slot and roll up to 3 random troops to choose from.
func buy_troop_slot() -> bool:
	var c := troop_slot_cost()
	if c < 0 or diamonds < c or not troop_offer.is_empty():
		return false
	diamonds -= c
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


func pick_troop(id: String) -> bool:
	if not troop_offer.has(id):
		return false
	owned_troops.append(id)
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
	changed.emit()
	return true


func troop_stars(id: String) -> int:
	var n := 0
	for lv in B.upgrade.evolve_levels:
		if troop_level(id) >= int(lv):
			n += 1
	return n


# ---------- heroes ----------

## Heroes are recruited with diamonds, then levelled with gold.
func hero_cost(h: Dictionary) -> float:
	return float(h.cost) * pow(B.upgrade.cost_growth, int(hero_levels.get(h.id, 0)))


func recruit_hero(h: Dictionary) -> bool:
	if hero_owned.has(h.id) or diamonds < int(h.diamonds):
		return false
	diamonds -= int(h.diamonds)
	hero_owned.append(h.id)
	save_game()
	changed.emit()
	return true


func buy_hero(h: Dictionary) -> bool:
	var c := hero_cost(h)
	if gold < c or not hero_owned.has(h.id):
		return false
	gold -= c
	hero_levels[h.id] = int(hero_levels.get(h.id, 0)) + 1
	changed.emit()
	return true


func owned_hero_defs() -> Array:
	var out: Array = []
	for h in B.heroes:
		if hero_owned.has(h.id):
			out.append(h)
	return out


# ---------- towers ----------

func tower_def(id: String) -> Dictionary:
	for t in B.towers:
		if t.id == id:
			return t
	return {}


func tower_place_cost(t: Dictionary) -> float:
	return float(t.cost) * pow(2.0, placed_towers.size())


func tower_level_cost(t: Dictionary) -> float:
	return float(t.cost) * pow(B.upgrade.cost_growth, int(tower_levels.get(t.id, 0)) + 1)


func tower_slots() -> int:
	return int(B.start_tower_slots) + tower_slots_bought


## Diamond cost of the next tower slot, or -1 at the maximum.
func tower_slot_cost() -> int:
	var costs: Array = B.diamonds.tower_slots
	return -1 if tower_slots_bought >= costs.size() else int(costs[tower_slots_bought])


func buy_tower_slot() -> bool:
	var c := tower_slot_cost()
	if c < 0 or diamonds < c:
		return false
	diamonds -= c
	tower_slots_bought += 1
	save_game()
	changed.emit()
	return true


func unlock_tower(t: Dictionary) -> bool:
	if tower_unlocked.has(t.id) or diamonds < int(t.diamonds):
		return false
	diamonds -= int(t.diamonds)
	tower_unlocked.append(t.id)
	save_game()
	changed.emit()
	return true


func can_place_tower(t: Dictionary) -> bool:
	return placed_towers.size() < tower_slots() and tower_unlocked.has(t.id) and gold >= tower_place_cost(t)


func place_tower(t: Dictionary, x: float, y: float) -> void:
	gold -= tower_place_cost(t)
	placed_towers.append({"id": t.id, "x": x, "y": y})
	changed.emit()


func remove_tower(i: int) -> void:
	placed_towers.remove_at(i)
	changed.emit()


func buy_tower_level(t: Dictionary) -> bool:
	var c := tower_level_cost(t)
	if gold < c:
		return false
	gold -= c
	tower_levels[t.id] = int(tower_levels.get(t.id, 0)) + 1
	changed.emit()
	return true


# ---------- battle hooks ----------

## Copy player state into a battle simulation before a map starts.
func setup_sim(sim: BattleSim) -> void:
	sim.troop_levels = troop_levels
	sim.unlocked_troops = unlocked_troop_ids()
	sim.heroes = owned_hero_defs()
	sim.hero_levels = hero_levels
	sim.tower_levels = tower_levels
	sim.towers.clear()
	for p in placed_towers:
		var d := tower_def(p.id)
		if not d.is_empty():
			sim.towers.append({"def": d, "x": float(p.x), "y": float(p.y), "r": float(d.r), "t": 0.0, "tg": null})


func boost_left() -> float:
	return max(0.0, boost_until - now())


func gold_mult() -> float:
	return float(B.boost.mult) if boost_left() > 0 else 1.0


## Add boost time (rewarded ad: 1 hour), capped at boost.max_seconds.
func add_boost(seconds: float) -> void:
	boost_until = min(max(now(), boost_until) + seconds, now() + float(B.boost.max_seconds))
	save_game()
	changed.emit()


## Mock store for test builds: grants the item without payment. Real Google Play Billing at launch.
func shop_buy(item: Dictionary) -> bool:
	if item.get("once", false) and bought_once.has(item.id):
		return false
	if item.has("cost_diamonds"):
		if diamonds < int(item.cost_diamonds):
			return false
		diamonds -= int(item.cost_diamonds)
	diamonds += int(item.get("diamonds", 0))
	if item.has("gold_minutes"):
		gold += gold_chest_amount(item)
	if item.has("boost_hours"):
		add_boost(float(item.boost_hours) * 3600.0)
	if item.get("once", false):
		bought_once.append(item.id)
	Analytics.event("shop_buy", {"item": item.id})
	save_game()
	changed.emit()
	return true


func gold_chest_amount(item: Dictionary) -> float:
	return max(500.0, gold_rate * 60.0 * float(item.gold_minutes))


func earn(amount: float, dt: float) -> void:
	gold += amount
	if dt > 0:
		gold_rate = lerp(gold_rate, amount / gold_mult() / dt, clampf(dt / 30.0, 0.0, 1.0))


func map_cleared() -> void:
	map += 1
	if map > best_map:
		best_map = map
		diamonds += int(B.diamonds.first_clear)
		if (map - 1) % 10 == 0:
			diamonds += int(B.diamonds.level_up)  # fixed: never scaled by level
	save_game()
	changed.emit()


# ---------- offline ----------

func compute_offline(elapsed: float) -> float:
	var cap: float = B.offline.cap_hours * 3600.0
	return gold_rate * B.offline.efficiency * clampf(elapsed, 0.0, cap)


func collect_offline(mult: float) -> void:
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
		_apply_offline()


func save_game() -> void:
	last_seen = now()
	var d := {
		"gold": gold, "diamonds": diamonds, "map": map, "best_map": best_map,
		"troop_levels": troop_levels, "owned_troops": owned_troops, "troop_offer": troop_offer,
		"tower_unlocked": tower_unlocked, "tower_slots_bought": tower_slots_bought,
		"boost_until": boost_until, "bought_once": bought_once, "hero_owned": hero_owned, "hero_levels": hero_levels,
		"tower_levels": tower_levels, "placed_towers": placed_towers,
		"gold_rate": gold_rate, "last_seen": last_seen, "tutorial_step": tutorial_step,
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
	troop_levels = d.get("troop_levels", {})
	hero_owned = d.get("hero_owned", [])
	hero_levels = d.get("hero_levels", {})
	tower_levels = d.get("tower_levels", {})
	placed_towers = d.get("placed_towers", [])
	gold_rate = float(d.get("gold_rate", 0))
	last_seen = float(d.get("last_seen", now()))
	tutorial_step = int(d.get("tutorial_step", 0))
	troop_offer = d.get("troop_offer", [])
	tower_unlocked = d.get("tower_unlocked", [])
	tower_slots_bought = int(d.get("tower_slots_bought", 0))
	boost_until = float(d.get("boost_until", 0))
	bought_once = d.get("bought_once", [])
	if d.has("owned_troops"):
		owned_troops = d.owned_troops
	else:
		_migrate_v02()
	_apply_offline()


## Saves from 0.1/0.2 unlocked troops, heroes and towers by map: keep what the player had.
func _migrate_v02() -> void:
	var old_troop_maps := [1, 1, 3, 5, 8, 12, 16, 21, 26, 31]
	owned_troops = []
	for i in B.troops.size():
		if best_map >= old_troop_maps[i] or troop_levels.has(B.troops[i].id):
			owned_troops.append(B.troops[i].id)
	for p in placed_towers:
		if not tower_unlocked.has(p.id):
			tower_unlocked.append(p.id)
	for id in tower_levels:
		if not tower_unlocked.has(id):
			tower_unlocked.append(id)
	var old_slots := mini(9, 3 + int((map - 1) / 10))
	tower_slots_bought = clampi(old_slots - int(B.start_tower_slots), 0, B.diamonds.tower_slots.size())


func _apply_offline() -> void:
	var elapsed := now() - last_seen
	if elapsed > 60.0:
		pending_offline += compute_offline(elapsed)
	last_seen = now()
	changed.emit()


func _new_game() -> void:
	gold = 20.0
	diamonds = int(B.diamonds.start)
	map = 1
	best_map = 1
	troop_levels = {}
	owned_troops = B.start_troops.duplicate()
	troop_offer = []
	hero_owned = []
	hero_levels = {}
	tower_levels = {}
	tower_unlocked = []
	tower_slots_bought = 0
	placed_towers = []
	boost_until = 0.0
	bought_once = []
	gold_rate = 0.0
	tutorial_step = 0
	pending_offline = 0.0
	last_seen = now()


func reset() -> void:
	_new_game()
	save_game()
	changed.emit()


## Short number format: 1.2K, 3.4M, 5.6B, 7.8T ...
static func fmt(v: float) -> String:
	var units := ["", "K", "M", "B", "T", "aa", "ab", "ac", "ad", "ae"]
	var i := 0
	while abs(v) >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	if i == 0:
		return str(int(v))
	return ("%.2f" % v) + units[i]
