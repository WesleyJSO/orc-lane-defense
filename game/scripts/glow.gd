class_name Glow
## Gold and light for what the player earned or bought (pictures approved by Wesley, 2026-12-27): the
## golden xN beside a multiplied number, the golden plate behind it, the light that crosses a card, and
## the short shine of a Prestige upgrade. What shines all the time is done by shaders, not by scripts.

const RIM := Color("ffd65a")
const HALO := Color("ffc94a")
const X_FACE := Color("ffd84a")
const NUMBER := Color("fff0bd")
const FACE := Color("523a0f")      # golden plate
const SHINE_S := 0.5               # a Prestige upgrade: short, never blocks a tap


## Outline of the xN: dark for x2, violet from x3, red from x5.
static func x_ink(mult: int) -> Color:
	return Color("7d1712") if mult >= 5 else Color("3a1f86") if mult >= 3 else Color("0d0f12")


## The golden "x2" beside a number that is already multiplied.
static func x_label(m: Control, mult: int, px: int) -> Label:
	var l: Label = m._label("", px)
	l.add_theme_font_override("font", m.title_font)
	l.add_theme_color_override("font_color", X_FACE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", maxi(8, int(px * 0.34)))
	l.set_meta("glow_x", true)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/beat.gdshader")
	l.material = mat
	l.resized.connect(func(): mat.set_shader_parameter("mid", l.size / 2.0))
	set_x(l, mult)
	return l


static func set_x(l: Label, mult: int) -> void:
	l.text = "x%d" % mult
	l.add_theme_color_override("font_outline_color", x_ink(mult))
	l.set_meta("mult", mult)


## Golden plate: like main._box, with the rim and a soft light around it.
static func box(radius: int, margin := 6.0, light_px := 9) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = FACE
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.set_border_width_all(3)
	s.border_color = RIM
	s.shadow_color = Color(HALO, 0.42)
	s.shadow_size = light_px
	return s


## A light over a control. phase < 0: it crosses every few seconds; else it is driven by the caller.
static func light(on: Control, radius: float, phase := -1.0, strength := 0.5) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/light.gdshader")
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("phase", phase)
	mat.set_shader_parameter("strength", strength)
	r.material = mat
	r.set_meta("light", true)
	_cover(on, r, func(): mat.set_shader_parameter("box", on.size))
	return r


## Puts r over all of `on`, also where `on` is a container that gives its children only the inside.
static func _cover(on: Control, r: Control, resized: Callable) -> void:
	var hold := Control.new()
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_child(r)
	on.add_child(hold)
	for c in on.get_children():
		if c.has_meta("on_top"):   # the red dot is never under the gold (Wesley, 2026-12-28)
			c.move_to_front()
	var place := func():
		r.position = -hold.position
		r.size = on.size
		resized.call()
	on.resized.connect(place)
	hold.item_rect_changed.connect(place)
	hold.tree_exiting.connect(func():
		if on.resized.is_connected(place):
			on.resized.disconnect(place))
	place.call()


## Golden rim with its light around a control and the light that crosses it; the inside stays see-through.
## Returns the node to free when it ends.
static func _rim(on: Control, radius: float, light_px: int, strength: float) -> Control:
	var rim := Panel.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := box(int(radius), 0.0, light_px)
	s.draw_center = false
	rim.add_theme_stylebox_override("panel", s)
	_cover(on, rim, func(): pass)
	light(rim, radius, -1.0, strength)
	return rim.get_parent()


## Size and place of the xN on a number of the HUD: small, a little see-through, over the lower right
## corner (Wesley, 2026-12-28).
const CORNER_PX := 24
const CORNER_A := 0.75


## A money of the HUD (main._chip): the golden xN hangs on the lower right corner of its number while
## the money is multiplied. No golden plate: the battle shows behind it (Wesley, 2026-12-28).
static func chip(m: Control, p: PanelContainer, mult: int) -> void:
	if int(p.get_meta("glow", 1)) == mult:
		return
	p.set_meta("glow", mult)
	var number: Label = p.get_child(0).get_child(1)
	if p.has_meta("glow_x_label"):
		(p.get_meta("glow_x_label") as Node).queue_free()
		p.remove_meta("glow_x_label")
	var sb: StyleBox = p.get_theme_stylebox("panel")
	if not p.has_meta("margin"):
		p.set_meta("margin", sb.content_margin_right)
	var room := 0.0
	if mult > 1:
		var x := x_label(m, mult, CORNER_PX)
		x.modulate.a = CORNER_A
		number.add_child(x)
		p.set_meta("glow_x_label", x)
		x.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
		var w := x.get_combined_minimum_size()
		x.offset_left = -7
		x.offset_right = w.x - 7
		x.offset_top = -w.y * 0.5 - 3
		x.offset_bottom = w.y * 0.5 - 3
		room = maxf(0.0, w.x - 9.0)
	sb.content_margin_right = float(p.get_meta("margin")) + room
	p.reset_size()


## Icon, number and xN on a golden plate: a multiplied prize.
static func prize(m: Control, icon: String, text: String, mult: int, icon_px: int, fs: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(9, 3.0, 7)
	s.content_margin_left = 7
	s.content_margin_right = 8
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	p.add_child(h)
	h.add_child(m._icon(icon, icon_px))
	var n: Label = m.look.number(text, fs)
	n.add_theme_color_override("font_color", NUMBER)
	h.add_child(n)
	h.add_child(x_label(m, mult, int(fs * 1.02)))
	light(p, 9.0)
	p.set_meta("mult", mult)
	return p


## xN on the corner of a square button: lower left, or lower right as on the numbers of the HUD.
static func corner(m: Control, b: Control, mult: int, hud := false) -> void:
	var l: Label = b.get_meta("glow_corner") if b.has_meta("glow_corner") else null
	if l == null:
		if mult <= 1:
			return
		l = x_label(m, mult, CORNER_PX if hud else 32)
		b.add_child(l)
		b.set_meta("glow_corner", l)
		if hud:
			l.modulate.a = CORNER_A
			l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
			l.offset_left = -26
			l.offset_right = 8
			l.offset_top = -16
			l.offset_bottom = 16
		else:
			l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			l.offset_left = -12
			l.offset_right = 34
			l.offset_top = -34
			l.offset_bottom = 6
	l.visible = mult > 1
	if mult > 1 and int(l.get_meta("mult")) != mult:
		set_x(l, mult)


## Only a thin golden rim, without light: the Hero Pass button while the pass is valid.
static func rim(b: Control, on: bool, radius := 10.0) -> void:
	if b.has_meta("glow_rim") == on:
		return
	if not on:
		(b.get_meta("glow_rim") as Node).queue_free()
		b.remove_meta("glow_rim")
		return
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := box(int(radius), 0.0, 0)
	s.draw_center = false
	p.add_theme_stylebox_override("panel", s)
	_cover(b, p, func(): pass)
	b.set_meta("glow_rim", p.get_parent())


## Golden rim and passing light on a button for as long as something bought lasts.
static func lit(b: Control, on: bool, radius := 10.0) -> void:
	if b.has_meta("glow_lit") == on:
		return
	if not on:
		(b.get_meta("glow_lit") as Node).queue_free()
		b.remove_meta("glow_lit")
		return
	b.set_meta("glow_lit", _rim(b, radius, 10, 0.55))


# ---------- the short shine of a Prestige upgrade ----------

## One light over a control and a golden flash of its numbers. A new one takes the place of the one
## still running, so quick taps never pile up.
static func shine(on: Control, numbers: Array = [], radius := 11.0) -> void:
	if not is_instance_valid(on) or not on.is_inside_tree():
		return
	var r: ColorRect = on.get_meta("shine") if on.has_meta("shine") else null
	if r == null:
		r = light(on, radius, 0.0, 0.6)
		on.set_meta("shine", r)
	if r.has_meta("tween"):
		(r.get_meta("tween") as Tween).kill()
	r.visible = true
	var tw := r.create_tween()
	r.set_meta("tween", tw)
	tw.tween_method(func(k: float): (r.material as ShaderMaterial).set_shader_parameter("phase", k), 0.0, 1.0, SHINE_S)
	tw.tween_callback(r.hide)
	for n in numbers:
		if is_instance_valid(n):
			flash(n)


## A control lights up in gold and goes back.
static func flash(c: CanvasItem) -> void:
	if c.has_meta("flash"):
		(c.get_meta("flash") as Tween).kill()
	c.self_modulate = Color(1.7, 1.35, 0.55)
	var tw := c.create_tween()
	c.set_meta("flash", tw)
	tw.tween_property(c, "self_modulate", Color.WHITE, SHINE_S)
