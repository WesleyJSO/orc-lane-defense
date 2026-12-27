class_name StatTiles
extends GridContainer
## The numbers of a unit's card, one tile each (picture approved by Wesley, 2026-12-24). A tile with
## a green edge goes up with the next level, by the green number.
## Items: [icon id, text, gain ("" = stays the same), more icons after the text ...].

var m: Control
var def: Dictionary   # the unit
var _key := "#"
var _tall := false   # room for the line over a buffed number, so the card keeps its size


static func make(main: Control, d: Dictionary, tall := false) -> StatTiles:
	var g := StatTiles.new()
	g._tall = tall
	g.m = main
	g.def = d
	g.add_theme_constant_override("h_separation", 9)
	g.add_theme_constant_override("v_separation", 9)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g


## The tiles stay while the same stats go up; only their texts change. buffs (main._tile_buffs): the
## tile and number of a buffed stat take the buff's colour, with the calculation over the number.
func show_items(items: Array, buffs := {}) -> void:
	var key := ""
	for it in items:
		key += "%s%s%s|" % [it[0], str(it[2]) != "", str(it.slice(3))]
	if key != _key:
		_key = key
		for c in get_children():
			remove_child(c)
			c.queue_free()
		columns = 2 if items.size() in [2, 4] else 3
		for it in items:
			add_child(_tile(it))
	for i in items.size():
		var t := get_child(i)
		var l: Label = t.get_meta("text")
		var s := str(items[i][1])
		l.text = s
		l.visible = s != ""
		l.add_theme_font_size_override("font_size", 28 if s.length() <= 7 else 23 if s.length() <= 9 else 19)
		(t.get_meta("gain") as Label).text = str(items[i][2])
		_show_buff(t, buffs.get(items[i][0], {}))


func _tile(it: Array) -> PanelContainer:
	var up := str(it[2]) != ""
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(1, 116 if _tall else 98)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.set_meta("edge", Color("5d8f52") if up else m.INK)
	_paint(p, m.CARD, p.get_meta("edge"))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var calc := HBoxContainer.new()   # "325 +20%" over a buffed number
	calc.alignment = BoxContainer.ALIGNMENT_CENTER
	calc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calc.add_theme_constant_override("separation", 5)
	calc.visible = false
	v.add_child(calc)
	calc.add_child(m._icon("guard", 22))
	for i in 2:
		var c: Label = m._label("", 20)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		calc.add_child(c)
	calc.get_child(1).add_theme_color_override("font_color", Color("c4c9d0"))
	p.set_meta("calc", calc)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	h.add_child(m._icon(it[0], 36))
	var l: Label = m._label("", 28)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	for more in it.slice(3):
		h.add_child(m._icon(more, 25))
	var g: Label = m._label("", 22)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.add_theme_color_override("font_color", m.GREEN)
	g.visible = up
	v.add_child(g)
	p.set_meta("text", l)
	p.set_meta("gain", g)
	m._hint_on(p, Glossary.stat_place(it[0], def))
	return p


func _paint(p: PanelContainer, fill: Color, edge: Color, width := 3) -> void:
	var sb: StyleBoxFlat = m._box(fill, 12, edge)
	sb.set_border_width_all(width)
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)


## b: {x, more, guard, col, base} of a buffed stat, {} for one without a buff.
func _show_buff(p: PanelContainer, b: Dictionary) -> void:
	var calc: HBoxContainer = p.get_meta("calc")
	var col: Variant = b.get("col", null)
	if not BuffLook.has_col(p, col):
		calc.visible = col != null
		if col == null:
			p.remove_meta("buff")
			_paint(p, m.CARD, p.get_meta("edge"))
		else:
			p.set_meta("buff", col)
			_paint(p, (m.CARD as Color).lerp(col, 0.15), col, UnitRow.BUFF_EDGE)
		m._tint_label(p.get_meta("text"), col)
		m._tint_label(calc.get_child(2), col)
	if col == null:
		return
	var more := float(b.more) > 0.0
	calc.get_child(0).visible = not more    # only protected: the life stays the same
	calc.get_child(1).visible = more
	calc.get_child(1).text = str(b.base)
	calc.get_child(2).text = "+" + Game.pct(float(b.more)) if more else "-" + Game.pct(float(b.guard))
