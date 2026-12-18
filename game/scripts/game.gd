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
var hero_owned: Array = []
var hero_levels: Dictionary = {}
var tower_levels: Dictionary = {}
var placed_towers: Array = []   # [{id, x, y}]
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

func troop_unlocked(t: Dictionary) -> bool:
	return best_map >= int(t.unlock_map)


func unlocked_troop_ids() -> Array:
	var out: Array = []
	for t in B.troops:
		if troop_unlocked(t):
			out.append(t.id)
	return out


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

func hero_cost(h: Dictionary) -> float:
	if not hero_owned.has(h.id):
		return float(h.cost)
	return float(h.cost) * pow(B.upgrade.cost_growth, int(hero_levels.get(h.id, 0)) + 1)


func buy_hero(h: Dictionary) -> bool:
	var c := hero_cost(h)
	if gold < c or best_map < int(h.unlock_map):
		return false
	gold -= c
	if hero_owned.has(h.id):
		hero_levels[h.id] = int(hero_levels.get(h.id, 0)) + 1
	else:
		hero_owned.append(h.id)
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


## Tower slots grow by one per level: 3 at level 1, up to 9.
func tower_slots() -> int:
	return min(int(B.max_tower_slots), int(B.max_towers) + int(B.tower_slots_per_level) * (level() - 1))


func can_place_tower(t: Dictionary) -> bool:
	return placed_towers.size() < tower_slots() and best_map >= int(t.unlock_map) and gold >= tower_place_cost(t)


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


func earn(amount: float, dt: float) -> void:
	gold += amount
	if dt > 0:
		gold_rate = lerp(gold_rate, amount / dt, clampf(dt / 30.0, 0.0, 1.0))


func map_cleared() -> void:
	map += 1
	best_map = max(best_map, map)
	if (map - 1) % 10 == 0:
		diamonds += 10  # fixed: never scaled by level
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
		"troop_levels": troop_levels, "hero_owned": hero_owned, "hero_levels": hero_levels,
		"tower_levels": tower_levels, "placed_towers": placed_towers,
		"gold_rate": gold_rate, "last_seen": last_seen, "tutorial_step": tutorial_step,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		gold = 20.0
		last_seen = now()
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
	_apply_offline()


func _apply_offline() -> void:
	var elapsed := now() - last_seen
	if elapsed > 60.0:
		pending_offline += compute_offline(elapsed)
	last_seen = now()
	changed.emit()


func reset() -> void:
	gold = 20.0
	diamonds = 0
	map = 1
	best_map = 1
	troop_levels = {}
	hero_owned = []
	hero_levels = {}
	tower_levels = {}
	placed_towers = []
	gold_rate = 0.0
	tutorial_step = 0
	pending_offline = 0.0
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
