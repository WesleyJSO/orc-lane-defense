class_name BattleSim
extends RefCounted
## Pure battle logic (no drawing), so tests and the balance sim can run it headless.
## Ground plane in S units: x across 0..W, y along 0 (top, orc side) .. H (bottom, player base).

const CELL := 2.0

var B: Dictionary            # balance.json
var W := 18.0
var H := 36.0
var rows: Array = []         # per row [lo, hi): low ground (walkable) span

var units: Array = []        # Dictionaries, see _make_unit
var towers: Array = []       # placed towers (random spots on high ground each map)
var tower_defs: Array = []   # selected tower defs, placed by start_map
var map_index := 1           # 1-based map number
var kill_target := 100       # orcs to defeat to clear the map
var spawned := 0             # orcs spawned so far this map
var escaped := 0             # orcs that reached the base (they are replaced)
var spawn_timer := 0.0
var end_reason := ""         # "kills" or "top" when cleared
var base_hp := 20
var state := "idle"          # idle, running, cleared, failed
var gold_earned := 0.0       # gold produced since last take_gold()
var kills := 0

# Provided by Game: troop levels, unlocked troop ids, heroes, attack multiplier.
var troop_levels: Dictionary = {}
var unlocked_troops: Array = []
var heroes: Array = []       # hero defs owned
var hero_levels: Dictionary = {}
var tower_levels: Dictionary = {}
var troop_ranks: Dictionary = {}
var army_bonus := 0.0  # +damage/+life for all troops from levels of heroes/towers in battle  # diamond ranks per troop (0..50), see gem_bonus
var gold_mult := 1.0

# Castle event (balance.events.castle + the event type's settings): no troops; event towers on the
# wall pads and event heroes at the gate hold off endless orcs. Every orcs_per_level kills the castle
# level goes up (stronger orcs, more gold). Orcs that reach the wall hit the gate; at 0 the level is lost.
var mode := ""               # "" = main lane, "castle" = event
var cc: Dictionary = {}      # castle settings merged with the event type's
var gate_hp := 0.0
var gate_max := 1.0
var tower_bonus := 0.0       # castle: +damage for towers (Keystone upgrades, veteran bonus)
var hero_bonus := 0.0        # castle: +damage and life for heroes
var tower_pads: Array = []   # castle: pad index for each tower_defs entry

var _grid: Dictionary = {}
var _next_id := 0
var _spawn_acc: Dictionary = {}
var _hero_dead: Dictionary = {}  # id -> respawn time left
var _rng := RandomNumberGenerator.new()


func _init(balance: Dictionary, seed_value: int = 0) -> void:
	B = balance
	W = B.lane.w
	H = B.lane.h
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_build_terrain()


func _build_terrain() -> void:
	rows.clear()
	var wi := int(W)
	for y in int(H):
		if y < 3:
			rows.append([1, wi - 1])
		elif y >= B.lane.base_row:
			rows.append([3, wi - 3])
		else:
			var mid := 1 if (y > 12 and y < 20) else 0
			var a := int(round(4.5 + 2.0 * sin(y / 4.2) + mid))
			var b := int(round(W - 4.5 - 2.0 * sin(y / 3.6 + 1.3) - mid))
			a = max(1, a)
			rows.append([a, min(wi - 1, max(a + 8, b))])


func row(y: float) -> Array:
	return rows[clampi(int(floor(y)), 0, int(H) - 1)]


func is_high(x: float, y: float) -> bool:
	if y < 0 or y >= H or x < 0 or x >= W:
		return true
	var r := row(y)
	return x < r[0] or x >= r[1]


func tower_fits(x: float, y: float, rad: float) -> bool:
	for d in [Vector2(0, 0), Vector2(rad, 0), Vector2(-rad, 0), Vector2(0, rad), Vector2(0, -rad * 0.99)]:
		if not is_high(x + d.x, y + d.y):
			return false
	for t in towers:
		if Vector2(t.x, t.y).distance_to(Vector2(x, y)) < t.r + rad:
			return false
	return true


# ---------- scaling ----------

func level_of_map(m: int) -> int:
	return int((m - 1) / 10) + 1


## Orc stats multiplier; progress 0..1 through the map makes later orcs a bit stronger.
func orc_strength(m: int, progress: float = 0.0) -> float:
	if mode == "castle":
		return pow(float(cc.strength_growth), m - 1) * float(cc.get("hp_mult", 1.0))
	var s: Dictionary = B.scaling
	return pow(float(s.map_strength), m - 1) * (1.0 + float(s.progress_strength) * progress)


func orc_gold_mult(m: int) -> float:
	if mode == "castle":
		return pow(float(cc.gold_growth), m - 1) * float(cc.get("gold_mult", 1.0))
	var s: Dictionary = B.scaling
	return pow(float(s.map_gold), m - 1)


## Orcs to defeat on map m.
func kill_target_for(m: int) -> int:
	if mode == "castle":
		return int(round(float(cc.orcs_per_level) * float(cc.get("count_mult", 1.0))))
	var o: Dictionary = B.map_orcs
	return int(o.base + o.per_map * ((m - 1) % 10) + o.per_level * (level_of_map(m) - 1))


## Army bonus from the summed levels of the heroes and towers in battle.
static func army_bonus_for(B_: Dictionary, total_levels: int) -> float:
	return float(B_.prestige.army_per_level) * total_levels


## Hero / tower stat multiplier from reset-point levels.
static func squad_mult(B_: Dictionary, lv: int) -> float:
	return 1.0 + float(B_.prestige.squad_per_level) * lv


## Seconds between orcs: gentle on the first maps, denser from map 8 on.
func spawn_interval_for(m: int) -> float:
	if mode == "castle":
		return float(cc.spawn_s) * float(cc.get("spawn_mult", 1.0))
	var o: Dictionary = B.orc_spawn
	return max(float(o.min), float(o.start) - float(o.per_map) * (m - 1))


## Troop stats multiplier: +stat_per_level each level, and every milestone_every levels
## a fixed +milestone_bonus jump (compounding) to keep up with stronger orcs.
static func troop_mult_for(B_: Dictionary, lvl: int) -> float:
	var u: Dictionary = B_.upgrade
	return (1.0 + u.stat_per_level * lvl) * pow(1.0 + float(u.milestone_bonus), int(lvl / int(u.milestone_every)))


func troop_mult(id: String) -> float:
	return troop_mult_for(B, int(troop_levels.get(id, 0)))


## Sum of attack per second of all troops on the lane; heroes and towers take a share of it.
func army_attack() -> float:
	var total := 0.0
	for u in units:
		if u.team == 1 and not u.hero:
			total += u.atk / u.cd
	return total


# ---------- lifecycle ----------

func start_map(m: int) -> void:
	map_index = m
	units.clear()
	_hero_dead.clear()
	kills = 0
	spawned = 0
	escaped = 0
	spawn_timer = 1.5
	end_reason = ""
	kill_target = kill_target_for(m)
	base_hp = int(B.base_hp)
	state = "running"
	for h in heroes:
		_spawn_hero(h)
	place_towers()


## Castle stat multiplier for an event tower or hero level: linear per level, and a fixed jump
## every milestone_every levels (like troops).
static func castle_mult(c: Dictionary, lv: int) -> float:
	return (1.0 + float(c.stat_per_level) * lv) * pow(1.0 + float(c.milestone_bonus), int(lv / int(c.milestone_every)))


## Start (or restart) the castle at `level`. Set heroes, tower_defs, tower_pads, the levels and
## the bonuses first.
func start_castle(cfg: Dictionary, level: int) -> void:
	mode = "castle"
	cc = cfg
	unlocked_troops = []
	start_map(maxi(1, level))
	gate_max = float(cc.gate_hp) * pow(float(cc.gate_growth), map_index - 1) * (1.0 + float(cc.get("gate_bonus", 0.0)))
	gate_hp = gate_max


## Castle: towers built or levels bought while it runs.
func castle_refresh() -> void:
	place_towers()
	for u in units:
		if u.team == 1 and u.hero:
			var m := castle_mult(cc, int(hero_levels.get(u.def.id, 0))) * (1.0 + hero_bonus)
			var frac: float = u.hp / maxf(1.0, u.maxhp)
			u.maxhp = float(u.def.hp) * m
			u.hp = u.maxhp * frac
			u.atk = float(u.def.atk) * m
	var have := {}
	for u in units:
		if u.team == 1 and u.hero:
			have[u.def.id] = true
	for h in heroes:
		if not have.has(h.id) and not _hero_dead.has(h.id):
			_spawn_hero(h)


func _castle_level_up() -> void:
	gold_earned += float(B.map_clear_gold) * float(cc.level_gold) * orc_gold_mult(map_index) * gold_mult
	map_index += 1
	kills = 0
	spawned = orcs_alive()  # orcs still on the road count toward the next level
	kill_target = kill_target_for(map_index)
	var old := gate_max
	gate_max = float(cc.gate_hp) * pow(float(cc.gate_growth), map_index - 1) * (1.0 + float(cc.get("gate_bonus", 0.0)))
	gate_hp = minf(gate_max, gate_hp * gate_max / old + gate_max * float(cc.gate_heal))


## Put the selected towers on random free high-ground spots of the battle zone
## (castle: on their wall pads).
func place_towers() -> void:
	towers.clear()
	if mode == "castle":
		for i in tower_defs.size():
			var d: Dictionary = tower_defs[i]
			var pad: Array = cc.pads[int(tower_pads[i]) if i < tower_pads.size() else i]
			towers.append({"def": d, "x": float(pad[0]), "y": float(pad[1]), "r": float(d.r) * 0.8, "t": 0.0, "tg": null})
		return
	for d in tower_defs:
		var rad := float(d.r) * 0.9
		var spots: Array = []
		for y in range(6, int(B.lane.base_row) - 1):
			for x in int(W):
				if tower_fits(x + 0.5, y + 0.5, rad):
					spots.append(Vector2(x + 0.5, y + 0.5))
		if spots.is_empty():
			continue
		var p: Vector2 = spots[_rng.randi() % spots.size()]
		towers.append({"def": d, "x": p.x, "y": p.y, "r": float(d.r), "t": 0.0, "tg": null})


func take_gold() -> float:
	var g := gold_earned
	gold_earned = 0.0
	return g


func _make_unit(def: Dictionary, team: int, x: float, y: float, mult: float) -> Dictionary:
	_next_id += 1
	return {
		"id": _next_id, "def": def, "team": team, "x": x, "y": y,
		"hp": def.hp * mult, "maxhp": def.hp * mult, "atk": def.atk * mult,
		"cd": float(def.cd), "t": _rng.randf() * float(def.cd),
		"spd": float(def.speed), "r": float(def.r), "range": float(def.range),
		"hero": false, "tg": null, "haste": 0.0, "slow": 0.0, "shield": 0.0, "area": 0.0,
	}


## Units per second for one troop type: upgrades raise it (the game's "speed" comes from upgrades).
func troop_rate(id: String) -> float:
	return float(_troop_def(id).rate) * (1.0 + B.upgrade.rate_per_level * float(troop_levels.get(id, 0)))


func _spawn_troop(id: String) -> void:
	var def: Dictionary = _troop_def(id)
	var sy := H - 4.5 + _rng.randf() * 1.5
	var r := row(sy)
	var u := _make_unit(def, 1, r[0] + 0.5 + _rng.randf() * (r[1] - r[0] - 1), sy, troop_mult(def.id))
	var g := gem_bonus(B, int(troop_ranks.get(id, 0)))
	u.atk *= (1.0 + g.atk) * (1.0 + army_bonus)
	u.hp *= (1.0 + g.hp) * (1.0 + army_bonus)
	u.maxhp = u.hp
	u.spd *= 1.0 + g.speed
	u.cd /= 1.0 + g.atk_speed
	u.area = g.area
	units.append(u)


## Bonuses from diamond ranks: rank k raises stats[(k-1) % n] by its step
## (damage, life, move speed, attack speed, damage area in S).
## Diamond price of the next troop rank (rank r -> r+1).
static func rank_price(B_: Dictionary, r: int) -> int:
	return int(ceil(float(B_.gem_upgrade.cost_base) * pow(float(B_.gem_upgrade.cost_growth), r)))


## Reset-point price of a hero/tower level (lvl -> lvl+1): tier * cost_per_tier * (lvl+1)^level_pow.
static func squad_level_price(B_: Dictionary, tier: int, lvl: int) -> int:
	var p: Dictionary = B_.prestige
	return int(ceil(tier * float(p.cost_per_tier) * pow(lvl + 1, float(p.get("level_pow", 1.0)))))


static func gem_bonus(B_: Dictionary, rank: int) -> Dictionary:
	var out := {"atk": 0.0, "hp": 0.0, "speed": 0.0, "atk_speed": 0.0, "area": 0.0}
	var st: Array = B_.gem_upgrade.stats
	for k in rank:
		var e: Array = st[k % st.size()]
		out[e[0]] += float(e[1])
	return out


func _spawn_hero(def: Dictionary) -> void:
	var lv := float(hero_levels.get(def.id, 0))
	if mode == "castle":
		var hm := castle_mult(cc, int(lv)) * (1.0 + hero_bonus)
		var hu := _make_unit(def, 1, W / 2 + _rng.randf_range(-2, 2), float(cc.hero_row), hm)
		hu.hero = true
		hu.share = 0.0
		hu.home_x = hu.x
		units.append(hu)
		return
	var u := _make_unit(def, 1, W / 2 + _rng.randf_range(-2, 2), float(B.lane.hero_row), squad_mult(B, int(lv)))
	u.hero = true
	u.share = def.share * (1.0 + float(B.prestige.share_per_level) * lv)
	u.spd = max(u.spd, float(B.get("hero_min_speed", 2.4)))  # heroes walk at the head of the army
	units.append(u)


func _spawn_orc() -> void:
	var def: Dictionary
	var boss_now := spawned - escaped == kill_target - 1
	if mode == "castle" and cc.get("boss", false) and boss_now:
		def = _orc_def("warboss").duplicate()
		def["hp"] = float(def.hp) * float(cc.boss_hp)
	elif mode != "castle" and map_index % 10 == 0 and boss_now:
		def = _orc_def("warboss")
	else:
		var pool: Array = []
		var total := 0.0
		for o in B.orcs:
			if o.weight > 0 and map_index >= o.from_map and (mode != "castle" or o.id != "warboss"):
				pool.append(o)
				total += o.weight
		var pick := _rng.randf() * total
		def = pool[0]
		for o in pool:
			pick -= o.weight
			if pick <= 0:
				def = o
				break
	var sy := -_rng.randf() * 1.5
	var r := row(0)
	var u := _make_unit(def, -1, r[0] + 0.5 + _rng.randf() * (r[1] - r[0] - 1), sy, orc_strength(map_index, progress()))
	u.gold = def.gold * orc_gold_mult(map_index)
	units.append(u)


func _troop_def(id: String) -> Dictionary:
	for t in B.troops:
		if t.id == id:
			return t
	return B.troops[0]


func _orc_def(id: String) -> Dictionary:
	for o in B.orcs:
		if o.id == id:
			return o
	return B.orcs[0]


## 0..1 share of the kill target defeated.
func progress() -> float:
	return clampf(float(kills) / max(1, kill_target), 0.0, 1.0)


## Troops (not heroes) currently on the lane.
func troops_alive() -> int:
	var n := 0
	for u in units:
		if u.team > 0 and not u.hero:
			n += 1
	return n


func orcs_alive() -> int:
	var n := 0
	for u in units:
		if u.team < 0:
			n += 1
	return n


# ---------- step ----------

func step(dt: float) -> void:
	if state != "running":
		return
	_spawn_orcs(dt)
	var troops := units.size() - orcs_alive()
	for id in unlocked_troops:
		_spawn_acc[id] = float(_spawn_acc.get(id, 0.0)) + troop_rate(id) * dt
		while _spawn_acc[id] >= 1.0:
			_spawn_acc[id] -= 1.0
			if troops < int(B.max_troops):
				_spawn_troop(id)
				troops += 1
	for id in _hero_dead.keys():
		_hero_dead[id] -= dt
		if _hero_dead[id] <= 0:
			_hero_dead.erase(id)
			for h in heroes:
				if h.id == id:
					_spawn_hero(h)
	for u in units:
		u.px = u.x
		u.py = u.y
	_build_grid()
	var army := army_attack()
	_auras()
	_towers(dt, army)
	for u in units:
		_act(u, dt, army)
	for u in units:
		_separate(u)
	for u in units:
		_clamp(u)
		if dt > 0 and u.has("px"):
			u.vx = (u.x - u.px) / dt
			u.vy = (u.y - u.py) / dt
	_cleanup()


## Orcs keep coming until the kill target is reached (escaped orcs are replaced).
## While fewer than min_alive are on the lane they spawn in a fast burst, so the army must
## really overpower them to reach the top.
func _spawn_orcs(dt: float) -> void:
	spawn_timer -= dt
	if spawn_timer > 0:
		return
	var alive := orcs_alive()
	# keep a wall of orcs: spawn in a fast burst while few are alive
	spawn_timer = float(B.orc_burst_interval) if alive < int(B.map_orcs.min_alive) and mode == "" else spawn_interval_for(map_index)
	var cap := int(cc.max_alive) if mode == "castle" else int(B.map_orcs.max_alive)
	if spawned - escaped < kill_target and alive < cap:
		_spawn_orc()
		spawned += 1


func _clear(reason: String) -> void:
	state = "cleared"
	end_reason = reason
	gold_earned += B.map_clear_gold * orc_gold_mult(map_index) * gold_mult


func _build_grid() -> void:
	_grid.clear()
	for u in units:
		var k := Vector2i(int(floor(u.x / CELL)), int(floor(u.y / CELL)))
		if not _grid.has(k):
			_grid[k] = []
		_grid[k].append(u)


func _near(x: float, y: float, rad: float) -> Array:
	var out: Array = []
	for i in range(int(floor((x - rad) / CELL)), int(floor((x + rad) / CELL)) + 1):
		for j in range(int(floor((y - rad) / CELL)), int(floor((y + rad) / CELL)) + 1):
			var k := Vector2i(i, j)
			if _grid.has(k):
				out.append_array(_grid[k])
	return out


func _find_target(x: float, y: float, team: int, reach_extra: float, rng_: float) -> Variant:
	var best: Variant = null
	var bd := 1e9
	for o in _near(x, y, rng_ + reach_extra + 1.5):
		if o.team == team or o.hp <= 0:
			continue
		var d := Vector2(o.x - x, o.y - y).length()
		if d <= rng_ + reach_extra + o.r and d < bd:
			bd = d
			best = o
	return best


func _act(u: Dictionary, dt: float, army: float) -> void:
	var def: Dictionary = u.def
	if mode == "castle":
		_castle_act(u, dt)
		return
	if def.role == "s":
		_support(u, dt)
		if u.team == 1:
			# support heroes keep walking with the army, stopping only when orcs are in reach
			var near: Variant = _find_target(u.x, u.y, u.team, u.r, u.range * 0.6)
			if near == null:
				u.y -= u.spd * dt * (1.0 - u.slow)
		return
	var tg: Variant = _find_target(u.x, u.y, u.team, u.r, u.range)
	u.tg = tg
	if tg != null:
		u.t -= dt * (1.0 + u.haste)
		if u.t <= 0:
			u.t = u.cd
			var dmg: float = u.atk
			if u.hero:
				dmg += u.share * army
			_hit(tg, dmg, max(float(def.get("splash", 0.0)), float(u.get("area", 0.0))), u.team, int(def.get("chain", 0)))
	else:
		u.y -= u.team * u.spd * dt * (1.0 - u.slow)


## Keep a unit inside the low ground of its current row.
func _clamp(u: Dictionary) -> void:
	var r := row(u.y)
	var m: float = min(u.r, (r[1] - r[0]) / 2.0 - 0.05)
	u.x = clampf(u.x, r[0] + m, r[1] - m)


func _front_ahead(u: Dictionary) -> bool:
	# support heroes stop when an ally melee line is just ahead of them
	for o in _near(u.x, u.y - 2.0, 2.0):
		if o.team == 1 and not is_same(o, u) and o.y < u.y - 0.5:
			return true
	return false


## Aura powers, recomputed every step before anyone acts:
## haste (allies attack faster), shield (allies take less damage), slow (orcs move slower).
func _auras() -> void:
	for u in units:
		u.haste = 0.0
		u.slow = 0.0
		u.shield = 0.0
	var sources: Array = []
	for u in units:
		if u.team == 1 and u.def.role == "s":
			sources.append(u)
	sources.append_array(towers)
	for s in sources:
		var def: Dictionary = s.def
		var rad: float = float(def.range)
		for o in _near(s.x, s.y, rad):
			if Vector2(o.x - s.x, o.y - s.y).length() > rad:
				continue
			if o.team == 1:
				o.haste = max(o.haste, float(def.get("haste", 0.0)))
				o.shield = max(o.shield, float(def.get("shield", 0.0)))
			else:
				o.slow = max(o.slow, float(def.get("slow", 0.0)))


## Castle: heroes guard the gate (chase orcs that come near, then walk back); orcs march down
## and hit heroes in reach, or the gate once they reach the wall.
func _castle_act(u: Dictionary, dt: float) -> void:
	var def: Dictionary = u.def
	if u.team == 1 and def.role == "s":
		_support(u, dt)
		_walk_to(u, float(u.home_x), float(cc.hero_row) + 0.8, dt)
		return
	var tg: Variant = _find_target(u.x, u.y, u.team, u.r, u.range)
	u.tg = tg
	if tg != null:
		u.t -= dt * (1.0 + u.haste)
		if u.t <= 0:
			u.t = u.cd
			_hit(tg, u.atk, max(float(def.get("splash", 0.0)), float(u.get("area", 0.0))), u.team, int(def.get("chain", 0)))
		return
	if u.team == 1:
		var near: Variant = _find_target(u.x, u.y, u.team, u.r, float(cc.guard_range))
		if near != null and float(near.y) > float(cc.hero_row) - float(cc.guard_range):
			_walk_to(u, float(near.x), float(near.y), dt)
		else:
			_walk_to(u, float(u.home_x), float(cc.hero_row), dt)
		return
	if u.y >= float(cc.gate_y) - float(u.range):
		u.t -= dt
		if u.t <= 0:
			u.t = u.cd
			gate_hp -= u.atk
		return
	u.y += u.spd * dt * (1.0 - u.slow)


func _walk_to(u: Dictionary, x: float, y: float, dt: float) -> void:
	var d := Vector2(x - u.x, y - u.y)
	if d.length() < 0.2:
		return
	var v := d.normalized() * minf(d.length(), u.spd * dt)
	u.x += v.x
	u.y += v.y


func _support(u: Dictionary, dt: float) -> void:
	u.t -= dt
	if u.t > 0:
		return
	u.t = u.cd
	if mode == "castle":
		gate_hp = minf(gate_max, gate_hp + gate_max * float(u.def.get("heal", 0.0)) * float(cc.gate_heal_share))
	for o in _near(u.x, u.y, u.range):
		if o.team == u.team and Vector2(o.x - u.x, o.y - u.y).length() <= u.range:
			o.hp = min(o.maxhp, o.hp + o.maxhp * float(u.def.get("heal", 0.0)))


func _hit(tg: Dictionary, dmg: float, splash: float, team: int, chain: int = 0) -> void:
	if splash <= 0:
		tg.hp -= dmg * (1.0 - tg.shield)
	else:
		for o in _near(tg.x, tg.y, splash):
			if o.team != team and Vector2(o.x - tg.x, o.y - tg.y).length() <= splash + o.r:
				o.hp -= dmg * (1.0 - o.shield)
	# chain: jump to the nearest other enemies within 2.5 S
	var hit := {tg.id: true}
	var cur: Dictionary = tg
	for i in chain:
		var best: Variant = null
		var bd := 2.5
		for o in _near(cur.x, cur.y, 2.5):
			if o.team == team or hit.has(o.id) or o.hp <= 0:
				continue
			var d := Vector2(o.x - cur.x, o.y - cur.y).length()
			if d < bd:
				bd = d
				best = o
		if best == null:
			break
		best.hp -= dmg * 0.7
		hit[best.id] = true
		cur = best


func _towers(dt: float, army: float) -> void:
	for t in towers:
		var def: Dictionary = t.def
		if def.role == "s" and def.atk <= 0:
			continue  # pure aura tower (handled in _auras)
		var tg: Variant = _find_target(t.x, t.y, 1, 0.0, def.range)
		t.tg = tg
		if tg == null:
			continue
		t.t -= dt
		if t.t <= 0:
			t.t = def.cd
			var lv := float(tower_levels.get(def.id, 0))
			var dmg: float = def.atk * squad_mult(B, int(lv)) + def.share * (1.0 + float(B.prestige.share_per_level) * lv) * army
			if mode == "castle":
				dmg = float(def.atk) * float(cc.tower_atk) * castle_mult(cc, int(lv)) * (1.0 + tower_bonus)
			_hit(tg, dmg, float(def.get("splash", 0.0)), 1, int(def.get("chain", 0)))


func _separate(e: Dictionary) -> void:
	for o in _near(e.x, e.y, 1.5):
		if is_same(o, e):
			continue
		var dx: float = o.x - e.x
		var dy: float = o.y - e.y
		var d: float = max(0.01, sqrt(dx * dx + dy * dy))
		var same: bool = o.team == e.team
		var ov: float = (e.r + o.r) * (0.7 if same else 1.0) - d
		if ov <= 0:
			continue
		var me: float = e.r * e.r
		var mo: float = o.r * o.r
		if same and e.hero != o.hero:
			# heroes push through their own troops instead of getting stuck behind them
			if e.hero:
				me = 1e6
			else:
				mo = 1e6
		var k: float = (0.5 if same else 1.0) * ov / (me + mo) / d
		e.x -= dx * k * mo
		e.y -= dy * k * mo
		o.x += dx * k * me
		o.y += dy * k * me


func _cleanup() -> void:
	var keep: Array = []
	for u in units:
		if u.hp <= 0:
			if u.team < 0:
				kills += 1
				gold_earned += u.gold * gold_mult
			elif u.hero:
				_hero_dead[u.def.id] = float(u.def.respawn)
			continue
		if mode == "castle":
			keep.append(u)
			continue
		if u.team < 0 and u.y > H - 1.0:
			base_hp -= 1
			escaped += 1
			continue
		if u.team > 0 and not u.hero and u.y < 0.5 and state == "running":
			_clear("top")  # a troop reached the top of the lane
		keep.append(u)
	units = keep
	if mode == "castle":
		if gate_hp <= 0.0:
			state = "failed"
		elif kills >= kill_target:
			_castle_level_up()
		return
	if base_hp <= 0:
		state = "failed"
	elif state == "running" and kills >= kill_target:
		_clear("kills")
