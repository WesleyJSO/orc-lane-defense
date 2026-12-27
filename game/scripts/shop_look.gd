class_name ShopLook
extends RefCounted
## The look shared by both shops and their pop-ups (pictures approved by Wesley, 2026-12-23): flat
## coloured cards with a picture box and chips, small tiles, and pop-ups whose head has light rays,
## a big picture and the title. Built with main.gd's widgets.

const POP_W := 648.0
const HEAD_LEFT := 264.0        # where the title starts, right of the picture
const HEAD_RIGHT := 88.0        # room for the X
const DARK := Color("15181c")
const INK_TEXT := Color("14110a")

## Head of a pop-up: light at the picture, middle, edge.
const COLORS := {
	"gold": [Color("5fb0ee"), Color("2f6ea9"), Color("1b466f")],
	"crest": [Color("e98068"), Color("a3432f"), Color("6a261b")],
	"lux": [Color("a986f5"), Color("6440b0"), Color("38216f")],
	"supreme": [Color("ffd468"), Color("b9771b"), Color("6a3d0b")],
	"steel": [Color("8fb0c9"), Color("456178"), Color("263a4b")],
	"teal": [Color("6fd0c8"), Color("25706e"), Color("134442")],
	"red": [Color("f08a6d"), Color("a33b32"), Color("651f1f")],
	"bronze": [Color("d9a06a"), Color("875630"), Color("4d2f1a")],
	"glory": [Color("ffbe62"), Color("a35c18"), Color("5c300a")],
	"green": [Color("8fd07c"), Color("3f7f47"), Color("1e4527")],
	"silver": [Color("dfe6ee"), Color("8b97a5"), Color("4b5561")],
	"copper": [Color("e7a06a"), Color("a05a2c"), Color("5b2f14")],
}

## Pictures of the heads: [icon ("spark" = a glint, "unit" = the given unit), x, y, size, turn in degrees].
const ART := {
	"card": [],   # a unit's card: its framed picture is a control (o.pic)
	"gold": [["gold", 12, 56, 70, -12], ["gold", 120, 60, 66, 12], ["gold", 52, 14, 112, 0]],
	"crest": [["coin", 18, 40, 88, -14], ["coin", 116, 40, 88, 14], ["coin", 48, 8, 128, 0]],
	"lux": [["sigil", 8, 16, 122, -6], ["coin", 98, 22, 118, 8], ["spark", 6, 14, 22, 0], ["spark", 190, 16, 22, 0]],
	"supreme": [["gold", -4, 84, 66, -10], ["gold", 146, 84, 66, 10], ["sigil", 6, 42, 106, -8], ["coin", 98, 44, 108, 8],
		["crown", 64, -12, 82, 0], ["spark", 20, 14, 22, 0], ["spark", 178, 12, 26, 0], ["spark", 196, 140, 16, 0]],
	"welcome": [["gold", 12, 56, 70, -12], ["gold", 120, 60, 66, 12], ["gold", 52, 14, 112, 0], ["spark", 8, 20, 22, 0], ["spark", 188, 14, 22, 0]],
	"unit": [["unit", 24, -4, 152, 0]],
	"glory": [["glory", 34, 0, 148, 0], ["spark", 14, 16, 24, 0], ["spark", 184, 24, 22, 0]],
	"prizes": [["prizes", 36, 4, 144, 0], ["spark", 12, 14, 22, 0], ["spark", 186, 10, 22, 0]],
	"army": [["army", 30, 6, 146, 0], ["spark", 12, 14, 22, 0], ["spark", 186, 10, 22, 0]],
	"towers": [["towers", 34, 8, 140, 0], ["spark", 12, 14, 22, 0], ["spark", 186, 10, 22, 0]],
	"heroes": [["heroes", 34, 8, 140, 0], ["spark", 12, 14, 22, 0], ["spark", 186, 10, 22, 0]],
	"prestige": [["prestige", 24, 2, 156, 0]],
	"prestige_ev": [["coin_again", 24, 2, 156, 0]],
	"sigil": [["sigil", 34, 0, 148, 0], ["spark", 14, 16, 24, 0], ["spark", 184, 24, 22, 0]],
	"pass": [["heropass", 38, 4, 142, -6], ["spark", 16, 24, 22, 0], ["spark", 186, 16, 24, 0]],
	"starter": [["diamond", 6, 52, 70, -10], ["diamond", 130, 54, 70, 10], ["starter", 44, 6, 132, 0]],
	"noads": [["noads", 42, 10, 132, 0]],
	"pouch": [["diamond", 14, 66, 56, -10], ["diamond", 144, 66, 56, 10], ["pouch", 48, 14, 120, 0]],
	"bag": [["diamond", -2, 56, 70, -10], ["diamond", 140, 56, 70, 10], ["bag", 38, -4, 144, 0]],
	"daily": [["gold", 3, 69, 72, -12], ["diamond", 138, 71, 72, 12], ["daily", 40, 4, 138, 0], ["spark", 12, 12, 21, 0], ["spark", 187, 7, 22, 0]],
	"activities": [["diamond", 1, 78, 64, -12], ["sigil", 142, 76, 68, 12], ["activities", 32, 0, 142, 0], ["spark", 12, 12, 21, 0], ["spark", 187, 7, 22, 0]],
	"missions": [["diamond", 1, 72, 66, -12], ["diamond", 141, 72, 66, 12], ["missions", 36, 2, 138, 0], ["spark", 12, 12, 21, 0], ["spark", 187, 7, 22, 0]],
	"chest": [["diamond", -4, 62, 70, -10], ["diamond", 146, 62, 70, 10], ["chest", 34, -2, 148, 0]],
}

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


## Light rays from a point over a coloured shape; look = a key of COLORS.
static func draw_rays(on: CanvasItem, shape: PackedVector2Array, light: Vector2, far: float, look: String, strength := 0.16, turn := 0.0) -> void:
	if on is Control and minf(on.size.x, on.size.y) < 34.0:
		return   # not laid out yet: too small for its corners
	var uvs := PackedVector2Array()
	for p in shape:
		uvs.append((p - light) / far * 0.5 + Vector2(0.5, 0.5))
	on.draw_polygon(shape, PackedColorArray([Color.WHITE]), uvs, _face(look))
	for k in 18:
		var a := deg_to_rad(4.0 + k * 20.0) + turn
		var ray := PackedVector2Array([light, light + Vector2.from_angle(a) * far * 1.1, light + Vector2.from_angle(a + PI / 18.0) * far * 1.1])
		for part in Geometry2D.intersect_polygons(shape, ray):
			if part.size() >= 3:
				on.draw_colored_polygon(part, Color(1, 1, 1, strength))


## Outline of a box with round corners.
static func round_shape(r: Rect2, radius: float) -> PackedVector2Array:
	var a := PackedVector2Array()
	for q in 4:
		var mid := Vector2(r.position.x + radius if q in [0, 3] else r.end.x - radius, r.position.y + radius if q < 2 else r.end.y - radius)
		for k in 5:
			a.append(mid + Vector2.from_angle(PI + q * PI / 2.0 + k * PI / 8.0) * radius)
	return a


## A panel whose face has light rays from behind its picture on the left. look "" = plain panel.
class RayPanel extends PanelContainer:
	var look := ""
	var light_x := 52.0

	func _draw() -> void:
		if look == "":
			return
		var all := Rect2(Vector2.ZERO, size)
		var light := Vector2(light_x, size.y / 2.0)
		var s: StyleBoxFlat = get_theme_stylebox("panel")
		ShopLook.draw_rays(self, ShopLook.round_shape(all.grow(-1), float(s.corner_radius_top_left)), light, light.distance_to(size), look, 0.15)
		var rim: StyleBoxFlat = s.duplicate()
		rim.draw_center = false
		rim.shadow_size = 0
		draw_style_box(rim, all)


static var _faces: Dictionary = {}

static func _face(look: String) -> Texture2D:
	if not _faces.has(look):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
		g.colors = PackedColorArray(COLORS[look])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 256
		t.height = 256
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_faces[look] = t
	return _faces[look]


# ---------- pop-ups ----------

## The head's background and picture. Children (title and what is under it) lie right of the picture.
class Head extends MarginContainer:
	const R := 11.0            # top corners, inside the pop-up's frame
	const SCALE := 1.16
	const AT := Vector2(6, 16)
	const LIGHT := Vector2(130, 108)
	var look := "gold"
	var art: Array = []
	var unit := ""
	var zoom := 1.0            # smaller for the low heads of the chat's sheets

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var shape := PackedVector2Array([Vector2(0, size.y)])
		for k in 7:
			shape.append(Vector2(R, R) + Vector2.from_angle(PI + k * PI / 12.0) * R)
		for k in 7:
			shape.append(Vector2(size.x - R, R) + Vector2.from_angle(-PI / 2.0 + k * PI / 12.0) * R)
		shape.append(size)
		ShopLook.draw_rays(self, shape, LIGHT * zoom, (LIGHT * zoom).distance_to(size), look)
		var rim := StyleBoxFlat.new()
		rim.draw_center = false
		rim.set_border_width_all(4)
		rim.border_color = Color(1, 1, 1, 0.2)
		rim.corner_radius_top_left = int(R)
		rim.corner_radius_top_right = int(R)
		draw_style_box(rim, Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(0, size.y - 3, size.x, 3), Color("0d0f12"))
		for shadow in [true, false]:
			for a in art:
				if not (shadow and a[0] == "spark"):
					_pic(a, shadow)
		draw_set_transform(Vector2.ZERO)

	func _pic(a: Array, shadow: bool) -> void:
		var s: float = float(a[3]) * SCALE * zoom
		var mid := (AT + Vector2(a[1], a[2]) * SCALE) * zoom + Vector2(s, s) / 2.0
		var tint := Color(0, 0, 0, 0.4) if shadow else Color.WHITE
		draw_set_transform(mid + (Vector2(0, 6) if shadow else Vector2.ZERO), deg_to_rad(a[4]))
		var r := Rect2(-Vector2(s, s) / 2.0, Vector2(s, s))
		if a[0] == "spark":
			var star := PackedVector2Array()
			for k in 8:
				star.append(Vector2.from_angle(k * PI / 4.0) * s * (0.5 if k % 2 == 0 else 0.153))
			draw_colored_polygon(star, Color("fff6cf"))
		elif a[0] == "unit":
			Art.draw_fitted(self, unit, r, tint)
		else:
			draw_texture_rect(Art.icon(a[0]), r, false, tint)


## A pop-up with the coloured head; returns the box under it, to fill.
## o: unit (its picture), under (controls below the title), x (big multiplier, "x3"), h (head's height),
## pic (a 172 px control in place of the picture), left (where the title starts),
## outside (what a tap outside and the X do; default: just close), back (adds a back arrow).
func popup(title: String, look: String, art: String, o := {}) -> VBoxContainer:
	var v: VBoxContainer = m._popup_box("", o.get("outside", Callable()))
	var empty: Node = v.get_child(0)
	v.remove_child(empty)
	empty.free()
	v.add_theme_constant_override("separation", 0)
	var box: PanelContainer = v.get_parent()
	box.custom_minimum_size.x = POP_W
	var frame: StyleBoxFlat = m._box(m.PANEL, 14, Color("4a515a"))
	frame.set_content_margin_all(3)
	box.add_theme_stylebox_override("panel", frame)

	var shut: Callable = o.get("outside", Callable())
	if not shut.is_valid():
		shut = func():
			m._close_popup()
			m._update_dynamic()
	v.add_child(head(title, look, art, o, shut))
	return body(v)


## The coloured head alone (pop-ups here, sheets of the chat). o: as in popup, plus zoom (size of the
## picture and the title) and no_x (a question that needs an answer has no X).
func head(title: String, look: String, art: String, o: Dictionary, shut: Callable) -> Head:
	var zoom := float(o.get("zoom", 1.0))
	var top := Head.new()
	top.look = look
	top.art = ART.get(art, [[art, 36, 4, 140, 0]])
	top.unit = str(o.get("unit", ""))
	top.zoom = zoom
	top.custom_minimum_size.y = float(o.get("h", 214.0 * zoom))
	var right := 24.0 if o.get("no_x", false) else HEAD_RIGHT
	for k in [["left", float(o.get("left", HEAD_LEFT * zoom))], ["right", right], ["top", 24], ["bottom", 16]]:
		top.add_theme_constant_override("margin_" + k[0], int(k[1]))
	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 10 if zoom == 1.0 else 2)
	if zoom < 1.0:
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(tv)
	var t: Label = m._label(title, 42 if zoom == 1.0 else 36)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_constant_override("line_spacing", -6)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 3)
	tv.add_child(t)
	for c in o.get("under", []):
		tv.add_child(c)

	# what sits in the head's corners, outside the column of the title
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(over)
	if o.has("pic"):
		over.add_child(o.pic)
		o.pic.position = Vector2(22.0 - float(o.get("left", HEAD_LEFT)), -8)
		o.pic.size = o.pic.custom_minimum_size
	if o.has("x"):
		var x: Label = m._label(str(o.x), 100)
		x.add_theme_color_override("font_color", Color("ffd65a"))
		x.add_theme_color_override("font_outline_color", INK_TEXT)
		x.add_theme_constant_override("outline_size", 18)
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		x.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		over.add_child(x)
		x.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		x.offset_left = -200
		x.offset_right = HEAD_RIGHT - 24
		x.offset_top = -110
		x.offset_bottom = 14
	if not o.get("no_x", false):
		_corner(over, m._icon_button("close", shut), Vector2(HEAD_RIGHT - 78, -12))
	var back: Callable = o.get("back", Callable())
	if back.is_valid():
		_corner(over, m._icon_button("back", back), Vector2(HEAD_RIGHT - 78, 60))
	return top


## A line under a title in the head.
func under(text: String, fs := 23) -> Label:
	var l: Label = m._label(text, fs)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


## A small picture on light rays, for the left end of a row or the top of a card.
func ray_pic(icon: String, look: String, px: float, box: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = box
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		draw_rays(c, round_shape(r, 9), r.get_center(), r.size.length() / 2.0, look, 0.13)
		var at := Rect2(r.get_center() - Vector2(px, px) / 2.0, Vector2(px, px))
		c.draw_texture_rect(Art.icon(icon), Rect2(at.position + Vector2(0, 4), at.size), false, Color(0, 0, 0, 0.4))
		c.draw_texture_rect(Art.icon(icon), at, false))
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return c


## The box under a head, to fill.
func body(v: VBoxContainer) -> VBoxContainer:
	var pad := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + k, 18)
	v.add_child(pad)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	pad.add_child(list)
	return list


func _corner(over: Control, b: Button, at: Vector2) -> void:
	b.custom_minimum_size = Vector2(64, 64)
	over.add_child(b)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = at.x
	b.offset_right = at.x + 64
	b.offset_top = at.y
	b.offset_bottom = at.y + 64
	var i: Control = b.get_child(0)
	i.position = Vector2(12, 9)
	i.size = Vector2(40, 40)


## Welcome back: the gold earned, big, on the gold head. Buttons are up to the caller.
func welcome(amount: float, text: String, outside: Callable) -> VBoxContainer:
	var v := popup(m.tr("Welcome back"), "gold", "welcome", {"outside": outside})
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	h.add_child(m._icon("gold", 72))
	var n: Label = m._label("+" + Game.fmt(amount), 72)
	n.add_theme_color_override("font_color", Color("ffd65a"))
	h.add_child(n)
	v.add_child(h)
	note(v, text)
	return v


## Time left, for under a title. place: its label (Glossary.places()).
func timer(left: Callable, place: String) -> HBoxContainer:
	var h: HBoxContainer = m._stat_box("timer", 26, 34)
	h.set_meta("hint", place)
	var tick := func(): h.get_child(1).text = m._days_clock(left.call())
	tick.call()
	# only once it is in the pop-up: opening one clears the list of the pop-up before it
	h.tree_entered.connect(func(): m._pop_dyn.append(tick), CONNECT_ONE_SHOT)
	return h


func once_tag() -> PanelContainer:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.78), 8)
	sb.set_content_margin_all(5)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = m._label(m.tr("One-time purchase"), 22)
	l.add_theme_color_override("font_color", Color("a9dc8c"))
	p.add_child(l)
	return p


## The full price with a line through it, beside a promotion price.
func old_price(usd: float, fs: int) -> Label:
	var l := number(Game.local_price(usd), fs)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.modulate = Color(1, 1, 1, 0.8)
	l.draw.connect(func(): l.draw_line(Vector2(-3, l.size.y * 0.62), Vector2(l.size.x + 3, l.size.y * 0.46), Color("ff6a55"), 3.0, true))
	return l


## Red tag with the discount of a promotion, worked out from the prices shown and rounded down.
func sale_tag(now_usd: float, full_usd: float, fs := 24) -> PanelContainer:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color("c8321f"), 8)
	sb.set_content_margin_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(m._icon("sale", fs * 1.25))
	h.add_child(number("-%d%%" % int(floor((1.0 - Game.local_value(now_usd) / Game.local_value(full_usd)) * 100.0)), fs))
	p.add_child(h)
	return p


## What you get, as tiles: [[icon, text, its own label [name, meaning] (can be left out)], ...].
func tiles(v: VBoxContainer, items: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	for e in items:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", m._box(m.CARD, 12))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(1, 130)
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_theme_constant_override("separation", 4)
		p.add_child(tv)
		var i: TextureRect = m._icon(e[0], 62)
		i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tv.add_child(i)
		tv.add_child(number(e[1], 32))
		m._hint_on(p, e[0], e[2] if e.size() > 2 else [])
		h.add_child(p)


func note(v: VBoxContainer, text: String) -> Label:
	var l: Label = m._label(text, 24)
	l.modulate = m.DIM
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return l


## The way out on the left, the real-money price on the right.
func pay_buttons(v: VBoxContainer, out: String, usd: float, buy: Callable) -> void:
	var later: Button = m._button(out, 28)
	later.pressed.connect(func():
		m._close_popup()
		m._update_dynamic())
	var b := money_button(usd, 34)
	b.pressed.connect(buy)
	m._pair(v, later, b)
	b.size_flags_stretch_ratio = 1.25


func number(text: String, fs: int) -> Label:
	var l: Label = m._label(text, fs)
	l.remove_theme_font_override("font")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func money_button(usd: float, fs: int) -> Button:
	var b: Button = m._button(Game.local_price(usd), fs)
	m._paint(b, m.BTN_MONEY)
	return b


# ---------- shop lists ----------

func title(list: VBoxContainer, text: String) -> void:
	var l: Label = m._label(text, 24)
	l.modulate = m.DIM
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(l)


func grid(list: VBoxContainer, cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	list.add_child(g)
	return g


## Amounts on dark plates in one line: the same items.
func chips(items: Array, fs := 22) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_theme_constant_override("separation", 6)
	for e in items:
		var p := PanelContainer.new()
		var sb: StyleBoxFlat = m._box(DARK, 10)
		sb.set_content_margin_all(5)
		p.add_theme_stylebox_override("panel", sb)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := HBoxContainer.new()
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_theme_constant_override("separation", 5)
		c.add_child(m._icon(e[0], fs * 1.4))
		var l: Label = m._label(e[1], fs)
		l.remove_theme_font_override("font")
		c.add_child(l)
		p.add_child(c)
		m._hint_on(p, e[0], e[2] if e.size() > 2 else [])
		h.add_child(p)
	return h


## Empty picture box of a card.
func pic_box(color: Color) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(104, 104)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", m._box(color, 10))
	return p


## Picture box with one icon, or a unit seen from above.
func pic(color: Color, icon_id: String, unit := "") -> Panel:
	var p := pic_box(color)
	if unit == "":
		m._place_icon(p, icon_id, Rect2(11, 11, 82, 82))
	else:
		var u := Control.new()
		u.mouse_filter = Control.MOUSE_FILTER_IGNORE
		u.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		u.position = Vector2(10, 10)
		u.size = Vector2(84, 84)
		u.draw.connect(func(): Art.draw_fitted(u, unit, Rect2(Vector2.ZERO, u.size)))
		p.add_child(u)
	return p


## One offer of a shop: picture, name, a line of text, what it gives and the button.
## o: badge (icon after the name), rim (border colour), left (Callable, seconds left), left_place (its label),
## tag (control after the name), under (control below the text), was (full price of a promotion).
func card(color: Color, picture: Control, name: String, text: String, items: Array, b: Button, o := {}) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", m._box(color, 12, o.get("rim", Color(0, 0, 0, 0))))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	h.add_child(picture)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	tv.add_child(th)
	var n: Label = m._label(name, 34)
	th.add_child(n)
	if o.has("badge"):
		th.add_child(m._icon(o.badge, 38))
	elif o.has("tag"):   # at the right end, a long name takes two lines
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		th.add_child(o.tag)
	else:
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if o.has("left"):
		var time: HBoxContainer = m._stat_box("timer", 22, 28)
		time.set_meta("hint", o.left_place)
		th.add_child(time)
		var tick := func(): time.get_child(1).text = m._days_clock(o.left.call())
		tick.call()
		m._dyn.append(tick)
	var d: Label = m._label(text, 22)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(d)
	if o.has("under"):
		tv.add_child(o.under)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(chips(items))
	b.custom_minimum_size = Vector2(158, 64)
	if o.has("was"):
		var pay := VBoxContainer.new()
		pay.add_theme_constant_override("separation", 0)
		pay.add_child(old_price(o.was, 24))
		pay.add_child(b)
		row.add_child(pay)
	else:
		row.add_child(b)
	return p


## Small shop card: big picture, its name, one line (icon and text), the button. Returns the line's label.
func tile(g: GridContainer, icon_id: String, px: float, name: String, line_icon: String, line: String, fs: int, b: Button) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", m._box(m.CARD, 12))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.x = 1
	m._hint_on(p, icon_id)
	g.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var mid := CenterContainer.new()
	mid.custom_minimum_size = Vector2(0, 104)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(m._icon(icon_id, px))
	v.add_child(mid)
	var n: Label = m._label(name, 23)
	n.modulate = m.DIM
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(n)
	var l: Label
	if line_icon == "":
		l = number(line, fs)
		l.custom_minimum_size.y = 36
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(l)
	else:
		var s: HBoxContainer = m._stat_box(line_icon, fs, 36)
		s.alignment = BoxContainer.ALIGNMENT_CENTER
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a tap is for the card's own label
		s.remove_meta("hint")
		l = s.get_child(1)
		l.text = line
		v.add_child(s)
	var gap := Control.new()   # names of two lines: the buttons stay in one row
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	b.custom_minimum_size = Vector2(0, 68)
	v.add_child(b)
	return l


# ---------- task lists ----------

const TASK_PAY_W := 128.0

## A task with a prize (missions, event activities): picture, name, progress bar, and the button that
## claims it. Ready = gold, taken = faded with a check. prize = [icon, amount].
## look: light rays of a row that is not ready yet ("" = plain).
func task_row(icon: String, name: String, done: int, goal: int, prize: Array, taken: bool, look: String, claim: Callable, height := 108.0) -> Control:
	var ready := done >= goal and not taken
	var p := RayPanel.new()
	p.look = "supreme" if ready else ("" if taken else look)
	p.add_theme_stylebox_override("panel", _task_frame(ready, look != "" and not taken))
	p.custom_minimum_size.y = height
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)

	var box: Panel = pic_box(Color("7a4a10") if ready else (Color("33235f") if look != "" else m.PANEL))
	box.custom_minimum_size = Vector2(80, 80)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m._place_icon(box, icon, Rect2(10, 10, 60, 60))
	h.add_child(box)

	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	h.add_child(mid)
	var l: Label = m._label(name, 24)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	if ready or look != "":
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
	mid.add_child(l)
	var bar: ProgressBar = m._bar(Color("6fb562") if done >= goal else m.GOLD, Color("0f1114"))
	bar.custom_minimum_size = Vector2(0, 28)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = goal
	bar.value = done
	mid.add_child(bar)
	var n: Label = m._outlined(m._label("%s / %s" % [Game.grouped(mini(done, goal)), Game.grouped(goal)], 20))
	n.set_anchors_preset(Control.PRESET_FULL_RECT)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(n)

	if taken:
		box.modulate.a = 0.4
		mid.modulate.a = 0.4
		var ok: TextureRect = m._icon("check", 54)
		ok.custom_minimum_size.x = TASK_PAY_W
		h.add_child(ok)
		return p
	var b: Button = m._button(str(prize[1]), 27)
	b.custom_minimum_size = Vector2(TASK_PAY_W, 62)
	m._paint(b, m.BTN_MONEY)
	m._side_icon(b, str(prize[0]), 36)
	b.disabled = not ready
	b.pressed.connect(claim)
	h.add_child(b)
	return p


func _task_frame(ready: bool, bonus: bool) -> StyleBoxFlat:
	var s: StyleBoxFlat = m._box(m.CARD, 13, Color("ffd65a") if ready else (Color("a986f5") if bonus else m.INK))
	s.set_content_margin_all(11)
	if ready:
		s.shadow_color = Color(1.0, 0.79, 0.29, 0.4)
		s.shadow_size = 10
	return s
