class_name TimedButton
extends Button
## Tall button beside the battle (Wesley, 2026-12-28): a square picture and, inside the button under it,
## a black bar with the time left. Without a time only the square shows.

const W := 72.0
const PIC_H := 72.0            # the square; the bar takes its place under the picture
const H := 100.0
const BAR_H := 28.0
const FS := 18

var note: Label                # small text on the lower corner of the picture (rank in the event)
var time_lbl: Label
var _bar: Panel


static func make(m: Control, face: Color) -> TimedButton:
	var b := TimedButton.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	m._paint(b, face)
	b._bar = Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("0b0c0e")
	s.corner_radius_bottom_left = 8
	s.corner_radius_bottom_right = 8
	b._bar.add_theme_stylebox_override("panel", s)
	b._bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._bar.position = Vector2(3, H - BAR_H - 3)
	b._bar.size = Vector2(W - 6, BAR_H)
	b.add_child(b._bar)
	b.time_lbl = m._label("", FS)
	b.time_lbl.remove_theme_font_override("font")
	b.time_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.time_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.time_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b._bar.add_child(b.time_lbl)
	b.note = m._outlined(m._label("", FS))
	b.note.position = Vector2(4, PIC_H - 30)
	b.note.size = Vector2(W - 9, 26)
	b.note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(b.note)
	b.set_time("")
	return b


## Where the picture goes. Call it before the note is needed, so the note stays on top.
static func pic_rect(px := 56.0) -> Rect2:
	return Rect2((W - px) / 2.0, (PIC_H - px) / 2.0 - 1.0, px, px)


func set_time(t: String) -> void:
	time_lbl.text = t
	_bar.visible = t != ""
	custom_minimum_size = Vector2(W, H if t != "" else PIC_H)
	size = custom_minimum_size
	var f := time_lbl.get_theme_font("font")
	var fs := FS
	while fs > 12 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > W - 10.0:
		fs -= 1
	time_lbl.add_theme_font_size_override("font_size", fs)
