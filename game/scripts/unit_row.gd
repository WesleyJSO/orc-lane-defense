class_name UnitRow
extends PanelContainer
## One troop, hero or tower in a list, the same in the main game and in every event (picture approved
## by Wesley, 2026-12-24): picture with "Lv N" (opens the unit's card), name, three stats, each with what
## the next level adds to it in green under it (Wesley, 2026-12-25), and the buy button. The card has the colour of the rarity (troops: of
## the diamond stage), fading to grey.

const EDGE := Color("262b31")
const TIER := [Color("2b3037"), Color("2f363e"), Color("3a3158"), Color("57401b")]                       # by tier
const STAGE := [Color("2b3037"), Color("3d322a"), Color("343c46"), Color("24344f"), Color("3a3158"), Color("57401b")]   # troops, by stage
const PIC := 92.0
const BUFF_EDGE := 1   # px of the edge of a buffed number, here and in the card (thin: Wesley, 2026-12-25)
const CHIP_H := 54.0   # the same with and without a gain
const STATS := 3   # how many a row shows (Wesley, 2026-12-24)

var m: Control                 # main.gd
var def: Dictionary
var icon: UnitIcon
var _troop := false
var _lv: Label
var _check: TextureRect
var _chips: HBoxContainer
var _chip_key := "#"
var _tint := Color(0, 0, 0, 0)
var _on := false


## open: what a tap on the picture does. b: the buy button.
static func make(main: Control, d: Dictionary, kind: String, open: Callable, b: Button) -> UnitRow:
	var r := UnitRow.new()
	r.m = main
	r.def = d
	r._troop = kind == "troop"
	r._build(kind, open, b)
	return r


func _build(kind: String, open: Callable, b: Button) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edge()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	add_child(h)
	var pic := Button.new()
	pic.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pic.custom_minimum_size = Vector2(PIC, PIC)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for s in ["normal", "hover", "pressed", "focus"]:
		pic.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	pic.set_meta("unit_pic", true)
	pic.pressed.connect(open)
	pic.button_down.connect(func(): icon.modulate = Color(0.8, 0.8, 0.8))
	pic.button_up.connect(func(): icon.modulate = Color.WHITE)
	h.add_child(pic)
	icon = UnitIcon.make(def, PIC, kind == "tower", kind == "hero")
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.add_child(icon)
	_lv = m._corner_level(icon, 19)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	v.add_child(nh)
	var n: Label = m._label(tr(def.name), 26)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh.add_child(n)
	_check = m._icon("check", 28)
	_check.visible = false
	nh.add_child(_check)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 6)
	v.add_child(_chips)
	b.custom_minimum_size = Vector2(146, 76)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_constant_override("icon_max_width", 38)
	h.add_child(b)


func show_level(text: String) -> void:
	_lv.text = text
	var c := _color()
	if c != _tint:   # a new diamond rank can change the troop's colour while the list is open
		_tint = c
		queue_redraw()


## items: [[icon id, text, what the next level adds or ""], ...], the most important first
## (main._tiles_of). buffs (BuffLook.now): these numbers take
## the buff's colour, in the same size (Wesley, 2026-12-25).
func show_stats(items: Array, buffs := {}) -> void:
	items = items.slice(0, STATS)
	var key := ""
	for it in items:
		key += str(it[0]) + "|"
	if key != _chip_key:
		_chip_key = key
		for c in _chips.get_children():
			_chips.remove_child(c)
			c.queue_free()
		for it in items:
			_chips.add_child(_chip(it[0]))
	for i in items.size():
		var v := _chips.get_child(i).get_child(0).get_child(1)
		var l := v.get_child(0) as Label
		l.text = str(items[i][1])
		var g := v.get_child(1) as Label
		g.text = str(items[i][2])
		g.visible = g.text != ""
		_show_buff(_chips.get_child(i), l, buffs[items[i][0]].col if buffs.has(items[i][0]) else null)


## A buffed number and the thin edge of its chip take the buff's colour, null = no buff.
func _show_buff(chip: PanelContainer, l: Label, col: Variant) -> void:
	if BuffLook.has_col(chip, col):
		return
	m._tint_label(l, col)
	var sb: StyleBoxFlat = chip.get_theme_stylebox("panel")
	if col == null:
		chip.remove_meta("buff")
		sb.set_border_width_all(0)
	else:
		chip.set_meta("buff", col)
		sb.set_border_width_all(BUFF_EDGE)
		sb.border_color = col


## The gains the row shows, "" for a stat that does not grow.
func gains() -> Array:
	return _chips.get_children().map(func(c): return c.get_child(0).get_child(1).get_child(1).text)


## The short shine of a level bought with Glory (glow.gd).
func shine() -> void:
	Glow.shine(self, [icon, _lv] + _chips.get_children().map(func(c): return c.get_child(0).get_child(1).get_child(0)), 12.0)


## In battle: green edge and a check.
func show_on(on: bool) -> void:
	if on != _on:
		_on = on
		_check.visible = on
		_edge()


func _chip(id: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.5), 8)
	sb.set_border_width_all(0)
	sb.set_content_margin_all(3)
	sb.content_margin_right = 8
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.y = CHIP_H
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	h.add_child(m._icon(id, 27))
	var l: Label = m._label("", 21)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -11)   # the font's lines are tall
	h.add_child(v)
	v.add_child(l)
	var g: Label = m._label("", 18)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_theme_color_override("font_color", m.GREEN)
	g.visible = false
	v.add_child(g)
	m._hint_on(p, Glossary.stat_place(id, def))
	return p


func _color() -> Color:
	return STAGE[Art.stage_of(def.id)] if _troop else TIER[clampi(int(def.get("tier", 0)), 0, 3)]


func _edge() -> void:
	var sb: StyleBoxFlat = m._box(EDGE, 12, m.GREEN if _on else m.INK)
	sb.set_content_margin_all(7)
	sb.content_margin_right = 10
	add_theme_stylebox_override("panel", sb)


## The rarity's colour over the left side of the card, fading to the right.
func _draw() -> void:
	var c := _color()
	var r := Rect2(Vector2.ZERO, size).grow(-3.0)
	var k := 9.0
	var pts := PackedVector2Array()
	for i in 5:
		pts.append(r.position + Vector2(k, k) + Vector2.from_angle(PI + i * PI / 8.0) * k)
	var mid := r.position.x + r.size.x * 0.55
	pts.append(Vector2(mid, r.position.y))
	pts.append(Vector2(mid, r.end.y))
	for i in 5:
		pts.append(Vector2(r.position.x + k, r.end.y - k) + Vector2.from_angle(PI / 2.0 + i * PI / 8.0) * k)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(Color(c, 1.0 - clampf((p.x - r.position.x - k) / (mid - r.position.x - k), 0.0, 1.0)))
	draw_polygon(pts, cols)
