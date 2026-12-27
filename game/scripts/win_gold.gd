class_name WinGold
extends CenterContainer
## Victory gold (pictures and rules approved by Wesley, 2026-12-27): one number on a green plate that
## hangs from the win band, and under it a button that doubles it with an ad. The button stays
## balance win_double_s seconds while the next level already runs; without a tap the plain gold stays.
## With "Remove ads" the double comes at once and there is no button. This node is the button.

const PLATE_H := 86.0
const GAP := 30.0                    # between the plate and the button
const FACE_H := 104.0
const GOLD := Color("ffd257")
const INK_TEXT := Color("241a0a")


## The band with its plate, and the button. `make` returns a new band; gold = what the win brought;
## pay(amount) adds the double after the ad.
static func show_win(main: Control, stage: Control, make: Callable, gold: float, gems: int, hold: float, pay: Callable) -> void:
	var mult := Game.win_mult()
	_band(main, stage, make, gold * mult, int(mult), gems, hold)
	for c in stage.get_children():
		if c is WinGold:
			c.queue_free()
	if gold >= 1.0 and mult == 1.0:
		stage.add_child(WinGold.new(main, gold, func():
			Ads.pausing = true
			Ads.show_rewarded("win_x2", func(ok: bool):
				Ads.pausing = false
				if not ok:
					return
				pay.call(gold)
				if is_instance_valid(stage):
					_band(main, stage, make, gold * 2.0, 2, 0, 1.5))))


static func _band(main: Control, stage: Control, make: Callable, gold: float, mult: int, gems: int, hold: float) -> void:
	var band: ResultBand = make.call()
	if gold >= 1.0 or gems > 0:
		band.add_prize(plate(main, gold, mult, gems))
	ResultBand.show_on(stage, band, hold)


## Gold (already multiplied, the golden xN beside it) and first-clear diamonds.
static func plate(main: Control, gold: float, mult: int, gems: int) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(0, PLATE_H)
	var back := _hanging(Art.INK, 5, 22)
	back.bg_color = ResultBand.COLORS[true][1]
	back.content_margin_left = 32
	back.content_margin_right = 32
	back.content_margin_top = 2
	back.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", back)
	var rim := _hanging(ResultBand.RIM, 3, 14)
	rim.draw_center = false
	p.draw.connect(func(): p.draw_style_box(rim, Rect2(10, 0, p.size.x - 20.0, p.size.y - 10.0)))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	if gold >= 1.0:
		row.add_child(main._icon("gold", 54))
		row.add_child(_number(main, "+" + Game.fmt(gold), 50, Color("ffe9b8")))
		if mult > 1:
			row.add_child(_number(main, "x%d" % mult, 46, Color("ffd84a")))
	if gems > 0:
		if gold >= 1.0:
			var line := ColorRect.new()
			line.color = Color(ResultBand.RIM, 0.45)
			line.custom_minimum_size = Vector2(3, 44)
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(line)
		row.add_child(main._icon("diamond", 46))
		row.add_child(_number(main, "+%d" % gems, 42, Color("fff6d8")))
	return p


static func _number(main: Control, text: String, px: int, color: Color) -> Label:
	var l: Label = main._outlined(main._label(text, px))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Open at the top, round at the bottom.
static func _hanging(border: Color, width: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.border_color = border
	s.set_border_width_all(width)
	s.border_width_top = 0
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s


var face: Button


func _init(main: Control, gold: float, pressed: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_top = ResultBand.Y + main._safe_top() + 62.0 + 226.0 + PLATE_H + GAP
	offset_bottom = offset_top + FACE_H
	face = main._button("", 26)
	main._paint(face, main.BTN_AD)
	face.pressed.connect(func():
		queue_free()
		pressed.call())
	add_child(face)
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = GOLD
	line.set_border_width_all(3)
	line.set_corner_radius_all(9)
	face.draw.connect(func(): face.draw_style_box(line, Rect2(5, 5, face.size.x - 10.0, face.size.y - 18.0)))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 22
	row.offset_bottom = -8
	row.add_theme_constant_override("separation", 14)
	row.add_child(main._icon("watchad", 66))
	row.add_child(main._icon("gold", 52))
	var l: Label = main._label("+" + Game.fmt(gold * 2.0), 50)
	l.add_theme_color_override("font_color", INK_TEXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	face.add_child(row)
	var fit := func(): face.custom_minimum_size = Vector2(row.get_combined_minimum_size().x + 104.0, FACE_H)
	row.minimum_size_changed.connect(fit)
	fit.call()
	face.add_child(_seal(main))
	_run_clock.call_deferred()


## The time left, as a bar under the button; at its end the button goes away.
func _run_clock() -> void:
	if not is_inside_tree():
		return
	var back := ColorRect.new()
	back.color = Color(0.04, 0.05, 0.06, 0.75)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	back.offset_left = 14
	back.offset_right = -14
	back.offset_top = 6
	back.offset_bottom = 16
	face.add_child(back)
	var left := ColorRect.new()
	left.color = GOLD
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		left.set("offset_" + side, 2.0 if side in ["left", "top"] else -2.0)
	back.add_child(left)
	var tw := create_tween()
	tw.tween_property(left, "anchor_right", 0.02, float(Game.B.win_double_s))
	tw.tween_callback(queue_free)


## Golden seal with the x2 on the button's right corner.
func _seal(main: Control) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	s.offset_left = -70
	s.offset_right = 48
	s.offset_top = -16
	s.offset_bottom = 102
	s.pivot_offset = Vector2(59, 59)
	s.rotation_degrees = 9.0
	s.draw.connect(func():
		var c := Vector2(59, 59)
		for ring in [[59.0, Art.INK], [52.0, Color("f0a830")]]:
			var star := PackedVector2Array()
			for i in 32:
				star.append(c + Vector2.from_angle(i * PI / 16.0) * float(ring[0]) * (0.84 if i % 2 else 1.0))
			s.draw_colored_polygon(star, ring[1])
		s.draw_circle(c, 36.0, Color("fff0b8"), true, -1.0, true)
		s.draw_circle(c, 32.5, Color("a8321c"), true, -1.0, true))
	var l := _number(main, "x2", 44, Color("fff3c4"))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.add_child(l)
	return s
