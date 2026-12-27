class_name BatterySaver
extends CanvasLayer
## Battery saver (Wesley, 2026-12-27). Without a touch for balance battery.dim_s the screen dims, the
## battle still in view; after battery.black_s it is black with the clock, the gold earned and the map.
## Fewer pictures per second are drawn meanwhile (battery.fps); the battle keeps its real speed.
## The touch that wakes the screen does nothing else. Switch in Settings, on by default.

enum {AWAKE, DIM, BLACK}
const EAT_S := 0.35      # s after waking in which the same touch is still ignored
const DRIFT := 26.0      # px the text on the black screen wanders, so it does not burn in

var m: Control           # main.gd
var stage := AWAKE
var idle := 0.0          # seconds without a touch
var hold := false        # tests and screenshots: never by itself
var _on := true
var _fps_before := 0
var _eat_until := -1.0
var _t := 0.0
var _source := ""        # where the gold comes from: the main lane or an event
var _gold0 := 0.0        # gold there when the screen dimmed
var _root: Control
var _box: VBoxContainer
var _clock: Label
var _gold: Label
var _place: Label
var _stopped: Label


func _init(main: Control) -> void:
	m = main
	layer = 100


func _ready() -> void:
	_on = bool(I18n._read_settings().get("battery_saver", true))


func enabled() -> bool:
	return _on


func set_enabled(on: bool) -> void:
	_on = on
	idle = 0.0
	I18n._write_setting("battery_saver", on)


func _process(delta: float) -> void:
	if stage == AWAKE:
		if not _on or hold or _typing():
			idle = 0.0
			return
	idle += delta
	var b: Dictionary = Game.B.battery
	if not hold:
		if stage != BLACK and idle >= float(b.black_s):
			show_stage(BLACK)
		elif stage == AWAKE and idle >= float(b.dim_s):
			show_stage(DIM)
	if stage == AWAKE:
		return
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		_update()


## The phone's keyboard is open: writing in the chat brings no touches to the game.
func _typing() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and DisplayServer.virtual_keyboard_get_height() > 0


func _input(e: InputEvent) -> void:
	if stage == AWAKE:
		idle = 0.0
		if Time.get_ticks_msec() / 1000.0 < _eat_until and _is_pointer(e):
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		return   # a phone has none; on a computer the click wakes it
	get_viewport().set_input_as_handled()
	if e.is_pressed():
		wake()


func _is_pointer(e: InputEvent) -> bool:
	return e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouseButton


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		wake()


func wake() -> void:
	idle = 0.0
	if stage == AWAKE:
		return
	stage = AWAKE
	Engine.max_fps = _fps_before
	m.show()
	_eat_until = Time.get_ticks_msec() / 1000.0 + EAT_S
	if _root != null:
		_root.queue_free()
		_root = null


## Dims (DIM) or blackens (BLACK) the screen now.
func show_stage(to: int) -> void:
	if stage == AWAKE:
		_fps_before = Engine.max_fps
		Engine.max_fps = int(Game.B.battery.fps)
		_source = ""
		get_parent().move_child(self, -1)   # the last node gets a touch first
	stage = to
	Analytics.event("battery_saver", {"stage": "black" if to == BLACK else "dim"})
	m.visible = to == DIM   # nothing of the game is drawn on the black screen
	_build()
	_update()


## Where the battle ends and the panel starts, on the screen that is open.
func _panel_y() -> float:
	var over: Control = m.event_ui.stage if _in_event() else m.battle
	return over.get_global_rect().end.y


func _in_event() -> bool:
	return m.event_ui != null and is_instance_valid(m.event_ui)


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.theme = m.theme
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var black := stage == BLACK
	var h := _root.get_viewport_rect().size.y
	var top := 0.0
	if black:
		_shade(0.0, h, 1.0)
	else:
		top = _panel_y()
		_shade(0.0, top, 0.7)
		_shade(top, h, 0.95)
		if m.banner.visible:   # an ad is not shown half dark
			_shade(m.banner.get_global_rect().position.y, h, 1.0)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 30 if black else 20)
	_box.modulate.a = 0.65 if black else 0.88
	_root.add_child(_box)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.offset_top = top
	_box.offset_bottom = -h * 0.08 if black else -(m.banner.size.y if m.banner.visible else 0.0)
	var saving := _row("battery", tr("Saving battery"), 30, 44)
	_clock = _line("", 130)
	_clock.visible = black
	_stopped = _line("", 38)
	_stopped.add_theme_color_override("font_color", Color("f08a6d"))
	var g := _row("gold", "", 60, 62)
	_gold = g.get_child(1)
	_gold.add_theme_color_override("font_color", Color("ffd65a"))
	_place = _row("level" if _in_event() else "map", "", 32, 40).get_child(1)
	_line(tr("Tap the screen to return"), 26).modulate = m.DIM
	if black:
		_box.move_child(saving, -2)


func _shade(from: float, to: float, a: float) -> void:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, a)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	r.position = Vector2(0, from)
	r.size = Vector2(_root.get_viewport_rect().size.x, to - from)


func _line(text: String, fs: int) -> Label:
	var l: Label = m._label(text, fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l


func _row(icon: String, text: String, fs: int, px: float) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 14)
	r.add_child(m._icon(icon, px))
	r.add_child(m._label(text, fs))
	_box.add_child(r)
	return r


## Gold of the open screen: the main lane's or the event's.
func _gold_now() -> float:
	return float(Events.st.get("gold", 0.0)) if _in_event() else Game.gold


func _update() -> void:
	var src := str(Events.st.get("id", "")) if _in_event() else "main"
	if src != _source:
		_source = src
		_gold0 = _gold_now()
	_clock.text = Time.get_time_string_from_system().left(5)
	_gold.text = "+" + Game.fmt(maxf(0.0, _gold_now() - _gold0))
	_place.text = tr("Level %d") % int(Events.st.get("level", 1)) if _in_event() else tr("Map %d") % Game.map
	# the base fell in the main game: the battle waits for the player's answer
	var fell: bool = not _in_event() and m.battle.sim.state == "failed"
	_stopped.visible = fell
	if fell:
		_stopped.text = tr("Battle stopped: the base fell")
	if stage == BLACK:
		var a := Time.get_ticks_msec() / 60000.0
		_root.get_child(_root.get_child_count() - 1).position = Vector2(sin(a), cos(a * 0.7)) * DRIFT
