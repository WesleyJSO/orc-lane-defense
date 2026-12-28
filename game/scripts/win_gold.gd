class_name WinGold
## Victory gold (Wesley, 2026-12-27): one number on a green plate that hangs from the win band. The ad
## button that doubled it was removed at his wish the same day: too little gold to click for. Doubling
## by ad exists for the gold earned while away.

const PLATE_H := 86.0


## Gold (already multiplied, the golden xN beside it) and diamonds; on a win that pays none,
## count ("7/10") tells how near the next ones are.
static func plate(main: Control, gold: float, mult: int, gems: int, count := "") -> Control:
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
			row.add_child(Glow.x_label(main, mult, 46))
			Glow.light(p, 20.0, -1.0, 0.4)
	if gems > 0 or count != "":
		if gold >= 1.0:
			var line := ColorRect.new()
			line.color = Color(ResultBand.RIM, 0.45)
			line.custom_minimum_size = Vector2(3, 44)
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(line)
		row.add_child(main._icon("diamond", 46))
		row.add_child(_number(main, "+%d" % gems if gems > 0 else count, 42, Color("fff6d8")))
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
