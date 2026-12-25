class_name ChoiceUI
extends RefCounted
## Pick 1 of 3, a new troop or an event tower or hero (model "Three cards" picked by Wesley,
## 2026-12-24): cards side by side, the unit big on light rays, its kind of attack, stats and Choose.

const PIC_H := 190.0
const BY_PLACE := ["gold", "red", "teal"]              # troops: a colour per place, only for looks
const BY_TIER := ["steel", "lux", "supreme"]           # towers and heroes: the colour of their tier
const ROLE_TEXT := {"melee": "Melee", "ranged": "Ranged", "support": "Support"}   # as in Glossary

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


## opts: [[def, is_tower, is_hero, stats [[icon, text, more icons...], ...], on_pick], ...]
func open(title: String, body: String, opts: Array) -> void:
	var under: Label = m._label(body, 23)
	under.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var art: String = "towers" if opts[0][1] else ("heroes" if opts[0][2] else "army")
	var v: VBoxContainer = m.look.popup(title, "supreme", art, {"under": [under], "h": 200.0})
	(v.get_parent().get_parent().get_parent() as Control).custom_minimum_size.x = 690.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in opts.size():
		var o: Array = opts[i]
		var look: String = BY_TIER[clampi(int(o[0].get("tier", 1)) - 1, 0, 2)] if o[1] or o[2] else BY_PLACE[i % 3]
		row.add_child(_card(o, look))


func _card(o: Array, look: String) -> Control:
	var d: Dictionary = o[0]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.x = 1   # all three the same width, whatever their names
	var face: StyleBoxFlat = m._box(m.CARD, 12)
	face.set_content_margin_all(2)
	card.add_theme_stylebox_override("panel", face)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	card.add_child(all)

	var pic := Picture.new()
	pic.unit = str(d.id)
	pic.look = look
	pic.custom_minimum_size.y = PIC_H
	all.add_child(pic)

	var pad := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + k, 9)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)
	var n: Label = m._label(m.tr(str(d.name)), 28)
	n.add_theme_font_override("font", m.title_font)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(n)
	var role := str(UnitIcon.ROLE.get(str(d.get("role", "")), ""))
	if role != "":
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 5)
		line.add_child(m._icon(role, 28))
		var rl: Label = m._label(m.tr(ROLE_TEXT[role]), 20)
		rl.modulate = m.DIM
		line.add_child(rl)
		m._hint_on(line, role)
		v.add_child(line)
	var stats := VBoxContainer.new()
	stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 6)
	v.add_child(stats)
	for st in o[3]:
		stats.add_child(_chip(st))
	var pick: Button = m._button(m.tr("Choose"), 27)
	m._paint(pick, m.BTN_ON)
	pick.custom_minimum_size = Vector2(0, 72)
	var cb: Callable = o[4]
	pick.pressed.connect(func():
		m._close_popup()
		cb.call())
	v.add_child(pick)
	return card


func _chip(st: Array) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color("14171b"), 9)
	sb.set_border_width_all(0)
	sb.set_content_margin_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 11
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 7)
	p.add_child(h)
	h.add_child(m._icon(st[0], 31))
	if str(st[1]) != "":
		h.add_child(m.look.number(str(st[1]), 25))
	for more in st.slice(2):
		h.add_child(m._icon(more, 31))
	m._hint_on(p, st[0])
	return p


## The unit (or an icon) on light rays, square at the bottom where the card goes on.
class Picture extends Control:
	const R := 10.0
	var unit := ""
	var icon := ""      # instead of a unit
	var look := "gold"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var shape := PackedVector2Array([Vector2(0, size.y)])
		for k in 5:
			shape.append(Vector2(R, R) + Vector2.from_angle(PI + k * PI / 8.0) * R)
		for k in 5:
			shape.append(Vector2(size.x - R, R) + Vector2.from_angle(-PI / 2.0 + k * PI / 8.0) * R)
		shape.append(size)
		var mid := size / 2.0
		ShopLook.draw_rays(self, shape, mid, mid.length(), look, 0.17)
		draw_rect(Rect2(0, size.y - 3, size.x, 3), Color("0d0f12"))
		var s := minf(size.x - 30.0, size.y - 30.0)
		if icon != "":
			draw_texture_rect(Art.icon(icon), Rect2(mid - Vector2(s, s) / 2.0, Vector2(s, s)), false)
			return
		Art.draw_fitted(self, unit, Rect2(mid - Vector2(s, s) / 2.0, Vector2(s, s)))
