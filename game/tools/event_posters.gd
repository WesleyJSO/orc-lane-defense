extends Node
## Makes art/poster_<type>.webp, the battle pictures of the "next event" pop-up (scripts/next_event_ui.gd),
## from the real battle. Rerun when an event's place or units look different. Needs a (virtual) screen:
##   xvfb-run -a -s "-screen 0 1440x3120x24" godot --path game --audio-driver Dummy --resolution 1440x3120 res://tools/event_posters.tscn

const SIZE := Vector2i(963, 495)   # 642 x 330 in the pop-up, at 1.5x for sharp phones
## the part shown: its middle (S on the field) and its width in the 720-wide layout of the event screen
const CROP := {"hunt": [9.0, 10.6, 560.0], "horde": [16.0, 21.4, 680.0], "siege": [9.0, 26.0, 560.0]}
const UNITS := {"hunt": [0, 0], "horde": [5, 2], "siege": [3, 0]}   # towers, heroes
const TOWERS := ["spike", "arrow", "catapult", "ballista", "cannon"]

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
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(4)
	main._ads_offer_due = false
	for ty in CROP:
		main._close_popup()
		Events.test_event(ty)
		main.open_events()
		await _frames(3)
		await _fight(ty)
		_hide_controls()
		await _frames(1)
		main.event_ui.view._reach_at.clear()   # no reach circles of the new towers
		if ty == "horde":   # the battle ran on during these frames: the ring just past the towers
			Events.sim.camp.ring = 8.2
		await _frames(1)
		await RenderingServer.frame_post_draw
		_save(ty)
		main.event_ui.close()
		await _frames(3)
	Game.reset()
	get_tree().quit()


func _fight(ty: String) -> void:
	seed(7)
	Events.st.gold = 1e12
	for i in UNITS[ty][0]:
		if Events.build("tower"):
			Events.st.offer.ids[0] = TOWERS[i]
			Events.pick_offer(TOWERS[i])
	for i in UNITS[ty][1]:
		if Events.build("hero"):
			Events.pick_offer(Events.st.offer.ids[0])
	if ty == "hunt":   # the boss as he lands, nobody in front of him
		await _frames(3)
		return
	if ty == "horde":
		for id in Events.st.pads + Events.st.heroes:
			for i in 2:
				Events.buy_level(id)
		for i in 8:
			Events.buy_fire("fire_reach")
	Events._start_sim()
	if ty == "siege":   # orcs too strong for these towers crowd the gate
		Events.sim.start_castle(Events.sim.cc, 9)
		for i in 600:
			Events.castle_step(0.05)
			if Events.sim.gate_hp < Events.sim.gate_max * 0.35:
				break
	else:
		for i in 190:
			Events.castle_step(0.08)
	Events.sim.fx.clear()
	if ty == "horde":
		var s: BattleSim = Events.sim
		s.camp.charge = 1.0
		for i in 90:
			Events.castle_step(0.03)
			if s.camp.ring > 9.0:
				break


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
