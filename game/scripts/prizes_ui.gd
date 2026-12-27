class_name PrizesUI
extends RefCounted
## What each place in the event's ranking wins (model "Podium" picked by Wesley, 2026-12-24): the
## first three on a podium with their trophies, the other places in rows. The prizes are
## balance.json events.ranks.

const CUPS := preload("res://art/trophies.png")   # 512 px cells: 1st, 2nd, 3rd, the rest
## per place: [column height, trophy size, colour in ShopLook.COLORS]
const STEPS := [[428.0, 196.0, "supreme"], [384.0, 172.0, "silver"], [352.0, 156.0, "copper"]]

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func open() -> void:
	var under: Label = m._label(m.tr("Paid when the event ends, by your final place in the room"), 22)
	under.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var v: VBoxContainer = m.look.popup(m.tr("Prizes"), "red", "prizes", {"under": [under], "h": 196.0})
	var podium := HBoxContainer.new()
	podium.add_theme_constant_override("separation", 10)
	v.add_child(podium)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	v.add_child(rows)
	var from := 1
	for r in Events.cfg().ranks:
		var to := int(r.to)
		var gives := _gives(Events.with_sigils(r, Events.offer_x("sigil_x")))
		if from == to and from <= 3:
			podium.add_child(_step(from, gives))
		else:
			rows.add_child(_row(str(from) if from == to else "%d-%d" % [from, to], gives))
		from = to + 1
	if podium.get_child_count() >= 2:
		podium.move_child(podium.get_child(1), 0)   # 2nd, 1st, 3rd


## [[icon, amount (, xN)], ...], without what this place does not get.
func _gives(r: Dictionary) -> Array:
	var a: Array = []
	for k in [["diamond", "diamonds"], ["glory", "glory"], ["sigil", "sigils"]]:
		if int(r.get(k[1], 0)) > 0:
			a.append([k[0], Game.grouped(int(r[k[1]]))])
	var x := roundi(Events.offer_x("sigil_x"))
	if x > 1 and int(r.get("sigils", 0)) > 0:   # only the Hero Sigils are multiplied
		a[-1].append(x)
	return a


func _step(place: int, gives: Array) -> Control:
	var s: Array = STEPS[place - 1]
	var p := Step.new()
	p.look = s[2]
	p.cup = place - 1
	p.cup_size = s[1]
	p.custom_minimum_size = Vector2(1, s[0])
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.12 if place == 1 else 1.0
	p.size_flags_vertical = Control.SIZE_SHRINK_END
	for k in ["left", "right", "bottom"]:
		p.add_theme_constant_override("margin_" + k, 12)
	p.add_theme_constant_override("margin_top", int(s[1]) - 6)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var n: Label = m._label(m.tr("#%s") % str(place), 42)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	n.add_theme_constant_override("shadow_offset_x", 0)
	n.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(n)
	var box := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.77), 11)
	sb.set_border_width_all(0)
	sb.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", sb)
	v.add_child(box)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	list.add_theme_constant_override("separation", 4)
	box.add_child(list)
	for g in gives:
		list.add_child(_amount(g, 36, 28))
	if gives.any(func(g): return g.size() > 2):
		sb.content_margin_left = 3   # room for the golden plate
		sb.content_margin_right = 3
	return p


func _row(place: String, gives: Array) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(m.CARD, 12)
	sb.content_margin_left = 16
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.y = 72
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	h.add_child(m._icon("prizes", 40))
	var n: Label = m.look.number(m.tr("#%s") % place, 29)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	for k in 3:   # three columns, so the amounts stand under each other
		var c: Control = _amount(gives[k], 34, 27) if k < gives.size() else Control.new()
		c.custom_minimum_size.x = 92
		h.add_child(c)
	return p


## g: [icon, amount] and, for an amount multiplied by an offer, its xN.
func _amount(g: Array, icon: int, fs: int) -> Control:
	if g.size() > 2:
		var p := Glow.prize(m, g[0], g[1], g[2], icon, fs)
		m._hint_on(p, g[0])
		return p
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.add_child(m._icon(g[0], icon))
	h.add_child(m.look.number(g[1], fs))
	m._hint_on(h, g[0])
	return h


## A column of the podium: light rays behind the trophy.
class Step extends MarginContainer:
	const R := 12.0
	var look := "supreme"
	var cup := 0
	var cup_size := 180.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var all := Rect2(Vector2.ZERO, size)
		var light := Vector2(size.x / 2.0, cup_size * 0.55)
		ShopLook.draw_rays(self, ShopLook.round_shape(all.grow(-1), R), light, light.distance_to(size), look, 0.2)
		var rim := StyleBoxFlat.new()
		rim.draw_center = false
		rim.set_border_width_all(3)
		rim.border_color = Color("0d0f12")
		rim.set_corner_radius_all(int(R))
		draw_style_box(rim, all)
		draw_texture_rect_region(CUPS, Rect2((size.x - cup_size) / 2.0, 0, cup_size, cup_size), Rect2(cup * 512, 0, 512, 512))
