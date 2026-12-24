extends Control
## The opening screen (picture approved by Wesley, 2026-12-24): night battle, the game's name and a bar
## while the main scene loads. The picture has no text; made by tools/art/opening.js.

const NEXT := "res://scenes/main.tscn"
const SHOW_S := 0.9            # shown at least this long, so that it does not only flash by

var bar: ProgressBar
var hold := false              # screenshots: stay here
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pic := TextureRect.new()
	pic.texture = preload("res://art/opening.webp")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pic)
	# darker behind the name and the bar
	for e in [[0.0, 0.36, Color(0.03, 0.04, 0.05, 0.94), Color(0.03, 0.04, 0.05, 0.0)], [0.84, 1.0, Color(0.03, 0.04, 0.05, 0.0), Color(0.03, 0.04, 0.05, 0.8)]]:
		var g := Gradient.new()
		g.set_color(0, e[2])
		g.set_color(1, e[3])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4
		t.height = 128
		t.fill_to = Vector2(0, 1)
		var shade := TextureRect.new()
		shade.texture = t
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.anchor_top = e[0]
		shade.anchor_bottom = e[1]
		add_child(shade)

	var name_box := VBoxContainer.new()
	name_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	name_box.anchor_top = 0.018
	name_box.anchor_bottom = 0.018
	name_box.add_theme_constant_override("separation", -100)
	add_child(name_box)
	for e in [["Orc Lane", 168, Color("f0b03a")], ["Defense", 104, Color("f1ede3")]]:
		var l := _text(e[0], e[1], I18n.ui_font(true, true))
		l.add_theme_color_override("font_color", e[2])
		l.add_theme_color_override("font_outline_color", Color("0d0f12"))
		l.add_theme_constant_override("outline_size", 22)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 8)
		l.add_theme_constant_override("shadow_outline_size", 22)
		name_box.add_child(l)

	var low := VBoxContainer.new()
	low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.offset_left = 110
	low.offset_right = -110
	low.offset_bottom = -48
	low.add_theme_constant_override("separation", 10)
	add_child(low)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 42)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	var back := StyleBoxFlat.new()
	back.bg_color = Color("14171b")
	back.set_corner_radius_all(12)
	back.set_border_width_all(4)
	back.border_color = Color("0d0f12")
	bar.add_theme_stylebox_override("background", back)
	var fill: StyleBoxFlat = back.duplicate()
	fill.bg_color = Color("f0b03a")
	bar.add_theme_stylebox_override("fill", fill)
	low.add_child(bar)
	var wait := _text(tr("Loading..."), 28, I18n.ui_font(false, true))
	wait.add_theme_color_override("font_outline_color", Color("0d0f12"))
	wait.add_theme_constant_override("outline_size", 8)
	low.add_child(wait)
	if not hold:
		ResourceLoader.load_threaded_request(NEXT)


func _text(text: String, fs: int, font: Font) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


func _process(delta: float) -> void:
	if hold:
		return
	_time += minf(delta, 0.1)
	var part: Array = []
	var state := ResourceLoader.load_threaded_get_status(NEXT, part)
	bar.value = maxf(bar.value, minf(float(part[0]) if not part.is_empty() else 0.0, _time / SHOW_S))
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS or (state == ResourceLoader.THREAD_LOAD_LOADED and _time < SHOW_S):
		return
	set_process(false)
	bar.value = 1.0
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(NEXT))
	else:
		get_tree().change_scene_to_file(NEXT)
