class_name BattleView
extends Control
## Runs the BattleSim and draws it. The still map (ground, trees, gates, wall), the darkness and the
## weather are in Ground; this node draws what moves: units, towers, health bars and hit flashes.

signal map_ended(cleared: bool)

const COLD := Color(0.62, 0.86, 1.25)  # orcs slowed by ice
const HIT_TIME := 0.12     # s a hit flash stays
const MAX_FLASHES := 14
const STRIDE := 1.5         # S walked in two steps
const RINGS := preload("res://art/rings.png")  # tools/art/bake_rings.js
const RING_R := 1.55        # radius of a heal or buff circle, in body radii
const HEAL_TIME := 1.5      # s one pulse of the heal circle runs
const BAR_TIME := 2.0      # s a life bar stays after the last hit

var ground: Ground
var force_look := ""       # development: always use this look
var sim: BattleSim
var sc := 20.0
var origin := Vector2.ZERO
var paused := false
var hud: Array = []        # buttons and plates over the battle: towers are not placed behind them
var _hud_known := false
var won_gold := 0.0        # victory gold of the last map won, for the win band
var fx := BattleFx.new()
var powers := Control.new()  # hero abilities: they shine through the night


func _ready() -> void:
	sim = BattleSim.new(Game.B)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_ground()
	start()


func _add_ground() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground = Ground.new(self)
	add_child(ground)
	add_child(ground.cover)  # first children: the HUD added later stays above the darkness
	powers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	powers.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	powers.draw.connect(func() -> void:
		if sim != null:
			fx.towers.draw_over(fx_look(powers))
			fx.heroes.draw_over(fx_look(powers)))
	add_child(powers)


## What HeroFx needs to draw on ci, this node or its layer above the darkness.
func fx_look(ci: CanvasItem) -> Dictionary:
	return {"ci": ci, "sim": sim, "sc": sc, "origin": origin, "area": size}


## Look of the current map: its place, light and weather.
func look() -> String:
	return force_look if force_look != "" else Looks.for_map(sim.places, sim.map_index)


## Row (S) of the top edge of the castle wall.
func wall_row() -> float:
	return float(sim.field.base_row) + 0.4


func start() -> void:
	fx.clear()
	Game.setup_map(sim)
	_find_covered()
	sim.start_map(Game.map)
	Analytics.event("level_start", {"map": Game.map})


## The buttons moved (camera cutout known): the towers are placed again.
func hud_moved() -> void:
	_hud_known = false


## Where the buttons are, in field units. Unknown until the screen has its size.
func _find_covered() -> void:
	sim.covered.clear()
	if size.x <= 0.0 or hud.is_empty():
		return
	_hud_known = true
	_layout()
	for c in hud:
		sim.covered.append(Rect2((c.position - origin) / sc, c.size.max(c.get_combined_minimum_size()) / sc))


func _process(delta: float) -> void:
	if not _hud_known and size.x > 0.0 and not hud.is_empty() and sim.mode != "castle":   # the first map started before the screen had its size
		_find_covered()
		sim.place_towers()
	# the War chest upgrade counts for offline gold too (it stays in gold_rate); a boost does not
	sim.gold_mult = Game.gold_mult() * (1.0 + Game.glory_up_value("gold"))
	var fast := Game.battle_speed()
	var hidden := is_covered()
	if not paused and sim.state == "running":
		sim.advance(delta, fast, not hidden)
		Game.earn(sim.take_gold(), delta)
		if sim.state == "cleared":
			var win := sim.take_win()
			won_gold = float(win[1])
			Game.earn(float(win[0]), 0.0)
			Analytics.event("level_complete", {"map": Game.map})
			map_ended.emit(true)
		elif sim.state == "failed":
			Analytics.event("level_fail", {"map": Game.map, "kills": sim.kills})
			map_ended.emit(false)
	if hidden:
		rest()
		return
	_sync_ground()
	fx.sync(sim, delta * fast)
	queue_redraw()


## Nobody sees this battle (the event is open over it, or the screen is black to save battery): it
## goes on, but nothing is drawn.
func is_covered() -> bool:
	return not is_visible_in_tree() or (paused and Events.viewing)


## No shots, effects or flashes are kept while nobody looks.
func rest() -> void:
	if sim != null and sim.fx_on:
		sim.fx_on = false
		sim.fx.clear()
		fx.clear()


func _exit_tree() -> void:
	if sim != null:
		sim.fx_on = false
		sim.fx.clear()


func _sync_ground() -> void:
	if sim != null and size.x > 0.0:
		_layout()
		ground.sync(look())


func _layout() -> void:
	# the bottom lane.hidden_rows S (where troops come in) sit below the screen edge
	var seen: float = sim.H - float(sim.field.get("hidden_rows", 0.0))
	sc = min(size.x / sim.W, size.y / seen)
	origin = Vector2((size.x - sim.W * sc) / 2.0, size.y - seen * sc)


func to_screen(x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * sc


func _draw() -> void:
	if sim == null:
		return
	_layout()
	# depth-sorted units and towers
	var items := _by_depth()
	var now := Time.get_ticks_msec() / 1000.0
	_draw_under(now)
	fx.towers.draw_under(fx_look(self))
	fx.heroes.draw_under(fx_look(self))
	fx.draw_bodies(self)
	_draw_drummers(now)
	for u in sim.units:  # on the ground: below every unit
		_draw_rings(u, now)
	var in_air: Array = []  # a leaping Warlord: above everyone
	var roofed := ground.visible  # units pass under the orc gates and the castle (Wesley, 2026-12-28)
	var on_wall: Array = []
	for u in items:
		if u.has("team"):
			if u.hero and u.team > 0 and not fx.heroes.leap(u).is_empty():
				in_air.append(u)
				continue
			_draw_unit(u, now)
		else:
			if roofed and u.y + float(u.def.r) > wall_row() - 0.8:
				on_wall.append(u)
			else:
				_draw_tower(u, now)
	if roofed:
		ground.draw_roof(self)
	for t in on_wall:
		_draw_tower(t, now)
	for u in in_air:
		_draw_unit(u, now)
	_reach_ready = true
	fx.draw_shots(self)
	_draw_over(now)
	powers.queue_redraw()
	_draw_marks(now)
	if Game.debug_lines:
		_draw_debug()


## Units and towers from the top of the screen to the bottom. Sorted by plain numbers (row and place
## in the list): much faster than comparing hundreds of units with a function.
func _by_depth() -> Array:
	var all: Array = sim.units.duplicate()
	all.append_array(sim.towers)
	var keys := PackedInt64Array()
	keys.resize(all.size())
	for i in all.size():
		keys[i] = (int((float(all[i].y) + 100.0) * 256.0) << 16) | i
	keys.sort()
	var out: Array = []
	out.resize(all.size())
	for i in keys.size():
		out[i] = all[keys[i] & 0xffff]
	return out


## More of an event's own drawing, under and over the units (EventView).
func _draw_under(_now: float) -> void:
	pass


func _draw_over(_now: float) -> void:
	pass


## Castle Siege: orc drummers standing on the earth between the roads (cc.drummers = spots in S).
const DRUMMER := preload("res://art/drummer.png")
const DRUM_FAR := 6.0     # S the beat of an orc drummer runs


func _draw_drummers(now: float) -> void:
	if sim.mode != "castle":
		return
	var spots: Array = sim.cc.get("drummers", [])
	if spots.is_empty():
		return
	for p in spots:
		var at := to_screen(float(p[0]), float(p[1]))
		var beat := fposmod(now, 0.6) / 0.6
		# a ring runs far and fades, only one at a time: every 4th beat sends one, 3 beats long, then a
		# rest (Wesley, 2026-12-28: fewer waves, the range is right); look only
		var k := fposmod(now, 0.6 * 4.0) / (0.6 * 3.0)
		if k < 1.0:
			draw_arc(at, (1.0 + DRUM_FAR * k) * sc, 0.0, TAU, 48, Color(1.0, 0.25, 0.15, 0.8 * (1.0 - k)), maxf(2.0, lerpf(0.2, 0.1, k) * sc))
		# they face the castle and stand still: only the arms beat the drum. Their own picture, drawn for
		# that side and never turned (Wesley, 2026-12-28)
		_draw_drummer(at, Art.body("drummer") * 1.25 * sc, 2 if beat < 0.25 else (1 if beat >= 0.5 and beat < 0.75 else 0))


func _draw_drummer(at: Vector2, r: float, pic: int) -> void:
	var m: Dictionary = Art.meta().drummer
	var cell := float(m.size)
	var s := cell * r / float(m.k)
	draw_texture_rect_region(DRUMMER, Rect2(at - Vector2(s, s) / 2.0, Vector2(s, s)), Rect2(pic * cell, 0, cell, cell))


## Circles under healed and buffed units (Wesley picked them, 2026-12-24): green with plus signs =
## gets life back, yellow turning dashes = faster attacks, red spikes = more damage, blue hexagon =
## takes less damage (or has the Oracle's extra life). Several at once lie one around the other.
## What holds a unit back lies closest to it, only the strongest one: ice spikes = frozen, stars =
## stunned, snowflakes = slowed (picked by Wesley, 2026-12-24).
func _draw_rings(u: Dictionary, now: float) -> void:
	if float(u.get("healed", 0.0)) > 0.0 and now - float(u.get("heal_at", -9.0)) > HEAL_TIME * 0.8:
		u.heal_at = now
		u.heal_part = float(u.healed) / float(u.maxhp)
		u.healed = 0.0
	var berserk: bool = u.team < 0 and sim.mode == "castle" and not sim.cc.get("drummers", []).is_empty()
	# most units have nothing to show
	if not berserk and u.haste <= 0.0 and u.slow <= 0.0 and u.shield <= 0.0 and u.hp <= u.maxhp * 1.001 \
			and float(u.get("stun", 0.0)) <= 0.0 and float(u.get("dmgb", 0.0)) <= 0.0 and now - float(u.get("heal_at", -9.0)) >= HEAL_TIME + 0.3:
		return
	if u.has("boss") or u.hp <= 0.0 or (u.hero and not fx.heroes.leap(u).is_empty()):
		return
	var at := to_screen(u.x, u.y)
	var r := Art.body_of(u, sim.mode == "castle") * sc * RING_R
	var spin := now + float(u.id) * 0.7
	# Castle Siege: the orc drummers make every orc faster (balance events.siege orc_speed) = berserk
	if berserk:
		_ring(8, at, r * 0.92, spin * 0.6)
		r *= 1.2
	if float(u.get("stun", 0.0)) > 0.0:
		_ring(6 if _frozen(u) else 5, at, r, 0.0 if _frozen(u) else spin)
		r *= 1.3
	elif float(u.slow) > 0.0:
		_ring(7, at, r, spin * 0.5)
		r *= 1.22
	if float(u.shield) > 0.0 or (float(u.hp) > float(u.maxhp) * 1.001 and not u.has("bubble")):
		_ring(4, at, r, spin * 0.35)
		r *= 1.14
	if float(u.haste) > 0.0:
		_ring(2, at, r, spin * 4.0)
		r *= 1.14
	if float(u.get("dmgb", 0.0)) > 0.0:
		_ring(3, at, r * (1.0 + 0.05 * sin(spin * 8.0)), spin * 0.9)
		r *= 1.2
	var age := now - float(u.get("heal_at", -9.0))
	if age < HEAL_TIME + 0.3:
		var k := minf(1.0, age / HEAL_TIME)
		var left := maxf(0.0, 1.0 - k * 1.15)
		var fade := 1.0 - clampf((age - HEAL_TIME) / 0.3, 0.0, 1.0)
		_ring(0, at, r * (0.75 + 0.25 * minf(1.0, k * 3.0)), 0.0, (0.35 + 0.65 * left) * fade)
		if left > 0.0:
			_ring(0, at, r * (0.8 + 0.55 * k), 0.0, 0.6 * left)
		for i in 4:
			var side := Vector2.ONE * r * 0.4
			var c := at + Vector2.from_angle(spin * 0.8 + i * TAU / 4.0) * r
			draw_texture_rect_region(RINGS, Rect2(c - side / 2.0, side), Rect2(256, 0, 256, 256), Color(1, 1, 1, (0.4 + 0.6 * left) * fade))


static func _frozen(u: Dictionary) -> bool:
	return float(u.get("stun", 0.0)) > 0.0 and float(u.get("ice", 0.0)) > 0.0


## One cell of the rings picture (its circle has a radius of 84 of the 256 px), turned by ang.
func _ring(cell: int, at: Vector2, r: float, ang: float, alpha := 1.0) -> void:
	var half := r * 128.0 / 84.0
	draw_set_transform(at, ang)
	draw_texture_rect_region(RINGS, Rect2(-half, -half, half * 2.0, half * 2.0), Rect2(cell * 256, 0, 256, 256), Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)


## Units turn toward where they walk and waddle a little; "ang" and "seen_hp" are only for drawing.
func _draw_unit(u: Dictionary, now: float) -> void:
	var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0)))
	var up := Vector2.UP if u.team > 0 else Vector2.DOWN
	var walking := v.length() > 0.35 and float(u.get("stun", 0.0)) <= 0.0
	# the way it has walked for a moment: a push in the crowd, or a short stop, doesn't turn it around
	var way: Vector2 = v.lerp(u.get("way_v", v), 0.9)
	u.way_v = way
	var want: float = up.angle_to(way) if way.length() > 0.5 else (float(u.get("ang", 0.0)) if u.has("ang") else 0.0)
	if u.tg != null and v.length() < 0.6 * float(u.spd):
		want = up.angle_to(Vector2(u.tg.x - u.x, u.tg.y - u.y))
	elif u.team < 0 and not walking and not sim.camp.is_empty():
		want = up.angle_to(Camp.centre(sim) - Vector2(u.x, u.y))  # beating on the bonfire
	u.ang = lerp_angle(float(u.get("ang", 0.0)), want, 0.15)
	u.gait = float(u.get("gait", float(u.id) * 0.37)) + (v.length() * get_process_delta_time() / STRIDE if not paused else 0.0)
	var body := Art.body_of(u, sim.mode == "castle")
	var grow := body / Art.body(u.def.id)
	var tint: Color = COLD if u.slow > 0.0 or _frozen(u) else Color.WHITE  # slowed and frozen ones are icy
	var at := to_screen(u.x, u.y)
	var pose := _pose(u, walking)
	var turn := 0.0    # in a blow (Melee) the body turns and one foot steps forward, the other stays put
	var step := 0.0
	var blow := Melee.NOTHING
	if u.team > 0 and Melee.has(u.def):
		blow = Melee.now(u, sim.lag, now)
		if not blow.is_empty():
			pose = blow.pose
			turn = blow.twist
			step = blow.step
		elif pose == Art.WIND or pose == Art.HIT:
			pose = Art.STAND
	elif u.has("jolt"):
		at += Melee.jolted(u, now) * sc
	if float(u.get("spin", 0.0)) > 0.0:  # the Champion's whirlwind
		u.ang = fx.heroes.spin_angle(u)
		pose = Art.STAND
		blow = Melee.NOTHING
	elif u.hero and u.def.id == "captain" and fx.heroes.bash_pose(u) >= 0:
		pose = fx.heroes.bash_pose(u)
		step = fx.heroes.bash_step(u)
		turn = 0.0
		blow = Melee.NOTHING
	elif u.hero and u.def.id != "captain" and fx.heroes.casting(u):
		pose = Art.HIT
		blow = Melee.NOTHING
	var jump: Array = fx.heroes.leap(u) if u.hero else []
	if not jump.is_empty():
		var high: float = jump[1]
		at = to_screen(jump[0].x, jump[0].y)
		Art.draw_prop(self, "dot", at, Art.body_of(u, false) * sc, Color(0, 0, 0, 0.4), 0.7)
		at.y -= high * sc
		grow *= 1.0 + 0.5 * high / HeroFx.LEAP_HIGH
		pose = Art.WIND
		blow = Melee.NOTHING
	if blow.is_empty() and step == 0.0:
		Art.draw_unit(self, u.def, u.team, at, sc * grow, u.ang, tint, pose)
	else:
		var left: bool = blow.get("left", true)   # the Captain's bash: his shield arm leads
		Melee.feet(self, u, at, body * sc, step, left, v.length() > 0.12, sc)
		var there := at + Vector2.UP.rotated(u.ang) * step * Melee.LEAN * sc
		Art.draw_unit(self, u.def, u.team, there, sc * grow, u.ang + turn, tint, pose, blow.get("flip", false))
		if not blow.is_empty():
			Melee.draw(self, u, blow, there, at, body, sc)
	if float(u.hp) < float(u.get("seen_hp", u.hp)) - 0.01:
		u.hurt_at = now
		if now - float(u.get("hit_at", -9.0)) > HIT_TIME:
			u.hit_at = now + fx.wait_for(u)  # flash when the arrow lands
	u.seen_hp = u.hp


## The top of a tower turns to its target, loads just before a shot and fires. "ang", "fired" (when it
## last shot) and "last_t" are only for drawing.
func _draw_tower(t: Dictionary, now: float) -> void:
	var id: String = t.def.id
	var c := to_screen(t.x, t.y)
	_draw_reach(t, c, now)
	if t.tg != null:
		t.ang = lerp_angle(float(t.get("ang", 0.0)), Vector2.UP.angle_to(Vector2(t.tg.x - t.x, t.tg.y - t.y)), 0.2)
	if t.t > float(t.get("last_t", 0.0)) + 0.01:
		t.fired = now
	t.last_t = t.t
	var since := now - float(t.get("fired", -9.0))
	var pose: int = [Art.STEP_A, Art.STAND, Art.STEP_B, Art.STAND][int(now * 5.0 + t.x) % 4]
	match id:
		"drum":  # left stick, right stick, left stick...
			var beat := fposmod(now, 0.9)
			pose = Art.STEP_A if beat < 0.14 else Art.STEP_B if beat >= 0.45 and beat < 0.59 else Art.WIND
			# each beat a ring runs out to the edge of the drum's reach, which stays faintly marked
			# (not in the Warlord Hunt, where the drum reaches the whole crater: Wesley, 2026-12-25)
			if not (sim.has_method("is_hunt") and sim.is_hunt()):
				var k := fposmod(now, 0.9) / 0.9
				var r0 := float(t.def.r) * sc
				var reach := float(t.def.range) * sc
				fx.ring(self, c, lerpf(r0, reach, ease(k, 0.5)), Color("e4ddc8"), 0.7 * (1.0 - k * k))
		"spike", "frost":  # empty after the shot, then new ones grow
			if since < 0.5:
				pose = Art.HIT
			elif since < 0.9:
				pose = Art.WIND
		_:
			if since < 0.16:
				pose = Art.HIT
			elif t.tg != null and t.t < minf(0.35, float(t.def.cd) * 0.35):
				pose = Art.WIND
	Art.draw_tower(self, t.def, c, sc, pose, float(t.get("ang", 0.0)))


var _reach_lv := {}       # tower id -> the level last seen, to notice a level-up
var _reach_at := {}       # tower id -> when its reach started to show
var _reach_ready := false # the first frame only records the levels (no flash on opening)
const REACH_SHOW := 1.8   # seconds the reach shows after a level-up or a new tower, fading out


## No tower shows its reach all the time (Wesley, 2026-12-23): after a level-up (or when it is
## built) its reach at the new level shows for a moment and fades out. Quick level-ups restart it.
func _draw_reach(t: Dictionary, c: Vector2, now: float) -> void:
	if sim.has_method("is_hunt") and sim.is_hunt():
		return   # Warlord Hunt: every tower reaches the boss, so no reach to show (Wesley, 2026-12-24)
	var id := str(t.def.id)
	var lv := int(t.get("lv", 0))
	if not _reach_lv.has(id) or int(_reach_lv[id]) != lv:
		if _reach_ready:
			_reach_at[id] = now
		_reach_lv[id] = lv
	var age := now - float(_reach_at.get(id, -99.0))
	if age >= REACH_SHOW:
		return
	var a := 1.0 - age / REACH_SHOW
	var col := Color(0.6, 0.85, 1.0) if id == "frost" else Color(0.95, 0.85, 0.55)
	var r := float(t.def.range) * sc
	draw_circle(c, r, Color(col, 0.10 * a))
	draw_arc(c, r, 0, TAU, 72, Color(col, 0.75 * a), 3.0)


## Picture of a unit: pull back just before a strike, strike just after it, else step or stand.
func _pose(u: Dictionary, walking: bool) -> int:
	var at_gate: bool = sim.mode == "castle" and u.team < 0 and not walking
	if u.tg != null or at_gate:
		var part := minf(0.2, float(u.cd) * 0.3)
		var t: float = float(u.get("bolt_t", u.t)) if u.def.role == "s" else float(u.t)
		if t > u.cd - part:
			return Art.HIT
		if t < part:
			return Art.WIND
	if not walking:
		return Art.STAND
	return [Art.STEP_A, Art.STAND, Art.STEP_B, Art.STAND][int(floor(u.gait * 4.0)) % 4]


## Hit flashes, and a life bar for every unit under attack: green = player, red = orcs.
func _draw_marks(now: float) -> void:
	var flashes := 0
	for u in sim.units:
		if u.has("boss"):   # his life is in the bar under the field
			continue
		if ground.under_castle(u.y):
			continue
		var c := to_screen(u.x, u.y)
		var since := now - float(u.get("hit_at", -9.0))
		if flashes < MAX_FLASHES and since >= 0.0 and since < HIT_TIME:
			flashes += 1
			Art.draw_prop(self, "star", c, Art.body_of(u, sim.mode == "castle") * 0.85 * sc)
		var healing := now - float(u.get("heal_at", -9.0))
		if u.hp < u.maxhp and minf(now - float(u.get("hurt_at", -9.0)), healing) < BAR_TIME:
			var big: bool = u.hero or u.def.r >= 0.6
			var br := Art.body_of(u, sim.mode == "castle")
			var w := br * 2.2 * sc
			var h := 5.0 if big else 4.0
			var p := Vector2(c.x - w / 2, c.y - br * sc * 1.15 - h - 2.0)
			var edge := 2.0 if big else 1.5
			draw_rect(Rect2(p, Vector2(w, h)).grow(edge), Art.INK)
			var full := clampf(u.hp / u.maxhp, 0.0, 1.0)
			draw_rect(Rect2(p, Vector2(w * full, h)), Art.HP_ORC if u.team < 0 else Art.HP_TROOP)
			if healing < HEAL_TIME:  # the part it just got back is lighter for a moment
				var part := minf(full, float(u.heal_part))
				draw_rect(Rect2(p + Vector2(w * (full - part), 0), Vector2(w * part, h)), Color(0.94, 1.0, 0.88, 1.0 - healing / HEAL_TIME))


## Debug overlay (menu toggle): target lines and movement arrows for every unit and tower.
func _draw_debug() -> void:
	for u in sim.units:
		var c := to_screen(u.x, u.y)
		if u.tg != null and is_instance_valid_dict(u.tg):
			var tg: Dictionary = u.tg
			draw_line(c, to_screen(tg.x, tg.y), Color(1, 0.3, 0.2, 0.55) if u.team < 0 else Color(0.4, 0.8, 1.0, 0.55), 1.0)
		var v := Vector2(float(u.get("vx", 0.0)), float(u.get("vy", 0.0)))
		if v.length() > 0.05:
			draw_line(c, c + v * sc * 0.5, Color(1, 1, 0.3, 0.8) if u.hero else Color(1, 1, 1, 0.45), 2.0 if u.hero else 1.0)
	for t in sim.towers:
		var p := to_screen(t.x, t.y)
		draw_arc(p, float(t.def.range) * sc, 0, TAU, 40, Color(1, 1, 1, 0.15), 1.0)
		if t.tg != null:
			var tg: Dictionary = t.tg
			draw_line(p, to_screen(tg.x, tg.y), Color(1, 0.9, 0.4, 0.7), 1.5)


static func is_instance_valid_dict(d: Variant) -> bool:
	return typeof(d) == TYPE_DICTIONARY and float(d.get("hp", 0.0)) > 0
