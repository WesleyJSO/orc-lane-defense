class_name ResultBand
extends Control
## Win and lose message: a band from edge to edge over the battle, green when the player wins and red
## when they lose (picture approved by Wesley, 2026-12-24). One look for the main game, the events and
## the event results. It never takes a tap; show_on() makes it go away by itself.

const H := 226.0               # the band
const Y := 118.0              # where it starts over a battle
const TOP := 62.0              # the badge stands out above it
const COLORS := {true: [Color("2f8f3a"), Color("1d5a2b")], false: [Color("a81f22"), Color("5f1218")]}  # middle, edges
const RIM := Color(1.0, 0.9, 0.627, 0.7)
const SIDE := 24.0             # free space beside the letters
const TITLE_PX := 112

var won := true
var title: Control
var inset := 0.0   # a notch moves the numbers at the top down, and the band with them


func _init(main: Control, win: bool, head: String, text: String, icon: String) -> void:
	won = win
	inset = main._safe_top()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = TOP + H
	custom_minimum_size = Vector2(0, TOP + H)
	title = _letters(main, head)
	add_child(title)
	var l: Label = main._outlined(main._label(text, 33))
	l.add_theme_font_override("font", main.label_font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = TOP + 168.0
	l.offset_bottom = TOP + 212.0
	add_child(l)
	var badge := TextureRect.new()
	badge.texture = Art.icon(icon)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	badge.offset_left = -35.0
	badge.offset_right = 35.0
	badge.offset_top = 21.0
	badge.offset_bottom = 91.0
	add_child(badge)


## The band over a battle, below the numbers at the top. `hold` = seconds it stays before it fades.
## A new one takes the place of the one still showing (event levels can pass quickly).
static func show_on(stage: Control, band: ResultBand, hold: float) -> void:
	for c in stage.get_children():
		if c is ResultBand:
			c.queue_free()
	stage.add_child(band)
	band.offset_top = Y + band.inset
	band.offset_bottom = band.offset_top + TOP + H
	band.open()
	var tw := band.create_tween()
	tw.tween_interval(hold)
	tw.tween_property(band, "modulate:a", 0.0, 0.3)
	tw.tween_callback(band.queue_free)


## The band opens from its middle line and the letters land on it.
func open() -> void:
	pivot_offset = Vector2(0, TOP + H / 2.0)
	scale.y = 0.05
	title.scale = Vector2(1.5, 1.5)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "scale:y", 1.0, 0.14)
	tw.tween_property(title, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## What was won, on a dark plate under the band.
func add_prize(main: Control, icon: String, text: String) -> void:
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	c.offset_top = TOP + H + 14.0
	c.offset_bottom = TOP + H + 74.0
	var p: PanelContainer = main._chip(icon, main._label(text, 36))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(p)
	add_child(c)


## The title: dark outline and shadow, then the letters in cream to gold. Long words get smaller.
func _letters(main: Control, text: String) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	box.offset_top = TOP + 34.0
	box.offset_bottom = TOP + 164.0
	box.resized.connect(func():
		box.pivot_offset = box.size / 2.0
		var font: Font = main.title_font
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_PX).x
		var px := mini(TITLE_PX, int(TITLE_PX * maxf(box.size.x - SIDE * 2.0, 100.0) / maxf(w, 1.0)))
		for l in box.get_children():
			l.add_theme_font_size_override("font_size", px))
	for i in 3:   # shadow, outline, letters
		var l: Label = main._label(text, TITLE_PX)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		if i < 2:
			l.add_theme_color_override("font_color", Art.INK)
			l.add_theme_color_override("font_outline_color", Art.INK)
			l.add_theme_constant_override("outline_size", 20)
			l.offset_top = 8.0 if i == 0 else 0.0
			l.offset_bottom = l.offset_top
		else:
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/letters.gdshader")
			mat.set_shader_parameter("top", Color.WHITE)
			mat.set_shader_parameter("bottom", Color("ffd98a"))
			mat.set_shader_parameter("from_y", 40.0)
			mat.set_shader_parameter("to_y", 105.0)
			l.material = mat
		box.add_child(l)
	return box


func _draw() -> void:
	var w := size.x
	var mid: Color = COLORS[won][0]
	var edge: Color = COLORS[won][1]
	edge.a = 0.93
	var xs := [0.0, w * 0.28, w * 0.72, w]
	var cs := [edge, mid, mid, edge]
	for i in 3:
		draw_polygon(PackedVector2Array([Vector2(xs[i], TOP), Vector2(xs[i + 1], TOP), Vector2(xs[i + 1], TOP + H), Vector2(xs[i], TOP + H)]),
			PackedColorArray([cs[i], cs[i + 1], cs[i + 1], cs[i]]))
	# light rays from the middle, cut at the band
	var c := Vector2(w / 2.0, TOP + H / 2.0)
	var shape := PackedVector2Array([Vector2(0, TOP), Vector2(w, TOP), Vector2(w, TOP + H), Vector2(0, TOP + H)])
	for k in 24:
		var a := deg_to_rad(3.0 + k * 15.0)
		var ray := PackedVector2Array([c, c + Vector2.from_angle(a) * w, c + Vector2.from_angle(a + deg_to_rad(7.0)) * w])
		for part in Geometry2D.intersect_polygons(shape, ray):
			if part.size() >= 3:
				draw_colored_polygon(part, Color(1, 1, 1, 0.11))
	for y in [TOP, TOP + H - 5.0]:
		draw_rect(Rect2(0, y, w, 5), Art.INK)
	for y in [TOP + 9.0, TOP + H - 12.0]:
		draw_rect(Rect2(0, y, w, 3), RIM)
	var b := Vector2(w / 2.0, 56.0)   # badge
	draw_circle(b, 56.0, Art.INK, true, -1.0, true)
	draw_circle(b, 51.0, Color("ffe6a0"), true, -1.0, true)
	draw_circle(b, 47.0, COLORS[won][1], true, -1.0, true)
