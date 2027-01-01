class_name SpotPicker
extends Control
## Place something on the battle screen itself (Wesley, 2026-12-24): the free spots glow on the
## field and a tap anywhere puts it on the free spot closest to the tap. Shared by every event
## mode: give it any list of spots in S (wall pads, rocks in the lava, places round the fire).
## Back calls on_cancel and changes nothing, so the choice and the gold stay.

var view: BattleView            # the field the spots are drawn on (to_screen, sc)
var spots: Array = []           # [Vector2 in S] of the free spots
var spot_ids: Array = []        # what on_pick gets for each spot (its pad number)
var on_pick: Callable           # func(spot_id)
var on_cancel: Callable
var _t := 0.0
var _down := Vector2.INF


## The free spot closest to p (both in S); -1 when there is none. Pure, for tests.
static func nearest(list: Array, p: Vector2) -> int:
	var best := -1
	var bd := INF
	for i in list.size():
		var d: float = (list[i] as Vector2).distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best


## Opens the picker over parent, the size of parent. ui = main.gd (buttons, labels, colours).
static func open(parent: Control, ui: Node, field: BattleView, free: Array, ids: Array, title: String, pick: Callable, cancel: Callable) -> SpotPicker:
	var p := SpotPicker.new()
	p.view = field
	p.spots = free
	p.spot_ids = ids
	p.on_pick = pick
	p.on_cancel = cancel
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# a dark band with the hint and Back, at the top of the field so the spots stay in view
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", ui._box(Color(0.06, 0.07, 0.08, 0.86), 14))
	p.add_child(band)
	band.position = Vector2((parent.size.x - 600.0) / 2.0, field.top + field.title_down + 16.0 if "top" in field else 16.0)
	band.custom_minimum_size = Vector2(600, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	band.add_child(row)
	var l: Label = ui._label(title, 24)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var back: Button = ui._button(ui.tr("Back"), 24)
	ui._paint(back, ui.BTN_OFF)
	back.custom_minimum_size = Vector2(150, 72)
	back.pressed.connect(func():
		p.queue_free()
		p.on_cancel.call())
	row.add_child(back)
	return p


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## A tap (press and release close together) picks; a drag that ends far away does nothing.
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
		return
	if e.pressed:
		_down = e.position
		return
	if _down == Vector2.INF or _down.distance_to(e.position) > 40.0:
		_down = Vector2.INF
		return
	_down = Vector2.INF
	tap(e.position)


## A tap at local position at: the closest free spot takes it.
func tap(at: Vector2) -> void:
	if view == null or view.sc <= 0.0:
		return
	var s: Vector2 = (at - (view.global_position - global_position) - view.origin) / view.sc
	var i := nearest(spots, s)
	if i < 0:
		return
	var id = spot_ids[i]
	queue_free()
	on_pick.call(id)


## Where spot i sits on this control.
func spot_pos(i: int) -> Vector2:
	var v: Vector2 = spots[i]
	return view.global_position - global_position + view.to_screen(v.x, v.y)


func _draw() -> void:
	if view == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	var r: float = view.sc * 1.3
	for i in spots.size():
		var c := spot_pos(i)
		draw_circle(c, r * (1.0 + 0.15 * pulse), Color(1.0, 0.78, 0.3, 0.22 + 0.18 * pulse))
		draw_arc(c, r, 0.0, TAU, 40, Color(1.0, 0.84, 0.4, 0.95), 4.0, true)
		draw_line(c - Vector2(r * 0.45, 0), c + Vector2(r * 0.45, 0), Color(1, 0.92, 0.6), 5.0)
		draw_line(c - Vector2(0, r * 0.45), c + Vector2(0, r * 0.45), Color(1, 0.92, 0.6), 5.0)
