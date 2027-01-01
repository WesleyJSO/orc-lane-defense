class_name ThanksCard
extends Control
## The card after a real-money purchase ("It's yours!", picture approved by Wesley, 2026-12-27): the same
## for every item, with its colours, its picture, one line and what it gave. "Continue" (or a tap
## outside) closes it; thanks.gd then lets the screen react. It is main.popup while it is open.
## o: look (ShopLook.COLORS), icon or unit, name, line, tiles [[icon, text, xN (left out: 0)]], x (xN of the head)

const BOX_W := 628.0
const HEAD_H := 390.0
const LEAVE_S := 0.22

var m: Control                 # main.gd
var o: Dictionary
var t := 0.0
var hold := false              # screenshots: the time stands still
var done := Callable()
var _left := -1.0
var _box: PanelContainer
var _head: Head
var _tag: PanelContainer
var _x: Label
var _tiles: Array = []         # [panel, its light]
var _light: ColorRect


class Head extends Control:
	var look := "gold"
	var unit := ""
	var icon := ""
	var t := 0.0
	var pop := 1.0

	func _draw() -> void:
		var mid := Vector2(size.x / 2.0, size.y * 0.46)
		var shape := PackedVector2Array([Vector2(0, size.y)])
		for k in 7:
			shape.append(Vector2(16, 16) + Vector2.from_angle(PI + k * PI / 12.0) * 16.0)
		for k in 7:
			shape.append(Vector2(size.x - 16, 16) + Vector2.from_angle(-PI / 2.0 + k * PI / 12.0) * 16.0)
		shape.append(size)
		ShopLook.draw_rays(self, shape, mid, mid.length(), look, 0.2, deg_to_rad(t * 14.0))
		draw_rect(Rect2(0, size.y - 4, size.x, 4), Color("0d0f12"))
		var s := 230.0 * pop
		if s < 2.0:
			return
		var r := Rect2(Vector2(size.x / 2.0, 178) - Vector2(s, s) / 2.0, Vector2(s, s))
		for shadow in [true, false]:
			var q := Rect2(r.position + (Vector2(0, 7) if shadow else Vector2.ZERO), r.size)
			var tint := Color(0, 0, 0, 0.4) if shadow else Color.WHITE
			if unit != "":
				Art.draw_fitted(self, unit, q, tint)
			else:
				draw_texture_rect(Art.icon(icon), q, false, tint)


func _init(main: Control, opt: Dictionary) -> void:
	m = main
	o = opt
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	m._on_tap(center, func():
		if t > 0.6:   # the finger that paid is still tapping
			leave())
	_box = PanelContainer.new()
	var frame := Glow.box(18, 4.0, 26)
	frame.bg_color = m.PANEL
	frame.set_border_width_all(4)
	_box.add_theme_stylebox_override("panel", frame)
	_box.custom_minimum_size.x = BOX_W
	center.add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_box.add_child(v)
	_head = Head.new()
	_head.look = o.look
	_head.unit = str(o.get("unit", ""))
	_head.icon = str(o.get("icon", ""))
	_head.custom_minimum_size.y = HEAD_H
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.add_child(_head)
	var n: Label = m._label(str(o.name), 58)
	n.add_theme_font_size_override("font_size", Sparkle.fit(m.title_font, str(o.name), 58, BOX_W - 50.0))
	n.add_theme_color_override("font_outline_color", m.INK)
	n.add_theme_constant_override("outline_size", 16)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	n.offset_top = -86
	n.offset_bottom = -12
	_head.add_child(n)
	if int(o.get("x", 0)) > 1:
		_x = Glow.x_label(m, int(o.x), 96)
		_head.add_child(_x)
		_x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_x.offset_left = -170
		_x.offset_right = -14
		_x.offset_top = 14
		_x.offset_bottom = 124
	_light = Glow.light(_head, 14.0, 0.0)
	_body(v)
	# "It's yours!" over the upper edge
	_tag = PanelContainer.new()
	var ts: StyleBoxFlat = m._box(Glow.RIM, 14, m.INK)
	ts.set_border_width_all(4)
	ts.content_margin_left = 34
	ts.content_margin_right = 34
	ts.content_margin_top = 8
	ts.content_margin_bottom = 8
	_tag.add_theme_stylebox_override("panel", ts)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl: Label = m._label(m.tr("It's yours!"), 34)
	tl.add_theme_font_override("font", m.label_font)
	tl.add_theme_color_override("font_color", Color("14110a"))
	_tag.add_child(tl)
	add_child(_tag)


func _body(v: VBoxContainer) -> void:
	var pad := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + k, 20)
	v.add_child(pad)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 18)
	pad.add_child(b)
	var l: Label = m._label(str(o.line), 29)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 1
	b.add_child(l)
	var gives: Array = o.get("tiles", [])
	if not gives.is_empty():
		var g := HBoxContainer.new()
		g.add_theme_constant_override("separation", 10)
		b.add_child(g)
		for e in gives:
			g.add_child(_tile(e))
	var go: Button = m._button(m.tr("Continue"), 36)
	m._paint(go, m.BTN_MONEY)
	go.custom_minimum_size = Vector2(0, 92)
	go.set_meta("continue", true)
	go.pressed.connect(leave)
	b.add_child(go)


func _tile(e: Array) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Glow.box(12, 6.0, 0))
	p.custom_minimum_size = Vector2(1, 128)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var i: TextureRect = m._icon(e[0], 54)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(i)
	var mult := int(e[2]) if e.size() > 2 else 0
	v.add_child(Glow.x_label(m, mult, 38) if mult > 1 else m.look.number(str(e[1]), 32))
	_tiles.append([p, Glow.light(p, 12.0, 0.0)])
	return p


func leave() -> void:
	if _left < 0.0:
		_left = t


func _process(delta: float) -> void:
	if not hold:
		t += delta
		if _left >= 0.0 and t >= _left + LEAVE_S:
			set_process(false)
			if done.is_valid():
				done.call()
			return
	_apply()


## For screenshots: how it looks at one moment.
func stop_at(when: float) -> void:
	hold = true
	t = when
	_apply()


func _apply() -> void:
	var off := Sparkle.seg(t, _left, LEAVE_S) if _left >= 0.0 else 0.0
	modulate.a = Sparkle.seg(t, 0.0, 0.2) * (1.0 - off)
	var s := lerpf(0.5, 1.0, Sparkle.back(Sparkle.seg(t, 0.05, 0.4))) * (1.0 - 0.25 * off)
	_box.pivot_offset = _box.size / 2.0
	_box.scale = Vector2(s, s)
	var mid := _box.position + _box.size / 2.0
	_tag.pivot_offset = _tag.size / 2.0
	_tag.scale = Vector2(s, s)
	_tag.position = mid + Vector2(0, -_box.size.y / 2.0 - 2.0) * s - _tag.size / 2.0
	_head.t = t
	_head.pop = Sparkle.back(Sparkle.seg(t, 0.25, 0.4)) * (1.0 + 0.03 * sin(t * 3.0))
	_head.queue_redraw()
	(_light.material as ShaderMaterial).set_shader_parameter("phase", Sparkle.seg(t, 0.7, 0.8))
	if _x != null:
		var k := lerpf(2.6, 1.0, Sparkle.out(Sparkle.seg(t, 0.55, 0.25)))
		_x.pivot_offset = _x.size / 2.0
		_x.scale = Vector2(k, k)
		_x.modulate.a = Sparkle.seg(t, 0.55, 0.12)
	for i in _tiles.size():
		var p: Control = _tiles[i][0]
		var k := Sparkle.back(Sparkle.seg(t, 0.75 + i * 0.16, 0.3))
		p.pivot_offset = p.size / 2.0
		p.scale = Vector2(k, k)
		(_tiles[i][1].material as ShaderMaterial).set_shader_parameter("phase", Sparkle.seg(t, 1.0 + i * 0.16, 0.5))
	queue_redraw()


## Behind the card: the dark, turning rays, sparks thrown out and glints around it.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.024, 0.027, 0.035, 0.78))
	var r := Rect2(_box.position, _box.size)
	var mid := Vector2(size.x / 2.0, r.position.y + 230.0)
	Sparkle.draw_halo(self, mid, 480.0, deg_to_rad(t * 14.0), 0.75 * Sparkle.seg(t, 0.1, 0.3), ShopLook.COLORS[o.look][0])
	Sparkle.draw_burst(self, Sparkle.seg(t, 0.3, 1.2), mid, 30, 460.0)
	Sparkle.draw_twinkle(self, t, [[r.position.x - 14, r.position.y + 50, 44], [r.end.x + 14, r.position.y + 100, 38], [r.position.x - 12, r.end.y - 130, 34],
		[r.end.x + 12, r.end.y - 60, 40], [180, r.position.y - 60, 30], [540, r.position.y - 62, 34]])
