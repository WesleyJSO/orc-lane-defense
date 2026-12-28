class_name HuntView
extends RefCounted
## Pictures of the Warlord Hunt (HuntBattle): the lava crater, the boss in layers, the red areas of
## his big blow, falling armour, "Dodged!" and damage numbers. EventView (v below) calls sync() every
## frame, draw_under() before the units, draw_boss() in their order and draw_over() after them.
## The pictures are baked by tools/art/bake_hunt.js (bosses) and bake_places.js (crater, floor).

const CRATER_TEX := preload("res://art/hunt_crater.webp")
const FLOOR_TEX := preload("res://art/hunt_floor.webp")
const BOSSES := preload("res://art/hunt_bosses.png")
const CRATER := Rect2(-5.0, -4.0, 28.0, 29.0)   # what the crater picture covers, in S
const FLOOR_S := 14.4        # side of the floor picture in S; its floor has the radius FLOOR_R
const FLOOR_R := 6.4
const ROWS := 22.4           # rows of the field that must be in view
const BODY := 1.85           # drawn body radius of a boss in S
const EDGE := Color("120d0e")
const RED := Color("ff3b22")
const EMBER := Color("ff9b3d")
const LAND_S := 0.45         # s of the big blow's last pose, weapon on the ground
const GHOST_S := 0.4         # s a hero's trail stays after a leap
const HURT_S := 0.55         # s a hero hit by the big blow stays red
const SAFE_S := 0.55         # s a hero who got out shines
const DROP_S := 0.45         # s of his jump into the crater
const DUST_S := 0.8          # s a puff of dust stays
const MARK_S := 1.0          # s the cracks of a blow stay in the ground
## Arm poses of the atlas (tools/art/hunt.html): a few in between, not a smooth film (Wesley, 2026-12-24).
const REST := 0
const LIFT := 1
const RAISED := 2
const DOWN := 3
const LANDED := 4
const BACK := 5
const SWING := 6
const HIT := 7
const BEATEN := 8
const CHAIN := 3             # the kind with the ball and chain: the ball is drawn on its own
const FISTS := 4
const CHAIN_HAND := [Vector2(1.12, -0.72), Vector2(0.8, -0.6), Vector2(0.35, -0.45), Vector2(0.2, -1.0), Vector2(0.15, -1.25),
	Vector2(1.4, -0.1), Vector2(1.2, -0.92), Vector2(0.5, -1.15), Vector2(1.7, -0.5)]
const BALL := {REST: Vector2(1.95, -0.95), LIFT: Vector2(1.85, -0.2), BACK: Vector2(2.1, 0.35), SWING: Vector2(1.5, -1.45), HIT: Vector2(0.1, -2.05), BEATEN: Vector2(2.5, -1.35)}
## His stomp (HuntBattle._stomp): the lava wave runs out from his feet and hardens on the towers it meets.
const CROUCH_S := 0.5        # s he bends his knees before the jump
const WAVE_FROM := 3.0       # S from his feet where the wave comes out from under the floor
const WAVE_SPEED := 11.0     # S/s
const LAVA_R := 8.25         # the lava ends here
const CRUST_R := 1.32        # radius of a tower's base
const CRACK_S := 0.45        # s the crust takes to break off
const PLATE_R := 2.15        # the lava plate around it: wide enough to be seen past the biggest towers
const ARC_R := 2.3           # the orange arc (time left)
const PLATE_N := 13          # corners of the lava plate
const HOT := Color("ffb347")
const BITS_S := 0.8          # s a broken piece flies
const POP_S := 0.9           # s a number or "Dodged!" stays
const NUMBER_EVERY := 0.6    # s of damage added up in one number, for what no weapon did
const HIT_S := 0.85          # s the number of a blow stays
const MAX_HITS := 20
const HIT_BOX := Vector2(2.7, 0.8)   # room a number takes, in S
const POWERS := ["captain", "ranger", "warlord", "stormcaller", "champion", "burst"]   # abilities that hurt
## The small picture beside a number: what hit him. Others show their projectile (BattleFx.SHOTS).
const WEAPON := {"captain": "ic_sword", "champion": "ic_sword", "warlord": "ic_axe", "stormcaller": "ic_bolt", "lightning": "ic_bolt",
	"sharpshooter": "ic_bullet", "spike": "spike", "frost": "ice", "fire": "sling_fire", "burst": "crystal"}
## Where each piece sits on the boss, in body radii (he faces up).
const SPOTS := {
	"helm": [Vector2(0, -0.25)], "shoulder": [Vector2(-1.05, 0), Vector2(1.05, 0)],
	"weapon0": [Vector2(1.75, -0.8)], "weapon1": [Vector2(-1.9, -1.25), Vector2(1.9, -1.25)], "weapon2": [Vector2(1.2, -1.95)],
	"weapon3": [Vector2(1.95, -0.95)], "weapon4": [Vector2(-1.3, -0.6), Vector2(1.3, -0.6)],
}

var t := 0.0
var _struck := -9.0          # when he last hit
var _bits: Array = []        # flying armour: {at, v, spin, t, col, r}
var _pops: Array = []        # {at, text, t, col, fs}
var _hits: Array = []        # numbers of single blows: {at, text, t, prop, col, fs}
var _dealt := 0.0
var _seen := -1.0            # his life in the last frame
var _number_t := 0.0
var _side := 1.0
var _dust: Array = []        # {at, r, t, col}
var _rings: Array = []       # {at, r, t, time, col}
var _marks: Array = []       # cracks in the ground: {at, from, r, t, hot}
var _areas: Array = []       # the red ground of the running big blow
var _ghosts: Array = []      # the trail of a dodge: {def, at, ang, t}
var _leaps := {}             # hero id -> when his leap began
var _hurt := {}              # hero id -> when the big blow hit him
var _safe := {}              # hero id -> when he got out of it
var _shake := 0.0            # how far the picture jumps, in S
var _pose := REST
var _mirror := false         # this hit comes from the left hand
var _lean := 0.0             # he turns his shoulders with a hit
var _walk := 0.0             # steps while he turns
var _amp := 0.0
var _turn := 0.0
var _face := 0.0
var _stomped := -99.0        # when his feet last hit the ground
var _wave := false           # that stomp threw up lava
var _crust_on := false
var _crusted := {}           # tower place -> when the lava reached it for the first time
var _hot := {}               # tower place -> when the lava last reached it
var _cracked := {}           # tower place -> when its crust broke
var _boss_id: Variant = null # the hunt these belong to
var _waited := false         # he stood in view before the first pick: no jump into the crater
var _landed := false         # the thud of his jump was shown
var _down := false           # the thud of his fall was shown
var _ball := Vector2.ZERO
var _spin := 0.0
var _spin_a := 0.0
static var _meta: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/hunt_atlas.json"))
	return _meta


func clear() -> void:
	_bits.clear()
	_pops.clear()
	_hits.clear()
	_dust.clear()
	_rings.clear()
	_marks.clear()
	_ghosts.clear()
	_crusted.clear()
	_cracked.clear()
	_boss_id = null
	_shake = 0.0
	_seen = -1.0
	_dealt = 0.0


## Reads the events of this frame; call it before BattleFx.sync, which clears them.
func sync(sim: BattleSim, delta: float) -> void:
	t += delta
	var b: Dictionary = sim.hunt.boss
	if not is_same(_boss_id, sim.hunt):
		_new_boss(sim)
	if not sim.hunt.blow.is_empty():
		_areas = sim.hunt.blow.areas
	for e in sim.fx:
		match e.k:
			"dodge":
				_pop(Vector2(e.x, e.y - 1.1), TranslationServer.translate("Dodged!"), Color("9ff089"), 1.25, "hunt_dodge")
				_rings.append({"at": Vector2(e.x, e.y), "r": 1.5, "t": 0.0, "time": 0.45, "col": Color("8fe07a")})
				_safe[int(e.u.id)] = t
			"struck":
				_pop(Vector2(e.u.x, e.u.y - 1.1), "-" + Game.fmt(e.dmg), Color("ff6a55"), 1.2)
				_hurt[int(e.u.id)] = t
			"part":
				match str(e.part):
					"blow":
						_struck = t
						_blow_lands(sim)
					"stomp":
						_stomp_lands(sim)
					"helm", "shoulder", "weapon":
						_shatter(sim, str(e.part))
	for l in [_bits, _pops, _dust, _rings, _marks]:
		for x in l:
			x.t += delta
	for x in _bits:
		x.at += x.v * delta
		x.v *= 1.0 - minf(1.0, 2.5 * delta)
	_bits = _bits.filter(func(x): return x.t < BITS_S)
	_pops = _pops.filter(func(x): return x.t < POP_S)
	_dust = _dust.filter(func(x): return x.t < DUST_S)
	_rings = _rings.filter(func(x): return x.t < x.time)
	_marks = _marks.filter(func(x): return x.t < float(x.get("time", MARK_S)))
	_ghosts = _ghosts.filter(func(x): return x.t < GHOST_S)
	for g in _ghosts:
		g.t += delta
	for u in sim.units:   # the trail of a hero who leaps out of the red ground
		if u.team > 0 and HuntBattle.dashing(sim, u):
			if not _leaps.has(int(u.id)):
				_leaps[int(u.id)] = t
				_puff(Vector2(u.x, u.y), 0.4, Color("8fb4cc"))
			_ghosts.append({"def": u.def, "at": Vector2(u.x, u.y), "ang": Vector2.UP.angle_to(u.dodge - Vector2(u.x, u.y)), "t": 0.0})
		else:
			_leaps.erase(int(u.id))
	_shake = maxf(0.0, _shake - delta * 1.1)
	_move(sim, delta)
	_sync_crust(sim)
	var hp := float(b.hp)
	if _seen >= 0.0 and hp < _seen and int(sim.hunt.phase) != HuntBattle.ENTER:
		_dealt += _share(sim, _seen - hp)
	_seen = hp
	_number_t -= delta
	if _dealt >= 0.5 and _number_t <= 0.0:
		_side = -_side
		_pop(Vector2(b.x + _side * 2.9, b.y - 0.6 - 0.5 * _side), "-" + Game.fmt(_dealt), Color("ffe7b0"), 0.9)
		_dealt = 0.0
		_number_t = NUMBER_EVERY


## One number per blow (Wesley, 2026-12-26). The life he lost since the last frame goes to the blows that
## took it: each event gets its part as "lost", and BattleFx gives it back when that shot lands (land()).
## Returns what no blow explains.
func _share(sim: BattleSim, lost: float) -> float:
	var b: Dictionary = sim.hunt.boss
	var blows: Array = []
	var powers: Array = []
	var sum := 0.0
	for e in sim.fx:
		if e.k == "shot" and int(e.team) > 0 and is_same(e.tg, b) and float(e.get("dmg", 0.0)) > 0.0:
			blows.append(e)
			sum += float(e.dmg)
		elif e.k == "power" and (e.has("boss") and e.has("tower") or e.has("hero") and String(e.hero) in POWERS):
			powers.append(e)
	var k := float(sim.cc.hunt.shoulder_x) if HuntBattle.broken(sim, "shoulder") else 1.0
	if sum * k > lost or powers.is_empty() and sum * k > lost * 0.5:   # his last bit of life, or the shoulder broke just now
		k = lost / sum
	for e in blows:
		e.lost = float(e.dmg) * k
	var rest := maxf(0.0, lost - sum * k)
	if powers.is_empty() or rest < lost * 0.02:
		return rest
	for e in powers:
		e.lost = rest / powers.size()
		e.boss = b
	return 0.0


## Shows the numbers of the blows that landed in this frame; call it after BattleFx.sync.
func land(fx: BattleFx, delta: float) -> void:
	for h in _hits:
		h.t += delta
	_hits = _hits.filter(func(h): return h.t < HIT_S)
	for h in fx.landed():
		if float(h.lost) < 0.5:
			continue
		var id := String(h.id)
		var style: Array = BattleFx.SHOTS.get(id, BattleFx.ARROW)
		var prop := String(WEAPON.get(id, style[0]))
		if h.power and id == "captain":
			prop = "ic_shield"
		var big: bool = h.power or String(style[4]) in ["boom", "blast", "fire"]
		_hits.append({"at": _free_spot(h.at), "text": "-" + Game.fmt(h.lost), "t": 0.0, "prop": prop, "fs": 1.0 if big else 0.82,
			"col": Color("ffd34d") if h.power or prop in ["ic_sword", "ic_axe"] else Color("fff3d6")})
	while _hits.size() > MAX_HITS:
		_hits.pop_front()


## The spot of the blow, or the closest one beside it where no other number is.
func _free_spot(at: Vector2) -> Vector2:
	var best := at
	var least := INF
	for i in 13:   # the spot itself, then two rings around it
		var p := at + (Vector2.ZERO if i == 0 else Vector2.from_angle(i * TAU / 6.0 + 0.5 * (i / 7)) * Vector2(1.7, 0.9) * (1.0 if i < 7 else 1.8))
		var cost := 0.12 * p.distance_to(at)
		for h in _hits:
			var d: Vector2 = (p - (h.at - Vector2(0, _risen(h)))).abs() / HIT_BOX
			cost += maxf(0.0, 1.0 - d.x) * maxf(0.0, 1.0 - d.y) * (1.0 - float(h.t) / HIT_S)
		if cost < least:
			least = cost
			best = p
	return best


static func _risen(h: Dictionary) -> float:
	return 1.1 * (1.0 - pow(1.0 - float(h.t) / HIT_S, 3.0))


## They rise from the spot of the blow, a bit bigger at first, with the weapon on their left.
func _draw_hits(v: EventView) -> void:
	var font: Font = v.get_theme_font("font", "Label")
	for h in _hits:
		var fs := int(maxf(15.0, float(h.fs) * v.sc * (1.0 + 0.35 * maxf(0.0, 1.0 - float(h.t) / 0.12))))
		var w := font.get_string_size(h.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var side := fs * 1.05
		var at := v.to_screen(h.at.x, h.at.y - 0.3 - _risen(h)) - Vector2((w + side) / 2.0, 0)
		at.x = clampf(at.x, 6.0, maxf(6.0, v.size.x - w - side - 6.0))
		var a := clampf((1.0 - float(h.t) / HIT_S) * 4.0, 0.0, 1.0)
		v.draw_set_transform(at + Vector2(side * 0.36, -fs * 0.34), PI / 4.0)
		Art.draw_prop(v, h.prop, Vector2.ZERO, fs * 0.6, Color(1, 1, 1, a))
		v.draw_set_transform(Vector2.ZERO)
		at.x += side
		v.draw_string_outline(font, at, h.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(5, fs / 4), Color(Art.INK, a))
		v.draw_string(font, at, h.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(h.col, a))


func _new_boss(sim: BattleSim) -> void:
	_boss_id = sim.hunt
	_pose = REST
	_lean = 0.0
	_amp = 0.0
	_struck = -9.0
	_stomped = -99.0
	_face = float(sim.hunt.boss.face)
	_ball = BALL[REST]
	_waited = false
	_landed = false
	_down = false
	_areas = []


## Where the picture jumps to when something heavy hits the ground, in S (EventView moves everything).
func shake() -> Vector2:
	return Vector2(sin(t * 61.0), cos(t * 53.0)) * _shake


## Seconds since he started to come in (ENTER) or to fall (FALL).
static func _since(sim: BattleSim, key: String) -> float:
	return float(sim.cc.hunt[key]) - float(sim.hunt.t) - sim.lag


## Pose of the arms, steps, lean and ball for this frame.
func _move(sim: BattleSim, delta: float) -> void:
	var h: Dictionary = sim.hunt
	var b: Dictionary = h.boss
	var phase := int(h.phase)
	var was := _pose
	_pose = REST
	if phase == HuntBattle.ENTER:
		if sim.heroes.is_empty() and sim.towers.is_empty():
			_waited = true
		elif not _waited and not _landed and _since(sim, "enter_s") >= DROP_S:
			_landed = true
			_thud(Vector2(b.x, _stand_y(sim) + 0.4), 2.6)
	elif phase == HuntBattle.FALL:
		if h.t < float(sim.cc.hunt.fall_s) - 0.45:
			_pose = BEATEN
		if not _down and _since(sim, "fall_s") >= 0.7:
			_down = true
			_thud(Vector2(b.x, b.y - 0.4), 2.4)
	elif not h.blow.is_empty():
		var left := float(h.blow.t) + sim.lag
		_pose = LIFT if float(h.blow.time) - left < 0.15 else (DOWN if left < 0.12 else RAISED)
	elif _to_stomp(sim) < float(sim.cc.hunt.jump_s) + CROUCH_S:
		_pose = LIFT
	elif t - _struck < LAND_S:
		_pose = LANDED
	elif t - _struck < LAND_S + 0.15:
		_pose = SWING
	elif b.tg != null and float(h.stun) <= 0.0:
		var to := float(b.t)
		var ago := float(b.cd) - to
		if ago < 0.16:
			_pose = HIT
		elif ago < 0.28 or to < 0.12:
			_pose = SWING
		elif to < 0.34:
			_pose = BACK
	if _pose == BACK and was != BACK:
		_mirror = not _mirror and int(h.kind) in [1, FISTS]
	var side := -1.0 if _mirror else 1.0
	var lean: float = {BACK: 0.13, SWING: 0.02, HIT: -0.15}.get(_pose, 0.0)
	_lean = lerpf(_lean, lean * side, minf(1.0, delta * 18.0))
	# steps while he turns
	var d := angle_difference(_face, float(b.face)) / maxf(delta, 0.001)
	_face = float(b.face)
	var busy := phase == HuntBattle.FIGHT and absf(d) > 0.12
	_amp = move_toward(_amp, 1.0 if busy else 0.0, delta * 5.0)
	_turn = lerpf(_turn, clampf(d, -1.5, 1.5) if busy else 0.0, minf(1.0, delta * 6.0))
	_walk += delta * 13.0
	if int(h.kind) == CHAIN:
		_move_ball(sim, delta)


## The ball: circles over his head, flies down the lane, comes back.
func _move_ball(sim: BattleSim, delta: float) -> void:
	var h: Dictionary = sim.hunt
	var far := Vector2(0, -(float(_areas[0].r) / BODY - 0.4)) if not _areas.is_empty() else BALL[HIT]
	_spin += delta * 1.5 if _pose == REST else delta * 7.0
	match _pose:
		RAISED:
			var gone := float(h.blow.time) - float(h.blow.t)
			_spin_a += delta * (5.0 + 6.0 * gone)
			_ball = _ball.lerp(Vector2(0.35 + cos(_spin_a) * 1.7, -0.45 + sin(_spin_a) * 1.5), minf(1.0, delta * 22.0))
		DOWN:
			_ball = _ball.lerp(far, clampf(delta / maxf(0.02, float(h.blow.t) + delta), 0.0, 1.0))
		LANDED:
			_ball = far
		_:
			_spin_a = 0.0
			var pace := 6.0 if t - _struck < 1.3 else 20.0
			_ball = _ball.lerp(BALL.get(_pose, BALL[REST]), minf(1.0, delta * pace))


## Seconds until his feet land; INF when he does not stomp.
static func _to_stomp(sim: BattleSim) -> float:
	var h: Dictionary = sim.hunt
	if int(h.phase) != HuntBattle.FIGHT or float(h.stun) > 0.0 or not h.blow.is_empty() or float(h.land) > 0.0 or sim.towers.is_empty():
		return INF
	if not HuntBattle.jumping(sim) and not HuntBattle._heroes(sim).is_empty():
		return INF
	return float(h.stomp_t) + sim.lag


## His feet come down: with nobody in front of him the lava jumps, too.
func _stomp_lands(sim: BattleSim) -> void:
	var b: Dictionary = sim.hunt.boss
	var at := Vector2(b.x, b.y)
	_stomped = t
	_wave = float(sim.hunt.crust) > 0.0
	_thud(at, 2.6, Color("ffd9a0"))
	_shake = 0.4
	_marks.append({"at": at, "from": 1.6, "r": 3.6, "t": 0.0, "hot": true, "time": 3.0})
	if _wave:
		_pop(at - Vector2(0, 2.6), TranslationServer.translate("STOMP!"), EMBER, 1.5, "", true)


static func _tower_at(tw: Dictionary) -> Vector2:
	return Vector2(tw.x, tw.y)


## The crust starts when the wave gets to a tower and breaks off when its time is over.
func _sync_crust(sim: BattleSim) -> void:
	var on := float(sim.hunt.crust) > 0.0
	var b: Dictionary = sim.hunt.boss
	for tw in sim.towers:
		var at := _tower_at(tw)
		var hit := _stomped + 0.05 + maxf(0.0, at.distance_to(Vector2(b.x, b.y)) - WAVE_FROM) / WAVE_SPEED
		if on and _wave and t >= hit and float(_hot.get(at, -99.0)) < hit:
			_hot[at] = t
			if not _crusted.has(at):
				_crusted[at] = t
				_cracked.erase(at)
				_pop(at - Vector2(0, 2.5), TranslationServer.translate("Slower!"), HOT, 0.85)
	if _crust_on and not on:
		for at in _crusted:
			_cracked[at] = t
		_crusted.clear()
	_crust_on = on
	for at in _cracked.keys():
		if t - float(_cracked[at]) >= CRACK_S:
			_cracked.erase(at)


## Something heavy hits the ground.
func _thud(at: Vector2, r: float, col := EMBER) -> void:
	_shake = maxf(_shake, 0.3)
	_puff(at, r)
	_rings.append({"at": at, "r": r * 1.6, "t": 0.0, "time": 0.4, "col": col})


func _puff(at: Vector2, r: float, col := Color("9a8a84")) -> void:
	_dust.append({"at": at, "r": r, "t": 0.0, "col": col})


## The big blow comes down on the red ground: dust, a wave, cracks, and the ground shakes.
func _blow_lands(sim: BattleSim) -> void:
	var hot := int(sim.hunt.kind) == FISTS
	_shake = 0.4 if not HuntBattle.broken(sim, "weapon") else 0.25
	for a in _areas:
		var at := Vector2(a.x, a.y)
		match str(a.k):
			"circle":
				var spell := int(sim.hunt.kind) == 2
				_puff(at, float(a.r) * 0.8, Color("7dff6a") if spell else Color("9a8a84"))
				_rings.append({"at": at, "r": float(a.r), "t": 0.0, "time": 0.4, "col": Color("7dff6a") if spell else EMBER})
				if not spell:
					_marks.append({"at": at, "from": 0.2, "r": float(a.r) * 0.95, "t": 0.0, "hot": false})
			"cone":
				var m := at + Vector2.from_angle(float(a.a)) * float(a.r) * 0.62
				_puff(m, float(a.r) * 0.38)
				_rings.append({"at": m, "r": float(a.r) * 0.45, "t": 0.0, "time": 0.35, "col": EMBER})
			"lane":
				var way := Vector2.from_angle(float(a.a))
				for i in range(2, 7):
					_puff(at + way * float(a.r) * i / 6.0, float(a.half) * 0.9)
				_rings.append({"at": at + way * float(a.r) * 0.92, "r": float(a.half) * 1.6, "t": 0.0, "time": 0.35, "col": EMBER})
			"ring":
				_puff(at + Vector2.UP.rotated(float(sim.hunt.boss.face)) * 2.4, 1.3)
				_rings.append({"at": at, "r": minf(float(a.r), 7.0), "t": 0.0, "time": 0.5, "col": EMBER})
				_marks.append({"at": at, "from": 1.9, "r": float(a.r), "t": 0.0, "hot": hot})


static func _stand_y(sim: BattleSim) -> float:
	return HuntBattle.center(sim).y - float(sim.cc.hunt.up)


func _pop(at: Vector2, text: String, col: Color, fs: float, icon := "", title := false) -> void:
	_pops.append({"at": at, "text": text, "t": 0.0, "col": col, "fs": fs, "icon": icon, "title": I18n.ui_font(true, true) if title else null})


## Where the pieces of a part are now, in S.
func _spots(sim: BattleSim, part: String) -> Array:
	var b: Dictionary = sim.hunt.boss
	if part == "weapon" and int(sim.hunt.kind) == CHAIN and int(sim.hunt.phase) == HuntBattle.FIGHT:
		return [Vector2(b.x, b.y) + _ball.rotated(float(b.face)) * BODY]
	var l: Array = SPOTS[part if part != "weapon" else "weapon%d" % int(sim.hunt.kind)]
	return l.map(func(p): return Vector2(b.x, b.y) + (p as Vector2).rotated(float(b.face)) * BODY)


func _shatter(sim: BattleSim, part: String) -> void:
	for at in _spots(sim, part):
		for i in 7:
			var a := i * TAU / 7.0 + randf()
			_bits.append({"at": at, "v": Vector2.from_angle(a) * randf_range(3.0, 7.0), "spin": randf_range(-9.0, 9.0), "t": 0.0,
				"col": Color("6b737d") if i % 3 else Color("f2b23c"), "r": randf_range(0.22, 0.45)})


# ---------- under the units ----------

func draw_under(v: EventView) -> void:
	var sim := v.sim
	var h: Dictionary = sim.hunt
	var c := HuntBattle.center(sim)
	v.draw_rect(Rect2(Vector2.ZERO, v.size), EDGE)
	v.draw_texture_rect(CRATER_TEX, Rect2(v.to_screen(CRATER.position.x, CRATER.position.y), CRATER.size * v.sc), false)
	_draw_bubbles(v, c)
	_draw_wave(v, c)
	var k := float(h.floor_r) / FLOOR_R
	var side := FLOOR_S * k * v.sc
	var glow := 0.5 + 0.5 * sin(t * 2.2)
	if h.fury:   # the lava rises: its edge glows
		v.draw_circle(v.to_screen(c.x, c.y), float(h.floor_r) * v.sc * 1.045, Color(1.0, 0.75, 0.3, 0.5 + 0.4 * glow))
	v.draw_texture_rect(FLOOR_TEX, Rect2(v.to_screen(c.x, c.y) - Vector2(side, side) / 2.0, Vector2(side, side)), false)
	for at in _crusted:   # hot light around the towers' feet
		var a := clampf((t - float(_crusted[at])) * 5.0, 0.0, 1.0) * (0.8 + 0.2 * sin(t * 6.0))
		Art.draw_prop(v, "glow", v.to_screen(at.x, at.y), PLATE_R * 1.35 * v.sc, Color(1.0, 0.42, 0.12, 0.8 * a))
		_draw_plate(v, at, t - float(_crusted[at]), t - float(_hot[at]), 0.0)
	for at in _cracked:
		_draw_plate(v, at, 9.0, 9.0, clampf((t - float(_cracked[at])) / CRACK_S, 0.0, 1.0))
	_draw_marks(v, c, float(h.floor_r))
	_draw_areas(v, h.blow, sim.lag)


## Slow bubbles in the lava ring.
func _draw_bubbles(v: EventView, c: Vector2) -> void:
	for i in 12:
		var age := fposmod(t * 0.45 + i * 0.37, 1.0)
		var turn := floorf(t * 0.45 + i * 0.37)
		var a := i * TAU / 12.0 + turn * 1.7
		var at := c + Vector2.from_angle(a) * (7.35 + 0.35 * sin(i * 5.0 + turn))
		v.draw_arc(v.to_screen(at.x, at.y), (0.1 + 0.4 * age) * v.sc, 0.0, TAU, 16, Color(1.0, 0.87, 0.5, 0.8 * (1.0 - age)), maxf(1.5, 0.1 * v.sc))


## The wave of a stomp: rings on the lava, running out from his feet (the floor is drawn over it).
func _draw_wave(v: EventView, c: Vector2) -> void:
	var r := WAVE_FROM + (t - _stomped) * WAVE_SPEED
	if not _wave or r > 15.0:
		return
	var from := Vector2(v.sim.hunt.boss.x, v.sim.hunt.boss.y)
	var fade := clampf((15.0 - r) / 4.0, 0.0, 1.0)
	for l in [[0.0, 0.95, Color("ff5a14"), 0.55], [-0.15, 0.5, HOT, 0.9], [-0.05, 0.2, Color("fff1b8"), 1.0]]:
		var pts := PackedVector2Array()
		for i in 73:
			var p := from + Vector2.from_angle(i * TAU / 72.0) * (r + float(l[0]))
			if p.distance_to(c) < LAVA_R - float(l[1]) * 0.5:
				pts.append(v.to_screen(p.x, p.y))
				continue
			_line(v, pts, Color(l[2], float(l[3]) * fade), float(l[1]) * v.sc)
			pts.clear()
		_line(v, pts, Color(l[2], float(l[3]) * fade), float(l[1]) * v.sc)


static func _line(v: EventView, pts: PackedVector2Array, col: Color, w: float) -> void:
	if pts.size() > 1:
		v.draw_polyline(pts, col, w)


## The plate of lava under a tower (Wesley's pick, 2026-12-27): hot at first, then dark rock with glowing
## cracks. since = s since it came, heat = s since the last wave, off 0..1 = four pieces breaking away.
func _draw_plate(v: EventView, at: Vector2, since: float, heat: float, off: float) -> void:
	var grow := clampf(since * 5.0, 0.0, 1.0)
	if grow < 0.05 or off >= 1.0:
		return
	var c := v.to_screen(at.x, at.y)
	var seed_ := at.x * 3.1 + at.y * 1.7
	var r := PLATE_R * v.sc
	var cool := clampf((heat - 0.4) / 2.4, 0.0, 1.0)
	var dark := minf(1.0, cool * 1.6)
	var a := 1.0 - off
	var rim := PackedVector2Array()
	for i in PLATE_N:
		var ang := (i + (_noise(seed_ + i) - 0.5) * 0.5) * TAU / PLATE_N
		rim.append(Vector2.from_angle(ang) * r * (0.95 + 0.13 * _noise(seed_ + i * 3.0) - (0.09 if i % 2 else 0.0)) * grow)
	var pieces: Array = [[0, PLATE_N]] if off <= 0.0 else [[0, 3], [3, 6], [6, 9], [9, PLATE_N]]
	for x in pieces:
		var pts := PackedVector2Array()
		var move := Vector2.ZERO
		if off > 0.0:
			for i in range(int(x[0]), int(x[1]) + 1):
				pts.append(rim[i % PLATE_N])
				move += rim[i % PLATE_N]
			pts.append(Vector2.ZERO)
			move = move.normalized() * off * r * 0.45
		else:
			pts = rim.duplicate()
		var body := PackedVector2Array()   # the lit edge stays free at the top left
		for i in pts.size():
			body.append(c + move + pts[i] * 0.93 + Vector2(0.05, 0.07) * v.sc * grow)
			pts[i] += c + move
		v.draw_colored_polygon(pts, Color(Color("ff9a3d").lerp(Color("907a7a"), dark), a))
		v.draw_colored_polygon(body, Color(Color("ff6a1f").lerp(Color("6e585a"), dark), a))
		pts.append(pts[0])
		v.draw_polyline(pts, Color(Art.INK, a), maxf(2.5, 0.14 * v.sc), true)
		for i in range(int(x[0]), int(x[1])):
			if i % 2 == 0:
				var q := rim[i]
				var side := rim[(i + 1) % PLATE_N].orthogonal() * -0.07
				var crack := PackedVector2Array([c + move + q * 0.62, c + move + q * 0.82 + side, c + move + q * 0.97])
				v.draw_polyline(crack, Color(Color("c23d0c").lerp(Color("1d1414"), cool), a), maxf(2.5, 0.18 * v.sc))
				v.draw_polyline(crack, Color(Color("fff1b8").lerp(Color("ff8a2a"), cool), a), maxf(1.5, 0.09 * v.sc))


## A fixed 0..1 for a place, the same in every frame.
static func _noise(n: float) -> float:
	return fposmod(sin(n * 127.1) * 43758.5, 1.0)


## Sparks and the orange arc (time left) of every slowed tower.
func _draw_crusts(v: EventView) -> void:
	var left := clampf((float(v.sim.hunt.crust) + v.sim.lag) / float(v.sim.cc.hunt.crust_s), 0.0, 1.0)
	for at in _crusted:
		var heat := t - float(_hot[at])
		var c := v.to_screen(at.x, at.y)
		if heat < 0.5:
			for j in 10:
				var d := Vector2.from_angle(_noise(j + at.x) * TAU) * CRUST_R * (0.8 + heat * 3.0 * (0.5 + _noise(j * 7.0 + at.y)))
				v.draw_circle(c + (d - Vector2(0, heat * 0.75)) * v.sc, 0.14 * v.sc, Color(Art.INK, 1.0 - heat / 0.5))
				v.draw_circle(c + (d - Vector2(0, heat * 0.75)) * v.sc, 0.09 * v.sc, Color(HOT if j % 2 else Color("ff6a1f"), 1.0 - heat / 0.5))
		for l in [[0.27, Art.INK], [0.14, HOT]]:
			v.draw_arc(c, ARC_R * v.sc, -PI / 2.0, -PI / 2.0 + TAU * left, 40, l[1], float(l[0]) * v.sc)


## Cracks that a blow leaves in the floor for a moment.
func _draw_marks(v: EventView, c: Vector2, floor_r: float) -> void:
	for m in _marks:
		var grow := clampf(float(m.t) / 0.2, 0.0, 1.0)
		var a := 1.0 - pow(float(m.t) / float(m.get("time", MARK_S)), 2.0)
		for i in 11:
			var ang := i * TAU / 11.0 + 0.2
			var pts := PackedVector2Array()
			var r := float(m.from)
			while r < float(m.r) * grow:
				var p: Vector2 = m.at + Vector2.from_angle(ang) * r
				if p.distance_to(c) > floor_r:
					break
				pts.append(v.to_screen(p.x, p.y))
				ang += 0.12 * sin(i * 3.0 + r * 4.0) / maxf(0.6, r * 0.5)
				r += 0.6
			if pts.size() > 1:
				v.draw_polyline(pts, Color(Color("7a2408") if m.hot else Color("231b1b"), a), maxf(3.0, 0.28 * v.sc))
				if m.hot:
					v.draw_polyline(pts, Color(Color("ffb347"), a), maxf(1.5, 0.12 * v.sc))


## The red ground of a big blow: the outline shows all of it, the fill grows until it lands.
func _draw_areas(v: EventView, blow: Dictionary, lag: float) -> void:
	if blow.is_empty():
		return
	var k := clampf(1.0 - (float(blow.t) + lag) / float(blow.time), 0.0, 1.0)
	for a in blow.areas:
		if a.k == "ring":
			_draw_ring_area(v, a, k)
			continue
		var pts := area_points(a)
		var full := PackedVector2Array()
		var fill := PackedVector2Array()
		for p in pts:
			full.append(v.to_screen(p.x, p.y))
			var q := Vector2(a.x, a.y).lerp(p, maxf(0.05, k))
			if a.k == "lane":   # full width, growing away from him
				var along := (p - Vector2(a.x, a.y)).rotated(-float(a.a))
				q = Vector2(a.x, a.y) + Vector2(along.x * maxf(0.05, k), along.y).rotated(float(a.a))
			fill.append(v.to_screen(q.x, q.y))
		v.draw_colored_polygon(full, Color(RED, 0.22))
		v.draw_colored_polygon(fill, Color(RED, 0.32))
		full.append(full[0])
		v.draw_polyline(full, Color(Art.INK, 0.8), maxf(4.0, 0.3 * v.sc))
		v.draw_polyline(full, Color(RED, 0.75 + 0.25 * sin(t * 18.0)), maxf(2.0, 0.15 * v.sc))


## All of the floor but a circle around him.
func _draw_ring_area(v: EventView, a: Dictionary, k: float) -> void:
	const N := 56
	var at := Vector2(a.x, a.y)
	var c := HuntBattle.center(v.sim)
	var floor_r := float(v.sim.hunt.floor_r)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	var grown := PackedVector2Array()
	for i in N + 1:
		var d := Vector2.from_angle(i * TAU / N)
		# from the boss along d to the edge of the floor
		var o := at - c
		var edge := -o.dot(d) + sqrt(maxf(0.0, pow(o.dot(d), 2.0) - o.length_squared() + floor_r * floor_r))
		var r1 := maxf(float(a.r0), minf(float(a.r), edge))
		for x in [[inner, float(a.r0)], [outer, r1], [grown, minf(r1, lerpf(float(a.r0), float(a.r), k))]]:
			var p: Vector2 = at + d * float(x[1])
			x[0].append(v.to_screen(p.x, p.y))
	for l in [[outer, 0.22], [grown, 0.32]]:
		var rim: PackedVector2Array = l[0]
		for i in N:
			if rim[i].distance_to(inner[i]) > 1.0 and rim[i + 1].distance_to(inner[i + 1]) > 1.0:
				v.draw_colored_polygon(PackedVector2Array([inner[i], rim[i], rim[i + 1], inner[i + 1]]), Color(RED, float(l[1])))
	for line in [inner, outer]:
		v.draw_polyline(line, Color(Art.INK, 0.8), maxf(4.0, 0.3 * v.sc))
		v.draw_polyline(line, Color(RED, 0.75 + 0.25 * sin(t * 18.0)), maxf(2.0, 0.15 * v.sc))


## Outline of a circle, cone or lane area, in S.
static func area_points(a: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var at := Vector2(a.x, a.y)
	if a.k == "circle":
		for i in 36:
			pts.append(at + Vector2.from_angle(i * TAU / 36.0) * float(a.r))
	elif a.k == "lane":
		for q in [Vector2(1.0, -1), Vector2(float(a.r), -1), Vector2(float(a.r), 1), Vector2(1.0, 1)]:
			pts.append(at + Vector2(q.x, q.y * float(a.half)).rotated(float(a.a)))
	else:
		pts.append(at)
		for i in 17:
			pts.append(at + Vector2.from_angle(float(a.a) + float(a.half) * (i / 8.0 - 1.0)) * float(a.r))
	return pts


# ---------- heroes and the big blow ----------

## A leaping hero is drawn here (bigger, off the ground, with a trail); false = draw him as always.
func draw_leap(v: EventView, u: Dictionary) -> bool:
	if not HuntBattle.dashing(v.sim, u):
		return false
	var grow := Art.body_of(u, true) / Art.body(u.def.id)
	for g in _ghosts:
		if is_same(g.def, u.def):
			Art.draw_unit(v, g.def, 1, v.to_screen(g.at.x, g.at.y), v.sc * grow, g.ang, Color(0.55, 0.85, 1.0, 0.6 * (1.0 - float(g.t) / GHOST_S)), Art.STEP_A)
	var k := clampf((t - float(_leaps.get(int(u.id), t))) / float(v.sim.cc.hunt.dodge_s), 0.0, 1.0)
	var high := sin(PI * k)
	u.ang = Vector2.UP.angle_to((u.dodge as Vector2) - Vector2(u.x, u.y))
	var c := v.to_screen(u.x, u.y)
	Art.draw_prop(v, "dot", c, Art.body_of(u, true) * v.sc, Color(0, 0, 0, 0.4), 0.7)
	Art.draw_unit(v, u.def, 1, c - Vector2(0, 0.7 * high * v.sc), v.sc * grow * (1.0 + 0.3 * high), u.ang, Color(0.9, 1.1, 1.3), Art.STEP_A)
	return true


## After the blow: green light on a hero who got out, a red flash on one who was hit.
func draw_mark(v: EventView, u: Dictionary) -> void:
	var c := v.to_screen(u.x, u.y)
	var grow := Art.body_of(u, true) / Art.body(u.def.id)
	var hurt := 1.0 - (t - float(_hurt.get(int(u.id), -9.0))) / HURT_S
	if hurt > 0.0:
		Art.draw_unit(v, u.def, 1, c + Vector2(sin(t * 70.0) * 0.12 * v.sc, 0), v.sc * grow, float(u.get("ang", 0.0)), Color(2.0, 0.25, 0.2, hurt))
	var safe := 1.0 - (t - float(_safe.get(int(u.id), -9.0))) / SAFE_S
	if safe > 0.0:
		Art.draw_prop(v, "glow", c, 1.6 * v.sc, Color(0.45, 1.0, 0.4, 0.7 * safe))


# ---------- the boss ----------

func draw_boss(v: EventView, u: Dictionary) -> void:
	var h: Dictionary = v.sim.hunt
	var c := v.to_screen(u.x, u.y)
	var r := BODY * v.sc
	var ang := float(u.face) + _lean
	var tint := Color.WHITE
	var phase := int(h.phase)
	var breath := 1.0 + 0.02 * sin(t * 2.6)
	var size := 1.0
	var shade := 1.0          # size and strength of his shadow
	if phase == HuntBattle.ENTER:   # he jumps into the crater and lands with a thud
		c = v.to_screen(u.x, _stand_y(v.sim))
		if not _waited:
			var e := _since(v.sim, "enter_s")
			var k := clampf(e / DROP_S, 0.0, 1.0)
			size = lerpf(2.3, 1.0, k * k)
			shade = lerpf(0.45, 1.0, k)
			tint.a = clampf(e / 0.15, 0.0, 1.0)
			if e > DROP_S:
				breath -= 0.18 * exp(-(e - DROP_S) * 9.0) * cos((e - DROP_S) * 16.0)
	elif phase == HuntBattle.FALL:   # he sways, tips over backwards and lies there for a moment
		var e := _since(v.sim, "fall_s")
		var k := pow(clampf((e - 0.3) / 0.4, 0.0, 1.0), 2.0)
		ang += 0.12 * sin(e * 11.0) * (1.0 - k) + 0.55 * k
		c += Vector2(0, 0.8 * k * v.sc).rotated(float(u.face))
		breath = 1.0 - 0.05 * k
		var g := 1.0 - 0.4 * k
		tint = Color(g, g, g, clampf(float(h.t) / 0.3, 0.0, 1.0))
	elif h.fury:
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		Art.draw_prop(v, "glow", c, r * 2.1, Color(1.0, 0.25, 0.1, 0.55 + 0.3 * pulse))
		tint = Color(1.35 + 0.25 * pulse, 0.85, 0.8)
		breath += 0.02 * sin(t * 11.0)
	if not h.blow.is_empty():   # he strains under the raised weapon
		ang += 0.025 * sin(t * 40.0) * clampf(1.0 - float(h.blow.t) / float(h.blow.time), 0.0, 1.0)
	var to_stomp := _to_stomp(v.sim)
	var jump_s := float(v.sim.cc.hunt.jump_s)
	if to_stomp < jump_s:   # both feet off the ground
		var high := sin(PI * clampf(1.0 - to_stomp / jump_s, 0.0, 1.0))
		size = 1.0 + 0.42 * high
		shade = 1.0 - 0.4 * high
	elif to_stomp < jump_s + CROUCH_S:
		breath -= 0.13 * clampf((jump_s + CROUCH_S - to_stomp) / (CROUCH_S * 0.7), 0.0, 1.0)
	elif t - _stomped < 0.8:
		breath -= 0.2 * exp(-(t - _stomped) * 7.0) * cos((t - _stomped) * 16.0)
	ang += 0.05 * _amp * sin(_walk)
	Art.draw_prop(v, "dot", c + Vector2(0, 0.35 * v.sc), r * 1.75 * shade, Color(0, 0, 0, 0.4 * tint.a * shade), 0.85)
	c.y -= maxf(0.0, size - 1.0) * 1.5 * v.sc if to_stomp < jump_s else 0.0
	var wide := 0.18 if t - _stomped < 0.6 else 0.0   # his feet stay apart for a moment
	var stunned: bool = float(h.stun) > 0.0 and phase == HuntBattle.FIGHT
	if stunned:
		ang += 0.16 * sin(t * 3.4)
	var kind := int(h.kind)
	var body := Transform2D(ang, Vector2(2.0 - breath, breath) * size, 0.0, c)
	var whole := not HuntBattle.broken(v.sim, "weapon")
	var arms := "arms%d_%d_%d" % [kind, _pose, 1 if whole or kind == CHAIN else 0]
	var top: bool = meta().top.has(float(_pose))
	for side in [-1.0, 1.0]:
		_layer(v, "foot", r, tint, body * Transform2D(0.0, Vector2(side * (0.52 + wide), -0.42 + side * 0.4 * _amp * sin(_walk)) * r))
	var sway := 0.05 * sin(t * 1.7) - 0.16 * _turn
	_layer(v, "cape%d" % kind, r, tint, body * Transform2D(Vector2(1, 0), Vector2(sway, 1.0 + 0.03 * sin(t * 2.3)), Vector2.ZERO))
	_layer(v, "body%d" % kind, r, tint, body)
	if not top:
		_arms(v, arms, r, tint, body, kind, whole)
	_layer(v, "pads0" if HuntBattle.broken(v.sim, "shoulder") else ("pads%d" % kind if kind >= CHAIN else "pads1"), r, tint, body)
	_layer(v, "head_bare" if HuntBattle.broken(v.sim, "helm") else "head%d" % kind, r, tint, body)
	if top:
		_arms(v, arms, r, tint, body, kind, whole)
	v.draw_set_transform(Vector2.ZERO)
	if phase == HuntBattle.FIGHT:
		if str(h.focus) != "":
			_draw_focus(v, str(h.focus))
		if stunned:
			for i in 4:
				var a := t * 4.0 + i * TAU / 4.0
				Art.draw_prop(v, "star", c + Vector2(cos(a) * 1.1, sin(a) * 0.55 - 0.9) * v.sc, 0.42 * v.sc)


func _arms(v: EventView, id: String, r: float, tint: Color, body: Transform2D, kind: int, whole: bool) -> void:
	var lifted := _pose == RAISED or _pose == DOWN
	if kind == CHAIN and not lifted:
		_draw_chain(v, r, tint, body, whole, 1.0)
	_layer(v, id, r, tint, body * Transform2D(Vector2(-1.0 if _mirror and _pose in [BACK, SWING, HIT] else 1.0, 0), Vector2(0, 1), Vector2(0, 0.02 * r * sin(t * 2.6 + 0.8))))
	if kind == CHAIN and lifted:
		_draw_chain(v, r, tint, body, whole, 1.25)


## Chain links from his right hand to the ball (or to the torn end), hanging a little.
func _draw_chain(v: EventView, r: float, tint: Color, body: Transform2D, whole: bool, size: float) -> void:
	var from: Vector2 = CHAIN_HAND[_pose]
	var to := _ball if whole else from + (_ball - from).limit_length(maxf(0.75, (_ball - from).length() * 0.7))
	var mid := (from + to) / 2.0 + Vector2(0.0, 0.0 if _pose == RAISED else 0.12)
	var n := maxi(2, roundi(from.distance_to(to) / 0.19))
	for i in n + 1:
		var k := float(i) / n
		var p := from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		var way := (mid - from).lerp(to - mid, k)
		_layer(v, "link%d" % (i % 2), r, tint, body * Transform2D(way.angle(), p * r))
	_layer(v, "ball" if whole else "hook", r, tint, body * Transform2D(_spin if whole else (to - from).angle() + PI / 2.0, Vector2(size, size), 0.0, to * r))


## One trimmed picture of the atlas, placed by m; r = body radius in px.
static func _layer(ci: CanvasItem, id: String, r: float, tint: Color, m: Transform2D) -> void:
	var a: Array = meta().ids[id]
	var k := r / float(meta().k)
	ci.draw_set_transform_matrix(m)
	ci.draw_texture_rect_region(BOSSES, Rect2(float(a[4]) * k, float(a[5]) * k, float(a[2]) * k, float(a[3]) * k), Rect2(a[0], a[1], a[2], a[3]), tint)


## Gold marks around the piece the heroes are breaking; the arc is what is left of it.
func _draw_focus(v: EventView, part: String) -> void:
	var p: Dictionary = v.sim.hunt.parts[part]
	var left := clampf(float(p.hp) / float(p.max), 0.0, 1.0)
	for at in _spots(v.sim, part):
		var c := v.to_screen(at.x, at.y)
		var r := (1.15 + 0.05 * sin(t * 5.0)) * v.sc
		var w := maxf(2.0, 0.16 * v.sc)
		v.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Art.INK, w * 2.0)
		v.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Color("f2b23c"), w)
		for i in 4:
			var d := Vector2.from_angle(t * 0.9 + i * TAU / 4.0)
			var tip := c + d * r * 0.86
			var back := c + d * r * 1.32
			var side := d.orthogonal() * r * 0.18
			v.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color("f2b23c"))
			v.draw_polyline(PackedVector2Array([tip, back + side, back - side, tip]), Art.INK, maxf(1.5, 0.08 * v.sc))


# ---------- over the units ----------

func draw_over(v: EventView) -> void:
	_draw_crusts(v)
	for x in _dust:
		var k := float(x.t) / DUST_S
		for i in 9:
			var at: Vector2 = x.at + Vector2.from_angle(i * 2.4 + x.at.x) * float(x.r) * (0.4 + 0.7 * sqrt(k)) * (0.8 + 0.25 * sin(i * 5.0))
			v.draw_circle(v.to_screen(at.x, at.y), (0.16 + 0.1 * (i % 3)) * (1.0 + k) * v.sc, Color((x.col as Color).darkened(0.2 * (i % 2)), 0.7 * (1.0 - k)))
	for x in _rings:
		var k := float(x.t) / float(x.time)
		var c := v.to_screen(x.at.x, x.at.y)
		var r := float(x.r) * (0.3 + 0.7 * ease(k, 0.6)) * v.sc
		v.draw_arc(c, r, 0.0, TAU, 40, Color(Art.INK, 1.0 - k), 0.32 * v.sc)
		v.draw_arc(c, r, 0.0, TAU, 40, Color(x.col, 1.0 - k), 0.18 * v.sc)
	for x in _bits:
		var k := float(x.t) / BITS_S
		var r := float(x.r) * v.sc
		v.draw_set_transform(v.to_screen(x.at.x, x.at.y) - Vector2(0, sin(PI * k) * 1.2 * v.sc), float(x.spin) * float(x.t))
		var pts := PackedVector2Array([Vector2(-r, -r * 0.7), Vector2(r * 0.8, -r), Vector2(r, r * 0.6), Vector2(-r * 0.4, r)])
		v.draw_colored_polygon(pts, Color(x.col, 1.0 - k * k))
		pts.append(pts[0])
		v.draw_polyline(pts, Color(Art.INK, 1.0 - k * k), maxf(1.5, 0.1 * v.sc))
	v.draw_set_transform(Vector2.ZERO)
	# embers rising from the lava
	for i in 26:
		var age := fposmod(t * (0.10 + 0.05 * fposmod(i * 0.618, 1.0)) + i * 0.137, 1.0)
		var x := fposmod(i * 0.3819, 1.0) * v.size.x + sin(t * 1.3 + i) * 0.5 * v.sc
		var at := Vector2(x, v.size.y * (1.05 - 1.1 * age))
		v.draw_circle(at, (0.06 + 0.05 * (i % 3)) * v.sc, Color(EMBER, 0.85 * sin(PI * age)))
	_draw_hits(v)
	for p in _pops:
		var font: Font = p.title if p.title != null else v.get_theme_font("font", "Label")
		var k := float(p.t) / POP_S
		var fs := int(maxf(16.0, float(p.fs) * v.sc))
		var w := font.get_string_size(p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := v.to_screen(p.at.x, p.at.y - 1.1 * ease(k, 0.5)) - Vector2(w / 2.0, 0)
		at.x = clampf(at.x, 6.0, maxf(6.0, v.size.x - w - 6.0))
		var a := clampf((1.0 - k) / 0.35, 0.0, 1.0)
		v.draw_string_outline(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(5, fs / 4), Color(Art.INK, a))
		v.draw_string(font, at, p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p.col, a))
		if p.icon != "":
			var side := fs * 1.1
			v.draw_texture_rect(Art.icon(p.icon), Rect2(at + Vector2(-side * 1.05, -side * 0.85), Vector2(side, side)), false, Color(1, 1, 1, a))
