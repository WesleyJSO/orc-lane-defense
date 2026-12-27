class_name ChoiceUI
extends RefCounted
## Pick 1 of 3, a new troop or an event tower or hero (model "Three cards" picked by Wesley,
## 2026-12-24; one-line name and full-width numbers, 2026-12-27): cards side by side, the unit big on
## light rays with its attack type in the corner, its three numbers and Choose.

const PIC_H := 190.0
const BY_PLACE := ["gold", "red", "teal"]              # troops: a colour per place, only for looks
const BY_TIER := ["steel", "lux", "supreme"]           # towers and heroes: the colour of their tier
const NAME_FS := 28
const ROLE_PX := 52.0

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


## opts: [[def, is_tower, is_hero, stats [[icon, text], ...], on_pick], ...]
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
	pic.role = str(UnitIcon.ROLE.get(str(d.get("role", "")), ""))
	if pic.role != "":
		var tap := Control.new()
		tap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		tap.offset_top = -ROLE_PX - 6
		tap.offset_right = ROLE_PX + 6
		pic.add_child(tap)
		m._hint_on(tap, pic.role)

	var pad := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + k, 9)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pad.add_child(v)
	var n: Label = m._label(m.tr(str(d.name)), NAME_FS)
	n.add_theme_font_override("font", m.title_font)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.custom_minimum_size.y = 40
	n.resized.connect(_fit.bind(n))
	v.add_child(n)
	var stats := VBoxContainer.new()
	stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 6)
	v.add_child(stats)
	for st in o[3]:
		stats.add_child(_chip(st, d))
	var pick: Button = m._button(m.tr("Choose"), 27)
	m._paint(pick, m.BTN_ON)
	pick.custom_minimum_size = Vector2(0, 72)
	var cb: Callable = o[4]
	pick.pressed.connect(func():
		m._close_popup()
		cb.call())
	v.add_child(pick)
	return card


## One line for every name: a long one gets a smaller font.
func _fit(l: Label) -> void:
	var f := l.get_theme_font("font")
	var fs := NAME_FS
	while fs > 17 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x - 2.0:
		fs -= 1
	if l.get_theme_font_size("font_size") != fs:
		l.add_theme_font_size_override("font_size", fs)


## A number on a dark plate: the icon on the left, the text in the middle of what is left.
func _chip(st: Array, d: Dictionary) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color("14171b"), 9)
	sb.set_border_width_all(0)
	sb.set_content_margin_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 11
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 7)
	p.add_child(h)
	h.add_child(m._icon(st[0], 31))
	var n: Label = m.look.number(str(st[1]), 25)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	m._hint_on(p, Glossary.stat_place(st[0], d))
	return p


## The unit (or an icon) on light rays, square at the bottom where the card goes on.
class Picture extends Control:
	const R := 10.0
	var unit := ""
	var icon := ""      # instead of a unit
	var role := ""      # attack type, in the bottom-left corner
	var look := "gold"
	var zoom := 1.0:    # of the icon
		set(k):
			zoom = k
			queue_redraw()
	var _tw: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## The icon jumps: its upgrade was bought.
	func jump() -> void:
		if _tw != null:
			_tw.kill()
		zoom = 1.25
		_tw = create_tween()
		_tw.tween_property(self, "zoom", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
			s *= zoom
			draw_texture_rect(Art.icon(icon), Rect2(mid - Vector2(s, s) / 2.0, Vector2(s, s)), false)
			return
		Art.draw_fitted(self, unit, Rect2(mid - Vector2(s, s) / 2.0, Vector2(s, s)))
		if role != "":
			UnitIcon.draw_role(self, role, Rect2(6, size.y - ROLE_PX - 8, ROLE_PX, ROLE_PX))
