class_name StatTiles
extends GridContainer
## The numbers of a unit's card, one tile each (picture approved by Wesley, 2026-12-24). A tile with
## a green edge goes up with the next level, by the green number.
## Items: [icon id, text, gain ("" = stays the same), more icons after the text ...].

var m: Control
var _key := "#"


static func make(main: Control) -> StatTiles:
	var g := StatTiles.new()
	g.m = main
	g.add_theme_constant_override("h_separation", 9)
	g.add_theme_constant_override("v_separation", 9)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g


## The tiles stay while the same stats go up; only their texts change.
func show_items(items: Array) -> void:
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


func _tile(it: Array) -> PanelContainer:
	var up := str(it[2]) != ""
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(1, 98)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = m._box(m.CARD, 12, Color("5d8f52") if up else m.INK)
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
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
	m._hint_on(p, it[0])
	return p
