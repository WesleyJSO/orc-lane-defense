class_name OffersUI
extends RefCounted
## Screens of the offer packs (rules in offers.gd), built with main.gd's widgets: the button on the
## right side of the battle, the card with everything the pack gives, and the row in the Shop.

const FACE := {"hero": Color("332c47"), "tower": Color("2c3a47"), "glory": Color("4a3418")}
const BTN_PX := 92.0

var m: Control                 # main.gd
var btn: Button
var time_lbl: Label
var _pic: Control
var _key := ""


func _init(main: Control) -> void:
	m = main


func _offers() -> Offers:
	return Game.offers


## Green button (real money) under the Hero Pass: what the pack sells, a red tag, the time left.
func build_button() -> Button:
	btn = m._button("", 20)
	btn.custom_minimum_size = Vector2(BTN_PX, BTN_PX)
	btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn.position = Vector2(-16 - BTN_PX, 466)
	btn.size = Vector2(BTN_PX, BTN_PX)
	m._paint(btn, Color("3f5f34"))
	btn.pressed.connect(open)
	m.battle.add_child(btn)
	_pic = Control.new()
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pic.position = Vector2(12, 8)
	_pic.size = Vector2(68, 68)
	_pic.draw.connect(func():
		var r := Rect2(Vector2.ZERO, _pic.size)
		if _offers().unit != "":
			Art.draw_fitted(_pic, _offers().unit, r)
		else:
			_pic.draw_texture_rect(Art.icon("glory"), r, false))
	btn.add_child(_pic)
	m._place_icon(btn, "offer", Rect2(-18, -15, 42, 42))
	time_lbl = m._outlined(m._label("", 22))
	time_lbl.position = Vector2(-14, 92)
	time_lbl.size = Vector2(120, 30)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(time_lbl)
	btn.visible = false
	return btn


## Called a few times a second: starts the next offer and keeps button and Shop up to date.
func update() -> void:
	var o := _offers()
	o.roll()
	btn.visible = o.active()
	if btn.visible:
		time_lbl.text = m._days_clock(o.time_left())
	if o.key() != _key:
		_key = o.key()
		_pic.queue_redraw()
		if _key != "":
			Analytics.event("offer_start", {"item": o.item().id})
		if m.tab == "shop":
			m._refresh()


func title() -> String:
	var o := _offers()
	return m.tr("Prestige pack") if o.unit == "" else m.tr("%s pack") % m.tr(str(o.def().name))


## The extras of the pack as [[icon, text], ...]; in a Prestige pack Glory is the main thing.
func _extras() -> Array:
	var it := _offers().item()
	var a: Array = []
	for k in [["diamond", "diamonds"], ["sigil", "sigils"], ["glory", "glory"]]:
		if it.has(k[1]) and not (k[0] == "glory" and _offers().unit == ""):
			a.append([k[0], "+" + Game.grouped(int(it[k[1]]))])
	if it.has("boost_hours"):
		a.append(["boost", m.tr("%d h") % int(it.boost_hours)])
	return a


func open() -> void:
	var o := _offers()
	if not o.active():
		return
	var it := o.item()
	Analytics.event("offer_open", {"item": it.id})
	var v: VBoxContainer = m._popup_head(title())
	v.get_parent().custom_minimum_size.x = 648
	var head: HBoxContainer = v.get_child(0)
	var time: HBoxContainer = m._stat_box("timer", 26, 36)
	head.add_child(time)
	head.move_child(time, head.get_child_count() - 2)
	var tick := func(): time.get_child(1).text = m._days_clock(o.time_left())
	tick.call()
	m._pop_dyn.append(tick)

	var top := PanelContainer.new()
	var face: StyleBoxFlat = m._box(FACE[o.kind], 12)
	face.set_content_margin_all(20)
	top.add_theme_stylebox_override("panel", face)
	v.add_child(top)
	if o.unit == "":
		_glory_top(top, it)
	else:
		_unit_top(top, o)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 12)
	v.add_child(tiles)
	for e in _extras():
		tiles.add_child(_tile(e[0], e[1]))

	var text: String = m.tr("Use it right away to level up heroes and towers, with no need to Prestige first.")
	if o.unit != "":
		text = m.tr("The hero is yours for good.") if o.kind == "hero" else m.tr("The tower is yours for good.")
	var note: Label = m._label(text, 22)
	note.modulate = m.DIM
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

	var later: Button = m._button(m.tr("Not now"), 26)
	later.pressed.connect(func():
		m._close_popup()
		m._update_dynamic())
	var buy: Button = m._button(Game.local_price(float(it.usd)), 30)
	m._paint(buy, m.BTN_MONEY)
	var shown := o.key()
	buy.pressed.connect(func():
		var what := "★ +%d" % int(it.glory) if o.unit == "" else m.tr("%s is yours!") % m.tr(str(o.def().name))
		var done: bool = o.key() == shown and o.buy()   # never sell the next offer on the old card
		m._close_popup()
		m._toast(what if done else m.tr("This offer has ended."))
		update()
		m._refresh())
	m._pair(v, later, buy)


## Picture, name, stats at level 1 and what it costs in its tab.
func _unit_top(top: PanelContainer, o: Offers) -> void:
	var d := o.def()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	top.add_child(h)
	h.add_child(UnitIcon.make(d, 210, o.kind == "tower", o.kind == "hero"))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	h.add_child(v)
	v.add_child(m._label(m.tr(str(d.name)), 38))
	var st := VBoxContainer.new()
	v.add_child(st)
	m._fill_stats(st, m._squad_stats(d).filter(func(s): return not s[0] in ["levelup", "armybonus"] and s[1] != ""), 24)
	var price: String = m.tr("In the Heroes tab: ◆ %s") if o.kind == "hero" else m.tr("In the Towers tab: ◆ %s")
	var l: Label = m._label(price % Game.grouped(int(d.diamonds)), 22)
	l.add_theme_color_override("font_color", Color("cfd2e2"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)


func _glory_top(top: PanelContainer, it: Dictionary) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	top.add_child(h)
	h.add_child(m._icon("glory", 150))
	h.add_child(_number("+%d" % int(it.glory), 72))


func _number(text: String, fs: int) -> Label:
	var l: Label = m._label(text, fs)
	l.remove_theme_font_override("font")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _tile(icon_id: String, text: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", m._box(m.CARD, 12))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 146)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var i: TextureRect = m._icon(icon_id, 66)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(i)
	v.add_child(_number(text, 34))
	m._hint_on(p, icon_id)
	return p


## First row of the Shop: the offer of the moment. Opens the same card. Call it only while active().
func shop_row() -> PanelContainer:
	var o := _offers()
	var pic: Control = m._icon("glory", 96) if o.unit == "" else UnitIcon.make(o.def(), 104, o.kind == "tower", o.kind == "hero")
	var row: PanelContainer = m._row(title(), "", pic)
	var info: VBoxContainer = row.get_child(0).get_child(1)
	info.get_child(1).visible = false
	var st := VBoxContainer.new()
	info.add_child(st)
	var items := _extras()
	if o.unit == "":
		items.push_front(["glory", "+%d" % int(o.item().glory)])
	m._fill_stats(st, items, 20, items.size())
	var time: HBoxContainer = m._stat_box("timer", 22, 30)
	info.add_child(time)
	var tick := func(): time.get_child(1).text = m._days_clock(o.time_left())
	tick.call()
	m._dyn.append(tick)
	var b: Button = m._button(Game.local_price(float(o.item().usd)), 28)
	m._paint(b, m.BTN_MONEY)
	b.pressed.connect(open)
	m._add_btn(row, b)
	return row
