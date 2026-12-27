extends Node
## Films every movement of all Warlord Hunt bosses with the game's own rules and drawing, for
## reviews of their look. One picture per 1/20 s; reel.json says which movement each picture shows.
##   godot --path game --fixed-fps 20 res://tests/boss_reel.tscn -- <output folder>

const DT := 0.05
const HEROES := ["captain", "ranger", "champion"]

var out := "user://"
var view: EventView
var s: BattleSim
var n := 0
var kind := 0
var frames: Array = []
var hold := true        # the boss's life and armour stay as they are
var wait_blow := true   # no big hit until asked
var safe := true        # nobody falls


func _ready() -> void:
	Events.online = false
	Chat.online = false
	Events.set_process(false)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	Game.reset()
	Game.debug_lines = false
	Events.test_event("hunt")
	Events.st.heroes = HEROES.duplicate()
	for id in HEROES:
		Events.st.levels[id] = 30
	Events._start_sim()
	s = Events.sim
	s.fx_on = true
	view = EventView.new()
	view.theme = Theme.new()   # the font of the game
	view.theme.default_font = I18n.ui_font()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(view)
	await get_tree().process_frame
	view.size = get_viewport().get_visible_rect().size
	for k in 5:
		await _boss(k)
	await _stomp()
	var f := FileAccess.open(out + "/reel.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(frames))
	f.close()
	get_tree().quit()


func _boss(k: int) -> void:
	kind = k
	n = 0
	hold = true
	wait_blow = true
	s.state = "running"
	s.start_castle(s.cc, 46 + k)
	assert(int(s.hunt.kind) == k)
	await _film("enter", float(s.cc.hunt.enter_s) + 0.3)
	_only([])
	await _film("still", 2.5)
	_only([1])
	await _film("turn", 2.0)
	_only([2])
	await _film("turn", 2.5)
	_only([0, 1, 2])
	await _film("hit", 4.0)
	await _blow("blow")
	await _break("helm")
	s.hunt.stun = 3.5
	await _film("stun", 3.0)
	s.hunt.stun = 0.0
	await _break("shoulder")
	await _break("weapon")
	await _blow("blow_broken")
	s.hunt.boss.hp = float(s.hunt.boss.maxhp) * 0.29
	s.hunt.seen_hp = s.hunt.boss.hp
	view.hunt._seen = s.hunt.boss.hp
	await _film("fury", 4.0)
	hold = false
	s.hunt.boss.hp = 0.01
	s.hunt.seen_hp = 0.01
	view.hunt._seen = 0.01
	while int(s.hunt.phase) != HuntBattle.FALL:
		await _film("fury", DT)
	await _film("fall", float(s.cc.hunt.fall_s) - 0.05)


## The last hero falls: he stomps, lava slows the towers, until a hero is back. b5, in Portuguese.
func _stomp() -> void:
	kind = 5
	n = 0
	hold = true
	wait_blow = true
	TranslationServer.set_locale("pt")
	Events.st.pads = ["ballista", "cannon", "lightning", "arrow"]
	Events.st.slots = {"ballista": 0, "cannon": 1, "lightning": 3, "arrow": 4}
	Events.st.heroes = ["captain"]
	for id in Events.st.pads:
		Events.st.levels[id] = 14
	Events._refresh_sim()
	s.state = "running"
	s.start_castle(s.cc, 46)
	await _film("enter", float(s.cc.hunt.enter_s) + 0.2)
	await _film("hit", 2.5)
	safe = false
	for u in s.units:
		if u.team > 0:
			u.hp = 0.01
	while s._hero_dead.is_empty():
		await _film("hit", DT)
	s.hunt.boss.atk = 0.0   # the hero who comes back stays
	await _film("stomp", float(s.cc.hunt.respawn))
	safe = true
	await _film("back", 3.0)


## Leaves only these heroes (by place) on the floor; the others do not come back meanwhile.
func _only(who: Array) -> void:
	s.units = s.units.filter(func(u): return u.team < 0)
	s._hero_dead.clear()
	for i in HEROES.size():
		if i in who:
			for d in s.heroes:
				if d.id == HEROES[i]:
					s._spawn_hero(d)
		else:
			s._hero_dead[HEROES[i]] = 999.0


func _blow(label: String) -> void:
	wait_blow = false
	s.hunt.blow_t = 0.0
	await _film(label, DT)
	for u in s.units:   # the first hero in the red ground is hit, the others get out: both to be seen
		if u.team > 0:
			u.dodge = null
	var caught := false
	for u in s.units:
		if u.team > 0 and HuntBattle.inside(s.hunt.blow.areas, Vector2(u.x, u.y), float(u.r)):
			if caught or label == "blow_broken" or _in_red() < 2:
				u.dodge = HuntBattle._safe_spot(s, u, s.hunt.blow.areas)
			caught = true
	while not s.hunt.blow.is_empty():
		await _film(label, DT)
	wait_blow = true
	await _film(label, 1.0)


func _in_red() -> int:
	return s.units.filter(func(u): return u.team > 0 and HuntBattle.inside(s.hunt.blow.areas, Vector2(u.x, u.y), float(u.r))).size()


func _break(part: String) -> void:
	s.hunt.focus = part
	await _film("break_" + part, 0.8)
	s.hunt.parts[part].hp = 0.001
	hold = false
	while not HuntBattle.broken(s, part):
		await _film("break_" + part, DT)
	hold = true
	await _film("break_" + part, 0.8)


func _film(label: String, secs: float) -> void:
	for i in maxi(1, roundi(secs / DT)):
		var b: Dictionary = s.hunt.boss
		var hp: float = b.hp
		var parts: Dictionary = s.hunt.parts.duplicate(true)
		var focus := str(s.hunt.focus)
		s.hunt.clock = s.hunt.clock_max
		if wait_blow:
			s.hunt.blow_t = 5.0
		s.step(DT)
		s.state = "running"
		for u in s.units:
			if u.team > 0 and safe:
				u.hp = u.maxhp
		if hold and int(s.hunt.phase) == HuntBattle.FIGHT:
			b.hp = hp
			s.hunt.seen_hp = hp
			s.hunt.parts = parts
			s.hunt.focus = focus
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/b%d_%04d.jpg" % [out, kind, n], 0.93)
		frames.append([kind, n, label])
		n += 1
