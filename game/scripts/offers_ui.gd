class_name OffersUI
extends RefCounted
## Screens of the offer packs (rules in offers.gd), built with main.gd's widgets: the button on the
## right side of the battle, the card with everything the pack gives, and the row in the Shop.

const HEAD := {"hero": "lux", "tower": "steel", "glory": "glory"}      # head of the pop-up
const CARD := {"hero": Color("41586b"), "tower": Color("41586b"), "glory": Color("7a5313")}
const BOX := {"hero": Color("33235f"), "tower": Color("a8741f"), "glory": Color("b98120")}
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


## What the pack gives beside the unit as [[icon, text], ...]; diamonds last (Wesley, 2026-12-23).
func _gets() -> Array:
	var it := _offers().item()
	var a: Array = []
	for k in [["sigil", "sigils"], ["glory", "glory"]]:
		if it.has(k[1]):
			a.append([k[0], "+" + Game.grouped(int(it[k[1]]))])
	if it.has("boost_hours"):
		a.append(["boost", m.tr("%d h") % int(it.boost_hours), Glossary.boost_words(int(it.boost_hours))])
	if it.has("diamonds"):
		a.append(["diamond", "+" + Game.grouped(int(it.diamonds))])
	return a


func _text() -> String:
	var o := _offers()
	if o.unit == "":
		return m.tr("Use it right away to level up heroes and towers, with no need to Prestige first.")
	return m.tr("The hero is yours for good.") if o.kind == "hero" else m.tr("The tower is yours for good.")


func open() -> void:
	var o := _offers()
	if not o.active():
		return
	var it := o.item()
	Analytics.event("offer_open", {"item": it.id})
	var under: Array = [m.look.timer(o.time_left, "ends_offer")]
	if o.unit != "":
		var price: String = m.tr("In the Heroes tab: ◆ %s") if o.kind == "hero" else m.tr("In the Towers tab: ◆ %s")
		var l: Label = m._label(price % Game.grouped(int(o.def().diamonds)), 23)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		under.append(l)
	var v: VBoxContainer = m.look.popup(title(), HEAD[o.kind], "glory" if o.unit == "" else "unit", {"unit": o.unit, "under": under})
	if o.unit != "":
		var st := VBoxContainer.new()
		v.add_child(st)
		m._fill_stats(st, m._squad_stats(o.def()).filter(func(s): return not s[0] in ["levelup", "armybonus"] and s[1] != ""), 24, 3, true)
	m.look.tiles(v, _gets())
	m.look.note(v, _text())
	var shown := o.key()
	m.look.pay_buttons(v, m.tr("Not now"), float(it.usd), func():
		var got := {"name": title(), "look": "lux" if o.unit == "" else m._tier_look(o.def()), "unit": o.unit, "kind": o.kind, "gets": _gets(), "sigils": int(it.get("sigils", 0))}
		if o.unit != "":
			got.name = m.tr(str(o.def().name))
		var done: bool = o.key() == shown and o.buy()   # never sell the next offer on the old card
		m._close_popup()
		update()
		m._refresh()
		if done:
			m.thanks.pack(got)
		else:
			m._toast(m.tr("This offer has ended.")))


## First row of the Shop: the offer of the moment. Opens the same card. Call it only while active().
func shop_row() -> PanelContainer:
	var o := _offers()
	var b: Button = m.look.money_button(float(o.item().usd), 26)
	b.pressed.connect(open)
	return m.look.card(CARD[o.kind], m.look.pic(BOX[o.kind], "glory", o.unit), title(), _text(), _gets(), b, {"left": o.time_left, "left_place": "ends_offer"})
