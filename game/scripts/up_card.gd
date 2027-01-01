class_name UpCard
## The Prestige banner and the upgrade cards under it, three in a row. Shared by the events (Crests)
## and the main game (Glory) so both look and work the same.


## o: icon, text (Callable -> String), pay (icon of what Prestige gives), gain (Callable -> int), go (Callable).
## x (Callable -> int, can be left out): what a bought offer multiplies the gain by.
## Returns the Callable that keeps it current.
static func banner(m: Control, list: VBoxContainer, o: Dictionary) -> Callable:
	var rc := ShopLook.RayPanel.new()
	rc.look = "glory"
	rc.light_x = 66.0
	rc.add_theme_stylebox_override("panel", m._box(m.CARD, 12))
	rc.custom_minimum_size.y = 118
	list.add_child(rc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	rc.add_child(h)
	h.add_child(m._icon(o.icon, 92))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(tv)
	var lines: Array = []
	for t in [[m.tr("Prestige"), 36], ["", 21]]:
		var l: Label = m._label(t[0], t[1])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
		tv.add_child(l)
		lines.append(l)
	var b: Button = m._button("", 28)
	m._paint(b, m.BTN_GLORY)
	m._side_icon(b, o.pay)
	b.pressed.connect(o.go)
	b.custom_minimum_size = Vector2(150, 72)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.set_meta("prestige", true)
	h.add_child(b)
	return func():
		if o.has("x"):
			Glow.corner(m, b, o.x.call())
		var g: int = o.gain.call()
		lines[1].text = o.text.call()
		b.text = "+" + Game.fmt(g)   # what you would get now; off at 0 (Wesley, 2026-12-23)
		b.disabled = g <= 0


## Picture on light rays with the level, name, what it gives now and (green) the next step, price.
## o: id, place (its label in Glossary.places(), for a tap anywhere but the button), icon, look, name, stats (Callable -> [[stat icon, "+30%  (+10%)"]]), level (Callable -> int),
## top (highest level, 0 = none), cost (Callable -> int, -1 = at the top), money (Callable -> int),
## pay (icon), buy (Callable). Returns the Callable that keeps it current.
static func make(m: Control, g: GridContainer, o: Dictionary) -> Callable:
	var p := PanelContainer.new()
	var face: StyleBoxFlat = m._box(m.CARD, 12)
	face.set_content_margin_all(2)
	p.add_theme_stylebox_override("panel", face)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.x = 1
	m._hint_on(p, o.place)
	g.add_child(p)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	p.add_child(all)
	var pic := ChoiceUI.Picture.new()
	pic.icon = o.icon
	pic.look = o.look
	pic.custom_minimum_size.y = 112
	all.add_child(pic)
	var lv: Label = m._outlined(m._label("", 22))
	pic.add_child(lv)
	lv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lv.offset_right = -9
	lv.offset_bottom = -4
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + k, 8)
	all.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pad.add_child(v)
	var name_l: Label = m._label(o.name, 23)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(name_l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	v.add_child(row)
	var first: Array = o.stats.call()
	for st in first:
		row.add_child(m._icon(st[0], 26))
	var now: Label = m.look.number("", 23)
	row.add_child(now)
	var more: Label = m.look.number("", 23)
	more.add_theme_color_override("font_color", m.GREEN)
	row.add_child(more)
	var b: Button = m._button("", 27)
	m._paint(b, m.BTN_GLORY)
	b.custom_minimum_size = Vector2(0, 66)
	m._side_icon(b, o.pay)
	b.set_meta("up", o.id)
	b.pressed.connect(func():
		var had: int = o.level.call()
		o.buy.call()
		if int(o.level.call()) > had:   # half a second of light, never in the way of the next tap
			Glow.shine(p, [now, lv], 12.0)
			pic.jump())
	v.add_child(b)
	return func():
		var n: int = o.level.call()
		lv.text = "%d/%d" % [n, int(o.top)] if int(o.top) > 0 else m.tr("Lv %d") % n
		var parts: PackedStringArray = str(o.stats.call()[0][1]).split("  (")   # "+30%  (+10%)"
		var cost: int = o.cost.call()
		now.text = parts[0]
		more.text = parts[1].trim_suffix(")") if parts.size() > 1 and cost >= 0 else ""
		more.visible = more.text != ""
		b.text = m.tr("Max") if cost < 0 else Game.fmt(cost)
		b.disabled = cost < 0 or int(o.money.call()) < cost
