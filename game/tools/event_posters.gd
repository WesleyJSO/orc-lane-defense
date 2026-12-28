extends Node
## Makes art/poster_<type>.webp, the battle pictures of the "next event" pop-up (scripts/next_event_ui.gd),
## from the real battle. Rerun when an event's place or units look different. Needs a (virtual) screen:
##   xvfb-run -a -s "-screen 0 1440x3120x24" godot --path game --fixed-fps 25 --audio-driver Dummy --resolution 1440x3120 res://tools/event_posters.tscn
## Only some of them: add -- horde (or hunt, siege).

const SIZE := Vector2i(963, 495)   # 642 x 330 in the pop-up, at 1.5x for sharp phones
## the part shown: its middle (S on the field) and its width in the 720-wide layout of the event screen
const CROP := {"hunt": [9.0, 11.775, 640.0], "horde": [16.0, 21.5, 427.5], "siege": [9.0, 24.67, 600.0]}
const UNITS := {"hunt": [6, 3], "horde": [6, 3], "siege": [6, 3]}   # towers, heroes
const TOWERS := {"hunt": ["cannon", "lightning", "fire", "ballista", "arrow", "catapult"],
	"siege": ["cannon", "lightning", "fire", "ballista", "arrow", "catapult"], "horde": ["cannon", "arrow", "fire", "lightning", "ballista", "catapult"]}
const HEROES := ["champion", "warlord", "stormcaller"]
const ORCS := ["grunt", "grunt", "goblin", "shield_orc", "brute", "orc_archer", "wolf_rider"]
const HUNT_LEVEL := 47   # its boss is the one with two axes
const FIRE := Vector2(16.0, 20.6)   # the bonfire of the Horde Night

var main: Control


func _ready() -> void:
	Events.online = false
	Chat.online = false
	Game.reset()
	Game.debug_lines = false   # no reach circles, no lines to the targets
	Game.prestige_told = true
	Game.consent = 0
	Game.tutorial_step = 9
	Game.daily_last_day = 999999
	Game.hero_stars = {"champion": 4, "warlord": 3, "stormcaller": 3}   # units players dream of
	Game.tower_stars = {"arrow": 2, "cannon": 3, "ballista": 2, "fire": 3, "lightning": 3, "catapult": 2}
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(4)
	main._ads_offer_due = false
	var only := OS.get_cmdline_user_args()
	for ty in CROP:
		if CROP.keys().any(func(k): return only.has(k)) and not only.has(ty):
			continue
		main._close_popup()
		Events.test_event(ty)
		main.open_events()
		await _frames(3)
		await _fight(ty)
		_hide_controls()
		await _frames(1)
		main.event_ui.view._reach_at.clear()   # no reach circles of the new towers
		for u in Events.sim.units:   # no life bars
			u.hp = u.maxhp
		for i in 3:   # no damage numbers
			main.event_ui.view.hunt._hits.clear()
			main.event_ui.view.hunt._pops.clear()
			await _frames(1)
		await RenderingServer.frame_post_draw
		_save(ty)
		Engine.time_scale = 1.0
		Events.set_process(true)
		main.event_ui.close()
		await _frames(3)
	Game.reset()
	get_tree().quit()


func _fight(ty: String) -> void:
	seed(7)
	Events.st.gold = 1e12
	for i in UNITS[ty][0]:
		if Events.build("tower"):
			Events.st.offer.ids[0] = TOWERS[ty][i]
			Events.pick_offer(TOWERS[ty][i])
	for i in UNITS[ty][1]:
		if Events.build("hero"):
			Events.st.offer.ids[0] = HEROES[i]
			Events.pick_offer(Events.st.offer.ids[0])
	Events.set_process(false)
	Events._start_sim()
	Events.sim._rng.seed = 5
	match ty:
		"horde": await _horde_fight()
		"hunt": await _hunt_fight()
		"siege": await _siege_fight()


## The boss lifts his two axes over three heroes (Wesley's pick, 2026-12-28).
func _hunt_fight() -> void:
	var s: BattleSim = Events.sim
	var h: Dictionary = s.cc.hunt
	s.start_castle(s.cc, HUNT_LEVEL)
	var b: Dictionary = s.hunt.boss
	b.y = HuntBattle.center(s).y - float(h.up)   # he is already there
	b.atk = 0.0
	s.hunt.t = 0.0
	s.hunt.blow_t = 99.0
	var heroes: Array = s.units.filter(func(u): return u.team > 0)
	for u in heroes:
		u.maxhp = 1e9
		u.hp = 1e9
	for i in 51:
		s.hunt.focus = ""   # no mark on his armour
		b.hp = b.maxhp
		s.hunt.seen_hp = b.hp
		for k in 3:
			var at: Vector2 = Vector2(b.x, b.y) + Vector2.from_angle(PI / 2.0 + [0.15, 1.3, -1.15][k]) * [3.9, 4.2, 4.5][k]
			heroes[k].x = at.x
			heroes[k].y = at.y
		Events.castle_step(0.04)
		await _frames(1)
		if i == 15:   # the big blow, on the hero in the middle
			s.hunt.blow_t = 0.0
			s.hunt.aim = heroes[0]
	Engine.time_scale = 0.001


## A crowd of orcs against three heroes before the gate (Wesley's pick, 2026-12-28), set by hand like the Horde Night.
func _siege_fight() -> void:
	var s: BattleSim = Events.sim
	s.cc.erase("drummers")   # no red spikes around every orc
	var heroes: Array = s.units.filter(func(u): return u.team > 0)
	var stand: Array[Vector2] = [Vector2(6.7, 26.7), Vector2(9.0, 27.1), Vector2(11.3, 26.7)]
	var put := stand.duplicate()
	for i in 4000:
		var p := Vector2(s._rng.randf_range(5.8, 12.2), s._rng.randf_range(17.0, 26.0))
		if put.size() < 60 and not put.any(func(q: Vector2) -> bool: return p.distance_to(q) < 0.95):
			put.append(p)
			_orc(ORCS[s._rng.randi() % ORCS.size()], p)
	_immortal()
	for i in 26:
		s.gate_hp = s.gate_max
		for k in 3:
			heroes[k].x = stand[k].x
			heroes[k].y = stand[k].y
		Events.castle_step(0.04)
		await _frames(1)


## Nobody falls while the picture is made.
func _immortal() -> void:
	for u in Events.sim.units:
		u.maxhp = 1e9
		u.hp = 1e9


## Two warbosses reach the bonfire with a crowd of orcs (Wesley's pick, 2026-12-28). The scene is set by hand
## and then fights for a moment, nearly in slow motion, so that arrows, axes and lightning are in the air.
func _horde_fight() -> void:
	Engine.time_scale = 0.02
	var s: BattleSim = Events.sim
	s.tower_levels["fire_reach"] = 20
	_orc("warboss", FIRE + Vector2(4.6, -1.4))
	_orc("warboss", FIRE + Vector2(-4.8, -1.9))
	var put: Array[Vector2] = []
	for i in 1500:
		var far := sqrt(s._rng.randf_range(3.4 * 3.4, 12.5 * 12.5))
		var p := FIRE + Vector2.from_angle(s._rng.randf_range(0.0, TAU)) * far
		if put.size() < 125 and not put.any(func(q: Vector2) -> bool: return p.distance_to(q) < 0.95):
			put.append(p)
			_orc(ORCS[s._rng.randi() % ORCS.size()], p)
	var heroes: Array = s.units.filter(func(u): return u.team > 0)
	for i in 2:
		heroes[i].x = FIRE.x + (2.6 if i == 0 else -2.6)
		heroes[i].y = FIRE.y - 1.2
	_immortal()
	for i in 20:
		s.camp.quiet = 0.0   # the light stays
		Events.castle_step(0.04)
		await _frames(1)


func _orc(id: String, p: Vector2) -> void:
	var s: BattleSim = Events.sim
	for t in s.towers:
		if p.distance_to(Vector2(t.x, t.y)) < float(t.r) + 0.5:
			return
	s.units.append(s._make_unit(s._orc_def(id), -1, p.x, p.y, 1.0))


## Only the field stays.
func _hide_controls() -> void:
	var ui: EventUI = main.event_ui
	for c in ui.chips + [ui.back_btn, ui.chat, ui.plate, ui.acts_btn, ui.title_lbl, ui.time_lbl]:
		c.modulate.a = 0.0


func _save(ty: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var k := img.get_width() / 720.0
	var c: Array = CROP[ty]
	var h: float = float(c[2]) * SIZE.y / SIZE.x
	var view: Control = main.event_ui.view
	var at: Vector2 = (view.global_position - main.global_position + view.to_screen(c[0], c[1])) - Vector2(c[2], h) / 2.0
	if OS.get_cmdline_user_args().has("full"):   # the whole screen too, to choose the part
		img.save_png("user://full_%s.png" % ty)
	img = img.get_region(Rect2i(Vector2i(at * k), Vector2i(Vector2(c[2], h) * k)))
	img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.save_webp("res://art/poster_%s.webp" % ty, true, 0.85)
	print("poster ", ty)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
