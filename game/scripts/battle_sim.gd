class_name BattleSim
extends RefCounted
## Pure battle logic (no drawing), so tests and the balance sim can run it headless.
## Ground plane in S units: x across 0..W, y along 0 (top, orc side) .. H (bottom, player base).

const CELL := 2.0
var _army_atk := 0.0         # the army's attack per second this step (support heroes' bolts)
const NUDGE := 0.12         # S a wall may push a unit in one step
const LOOK_EVERY := 0.25    # s between looks for someone to attack
const STEP := 1.0 / 30.0    # s of battle worked out at once (advance)
const MAX_WAIT := 0.1       # s of real time one frame may catch up; what a slow phone can't do is dropped
const BUSY := 0.6           # share of a frame's time the steps may take before the rest waits for the next one
const SEE_EVERY := 0.1      # s a unit keeps its target, or its "nobody in reach", before it looks again
const KEEP := 0.7           # another orc on its road must be this much closer before a unit turns to that one
const GO_EVERY := 0.4       # s between decisions how to get to an orc (maps with several roads)
const BESIDE := 2.0         # S: this close, a unit also goes for an orc of another road, if no wall is between
const BACK := 1.0           # S an orc behind a wall must be past a unit before the unit turns back for it
const HOME_GAP := 2.2       # S between the places where the event heroes wait
const TURN_WAIT := 0.25     # s an event hero stands before it turns around for another orc or goes home
const HOLD_GROUND := 16.0   # a unit that fights is that much harder to push: who walks up from behind gives way
# Units of one side keep apart and walk side by side over the whole road (Wesley, 2026-12-28)
const SPACE := 0.8          # room between two of them, as a share of their drawn width: the rest may overlap
const PUSH := 0.12          # S at most that a crowd pushes a unit in one step
const LANE_EDGE := 0.1      # share of the road's width that stays free at each side
const LANE_LOOK := 6        # S from the way of the road to each side that count as road: wide places fill up
const WALL_COST := 2.0      # a step beside a wall counts that much more when the way of the road is worked out
const WALL_FAR := 4.0       # S from the wall where that ends
const LANE_FAR := 4.0       # S: an orc further ahead is reached along the own lane, not in a straight line
const STUCK := 0.2          # s a unit walks against others before it looks for a way around them
const DODGE := 0.5          # s it then walks sideways
const QUEUE := 0.3          # s it stands instead, when both sides are full
const LEAP := 1.5           # S in one step: a jump, not a walk (no places in between are shown)

var B: Dictionary            # balance.json
var W := 18.0
var H := 36.0
var rows: Array = []         # per row [lo, hi): low ground (walkable) span

# Paths and orc gates of the 90 maps (data/layouts.json, ten for each of the nine places).
# Every route runs from an orc gate to the base; units follow its flow field (_flow).
const LANE := -2             # force_layout: the plain single lane, for tests
var layout: Dictionary = {}  # {} = the single lane above
var force_layout := -1       # development: always use this one of layouts(), or LANE
var places: Array = Looks.ORDER   # the nine places in the order of this run, ten maps each (Game.places)
var routes: Array = []       # layout.routes
var gates_taken: Array = []  # per gate: a troop reached it, no more orcs come out
var runs: Array = []         # [y, x0, x1): low-ground spans, for drawing
var _low := PackedByteArray()     # per tile: 1 = low ground
var _edge := PackedByteArray()    # per tile: 1 = high ground next to it
var _fork := PackedByteArray()    # per tile: 1 = troops may change route here
var _sides: Array = []            # per route and direction: S of road to the left and right of each tile (_lane)
var _beside: Array = []           # per route: like _on, but extra ground only counts for the closest road
var _gate_far: Array = []         # per route: way from each tile to its orc gate
var _dist := PackedFloat32Array() # what _flow_field worked out last
var _side_orcs: Array = []        # per route: the orcs that stand on it now (main game with several roads)
var _on: Array = []               # per route: 1 = the tile belongs to it
var _flow: Array = []             # per route: [troop directions, orc directions] per tile
var _paths := {}                  # goal tile -> steps to it from every low tile (_path_to)
var _links: Array = []            # per tile: the low tiles one step away
var _path_due := true             # one new path a step: many at once would make the picture stop
var _enemy_power: Array = []      # per route: summed power of its orcs
var _own_power: Array = []        # per route: summed power of its troops and heroes

var units: Array = []        # Dictionaries, see _make_unit
var covered: Array[Rect2] = []  # field places behind the buttons of the screen (S): no tower goes there
var towers: Array = []       # placed towers (random spots on high ground each map)
var tower_defs: Array = []   # selected tower defs, placed by start_map
var map_index := 1           # 1-based map number
var kill_target := 100       # orcs to defeat to clear the map
var spawned := 0             # orcs spawned so far this map
var escaped := 0             # orcs that reached the base (they are replaced)
var spawn_timer := 0.0
var _orc_part := 0.0         # part of an extra orc owed by the advance zones (_zone_bonus)
static var _waits := {}        # _wait: seconds asked for -> seconds it takes
var end_reason := ""         # "kills" or "top" when cleared
var base_hp := 20.0
var field: Dictionary = {}     # w, h, base_row, hero_row, walk: balance.lane, or the castle's own
var state := "idle"          # idle, running, cleared, failed
var gold_earned := 0.0       # gold produced since last take_gold()
var kills := 0
var level_gold := 0.0        # gold of the orcs defeated in this map or event level
var win_gold := 0.0          # victory gold not in gold_earned (bonus, orcs left alive): see take_win()
var win_shown := 0.0         # all the gold the win itself brings: the number on the win band

# Provided by Game: troop levels, unlocked troop ids, heroes, attack multiplier.
var troop_levels: Dictionary = {}
var unlocked_troops: Array = []
var heroes: Array = []       # hero defs owned
var hero_levels: Dictionary = {}
var tower_levels: Dictionary = {}
var troop_ranks: Dictionary = {}
var army_bonus := 0.0  # +damage/+life for all troops from levels of heroes/towers in battle  # diamond ranks per troop (0..50), see gem_bonus
var gold_mult := 1.0
var hero_stars: Dictionary = {}  # stars per hero id (HeroPowers)
var tower_stars: Dictionary = {} # stars per tower id (TowerPowers)
var tower_owned := 0.0       # main game: +damage for every tower from the towers owned (HeroPowers.tower_owned)
var glory_up := {}            # Glory upgrades of the main game: {atk, hp, rate, heroes, walls} as fractions (0.1 = +10%)
var army_hp_bonus := 0.0     # extra troop life from star passives (Warden)
var banners: Array = []      # Warden banners: {x, y, t, r, buff, heal}
var zones: Array = []        # what tower abilities leave on the road for a while, see TowerPowers
var froze := false           # Oracle star 5 used this map
var revived := false         # Chaplain star 5 used this map
var reborn := ""             # the hero it brought back, until it walks in (drawing only)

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
var hunt: Dictionary = {}    # Warlord Hunt (cc.hunt): the boss and its fight, see HuntBattle
var camp: Dictionary = {}    # Horde Night (cc.camp): light, torches and Great Flame, see camp.gd; {} = none

# Log for BattleFx: shots, lightning jumps, deaths. Only filled while a view reads it; never changes the battle.
const FX_MAX := 160
var fx_on := false
var fx: Array = []
var _grid: Dictionary = {}
var _of_team: Array = [{}, {}]   # the same grid with only the orcs, only the player's units
var _due := 0.0              # s of battle not worked out yet
var _between := false        # units stand at their shown places, the real ones are in tx, ty
var step_ms := 0.0           # ms one step takes on this phone, smoothed (the counter of test builds)
var lag := 0.0               # s the picture is behind the last step (drawing only: clocks of a blow, rings)
var _next_id := 0
var _spawn_acc: Dictionary = {}
var _hero_dead: Dictionary = {}  # id -> respawn time left
var _rng := RandomNumberGenerator.new()


func _init(balance: Dictionary, seed_value: int = 0) -> void:
	B = balance
	_use_field(B.lane)
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_build_terrain()


func _use_field(f: Dictionary) -> void:
	field = f
	W = f.w
	H = f.h


## The single lane: a winding road, drawn for 18 x 36 S and stretched to the field.
func _build_terrain() -> void:
	rows.clear()
	var wi := int(W)
	if field.get("open", false):  # no walls at all (Horde Night)
		for y in int(H):
			rows.append([0, wi])
		return
	for y in int(H):
		if y < 3:
			rows.append([1, wi - 1])
		elif y >= int(field.base_row):
			rows.append([3, wi - 3])
		else:
			var k := W / 18.0
			var t := y * 31.0 / float(field.base_row)
			var mid := 1 if (t > 12 and t < 20) else 0
			var a := int(round((4.5 + 2.0 * sin(t / 4.2)) * k + mid))
			var b := int(round(W - (4.5 + 2.0 * sin(t / 3.6 + 1.3)) * k - mid))
			a = max(1, a)
			rows.append([a, min(wi - 1, max(a + 8, b))])


static var _layouts: Array = []


## All maps: the ten of the first place of Looks.ORDER, then the ten of the second ... Written by tools/art/bake_places.js.
static func layouts() -> Array:
	if _layouts.is_empty():
		_layouts = JSON.parse_string(FileAccess.get_file_as_string("res://data/layouts.json"))
	return _layouts


## Place of map m: ten maps in each, in the order of this run; after the last place the same order again.
static func place_of(order: Array, m: int) -> String:
	return order[(maxi(m, 1) - 1) / 10 % order.size()]


## Which of the ten layouts of its place map m has, 0 to 9: each time the player comes to a place, its ten maps
## come in a new order (Wesley, 2026-12-28).
static func path_of(order: Array, m: int) -> int:
	var i := maxi(m, 1) - 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s paths %d" % [",".join(order), i / 10])
	var left := range(10)
	for k in i % 10:
		left.remove_at(rng.randi() % left.size())
	return left[rng.randi() % left.size()]


## Layout of map m: one of the ten of its place.
func layout_for(m: int) -> Dictionary:
	if mode == "castle":
		return cc.get("layout", {})  # the castle road: one or more orc gates
	if force_layout == LANE:
		return {}
	if force_layout >= 0:
		return layouts()[force_layout % layouts().size()]
	return layouts()[Looks.ORDER.find(place_of(places, m)) * 10 + path_of(places, m)]


func _use_layout(l: Dictionary) -> void:
	if layout.get("id", "") != l.get("id", ""):
		layout = l
		if l.is_empty():
			W = field.w
			routes = []
			_build_terrain()
		else:
			_build_layout()
	gates_taken = []
	for g in layout.get("gates", []):
		gates_taken.append(false)
	_measure_routes()


static func _path_dist(c: Vector2, pts: Array) -> float:
	var best := 1e9
	for k in pts.size() - 1:
		best = minf(best, c.distance_to(Geometry2D.get_closest_point_to_segment(c, Vector2(pts[k][0], pts[k][1]), Vector2(pts[k + 1][0], pts[k + 1][1]))))
	return best


func _near_path(p: Vector2, pts: Array, half: float) -> bool:
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < half:
			return true
	return false


## Tiles, wall edges, forks and flow fields of the current layout.
func _build_layout() -> void:
	W = float(layout.w)
	routes = layout.routes
	var wi := int(W)
	var hi := int(H)
	var base_row := int(field.base_row)
	var n := wi * hi
	_low.resize(n)
	_low.fill(0)
	_paths.clear()
	_edge.resize(n)
	_edge.fill(0)
	_fork.resize(n)
	_fork.fill(0)
	var on: Array = []  # per route: tiles that belong to it
	for r in routes:
		var mask := PackedByteArray()
		mask.resize(n)
		on.append(mask)
	_beside.clear()
	for r in routes:
		var mask := PackedByteArray()
		mask.resize(n)
		_beside.append(mask)
	for y in hi:
		for x in wi:
			var i := y * wi + x
			var c := Vector2(x + 0.5, y + 0.5)
			# the ground drawn before the castle begins two rows above it on the maps of the places
			if y >= base_row - (2 if layout.has("place") else 0) and x >= int(layout.base[0]) and x < int(layout.base[1]):
				_low[i] = 1
				for k in routes.size():
					on[k][i] = 1
					_beside[k][i] = 1
				continue
			if y >= base_row:
				continue
			for k in routes.size():
				var g: Array = layout.gates[int(routes[k].gate)]
				if _near_path(c, routes[k].pts, float(routes[k].w) / 2.0) or (y < 3 and absf(c.x - float(g[0])) < float(g[1]) / 2.0):
					_low[i] = 1
					on[k][i] = 1
					_beside[k][i] = 1
			var paved: bool = _low[i] == 1
			for e in layout.get("extra", []):
				var hit: bool = c.distance_to(Vector2(e.circle[0], e.circle[1])) < float(e.circle[2]) if e.has("circle") else _near_path(c, e.pts, float(e.w) / 2.0)
				if hit:
					_low[i] = 1
					_fork[i] = 1
					for k in routes.size():
						on[k][i] = 1
			if _low[i] == 1 and not paved:
				var far: Array = routes.map(func(r): return _path_dist(c, r.pts))
				for k in routes.size():
					if far[k] < far.min() + 0.5:
						_beside[k][i] = 1
	rows.clear()
	runs.clear()
	for y in hi:
		var x := 0
		var lo := wi
		var last := 0
		while x < wi:
			if _low[y * wi + x] == 0:
				x += 1
				continue
			var a := x
			while x < wi and _low[y * wi + x] == 1:
				x += 1
			runs.append([y, a, x])
			lo = mini(lo, a)
			last = x
		rows.append([lo, last])
	for y in hi:
		for x in wi:
			var i := y * wi + x
			if _low[i] == 0:
				continue
			var shared := 0
			for k in routes.size():
				shared += on[k][i]
			if shared > 1:
				_fork[i] = 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx := x + dx
					var yy := y + dy
					if yy < 0 or yy >= hi:
						continue
					if xx < 0 or xx >= wi or _low[yy * wi + xx] == 0:
						_edge[i] = 1
	_links.clear()
	for i in n:
		_links.append(PackedInt32Array(_steps_from(i, wi) if _low[i] == 1 else []))
	_on = on
	_sides.clear()
	for k in routes.size() * 2:
		var none := PackedVector2Array()
		none.resize(n)
		none.fill(Vector2(-1.0, -1.0))
		_sides.append(none)
	_flow.clear()
	_gate_far.clear()
	for k in routes.size():
		var g: Array = layout.gates[int(routes[k].gate)]
		var up: Array = []
		var down: Array = []
		for x in wi:
			if _low[x] == 1 and absf(x + 0.5 - float(g[0])) < float(g[1]) / 2.0:
				up.append(x)
			if _low[(hi - 1) * wi + x] == 1:
				down.append((hi - 1) * wi + x)
		var to_gate := _flow_field(on[k], up, Vector2.UP)
		_gate_far.append(_dist)
		_flow.append([to_gate, _flow_field(on[k], down, Vector2.DOWN)])


## Walking direction per tile toward the goal tiles. Tiles off the route count as longer, so units
## stay on their own path and come back to it when they were pushed off.
func _flow_field(mask: PackedByteArray, goals: Array, at_goal: Vector2) -> PackedVector2Array:
	var wi := int(W)
	var hi := int(H)
	var dist := PackedFloat32Array()
	dist.resize(wi * hi)
	dist.fill(1e9)
	var raw := PackedVector2Array()
	raw.resize(wi * hi)
	var dear := _wall_cost() if mode != "castle" else PackedFloat32Array()
	var queue: Array = goals.duplicate()
	for i in goals:
		dist[i] = 0.0
		raw[i] = at_goal
	var head := 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		var x := i % wi
		var y := int(i / wi)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var xx := x + dx
				var yy := y + dy
				if (dx == 0 and dy == 0) or xx < 0 or xx >= wi or yy < 0 or yy >= hi:
					continue
				var j := yy * wi + xx
				if _low[j] == 0 or _low[y * wi + xx] == 0 or _low[yy * wi + x] == 0:
					continue  # high ground, or cutting a corner
				var d := dist[i] + Vector2(dx, dy).length() * (1.0 if mask[j] == 1 else 6.0) * (1.0 if dear.is_empty() else dear[j])
				if d < dist[j] - 0.001:
					dist[j] = d
					raw[j] = Vector2(-dx, -dy).normalized()
					queue.append(j)
	_dist = dist
	# average with the neighbours, so a crowd turns smoothly
	var out := raw.duplicate()
	for y in hi:
		for x in wi:
			var i := y * wi + x
			if _low[i] == 0:
				continue
			var sum := raw[i] * 2.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if x + dx >= 0 and x + dx < wi and y + dy >= 0 and y + dy < hi:
						sum += raw[(y + dy) * wi + x + dx]
			if sum.length() > 1.0:
				out[i] = sum.normalized()
	return out


## What a step costs beside high ground: the way of the road runs through its middle, not around the
## corners along the wall. From WALL_FAR S on every tile costs the same.
func _wall_cost() -> PackedFloat32Array:
	var wi := int(W)
	var far := PackedInt32Array()
	far.resize(_low.size())
	far.fill(-1)
	var queue: Array = []
	for i in _low.size():
		if _low[i] == 1 and _edge[i] == 1:
			far[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		for j in _links[i]:
			if far[j] < 0:
				far[j] = far[i] + 1
				queue.append(j)
	var out := PackedFloat32Array()
	out.resize(_low.size())
	for i in _low.size():
		out[i] = 1.0 + WALL_COST * maxf(0.0, 1.0 - far[i] / WALL_FAR)
	return out


func _tile(x: float, y: float) -> int:
	return clampi(int(floor(y)), 0, int(H) - 1) * int(W) + clampi(int(floor(x)), 0, int(W) - 1)


## Fighting power of a unit: life and damage per second together.
static func power_of(u: Dictionary) -> float:
	return sqrt(maxf(1.0, u.maxhp) * maxf(0.5, u.atk / u.cd))


func _measure_routes() -> void:
	_enemy_power.resize(routes.size())
	_enemy_power.fill(0.0)
	_own_power.resize(routes.size())
	_own_power.fill(0.0)
	if routes.is_empty():
		return
	for u in units:
		if u.team < 0:
			_enemy_power[u.route] += power_of(u)
		else:
			_own_power[u.route] += power_of(u)
	_side_orcs.clear()
	if mode == "castle" or routes.size() < 2:
		return
	for k in routes.size():
		_side_orcs.append([])
	for u in units:
		if u.team < 0 and u.hp > 0 and u.y > -0.5:
			var t := _tile(u.x, u.y)
			for k in routes.size():
				if _beside[k][t] == 1:
					_side_orcs[k].append(u)


func gate_open(r: int) -> bool:
	return not gates_taken[int(routes[r].gate)]


## Enemy power per own power on a route: troops go where it is highest, so the army
## splits in proportion to the enemies. A taken gate with no orcs left needs nobody.
func _need(r: int, own: float) -> float:
	if not gate_open(r) and _enemy_power[r] <= 0.0:
		return -1.0
	var total := 0.0
	for e in _enemy_power:
		total += e
	return (_enemy_power[r] + 0.05 * total + 1.0) / maxf(1.0, own)


func _pick_route(pw: float) -> int:
	var best := 0
	var bn := -2.0
	var start := _rng.randi() % routes.size()
	for k in routes.size():
		var r := (start + k) % routes.size()
		var need := _need(r, _own_power[r] + pw)
		if need > bn:
			bn = need
			best = r
	return best


## Give a new troop or hero its route.
func _join_route(u: Dictionary) -> void:
	if routes.is_empty():
		return
	var pw := power_of(u)
	u.route = _pick_route(pw)
	_own_power[u.route] += pw
	u.think = 1.0 + _rng.randf()


## Who chose a road stays on it until it is finished: its gate is taken and no orc is left on it
## (Wesley, 2026-12-29: at forks they went back and forth). The other way out is _help.
func _rethink_route(u: Dictionary, dt: float) -> void:
	u.think -= dt
	if u.think > 0.0:
		return
	u.think = 1.0 + _rng.randf()
	var pw := power_of(u)
	if gate_open(u.route) or not _side_orcs[u.route].is_empty():
		return
	_change_route(u, _pick_route(pw), pw)


func _change_route(u: Dictionary, r: int, pw: float) -> void:
	if r == u.route:
		return
	_own_power[u.route] -= pw
	_own_power[r] += pw
	u.route = r


## The orc a troop or hero goes for where the map has several roads: the closest one on its own road.
## It keeps that one unless another is clearly closer. With no orc on its road it marches on, or helps.
func _side_prey(u: Dictionary, dt: float) -> Variant:
	u.look = float(u.get("look", _rng.randf() * LOOK_EVERY)) - dt
	u.far_look = float(u.get("far_look", 0.0)) - dt
	var old: Variant = u.get("prey")
	if old != null and old.hp <= 0:
		old = null
	if old != null and u.look > 0.0:
		return old
	u.look = LOOK_EVERY
	var far: PackedFloat32Array = _gate_far[u.route]
	var here := far[_tile(u.x, u.y)]
	var best: Variant = null
	var bd := 1e9
	for e in _side_orcs[u.route]:
		if e.hp <= 0:
			continue
		var d := maxf(Vector2(e.x - u.x, e.y - u.y).length(), 0.5 * absf(far[_tile(e.x, e.y)] - here))
		if old != null and is_same(e, old):
			d *= KEEP
		if d < bd:
			bd = d
			best = e
	if bd > BESIDE:
		var o: Variant = _find_target(u.x, u.y, u.team, u.r, BESIDE)
		if o != null and _way_free(u, o):
			best = o
	if best != null:
		u.far_look = 1.0   # for the moment it is empty: only after a second it counts as finished
	elif u.far_look <= 0.0:
		u.far_look = 1.0
		best = _help(u)
	if best == null or old == null or not is_same(best, old):
		u.back = false
	u.prey = best
	return best


## Its road is empty: a unit turns to another road where orcs got past it and are stronger than the
## troops there, unless its own gate is closer, and stays on that road from then on. Otherwise null: it marches on to its gate. Who is
## there already (heroes take no gate) helps in any case.
func _help(u: Dictionary) -> Variant:
	var best: Variant = null
	var bd := 1e9
	var to := -1
	var idle: bool = u.y < 2.0
	var gate: float = _gate_far[u.route][_tile(u.x, u.y)]
	for r in routes.size():
		if r == u.route or (not idle and _enemy_power[r] <= _own_power[r]):
			continue
		for e in _side_orcs[r]:
			var d := Vector2(e.x - u.x, e.y - u.y).length()
			if e.hp > 0 and (idle or (e.y > u.y + BACK and d * 1.5 < gate)) and d < bd:
				bd = d
				best = e
				to = r
	if to >= 0:
		_change_route(u, to, power_of(u))
	return best


## Orcs stand in a queue where roads meet: some of them take another road, as long as fewer orcs walk
## there (Wesley, 2026-12-28).
func _leave_jam(u: Dictionary, dt: float) -> void:
	var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0)))
	if v.length() > float(B.orc_jam.speed) * float(u.spd):
		u.jam = 0.0
		return
	u.jam = float(u.get("jam", 0.0)) + dt
	var t := _tile(u.x, u.y)
	if u.jam < float(B.orc_jam.wait) or _fork[t] == 0 or u.y < 0.0:
		return
	u.jam = 0.0
	var pw := power_of(u)
	var best: int = u.route
	for r in routes.size():
		if _on[r][t] == 1 and _enemy_power[r] + pw < float(B.orc_jam.less) * _enemy_power[u.route] and (best == u.route or _enemy_power[r] < _enemy_power[best]):
			best = r
	if best != u.route:
		_enemy_power[u.route] -= pw
		_enemy_power[best] += pw
		u.route = best


## Single lane: walk d along the road. Where it bends or gets narrower a few rows ahead, turn early
## and walk around the corner.
func _march(u: Dictionary, d: float, back := false) -> void:
	var dir: float = u.team if back else -u.team
	var v := Vector2(0.0, dir)
	for k in range(0, 7):
		var y: float = floorf(u.y) + dir * k
		if y < 0.0 or y >= H:
			continue
		var want := _lane_x(u, y + 0.5)
		if absf(want - u.x) > 0.02:
			var ahead: float = 0.0 if k == 0 else (y - u.y if dir > 0.0 else u.y - y - 1.0)
			v = Vector2(want - u.x, dir * maxf(0.0, ahead - 0.05)).normalized()
			break
	u.x += v.x * d
	u.y += v.y * d


## x of the unit moved inside the road of the row at y.
func _lane_x(u: Dictionary, y: float) -> float:
	var r := row(y)
	var m: float = min(u.r, (r[1] - r[0]) / 2.0 - 0.05)
	return clampf(u.x, r[0] + m, r[1] - m)


## Walk toward the enemy side (troops) or the base (orcs).
func _advance(u: Dictionary, dt: float) -> void:
	var d: float = u.spd * dt * (1.0 - u.slow)
	if routes.is_empty():
		_march(u, d)
		return
	if mode != "castle" and routes.size() > 1:
		if u.team > 0:
			_rethink_route(u, dt)
		else:
			_leave_jam(u, dt)
	u.head_t = float(u.get("head_t", 0.0)) - dt
	if u.head_t <= 0.0:   # its way is worked out again every SEE_EVERY s
		u.head_t = SEE_EVERY
		var v: Vector2 = _flow[u.route][0 if u.team > 0 else 1][_tile(u.x, u.y)]
		if v.length() < 0.1:
			# shoved onto high ground (a crowd above the gate): step back toward its gate
			var g: Array = layout.gates[int(routes[u.route].gate)]
			v = Vector2(float(g[0]) - u.x, -float(u.team)).normalized()
		elif mode != "castle":
			v = _lane(u, v)
		u.head = v
	_go(u, u.head, d)


## The way v of the road, bent toward the unit's own lane: each one keeps its share of the road's width
## at that place, so an army fills it instead of walking behind each other along the shortest line.
func _lane(u: Dictionary, v: Vector2) -> Vector2:
	v = v.normalized()
	var side := v.orthogonal()
	var known: PackedVector2Array = _sides[int(u.route) * 2 + (0 if u.team > 0 else 1)]
	var i := _tile(u.x, u.y)
	var at := Vector2(i % int(W) + 0.5, i / int(W) + 0.5)
	if known[i].x < 0.0:
		var free := Vector2.ZERO
		for k in 2:
			var way := side * (-1.0 if k == 0 else 1.0)
			var far := 0.0
			while far < LANE_LOOK and not is_high(at.x + way.x * (far + 0.5), at.y + way.y * (far + 0.5)):
				far += 0.5
			free[k] = far
		known[i] = free
		_sides[int(u.route) * 2 + (0 if u.team > 0 else 1)] = known
	var here := (Vector2(u.x, u.y) - at).dot(side)
	var f := LANE_EDGE + (1.0 - 2.0 * LANE_EDGE) * fposmod(u.id * 0.618034, 1.0)
	return (v + side * clampf((lerpf(-known[i].x, known[i].y, f) - here) * 0.8, -1.2, 1.2)).normalized()


## One step of d S in the direction v. Who gets nowhere because its own side stands in the way walks
## around it on the emptier side, or waits when there is no room.
func _go(u: Dictionary, v: Vector2, d: float) -> void:
	if not u.hero and u.has("vx"):
		var dt: float = d / maxf(0.01, u.spd)
		if float(u.get("wait_t", 0.0)) > 0.0:
			u.wait_t -= dt
			return
		if float(u.get("dodge_t", 0.0)) > 0.0:
			u.dodge_t -= dt
			v = (v * 0.35 + v.orthogonal() * float(u.dodge)).normalized()
			d *= float(u.get("pace", 1.0))
			u.x += v.x * d
			u.y += v.y * d
			return
		u.go_t = float(u.get("go_t", 0.0)) + dt
		if u.go_t >= SEE_EVERY:
			_pace(u, v, u.go_t)
			u.go_t = 0.0
		d *= float(u.get("pace", 1.0))
	u.x += v.x * d
	u.y += v.y * d


## Every SEE_EVERY s of walking: in a slow crowd a unit takes the pace of the crowd (pushing at full speed
## made it tremble), and one that is stuck looks for a way around.
func _pace(u: Dictionary, v: Vector2, dt: float) -> void:
	var got: float = (u.vx * v.x + u.vy * v.y) / maxf(0.01, u.spd * (1.0 - u.slow))
	var old := float(u.get("pace", 1.0))
	u.pace = lerpf(old, clampf(got + 0.35, 0.25, 1.0), 0.4)
	if got > 0.35 * old:
		u.stuck = 0.0
		return
	u.stuck = float(u.get("stuck", 0.0)) + dt
	if u.stuck <= STUCK:
		return
	u.stuck = 0.0
	var left := _room(u, v, -1.0)
	var right := _room(u, v, 1.0)
	if mini(left, right) > 1:
		u.wait_t = QUEUE
	else:
		var side: float = u.get("dodge", -1.0 if int(u.id) % 2 == 0 else 1.0)   # the same side as last time ...
		if (left if side < 0.0 else right) > (right if side < 0.0 else left):
			side = -side   # ... unless the other one is emptier
		u.dodge = side
		u.dodge_t = DODGE


## How many of its own side stand beside u, to the left (-1) or right (1) of its way v. 99 = a wall.
func _room(u: Dictionary, v: Vector2, side: float) -> int:
	var p := Vector2(u.x, u.y) + v.orthogonal() * side * 1.1 + v * 0.4
	if camp.is_empty() and p.y >= 0.0 and is_high(p.x, p.y):
		return 99
	var n := 0
	var own: Dictionary = _of_team[1 if u.team > 0 else 0]
	for i in range(int(floor((p.x - 0.8) / CELL)), int(floor((p.x + 0.8) / CELL)) + 1):
		for j in range(int(floor((p.y - 0.8) / CELL)), int(floor((p.y + 0.8) / CELL)) + 1):
			for o in own.get(Vector2i(i, j), []):
				if absf(o.x - p.x) + absf(o.y - p.y) < 0.9 and not is_same(o, u):
					n += 1
	return n


func row(y: float) -> Array:
	return rows[clampi(int(floor(y)), 0, int(H) - 1)]


func is_high(x: float, y: float) -> bool:
	if y < 0 or y >= H or x < 0 or x >= W:
		return true
	if not routes.is_empty():
		return _low[_tile(x, y)] == 0
	var r := row(y)
	return x < r[0] or x >= r[1]


# ---------- scaling ----------

func level_of_map(m: int) -> int:
	return int((m - 1) / 10) + 1


## Castle crowd: x times more orcs, each 1/x as strong and worth 1/x the gold (same total).
func _cc_crowd() -> float:
	return float(cc.get("crowd", 1.0))


## Orc stats multiplier; progress 0..1 through the map makes later orcs a bit stronger.
func orc_strength(m: int, progress: float = 0.0) -> float:
	if mode == "castle":
		return pow(float(cc.strength_growth), m - 1) * float(cc.get("hp_mult", 1.0)) * float(cc.get("strength", 1.0)) / _cc_crowd()
	var s: Dictionary = B.scaling
	# late_strength: extra growth per map past late_from, to balance the Glory upgrades without touching the first run
	var late := pow(float(s.get("late_strength", 1.0)), maxi(0, m - int(s.get("late_from", 35))))
	# ramp: extra growth per map only up to map ramp_to (1 = none), for armies where every troop counts
	var ramp := pow(float(s.get("ramp", 1.0)), mini(m, int(s.get("ramp_to", 38))) - 1)
	return float(s.strength) * pow(float(s.map_strength), m - 1) * ramp * late / crowd(m) * (1.0 + float(s.progress_strength) * progress)


## How often an orc kind shows up on map m: big orcs (weight_growth) get more common every level.
func orc_weight(o: Dictionary, m: int) -> float:
	if mode == "castle":
		return float(o.weight)
	return float(o.weight) * (1.0 + float(o.get("weight_growth", 0.0)) * (level_of_map(m) - 1))


func orc_gold_mult(m: int) -> float:
	if mode == "castle":
		return pow(float(cc.gold_growth), m - 1) * float(cc.get("gold_mult", 1.0)) / _cc_crowd()
	var s: Dictionary = B.scaling
	return pow(float(s.map_gold), m - 1) / crowd(m)


## How much bigger the hordes of map m are than on map 1, as a factor that grows by 1 every
## crowd_maps maps. The number of orcs grows with its square and arrives crowd times as dense, so
## each orc is that much weaker, gives that much less gold and does that much less to the base.
func crowd(m: int) -> float:
	return 1.0 if mode == "castle" else 1.0 + (m - 1) / float(B.map_orcs.crowd_maps)


## Orcs to defeat on map m.
func kill_target_for(m: int) -> int:
	if mode == "castle":
		# more orcs every few levels: orcs_step (as shown, after the crowd) per orcs_step_every levels
		var steps := (m - 1) / maxi(1, int(cc.get("orcs_step_every", 10)))
		return int(round((float(cc.orcs_per_level) * _cc_crowd() + float(cc.get("orcs_step", 0)) * steps) * float(cc.get("count_mult", 1.0))))
	return int(round(float(B.map_orcs.base) * pow(crowd(m), 2.0)))


## Army bonus from the summed levels of the heroes and towers in battle.
static func army_bonus_for(B_: Dictionary, total_levels: int) -> float:
	return float(B_.prestige.army_per_level) * total_levels


## A hero's castle stats: the event keeps its own numbers (def.castle), apart from the main game's.
static func castle_def(def: Dictionary) -> Dictionary:
	if not def.has("castle"):
		return def
	var d := def.duplicate()
	d.merge(def.castle, true)
	return d


## Main lane: a hero's life = its own life + hp_share of the troops' life on the lane, so a hero
## is strong with a big army and weak alone. Keeps the same fraction of life when the army changes.
func _hero_life() -> void:
	var army_life := 0.0
	for u in units:
		if u.team == 1 and not u.hero:
			army_life += float(u.maxhp)
	for u in units:
		if u.team == 1 and u.hero and u.has("own_hp"):
			var m := float(u.own_hp) + float(u.get("hp_share", 0.0)) * float(u.get("hpm", 1.0)) * army_life
			if absf(m - float(u.maxhp)) > 0.5:
				u.hp = maxf(1.0, float(u.hp) * m / maxf(1.0, float(u.maxhp)))
				u.maxhp = m


## Hero / tower stat multiplier from reset-point levels.
static func squad_mult(B_: Dictionary, lv: int) -> float:
	return 1.0 + float(B_.prestige.squad_per_level) * lv


## A hero's own life and attack from its level: small, since heroes lean on the army's share.
static func hero_mult(B_: Dictionary, lv: int) -> float:
	return 1.0 + float(B_.prestige.get("hero_own_per_level", B_.prestige.squad_per_level)) * lv


## Seconds between orcs: gentle on the first maps, denser from map 8 on.
func spawn_interval_for(m: int) -> float:
	if mode == "castle":
		return float(cc.spawn_s) * float(cc.get("spawn_mult", 1.0)) / _cc_crowd()
	var o: Dictionary = B.orc_spawn
	return maxf(float(o.min), (float(o.seconds) + float(o.per_map) * (m - 1)) / kill_target_for(m))


## Troop stats multiplier: +stat_per_level each level, and every milestone_every levels
## a fixed +milestone_bonus jump (compounding) to keep up with stronger orcs.
static func troop_mult_for(B_: Dictionary, lvl: int) -> float:
	var u: Dictionary = B_.upgrade
	return (1.0 + u.stat_per_level * lvl) * pow(1.0 + float(u.milestone_bonus), milestones(lvl, int(u.milestone_every)))


## Jumps reached at internal level lvl. Levels are shown from 1 (shown = lvl + 1), so the jump
## lands on the shown levels 10, 20, 30... (Wesley, 2026-12-25: "people like round numbers").
static func milestones(lvl: int, every: int) -> int:
	return int((lvl + 1) / every)


static func rate_mult_for(B_: Dictionary, lvl: int) -> float:
	return 1.0 + float(B_.upgrade.rate_per_level) * lvl


func troop_mult(id: String) -> float:
	return troop_mult_for(B, int(troop_levels.get(id, 0)))


## Sum of attack per second of all troops on the lane; heroes and towers take a share of it.
func army_attack() -> float:
	var total := 0.0
	for u in units:
		if u.team == 1 and not u.hero:
			total += u.atk / u.cd
	return total


## The events have no troops: there the army is the heroes and the towers.
func event_army() -> float:
	var total := 0.0
	for u in units:
		if u.team == 1:
			total += u.atk / u.cd
	for t in towers:
		if t.def.atk > 0:
			total += (HuntBattle.tower_hit(self, t) if is_hunt() else tower_hit(t, 0.0)) / float(t.def.cd)
	return total


# ---------- lifecycle ----------

func start_map(m: int) -> void:
	map_index = m
	_between = false
	_due = 0.0
	lag = 0.0
	units.clear()
	_use_layout(layout_for(m))
	_hero_dead.clear()
	banners.clear()
	zones.clear()
	froze = false
	revived = false
	reborn = ""
	kills = 0
	level_gold = 0.0
	spawned = 0
	escaped = 0
	spawn_timer = 1.5
	_orc_part = 0.0
	end_reason = ""
	kill_target = kill_target_for(m)
	base_hp = float(B.base_hp)
	state = "running"
	for h in heroes:
		_spawn_hero(h)
	place_towers()


## Castle stat multiplier for an event tower or hero level: linear per level, and a fixed jump
## every milestone_every levels (like troops).
static func castle_mult(c: Dictionary, lv: int) -> float:
	return (1.0 + float(c.stat_per_level) * lv) * pow(1.0 + float(c.milestone_bonus), milestones(lv, int(c.milestone_every)))


## A tower's or hero's numbers at level `lv`: besides damage, each one grows its own thing
## (balance.json level_gains: arrow attack speed, spike count, ballista range, area, chain, and
## the effect and reach of supports), up to a cap. Damage per hit gives part of its growth back
## for it: multiply it by the returned dmg_k. Same in the main game and the event.
## no_range: the Warlord Hunt, where every tower reaches the boss: levels give no range there, and
## nothing is paid for it (Wesley, 2026-12-24).
static func leveled(B_: Dictionary, def: Dictionary, lv: int, no_range := false) -> Dictionary:
	var g: Dictionary = B_.get("level_gains", {}).get(str(def.get("id", "")), {})
	var d := def.duplicate()
	d["dmg_k"] = 1.0
	d["maxed"] = false
	if g.is_empty():
		return d
	var worth := 0.0
	var all_max := true
	for stat in g:
		if str(stat).begins_with("_") or (no_range and str(stat) == "range"):
			continue
		var s: Dictionary = g[stat]
		var add := minf(float(s.per) * maxi(lv, 0), float(s.max))
		if add < float(s.max) - 1e-6:
			all_max = false
		var w := float(s.get("worth", 0.0))
		match str(stat):
			"atk_speed":
				d.cd = float(def.cd) / (1.0 + add)
				worth += w * add
			"spikes", "chain":
				var base := float(def.get(stat, 0))
				d[stat] = int(base + floorf(add + 1e-6))
				# the give-back follows the smooth gain, so damage never drops when a whole one lands
				worth += w * add / maxf(1.0, base + (1.0 if stat == "chain" else 0.0))
			_:
				var base := float(def.get(stat, 0.0))
				d[stat] = base + add
				if base > 0.0:
					worth += w * add / base
	d.dmg_k = 1.0 / (1.0 + worth)
	d.maxed = all_max and float(def.get("atk", 0.0)) <= 0.0
	return d


## Start (or restart) the castle at `level`. Set heroes, tower_defs, tower_pads, the levels and
## the bonuses first.
func start_castle(cfg: Dictionary, level: int) -> void:
	mode = "castle"
	cc = cfg
	camp = Camp.fresh(cc) if cc.has("camp") else {}
	if field != cc.field:
		_use_field(cc.field)
		_build_terrain()
	unlocked_troops = []
	start_map(maxi(1, level))
	gate_max = float(cc.gate_hp) * pow(float(cc.gate_growth), map_index - 1) * (1.0 + float(cc.get("gate_bonus", 0.0)))
	gate_hp = gate_max
	hunt = {}
	if is_hunt():
		HuntBattle.start(self)


## How much of an "ability" or a "passive" of the stars counts here: all in the main game, the share
## events.castle.stars in the events.
func star_k(kind: String) -> float:
	return float(cc.stars[kind]) if mode == "castle" and cc.has("stars") else 1.0


## Warlord Hunt: one boss in a crater instead of a castle (cfg block cc.hunt).
func is_hunt() -> bool:
	return mode == "castle" and cc.has("hunt")


## Castle: towers built or levels bought while it runs.
## fresh: the tower just levelled up. It fires at once (Wesley liked that); every other tower
## keeps its attack timer, so one upgrade no longer makes all of them fire (Wesley, 2026-12-25).
func castle_refresh(fresh := "") -> void:
	var old_towers := {}
	for t in towers:
		old_towers[str(t.def.id) + "@%.1f,%.1f" % [t.x, t.y]] = t
	place_towers()
	for t in towers:
		var key := str(t.def.id) + "@%.1f,%.1f" % [t.x, t.y]
		if old_towers.has(key):
			t.merge(old_towers[key])   # its ability goes on, and what heroes gave it
			if str(t.def.id) != fresh:
				t.t = old_towers[key].t
	var old := gate_max
	gate_max = float(cc.gate_hp) * pow(float(cc.gate_growth), map_index - 1) * (1.0 + float(cc.get("gate_bonus", 0.0)))
	if gate_max > old:
		gate_hp += gate_max - old  # a stronger gate gets the extra life right away
	for u in units:
		if u.team == 1 and u.hero:
			var hlv := int(hero_levels.get(u.def.id, 0))
			var m := castle_mult(cc, hlv) * (1.0 + hero_bonus)
			var hb := _hero_base(str(u.def.id))
			if not hb.is_empty():
				u.def = leveled(B, castle_def(hb), hlv, is_hunt())
			var frac: float = u.hp / maxf(1.0, u.maxhp)
			u.maxhp = float(u.def.hp) * m
			u.hp = u.maxhp
			u.atk = float(u.def.atk) * m
			if int(hero_stars.get(u.def.id, 0)) != int(u.get("stars", 0)):   # a star bought during the event
				u.cd = float(u.def.cd) / _shot_haste(u.def)
				u.range = float(u.def.range)
				HeroPowers.on_spawn(self, u)
			else:
				HeroPowers.passives(self, u, true)
			u.hp = u.maxhp * frac
	var have := {}
	for u in units:
		if u.team == 1 and u.hero:
			have[u.def.id] = true
			u.home_x = _home_x(str(u.def.id))   # a new hero needs a place too
	for h in heroes:
		if not have.has(h.id) and not _hero_dead.has(h.id):
			_spawn_hero(h)
	if is_hunt():
		HuntBattle.refresh(self)


func _hero_base(id: String) -> Dictionary:
	for h in heroes:
		if str(h.id) == id:
			return h
	return {}


func _castle_level_up() -> void:
	var clear := float(B.map_clear_gold) * float(cc.level_gold) * orc_gold_mult(map_index) * gold_mult
	gold_earned += clear
	won(clear, 0.0)
	map_index += 1
	kills = 0
	froze = false     # once per level, as in the main game
	revived = false
	spawned = orcs_alive()  # orcs still on the road count toward the next level
	kill_target = kill_target_for(map_index)
	if not camp.is_empty():
		spawn_timer = float(cc.camp.pause)  # a short breath between two nights
	var old := gate_max
	gate_max = float(cc.gate_hp) * pow(float(cc.gate_growth), map_index - 1) * (1.0 + float(cc.get("gate_bonus", 0.0)))
	gate_hp = minf(gate_max, gate_hp * gate_max / old + gate_max * float(cc.gate_heal))


## Orcs still to come out on this map: 0 = all of them are in the battle. One that reaches the base is
## replaced, so it counts again (Wesley, 2026-12-28).
func orcs_to_come() -> int:
	return maxi(0, kill_target - (spawned - escaped))


## Put the selected towers on random clearings of the map (layout.clear: open ground beside the road, never
## on trees or rocks; Wesley, 2026-12-28), not behind the buttons of the screen if that is possible.
## Castle: on their wall pads.
func place_towers() -> void:
	towers.clear()
	if mode == "castle":
		for i in tower_defs.size():
			var d: Dictionary = tower_defs[i]
			var pad: Array = cc.pads[int(tower_pads[i]) if i < tower_pads.size() else i]
			towers.append({"def": d, "base": d, "lv": -1, "x": float(pad[0]), "y": float(pad[1]), "r": float(d.r) * 0.8, "t": 0.0, "tg": null})
		_level_towers()
		return
	var free: Array = layout.get("clear", []).map(func(c): return Vector2(c[0], c[1]))
	for d in tower_defs:
		if free.is_empty():
			break
		var rad := float(d.r) * 1.08
		var spots := free.filter(func(q: Vector2) -> bool: return not covered.any(func(c: Rect2) -> bool: return c.grow(rad).has_point(q)))
		if spots.is_empty():
			spots = free
		var p: Vector2 = spots[_rng.randi() % spots.size()]
		if d.role == "s":   # an aura helps only who walks through it: the spot that covers most road
			for q in spots:
				if _road_in(q, float(d.range)) > _road_in(p, float(d.range)):
					p = q
		free.erase(p)
		towers.append({"def": d, "base": d, "lv": -1, "x": p.x, "y": p.y, "r": float(d.r), "t": 0.0, "tg": null})
	_level_towers()


## Each tower's numbers for its current level (BattleSim.leveled); redone only when it changes.
func _level_towers() -> void:
	for t in towers:
		var base: Dictionary = t.get("base", t.def)
		var lv := int(tower_levels.get(base.id, 0))
		var st := TowerPowers.stars_of(self, base.id)
		if int(t.get("lv", -1)) != lv or int(t.get("stars", 0)) != st:
			t.base = base
			t.lv = lv
			t.stars = st
			t.def = TowerPowers.starred(B, leveled(B, base, lv, is_hunt()), st, is_hunt(), star_k("passive"))


## Tiles of road within rad of p.
func _road_in(p: Vector2, rad: float) -> int:
	var n := 0
	for y in range(maxi(0, int(p.y - rad)), mini(int(field.base_row), int(p.y + rad) + 1)):
		for x in range(maxi(0, int(p.x - rad)), mini(int(W), int(p.x + rad) + 1)):
			var c := Vector2(x + 0.5, y + 0.5)
			if c.distance_squared_to(p) <= rad * rad and not is_high(c.x, c.y):
				n += 1
	return n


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
		"spd": float(def.speed) * float(field.get("walk", 1.0)), "r": float(def.r), "range": float(def.range),
		"hero": false, "tg": null, "haste": 0.0, "slow": 0.0, "shield": 0.0, "area": 0.0,
		"route": 0, "think": 0.0, "s": Art.body(str(def.id)) * SPACE,
	}


## Units per second for one troop type: upgrades raise it (the game's "speed" comes from upgrades).
func troop_rate(id: String) -> float:
	return float(_troop_def(id).rate) * rate_mult_for(B, int(troop_levels.get(id, 0))) * (1.0 + float(glory_up.get("rate", 0.0)))


## Where new troops and heroes come in: just below the bottom edge of the screen
## (lane.hidden_rows S of the field are under the panel), so they walk into view.
func spawn_row() -> float:
	var hide := float(field.get("hidden_rows", 0.0))
	return H - hide + 0.4 if hide > 0.0 else H - 4.5


func _spawn_troop(id: String) -> void:
	var def: Dictionary = _troop_def(id)
	var sy := spawn_row() + _rng.randf() * 1.0
	var r := row(sy)
	var u := _make_unit(def, 1, r[0] + 0.5 + _rng.randf() * (r[1] - r[0] - 1), sy, troop_mult(def.id))
	var g := gem_bonus(B, int(troop_ranks.get(id, 0)), def)
	u.atk *= (1.0 + g.atk) * (1.0 + army_bonus) * (1.0 + float(glory_up.get("atk", 0.0)))
	u.hp *= (1.0 + g.hp) * (1.0 + army_bonus) * (1.0 + army_hp_bonus) * (1.0 + float(glory_up.get("hp", 0.0)))
	u.maxhp = u.hp
	u.spd *= 1.0 + g.speed
	u.cd /= 1.0 + g.atk_speed
	u.area = g.area
	_join_route(u)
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


static func gem_bonus(B_: Dictionary, rank: int, def := {}) -> Dictionary:
	var out := {"atk": 0.0, "hp": 0.0, "speed": 0.0, "atk_speed": 0.0, "area": 0.0}
	for k in rank:
		var e: Array = rank_stat(B_, k, def)
		out[e[0]] += float(e[1])
	return out


## [stat, step] of rank k+1. An arrow or a bullet has no area (Wesley, 2026-12-23): for
## single-shot troops the area rank raises attack speed instead (gem_upgrade.single_area).
static func rank_stat(B_: Dictionary, k: int, def := {}) -> Array:
	var st: Array = B_.gem_upgrade.stats
	var e: Array = st[k % st.size()]
	if e[0] == "area" and not def.is_empty() and single_shot(def):
		return B_.gem_upgrade.get("single_area", ["atk_speed", 0.04])
	return e


## Arrows, bullets and spikes: one shot hits one orc, never several (no area, no chain).
static func single_shot(def: Dictionary) -> bool:
	return float(def.get("splash", 0.0)) <= 0.0 and int(def.get("chain", 0)) <= 0 and (str(def.get("role", "")) == "r" or def.has("spikes"))


## Castle crowd makes orcs small and many; single shots get faster instead of hitting
## several of them (events.castle.shot_haste).
func _shot_haste(def: Dictionary) -> float:
	return float(cc.get("shot_haste", 1.0)) if mode == "castle" and single_shot(def) else 1.0


func _spawn_hero(def: Dictionary) -> void:
	var lv := float(hero_levels.get(def.id, 0))
	if mode == "castle":
		var hm := castle_mult(cc, int(lv)) * (1.0 + hero_bonus)
		var hu := _make_unit(leveled(B, castle_def(def), int(lv), is_hunt()), 1, W / 2 + _rng.randf_range(-2, 2), float(cc.hero_row), hm)
		hu.hero = true
		hu.share = 0.0
		hu.cd /= _shot_haste(def)
		hu.home_x = hu.x
		if camp.is_empty():
			hu.home_x = _home_x(str(def.id))
			hu.x = hu.home_x
		if not camp.is_empty():
			for i in heroes.size():
				if str(heroes[i].id) == str(def.id):
					hu.home_i = i
			var at := Camp.home(self, int(hu.get("home_i", 0)))
			hu.x = at.x
			hu.y = at.y
		HeroPowers.on_spawn(self, hu)
		units.append(hu)
		return
	var u := _make_unit(leveled(B, def, int(lv)), 1, W / 2 + _rng.randf_range(-2, 2), spawn_row() + 0.5, hero_mult(B, int(lv)))
	u.hero = true
	u.share = def.share * (1.0 + float(B.prestige.share_per_level) * lv)
	# life: its own (small) plus a share of the troops' life on the lane, see _hero_life
	u.hp_share = float(def.get("hp_share", 0.0)) * (1.0 + float(B.prestige.share_per_level) * lv)
	var hk := 1.0 + float(glory_up.get("heroes", 0.0))
	u.atk *= hk
	u.share *= hk
	u.maxhp *= hk
	u.hp = u.maxhp
	u.hp_share *= hk
	u.spd = max(u.spd, float(B.get("hero_min_speed", 2.4)) * float(field.walk))  # heroes walk at the head of the army
	HeroPowers.on_spawn(self, u)
	u.own_hp = u.maxhp
	_join_route(u)
	units.append(u)


## Where an event hero waits: side by side. With places inside each other they pushed each other
## off and walked back all the time.
func _home_x(id: String) -> float:
	var at := 0
	for i in heroes.size():
		if str(heroes[i].id) == id:
			at = i
	return W / 2 + HOME_GAP * (at - (heroes.size() - 1) / 2.0)


func _spawn_orc() -> void:
	var def: Dictionary
	var boss_now := spawned - escaped == kill_target - 1
	if mode != "castle" and map_index % 10 == 0 and boss_now:
		def = _orc_def("warboss")
	else:
		var pool: Array = []
		var weights: Array = []
		var total := 0.0
		for o in B.orcs:
			if o.weight > 0 and map_index >= o.from_map and (mode != "castle" or o.id != "warboss"):
				pool.append(o)
				weights.append(orc_weight(o, map_index))
				total += weights[-1]
		var pick := _rng.randf() * total
		def = pool[0]
		for i in pool.size():
			pick -= weights[i]
			if pick <= 0:
				def = pool[i]
				break
	var sy := -_rng.randf() * 1.5 - (float(cc.get("spawn_above", 0.0)) if mode == "castle" else 0.0)
	var r := row(0)
	var route := 0
	if not routes.is_empty():
		var open: Array = []
		for k in routes.size():
			if gate_open(k):
				open.append(k)
		if open.is_empty():
			return
		route = open[_rng.randi() % open.size()]
		var g: Array = layout.gates[int(routes[route].gate)]
		r = [float(g[0]) - float(g[1]) / 2.0, float(g[0]) + float(g[1]) / 2.0]
	var at := Vector2(r[0] + 0.5 + _rng.randf() * (r[1] - r[0] - 1), sy)
	if not camp.is_empty():
		at = Camp.spawn_point(self)
	var u := _make_unit(def, -1, at.x, at.y, orc_strength(map_index, progress()) * float(B.get("path_ease", {}).get(layout.get("id", ""), 1.0)) * (float(B.map_orcs.get("front", 1.0)) if mode != "castle" else 1.0))
	u.gold = def.gold * orc_gold_mult(map_index) * (float(cc.get("orc_gold", 1.0)) if mode == "castle" else 1.0)
	if mode == "castle":  # event tuning (default 1): orc walk speed and life
		u.spd = float(u.spd) * float(cc.get("orc_speed", 1.0))
		u.maxhp = float(u.maxhp) * float(cc.get("orc_hp", 1.0))
		u.hp = u.maxhp
	u.route = route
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
	if is_hunt():
		return HuntBattle.progress(self)
	return clampf(float(kills) / max(1, kill_target), 0.0, 1.0)


## Troops (not heroes) currently on the lane.
func troops_alive() -> int:
	var n := 0
	for u in units:
		if u.team > 0 and not u.hero:
			n += 1
	return n


## Troops on the field, without the heroes: max_troops counts these.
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

## Runs the battle for `real` seconds at `speed`: always steps of STEP, as many as are due, whatever
## the frame rate is. With show, units then stand where they are between the last two steps, so they
## move smoothly on any screen; the next step puts them back first. Returns the steps done.
func advance(real: float, speed := 1.0, show := true) -> int:
	_due = minf(_due + real * speed, MAX_WAIT * speed + STEP)
	var n := 0
	var t0 := Time.get_ticks_usec()
	while _due >= STEP and state == "running":
		if n > 0 and Time.get_ticks_usec() - t0 > maxf(20000.0, real * BUSY * 1e6):
			break   # a slow phone: draw first, or every frame would come later than the one before
		_due -= STEP
		step(STEP)
		n += 1
	if n > 0:
		step_ms = lerpf(step_ms, (Time.get_ticks_usec() - t0) / 1000.0 / n, 0.1)
	if show:
		_show_between(clampf(_due / STEP, 0.0, 1.0))
	else:
		_real_places()
		lag = 0.0
	return n


func _show_between(k: float) -> void:
	_real_places()
	_between = true
	lag = (1.0 - k) * STEP
	for u in units:
		var x: float = u.x
		var y: float = u.y
		u.tx = x
		u.ty = y
		var dx: float = u.get("px", x) - x
		var dy: float = u.get("py", y) - y
		if absf(dx) + absf(dy) < LEAP:
			u.x = x + dx * (1.0 - k)
			u.y = y + dy * (1.0 - k)
	if not hunt.is_empty() and hunt.has("old_face"):   # the boss turns smoothly too
		hunt.face = hunt.boss.face
		hunt.boss.face = lerp_angle(float(hunt.face), float(hunt.old_face), 1.0 - k)


func _real_places() -> void:
	if not _between:
		return
	_between = false
	for u in units:
		if u.has("tx"):
			u.x = u.tx
			u.y = u.ty
	if not hunt.is_empty() and hunt.has("face"):
		hunt.boss.face = hunt.face


func step(dt: float) -> void:
	if state != "running":
		return
	_real_places()
	if is_hunt():
		hunt.old_face = hunt.boss.face
		HuntBattle.step(self, dt)
		return
	_spawn_orcs(dt)
	var troops := troops_alive()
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
	_path_due = true
	_build_grid()
	_measure_routes()
	var army := army_attack()
	_army_atk = army
	_level_towers()
	_auras()
	if mode != "castle":
		_hero_life()
	elif not camp.is_empty():
		Camp.step(self, dt)
	var force := army if mode != "castle" else event_army()
	HeroPowers.step(self, dt, force)
	TowerPowers.step(self, dt, army)
	_towers(dt, army)
	for u in units:
		_act(u, dt, army)
	TowerPowers.after(self)
	_separate()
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
	spawn_timer = _wait(float(B.orc_burst_interval) if alive < int(B.map_orcs.min_alive) and mode == "" else spawn_interval_for(map_index), spawn_timer)
	var cap := mini(int(B.map_orcs.max_alive_top), int(float(cc.max_alive) * _cc_crowd())) if mode == "castle" else mini(int(B.map_orcs.max_alive_top), int(float(B.map_orcs.max_alive) * crowd(map_index)))
	# far ahead, some orcs bring another one along: +10% = one more every ten
	_orc_part += _zone_bonus()
	var n := 1 + int(_orc_part)
	_orc_part -= n - 1
	for i in n:
		if spawned - escaped < kill_target and alive < cap:
			_spawn_orc()
			spawned += 1
			alive += 1


## How much faster orcs come out by how far the army is (map_orcs.zones): the visible field in equal
## bands from the player's wall up. The army is in the furthest band that zone_units of its units
## reached; pushed back, the pace goes back too. Main game only, from map zones_from on.
func _zone_bonus() -> float:
	var zones: Array = B.map_orcs.get("zones", [])
	if mode != "" or zones.is_empty() or map_index < int(B.map_orcs.get("zones_from", 1)):
		return 0.0
	var need := int(B.map_orcs.get("zone_units", 1))
	var band := (H - float(field.get("hidden_rows", 0.0))) / zones.size()
	for z in range(zones.size() - 1, 0, -1):
		var line := band * (zones.size() - z)
		var n := 0
		for u in units:
			if u.team > 0 and u.y < line:
				n += 1
				if n >= need:
					return float(zones[z])
	return float(zones[0])


func _clear(reason: String) -> void:
	state = "cleared"
	end_reason = reason


## The gold of a won map: every orc of it pays as if defeated, the ones still alive and the ones
## that had no time to come too (Wesley, 2026-12-26).
func _map_won() -> void:
	var clear: float = float(B.map_clear_gold) * orc_gold_mult(map_index) * crowd(map_index) * gold_mult
	gold_earned += clear
	won(clear, _gold_left() * gold_mult)


## Victory gold: win_bonus of the level's gold (Wesley, 2026-12-27) and `left`, the gold of the orcs
## not defeated. `clear` is already in gold_earned and is only shown.
func won(clear: float, left: float) -> void:
	var extra := left + (level_gold + left) * float(B.win_bonus)
	win_gold += extra
	win_shown += extra + clear
	level_gold = 0.0


## [gold to pay, gold to show] of the wins since the last call. It is a prize, not income: pay it
## without time, so it does not raise the offline gold or the gold chests.
func take_win() -> Array:
	var w := [win_gold, win_shown]
	win_gold = 0.0
	win_shown = 0.0
	return w


## Gold (before gold_mult) of this map's orcs that were not defeated.
func _gold_left() -> float:
	var sum := 0.0
	var n := kill_target - kills
	for u in units:
		if u.team < 0 and u.hp > 0 and n > 0:
			sum += float(u.gold)
			n -= 1
	if n <= 0:
		return sum
	var gm := orc_gold_mult(map_index)
	if map_index % 10 == 0:   # the boss comes last, so he is one of them
		sum += float(_orc_def("warboss").gold) * gm
		n -= 1
	var total := 0.0
	var gold := 0.0
	for o in B.orcs:
		if o.weight > 0 and map_index >= o.from_map:
			var w := orc_weight(o, map_index)
			total += w
			gold += w * float(o.gold)
	return sum + n * gm * gold / maxf(total, 0.001)


## A troop reached an orc gate: it closes. The map is won when every gate is closed.
func _take_gate(x: float) -> void:
	for g in gates_taken.size():
		if absf(x - float(layout.gates[g][0])) <= float(layout.gates[g][1]) / 2.0 + 0.5:
			gates_taken[g] = true
	if not gates_taken.has(false):
		_clear("top")


func _build_grid() -> void:
	_grid.clear()
	for g in _of_team:
		g.clear()
	for u in units:
		var k := Vector2i(int(floor(u.x / CELL)), int(floor(u.y / CELL)))
		if _grid.has(k):
			_grid[k].append(u)
		else:
			_grid[k] = [u]
		var g: Dictionary = _of_team[1 if u.team > 0 else 0]
		if g.has(k):
			g[k].append(u)
		else:
			g[k] = [u]


func _near(x: float, y: float, rad: float) -> Array:
	var out: Array = []
	for i in range(int(floor((x - rad) / CELL)), int(floor((x + rad) / CELL)) + 1):
		for j in range(int(floor((y - rad) / CELL)), int(floor((y + rad) / CELL)) + 1):
			var k := Vector2i(i, j)
			if _grid.has(k):
				out.append_array(_grid[k])
	return out


## Horde Night: an orc no light falls on can't be hit: no shot, area, chain, carried damage or slow.
func _in_dark(o: Dictionary) -> bool:
	return o.team < 0 and not camp.is_empty() and not o.get("lit", false)


func _find_target(x: float, y: float, team: int, reach_extra: float, rng_: float) -> Variant:
	var best: Variant = null
	var bd := 1e9
	var reach := rng_ + reach_extra
	var rad := reach + 1.5
	var foes: Dictionary = _of_team[0 if team > 0 else 1]
	var dark := team > 0 and not camp.is_empty()
	var j0 := int(floor((y - rad) / CELL))
	var j1 := int(floor((y + rad) / CELL)) + 1
	for i in range(int(floor((x - rad) / CELL)), int(floor((x + rad) / CELL)) + 1):
		for j in range(j0, j1):
			var cell: Variant = foes.get(Vector2i(i, j))
			if cell == null:
				continue
			for o in cell:
				if o.hp <= 0 or (dark and _in_dark(o)):
					continue
				var dx: float = o.x - x
				var dy: float = o.y - y
				var d: float = sqrt(dx * dx + dy * dy) - o.r  # to its edge: heroes are wider
				if d <= reach and d < bd:
					bd = d
					best = o
	return best


## The enemy a unit fights: the closest one in reach. It looks again every SEE_EVERY s, or at once
## when that one died, walked out of reach or into the dark. Heroes always look.
func _foe(u: Dictionary, dt: float) -> Variant:
	if not u.hero:
		u.see = float(u.get("see", 0.0)) - dt
		if u.see > 0.0:
			var o: Variant = u.tg
			if o == null:
				return null
			if o.hp > 0 and not _in_dark(o):
				var dx: float = o.x - u.x
				var dy: float = o.y - u.y
				if sqrt(dx * dx + dy * dy) - o.r <= u.range + u.r:
					return o
	# the first look is shorter for some, so that they don't all look in the same step
	u.see = SEE_EVERY if u.has("saw") else SEE_EVERY * fposmod(u.id * 0.37, 1.0)
	u.saw = true
	return _find_target(u.x, u.y, u.team, u.r, u.range)


## Everyone walks to the closest enemy in sight instead of marching past it.
## Returns false when there is nobody to go for.
func _hunt(u: Dictionary, dt: float) -> bool:
	u.look = float(u.get("look", _rng.randf() * LOOK_EVERY)) - dt
	if u.look <= 0.0:
		u.look = LOOK_EVERY
		u.prey = _find_target(u.x, u.y, u.team, u.r, float(B.sight))
	var o: Variant = u.get("prey")
	if o == null or o.hp <= 0 or u.y < 0.5:
		return false
	# an enemy that is already past walks away: let it go
	if mode != "castle" and (o.y - u.y) * u.team > 1.5:
		return false
	if not _way_open(u, o, dt):
		return false  # a wall in between: follow the road
	_walk_to(u, o.x, o.y, dt * (1.0 - u.slow))
	return true


## _way_free, looked at again every SEE_EVERY s or for another prey. Heroes always look.
func _way_open(u: Dictionary, o: Dictionary, dt: float) -> bool:
	if u.hero:
		return _way_free(u, o)
	u.way_t = float(u.get("way_t", 0.0)) - dt
	if u.way_t <= 0.0 or int(u.get("way_to", -1)) != int(o.id):
		u.way_t = SEE_EVERY
		u.way_to = o.id
		u.way = _way_free(u, o)
	return u.way


## Is there no wall on the straight line from u to o?
func _way_free(u: Dictionary, o: Dictionary) -> bool:
	var to := Vector2(o.x - u.x, o.y - u.y)
	var n := int(ceil(to.length() * 2.0))
	for i in range(1, n):
		var at := Vector2(u.x, u.y) + to * i / n
		for side in [-0.8, 0.8]:
			if at.y >= 0.0 and is_high(at.x + side * minf(u.r, 0.6), at.y):
				return false
	return true


## Walk toward (x, y) over low ground, the shortest way around high ground (8 directions,
## no cutting corners). Step counts per goal tile are worked out once and kept in _paths.
func _path_to(u: Dictionary, x: float, y: float, dt: float) -> void:
	var wi := int(W)
	var goal := _tile(x, y)
	if _low[goal] == 0:  # an orc pushed onto the edge: aim at the closest low tile next to it
		var bd := 1e9
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var t := _tile(x + dx, y + dy)
				var dd := Vector2(dx, dy).length()
				if _low[t] == 1 and dd < bd:
					bd = dd
					goal = t
	if not _paths.has(goal) and not _path_due and _paths.has(int(u.get("goal", -1))):
		goal = u.goal
	if not _paths.has(goal):
		_path_due = false
		var dist := PackedInt32Array()
		dist.resize(_low.size())
		dist.fill(-1)
		if _low[goal] == 1:
			dist[goal] = 0
			var q: Array = [goal]
			var head := 0
			while head < q.size():
				var c: int = q[head]
				head += 1
				for nb in _links[c]:
					if dist[nb] < 0:
						dist[nb] = dist[c] + 1
						q.append(nb)
		_paths[goal] = dist
	u.goal = goal
	var dist: PackedInt32Array = _paths[goal]
	var here := _tile(u.x, u.y)
	if here == goal or dist[here] < 0:
		_walk_to(u, x, y, dt)
		return
	var best := here
	for nb in _links[here]:
		if dist[nb] >= 0 and dist[nb] < dist[best]:
			best = nb
	_walk_to(u, float(best % wi) + 0.5, float(best / wi) + 0.5, dt)


## Low tiles one step from tile c: the 4 sides, and diagonals only when both sides are low.
func _steps_from(c: int, wi: int) -> Array:
	var out: Array = []
	var cx := c % wi
	var cy := c / wi
	var hi := int(H)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var nx: int = cx + d.x
		var ny: int = cy + d.y
		if nx < 0 or ny < 0 or nx >= wi or ny >= hi or _low[ny * wi + nx] == 0:
			continue
		if d.x != 0 and d.y != 0 and (_low[cy * wi + nx] == 0 or _low[ny * wi + cx] == 0):
			continue
		out.append(ny * wi + nx)
	return out


## Castle heroes go for the closest orc anywhere on the road, around the corners if needed.
## Returns false when there is none.
func _chase(u: Dictionary, dt: float) -> bool:
	u.look = float(u.get("look", 0.0)) - dt
	var o: Variant = u.get("prey")
	if u.look <= 0.0 or o == null or o.hp <= 0:
		u.look = LOOK_EVERY
		o = null
		var bd := 1e9
		# castle heroes hold the lower road (cc.hero_top): no camping at the orc gate
		var top: float = maxf(1.0, float(cc.get("hero_top", 1.0))) if mode == "castle" else 1.0
		for e in units:
			# above it only orcs that are already fighting (archers shooting down), so none hide there
			if e.team != u.team and e.hp > 0 and e.y > 1.0 and (e.y > top or e.tg != null):
				var d: float = Vector2(e.x - u.x, e.y - u.y).length()
				if d < bd:
					bd = d
					o = e
		u.prey = o
	if _turns(u, o, float(u.get("home_x", u.x)), float(cc.get("hero_row", u.y)), dt):
		return true
	if o == null:
		return false
	if _way_free(u, o):
		_walk_to(u, o.x, o.y, dt)
	elif not routes.is_empty():
		# around the high ground by the shortest way over the road. (It used to follow the orc's
		# route flow, which has no direction on the tiles where roads join, so a hero just below
		# a divider's tip walked into the tip and stood there while archers shot it.)
		_path_to(u, o.x, o.y, dt)
	elif o.y < u.y:
		_march(u, u.spd * dt)
	else:
		_walk_to(u, _lane_x(u, u.y + 1.0), u.y + 1.0, dt)
	return true


## Event heroes: the towers often kill the orc a hero goes for, and the next one is on the other side.
## Before it turns around, for that one or back to its place at (hx, hy), it stands for a moment;
## without that it trembled on the spot. True while it stands. Drawn-out walks one way go on.
func _turns(u: Dictionary, o: Variant, hx: float, hy: float, dt: float) -> bool:
	u.hold = maxf(0.0, float(u.get("hold", 0.0)) - dt)
	var way := Vector2(hx - u.x, hy - u.y) if o == null else Vector2(o.x - u.x, o.y - u.y)
	if way.length() < 0.2:
		return false
	way = way.normalized()
	var old: Vector2 = u.get("way_dir", Vector2.ZERO)
	if old.dot(way) < 0.0 and u.hold <= 0.0:
		u.hold = TURN_WAIT
		u.way_dir = Vector2.ZERO
		return true
	if u.hold > 0.0:
		return true
	u.way_dir = way
	return false


## One attack of a unit. charge: the first one hits that many times harder.
## explode: the attacker dies with it.
func _strike(u: Dictionary, tg: Dictionary, dmg: float) -> void:
	var def: Dictionary = u.def
	if def.has("charge") and not u.get("charged", false):
		u.charged = true
		dmg *= float(def.charge)
	_log_shot(u, u.team, tg, dmg)
	_hit(tg, dmg, maxf(float(def.get("splash", 0.0)), float(u.get("area", 0.0))), u.team, int(def.get("chain", 0)) + int(u.get("chain_x", 0)), def.role == "r")
	if def.get("explode", false):
		u.hp = 0.0


## Time to the next attack or orc. The numbers were balanced at 60 steps a second, where a wait
## ended with the first step past it (0.3 s took 19 steps), so it still lasts that long. What a step
## went past the end of the last wait counts for the next one, or 30 steps a second would be slower.
static func _wait(cd: float, over: float) -> float:
	if not _waits.has(cd):
		var left := cd
		var n := 0
		while left > 0.0:
			left -= 1.0 / 60.0
			n += 1
		_waits[cd] = n / 60.0 - 0.0001
	return _waits[cd] + clampf(over, -STEP, 0.0)


func _act(u: Dictionary, dt: float, army: float) -> void:
	var def: Dictionary = u.def
	if mode == "castle":
		_castle_act(u, dt)
		return
	if u.get("stun", 0.0) > 0.0:
		return
	if def.role == "s":
		_support(u, dt)
		# support units keep walking with their army, stopping only when enemies are in reach
		var near: Variant = _find_target(u.x, u.y, u.team, u.r, u.range * 0.6)
		if near == null:
			_advance(u, dt)
		return
	var tg: Variant = _foe(u, dt)
	u.tg = tg
	if tg != null:
		if u.get("back", false):
			u.back = false
		u.t -= dt * (1.0 + u.haste)
		if u.t <= 0:
			u.t = _wait(u.cd, u.t)
			var dmg: float = u.atk * (1.0 + float(u.get("dmgb", 0.0)))
			if u.hero:
				dmg += u.share * army
				var hs: Array = HeroPowers.shot(self, u, tg, dmg)
				tg = hs[0]
				dmg = hs[1]
			_strike(u, tg, dmg)
	elif not (_seek(u, dt) if u.team > 0 else _hunt(u, dt)):
		_advance(u, dt)


## Main lane troops and heroes: go for the closest orc anywhere on the map (back toward the base
## too), not only the ones in sight. Only with no orc left do they march on to the orc gates.
## Returns false when they should just advance.
func _seek(u: Dictionary, dt: float) -> bool:
	var o: Variant = u.get("prey")
	if not _side_orcs.is_empty():
		o = _side_prey(u, dt)
		if o == null:
			return false
		return _go_for(u, o, dt)
	u.look = float(u.get("look", _rng.randf() * LOOK_EVERY)) - dt
	if u.look <= 0.0 or o == null or o.hp <= 0:
		u.look = LOOK_EVERY
		var old: Variant = o if o != null and o.hp > 0 else null
		o = _find_target(u.x, u.y, u.team, u.r, float(B.sight))
		if o == null and float(u.get("far_look", 0.0)) > 0.0:
			o = old  # keep going for the far one until the next far look
		elif o == null:
			# nobody in sight: the closest orc anywhere (looked up once a second, it costs more)
			u.far_look = 1.0
			var bd := 1e9
			for e in units:
				if e.team != u.team and e.hp > 0 and e.y > -0.5:
					var d: float = Vector2(e.x - u.x, e.y - u.y).length_squared()
					if d < bd:
						bd = d
						o = e
		u.prey = o
	u.far_look = float(u.get("far_look", 0.0)) - dt
	if o == null:
		u.back = false
		return false
	return _go_for(u, o, dt)


func _go_for(u: Dictionary, o: Dictionary, dt: float) -> bool:
	var spd: float = dt * (1.0 - float(u.slow))
	if not _side_orcs.is_empty():
		return _go_on_road(u, o, dt, spd)
	if _way_open(u, o, dt):
		if not routes.is_empty():
			u.road_t = float(u.get("road_t", 0.0)) - dt
			if u.road_t <= 0.0:
				u.road_t = SEE_EVERY
				var to := Vector2(o.x - u.x, o.y - u.y)
				u.road = not u.get("back", false) and to.length() > LANE_FAR and to.normalized().dot(_flow[u.route][0][_tile(u.x, u.y)]) > 0.6
			if u.road:
				return false  # still far ahead: along the road, each in its lane
		_walk_to(u, o.x, o.y, spd)
		return true
	if routes.is_empty():
		if o.y <= u.y:
			return false  # ahead: the road leads there
		_march(u, u.spd * spd, true)
		return true
	# Ahead the road leads there. Behind (it got past, or it is on another road): the shortest way over
	# the roads, until there is a fight. Deciding again each step by who is higher up made a unit beside
	# an orc on the next road turn around every step and stay on the spot.
	if not u.get("back", false) and o.y <= u.y + BACK:
		return false
	u.back = true
	_path_to(u, o.x, o.y, spd)
	return true


## The same where the map has several roads. How it goes there is decided every GO_EVERY s, not each step:
## straight to an orc close by, along the road to one farther ahead, back over the road to one that got past.
func _go_on_road(u: Dictionary, o: Dictionary, dt: float, spd: float) -> bool:
	u.road_t = float(u.get("road_t", 0.0)) - dt
	if u.road_t <= 0.0 or int(u.get("road_to", -1)) != int(o.id):
		u.road_t = GO_EVERY
		u.road_to = o.id
		var far: PackedFloat32Array = _gate_far[u.route]
		if Vector2(o.x - u.x, o.y - u.y).length() < LANE_FAR and _way_free(u, o):
			u.go = 0
		elif u.get("back", false) or far[_tile(o.x, o.y)] > far[_tile(u.x, u.y)] + BACK:
			u.go = 1
			u.back = true
		else:
			u.go = 2
	if u.go == 2:
		return false
	if u.go == 0:
		_walk_to(u, o.x, o.y, spd)
	else:
		_path_to(u, o.x, o.y, spd)
	return true


## Layout maps: keep a unit off the high ground, sliding along the walls.
func _clamp_tiles(u: Dictionary) -> void:
	if u.team > 0:
		u.y = maxf(u.y, 0.3)
	if _low[_tile(u.x, u.y)] == 0 and u.has("px"):
		if _low[_tile(u.px, u.y)] == 1:
			u.x = u.px
		elif _low[_tile(u.x, u.py)] == 1:
			u.y = u.py
		else:
			u.x = u.px
			u.y = u.py
	# above the field (orcs waiting at a gate) the wall corners would push them back up
	if _edge[_tile(u.x, u.y)] == 0 or u.y < 0.0:
		return
	var m: float = minf(u.r, 0.6)
	var cx := int(floor(u.x))
	var cy := clampi(int(floor(u.y)), 0, int(H) - 1)
	for ty in range(cy - 1, cy + 2):
		for tx in range(cx - 1, cx + 2):
			if ty < 0 or ty >= int(H) or (tx >= 0 and tx < int(W) and _low[ty * int(W) + tx] == 1):
				continue
			var qx := clampf(u.x, tx, tx + 1.0)
			var qy := clampf(u.y, ty, ty + 1.0)
			var d := Vector2(u.x - qx, u.y - qy)
			var l := d.length()
			if l < m and l > 0.001:
				u.x += d.x / l * (m - l)
				u.y += d.y / l * (m - l)


## Keep a unit inside the low ground of its current row. It never jumps: at a corner it waits in its
## row while _march walks it sideways.
func _clamp(u: Dictionary) -> void:
	if not camp.is_empty():
		Camp.clamp_unit(self, u)
		return
	if not routes.is_empty():
		_clamp_tiles(u)
		return
	var x := _lane_x(u, u.y)
	if u.has("px") and absf(x - u.x) > NUDGE:
		u.y = u.py
		x = move_toward(u.x, _lane_x(u, u.y), NUDGE)
	u.x = x


func _front_ahead(u: Dictionary) -> bool:
	# support heroes stop when an ally melee line is just ahead of them
	for o in _near(u.x, u.y - 2.0, 2.0):
		if o.team == 1 and not is_same(o, u) and o.y < u.y - 0.5:
			return true
	return false


## The most extra attack speed a troop can get from all bonuses together (balance haste_cap).
static func haste_cap(B_: Dictionary) -> float:
	return float(B_.get("haste_cap", 1.5))


## Aura powers, recomputed every step before anyone acts:
## haste (allies attack faster), shield (allies take less damage), slow (orcs move slower).
func _auras() -> void:
	for u in units:
		u.haste = 0.0
		u.slow = 0.0
		u.shield = 0.0
	var sources: Array = []
	for u in units:
		if u.def.role == "s":
			sources.append(u)
	sources.append_array(towers)
	for s in sources:
		var def: Dictionary = s.def
		var rad: float = float(s.get("aura", def.range))
		var side: int = s.get("team", 1)
		for o in _near(s.x, s.y, rad):
			var dx: float = o.x - s.x
			var dy: float = o.y - s.y
			if dx * dx + dy * dy > rad * rad:
				continue
			if o.team == side:
				# troops add up every attack-speed bonus (Wesley, 2026-12-25); orcs keep the strongest one
				if side == 1:
					o.haste = minf(o.haste + float(def.get("haste", 0.0)) * float(s.get("hastem", 1.0)), haste_cap(B))
				else:
					o.haste = max(o.haste, float(def.get("haste", 0.0)))
				o.shield = max(o.shield, float(def.get("shield", 0.0)))
			elif not _in_dark(o):
				o.slow = max(o.slow, float(def.get("slow", 0.0)))


## Castle: heroes go for the closest orc and walk back when there is none; orcs march down
## and hit heroes in reach, or the gate once they reach the wall.
func _castle_act(u: Dictionary, dt: float) -> void:
	if not camp.is_empty():
		Camp.act(self, u, dt)
		return
	if u.get("stun", 0.0) > 0.0:
		return
	var def: Dictionary = u.def
	if u.team == 1 and def.role == "s":
		_support(u, dt)
		var o: Variant = _closest_enemy(u)
		if o != null and o.y > 1.0:
			if Vector2(o.x - u.x, o.y - u.y).length() > float(u.range) * 0.7:
				_walk_to(u, o.x, o.y, dt)
		else:
			_walk_to(u, float(u.home_x), float(cc.hero_row) + 0.8, dt)
		return
	if def.role == "s":  # orc shaman and drummer stay behind the ones at the gate
		_support(u, dt)
		if u.y < float(cc.gate_y) - 3.0 and _find_target(u.x, u.y, u.team, u.r, u.range * 0.6) == null:
			_castle_walk(u, dt)
		return
	var tg: Variant = _foe(u, dt)
	u.tg = tg
	if tg != null:
		u.t -= dt * (1.0 + u.haste)
		if u.t <= 0:
			u.t = _wait(u.cd, u.t)
			blow_of(u, tg)
		return
	if u.team == 1:
		if not _chase(u, dt):
			_walk_to(u, float(u.home_x), float(cc.hero_row), dt)
		return
	if _hunt(u, dt):
		return
	if u.y >= float(cc.gate_y) - float(u.range):
		u.t -= dt
		if u.t <= 0:
			u.t = _wait(u.cd, u.t)
			gate_hp -= u.atk
			if def.get("explode", false):
				u.hp = 0.0
			_log_shot(u, u.team, {"id": -1, "x": u.x, "y": float(cc.gate_y) + 0.6, "r": 0.0, "hp": 0.0})
		return
	_castle_walk(u, dt)


## One blow in an event: with the buffs and the headshots of the hero stars.
func blow_of(u: Dictionary, tg: Dictionary) -> void:
	var dmg: float = u.atk * (1.0 + float(u.get("dmgb", 0.0)))
	if u.hero:
		var hs: Array = HeroPowers.shot(self, u, tg, dmg)
		tg = hs[0]
		dmg = hs[1]
	_strike(u, tg, dmg)


## Castle orcs walk down their road: the single lane, or the paths of the castle layout.
func _castle_walk(u: Dictionary, dt: float) -> void:
	if routes.is_empty():
		_march(u, u.spd * dt * (1.0 - u.slow))
	else:
		_advance(u, dt)


func _closest_enemy(u: Dictionary) -> Variant:
	var best: Variant = null
	var bd := 1e9
	for e in units:
		if e.team != u.team and e.hp > 0:
			var d: float = Vector2(e.x - u.x, e.y - u.y).length_squared()
			if d < bd:
				bd = d
				best = e
	return best


func _walk_to(u: Dictionary, x: float, y: float, dt: float) -> void:
	var d := Vector2(x - u.x, y - u.y)
	if d.length() < 0.2:
		return
	var far := d.length()
	if far > 1.0 and not u.hero:
		_go(u, d / far, u.spd * dt)
		return
	var v := d / far * minf(far, u.spd * dt)
	u.x += v.x
	u.y += v.y


## Gives back a share of its full life, never above it; "healed" adds up what it got, for the
## drawing (BattleView empties it).
static func heal(o: Dictionary, share: float) -> void:
	var got := minf(float(o.maxhp) - float(o.hp), float(o.maxhp) * share)
	if got > 0.0:
		o.hp += got
		o.healed = float(o.get("healed", 0.0)) + got


func _support(u: Dictionary, dt: float) -> void:
	# attackers among them (the Sage) throw a bolt at the orc in reach; healers only face
	# an orc when they have something to cast at it, so no empty attack moves
	var foe: Variant = _find_target(u.x, u.y, u.team, u.r, u.range)
	u.tg = foe if float(u.atk) > 0.0 else null
	if foe != null and float(u.atk) > 0.0:
		u.bolt_t = float(u.get("bolt_t", 0.0)) - dt * (1.0 + u.haste)
		if u.bolt_t <= 0.0:
			u.bolt_t = _wait(u.cd, u.bolt_t)
			var dmg: float = u.atk * (1.0 + float(u.get("dmgb", 0.0)))
			if u.hero and mode != "castle":
				dmg += float(u.get("share", 0.0)) * _army_atk
			_strike(u, foe, dmg)
	u.t -= dt
	if u.t > 0:
		return
	u.t = _wait(u.cd, u.t)
	if mode == "castle" and u.team == 1:
		gate_hp = minf(gate_max, gate_hp + gate_max * float(u.def.get("heal", 0.0)) * float(u.get("healm", 1.0)) * float(cc.gate_heal_share))
	for o in _near(u.x, u.y, u.range):
		if o.team == u.team and Vector2(o.x - u.x, o.y - u.y).length() <= u.range:
			heal(o, float(u.def.get("heal", 0.0)) * float(u.get("healm", 1.0)))


func _log(e: Dictionary) -> void:
	if fx.size() < FX_MAX:
		fx.append(e)


## Call it before the damage: tg is the target (its id is -1 for the castle gate), dmg = for the Hunt's numbers.
func _log_shot(src: Dictionary, team: int, tg: Dictionary, dmg := 0.0) -> void:
	if fx_on:
		_log({"k": "shot", "def": src.def, "team": team, "x": src.x, "y": src.y, "tg": tg, "hero": src.get("hero", false), "castle": mode == "castle", "dmg": dmg,
			"splash": maxf(float(src.def.get("splash", 0.0)), float(src.get("area", 0.0)))})


func _hit(tg: Dictionary, dmg: float, splash: float, team: int, chain: int = 0, shot := false) -> void:
	if _in_dark(tg) and splash <= 0:
		return
	if splash <= 0:
		var k: float = (1.0 - tg.shield) * (1.0 - (float(tg.def.get("guard", 0.0)) if shot else 0.0))
		var before: float = tg.hp
		tg.hp -= dmg * k
		# a sword cuts through the small castle orcs; an arrow or a bullet stops at the first (Wesley, 2026-12-23)
		if mode == "castle" and team > 0 and not shot and before > 0.0 and tg.hp < 0.0 and _cc_crowd() > 1.0:
			_carry(tg, dmg - before / maxf(k, 0.05), team)
	else:
		for o in _near(tg.x, tg.y, splash):
			if o.team != team and not _in_dark(o) and Vector2(o.x - tg.x, o.y - tg.y).length() <= splash + o.r:
				o.hp -= dmg * (1.0 - o.shield)
	# chain: jump to the nearest other enemies within 2.5 S
	var hit := {tg.id: true}
	var cur: Dictionary = tg
	for i in chain:
		var best: Variant = null
		var bd := 2.5
		for o in _near(cur.x, cur.y, 2.5):
			if o.team == team or hit.has(o.id) or o.hp <= 0 or _in_dark(o):
				continue
			var d := Vector2(o.x - cur.x, o.y - cur.y).length()
			if d < bd:
				bd = d
				best = o
		if best == null:
			break
		best.hp -= dmg * 0.7
		if fx_on:
			_log({"k": "jump", "x": cur.x, "y": cur.y, "x2": best.x, "y2": best.y})
		hit[best.id] = true
		cur = best


## Castle crowd: one old orc is now crowd small ones, so what a single hit has left after a kill
## goes on to the closest orcs next to it (up to crowd - 1 of them), and a hit still clears
## as much of the horde as before.
func _carry(tg: Dictionary, left: float, team: int) -> void:
	var done := {tg.id: true}
	for i in int(_cc_crowd()) - 1:
		if left <= 0.0:
			return
		var best: Variant = null
		var bd := 1.6
		for o in _near(tg.x, tg.y, 1.6):
			if o.team == team or o.hp <= 0 or done.has(o.id) or _in_dark(o):
				continue
			var d := Vector2(o.x - tg.x, o.y - tg.y).length() - float(o.r)
			if d < bd:
				bd = d
				best = o
		if best == null:
			return
		done[best.id] = true
		var k: float = 1.0 - float(best.shield)
		var hp: float = best.hp
		best.hp -= left * k
		left -= hp / maxf(k, 0.05)


## Damage of one normal hit of a tower.
func tower_hit(t: Dictionary, army: float) -> float:
	var def: Dictionary = t.def
	var lv := float(tower_levels.get(def.id, 0))
	var dmg: float = def.atk * squad_mult(B, int(lv)) + def.share * (1.0 + float(B.prestige.share_per_level) * lv) * army
	dmg *= (1.0 + float(glory_up.get("walls", 0.0))) * (1.0 + tower_owned)
	if mode == "castle":
		dmg = float(def.atk) * float(cc.tower_atk) * castle_mult(cc, int(lv)) * (1.0 + tower_bonus)
	return dmg * float(def.get("dmg_k", 1.0)) * (1.0 + float(t.get("dmgb", 0.0)))


func _towers(dt: float, army: float) -> void:
	for t in towers:
		var def: Dictionary = t.def
		if def.role == "s" and def.atk <= 0:
			continue  # pure aura tower (handled in _auras)
		var tg: Variant = _find_target(t.x, t.y, 1, 0.0, def.range)
		t.tg = tg
		if tg == null:
			continue
		t.t -= dt * (1.0 + float(t.get("haste", 0.0)))
		if t.t <= 0:
			t.t = _wait(float(def.cd) / _shot_haste(def), t.t)
			var dmg := tower_hit(t, army)
			if def.has("spikes"):
				_burst(t, dmg)
				continue
			_log_shot(t, 1, tg, dmg)
			_hit(tg, dmg, float(def.get("splash", 0.0)), 1, int(def.get("chain", 0)), true)


## Spike post and frost tower: spikes or ice, each hits one of the closest orcs in range.
func _burst(t: Dictionary, dmg: float) -> void:
	var hits: Array = []
	for o in _near(t.x, t.y, float(t.def.range) + 1.5):
		if o.team < 0 and o.hp > 0 and not _in_dark(o):
			var d: float = Vector2(o.x - t.x, o.y - t.y).length() - o.r
			if d <= float(t.def.range):
				hits.append([d, o])
	hits.sort_custom(func(a, b): return a[0] < b[0])
	hits = hits.slice(0, int(t.def.spikes)).map(func(h): return h[1])
	if fx_on:
		_log({"k": "shot", "def": t.def, "team": 1, "x": t.x, "y": t.y, "tg": hits[0] if not hits.is_empty() else t.tg, "splash": 0.0, "hits": hits})
	for o in hits:
		_hit(o, dmg, 0.0, 1, 0, true)


## How hard a unit is to shove: by its size; heroes stand like rocks and a unit that is
## fighting (has a target) plants its feet, so a crowd of orcs can't push it back.
func _mass(u: Dictionary) -> float:
	if u.team > 0 and u.hero:
		return 1e6
	return u.r * u.r * (HOLD_GROUND if u.tg != null else 1.0)


## Units that overlap push each other apart, every pair once. It runs on plain number lists: with 300
## units there are thousands of pairs, and reading the unit dictionaries for each took most of a step.
func _separate() -> void:
	var n := units.size()
	var x := PackedFloat32Array()
	var y := PackedFloat32Array()
	var r := PackedFloat32Array()
	var s := PackedFloat32Array()    # room it takes among its own side
	var m := PackedFloat32Array()
	var side := PackedInt32Array()   # 2 = the player's, +1 = a hero
	x.resize(n)
	y.resize(n)
	r.resize(n)
	s.resize(n)
	m.resize(n)
	side.resize(n)
	var cw := int(W / CELL) + 4
	var ch := int(H / CELL) + 6
	var cells: Array[PackedInt32Array] = []
	cells.resize(cw * ch)
	for i in n:
		var u: Dictionary = units[i]
		x[i] = u.x
		y[i] = u.y
		r[i] = u.r
		s[i] = u.r * 0.7 if u.hero else u.s
		m[i] = _mass(u)
		side[i] = (2 if u.team > 0 else 0) + (1 if u.hero else 0)
		cells[clampi(int((u.y + 4.0) / CELL), 0, ch - 1) * cw + clampi(int((u.x + 3.0) / CELL), 0, cw - 1)].append(i)
	for c in cells.size():
		var own := cells[c]
		if own.is_empty():
			continue
		# the units of this cell, and of the next one and the three below: the others look at this one
		var near := own.duplicate()
		var cx := c % cw
		if cx + 1 < cw:
			near.append_array(cells[c + 1])
		if c + cw < cells.size():
			if cx > 0:
				near.append_array(cells[c + cw - 1])
			near.append_array(cells[c + cw])
			if cx + 1 < cw:
				near.append_array(cells[c + cw + 1])
		for a in own.size():
			var i := own[a]
			var xi := x[i]
			var yi := y[i]
			var ri := r[i]
			var sp := s[i]
			var si := side[i]
			for b in range(a + 1, near.size()):
				var o := near[b]
				var dx := x[o] - xi
				var dy := y[o] - yi
				var same := (si ^ side[o]) < 2
				var full := sp + s[o] if same else ri + r[o]
				var d2 := dx * dx + dy * dy
				if d2 >= full * full:
					continue
				var d := maxf(0.01, sqrt(d2))
				var me := m[i]
				var mo := m[o]
				if same and si != side[o]:
					# heroes push through their own troops instead of getting stuck behind them
					if si & 1:
						me = 1e6
					else:
						mo = 1e6
				var k := (0.5 if same else 1.0) * (full - d) / (me + mo) / d
				xi -= dx * k * mo
				yi -= dy * k * mo
				x[o] += dx * k * me
				y[o] += dy * k * me
			x[i] = xi
			y[i] = yi
	for i in n:
		var u: Dictionary = units[i]
		var moved := Vector2(x[i] - u.x, y[i] - u.y).length()
		if moved > PUSH:
			x[i] = u.x + (x[i] - u.x) * PUSH / moved
			y[i] = u.y + (y[i] - u.y) * PUSH / moved
		if u.tg == null and u.has("px"):
			# who walks up to a crowd that holds its ground stops there, instead of bouncing back each step
			var gx: float = u.x - u.px
			var gy: float = u.y - u.py
			var go := gx * gx + gy * gy
			if go > 1e-6:
				var net: float = (x[i] - u.px) * gx + (y[i] - u.py) * gy   # < 0: pushed further back than it walked
				if net < 0.0:
					var k := minf(-net / go, NUDGE / sqrt(go))
					x[i] += gx * k
					y[i] += gy * k
		u.x = x[i]
		u.y = y[i]


func _cleanup() -> void:
	var keep: Array = []
	for u in units:
		if u.hp <= 0:
			if fx_on:
				_log({"k": "death", "u": u})
			if u.team < 0:
				kills += 1
				gold_earned += u.gold * gold_mult
				level_gold += u.gold * gold_mult
			elif u.hero:
				_hero_dead[u.def.id] = HeroPowers.respawn_time(self, u, float(u.def.respawn))
			continue
		if mode == "castle":
			keep.append(u)
			continue
		if u.team < 0 and u.y > H - 1.0:
			base_hp -= 1.0 / crowd(map_index)
			escaped += 1
			if fx_on:
				_log({"k": "escape", "u": u})
			continue
		if u.team > 0 and not u.hero and u.y < 0.5 and state == "running":
			if routes.is_empty():
				_clear("top")  # a troop reached the top of the lane
			else:
				_take_gate(u.x)
		keep.append(u)
	units = keep
	if mode == "castle":
		if gate_hp <= 0.0:
			state = "failed"
		elif kills >= kill_target:
			_castle_level_up()
		return
	if base_hp <= 0.001:
		state = "failed"
	elif state == "running" and kills >= kill_target:
		_clear("kills")
	if state == "cleared":
		_map_won()   # after the loop: orcs can still die in the step that closes the last gate
