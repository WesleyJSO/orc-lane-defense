class_name ChatDock
extends Control
## The chat over the bottom of a battle (main lane and the event castle), chosen by Wesley 2026-12-27:
## open = a very see-through bar with the last 2 messages and a minimise button on the right;
## minimised = only a chat bubble in the corner, with a red dot for new messages and "@N" when someone
## names you. Tapping the bar or the bubble opens the chat; the choice is remembered (Chat.minimized).

const BAR_BG := Color(0.05, 0.06, 0.07, 0.3)
const BUBBLE_BG := Color(0.05, 0.06, 0.07, 0.55)
const EDGE := Color(1, 1, 1, 0.16)

var m: Control                 # main.gd
var bar: Button
var text: RichTextLabel
var min_btn: Button
var bubble: Button
var dot: Panel
var at_lbl: Label
var lift := 0.0                # raise bar and bubble (Warlord Hunt keeps the armour row under them)


func _init(main: Control) -> void:
	m = main


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	bar = m._button("", 20)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 12
	bar.offset_right = -12
	bar.offset_top = -104
	bar.offset_bottom = -10
	for st in ["normal", "hover", "pressed", "focus"]:
		bar.add_theme_stylebox_override(st, m._box(BAR_BG, 14, EDGE))
	bar.pressed.connect(func(): m.open_chat())
	add_child(bar)
	m._place_icon(bar, "chat", Rect2(14, 25, 44, 44))
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_active = false
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.clip_contents = true
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", 22)
	text.add_theme_font_size_override("bold_font_size", 22)
	text.add_theme_constant_override("outline_size", 7)
	text.add_theme_color_override("font_outline_color", Color("0d0f12"))
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.offset_left = 70
	text.offset_right = -78
	text.offset_top = 14
	text.offset_bottom = -8
	bar.add_child(text)

	# minimise: a round button with a down arrow, where the unread count used to be
	min_btn = m._button("", 20)
	min_btn.custom_minimum_size = Vector2(60, 60)
	min_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	min_btn.position = Vector2(-72, -30)
	min_btn.size = Vector2(60, 60)
	for st in ["normal", "hover", "pressed", "focus"]:
		min_btn.add_theme_stylebox_override(st, m._box(Color(1, 1, 1, 0.14 if st != "pressed" else 0.3), 30, Color(1, 1, 1, 0.45)))
	min_btn.pressed.connect(func(): Chat.set_minimized(true))
	var arrow := Control.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrow.draw.connect(func():
		var c := arrow.size / 2.0
		arrow.draw_polyline(PackedVector2Array([c + Vector2(-12, -5), c + Vector2(0, 7), c + Vector2(12, -5)]), Color.WHITE, 6.0, true))
	min_btn.add_child(arrow)
	bar.add_child(min_btn)

	# minimised: the bubble alone, bottom left
	bubble = m._button("", 20)
	bubble.custom_minimum_size = Vector2(88, 88)
	bubble.position = Vector2(14, 0)
	bubble.size = Vector2(88, 88)
	for st in ["normal", "hover", "pressed", "focus"]:
		bubble.add_theme_stylebox_override(st, m._box(BUBBLE_BG, 44, Color(1, 1, 1, 0.25)))
	bubble.pressed.connect(func(): m.open_chat())
	add_child(bubble)
	m._place_icon(bubble, "chat", Rect2(20, 20, 48, 48))
	dot = Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(dot)
	at_lbl = m._label("", 22)
	at_lbl.remove_theme_font_override("font")
	at_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	at_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	at_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dot.add_child(at_lbl)

	Chat.messages_changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	bar.offset_top = -104.0 - lift
	bar.offset_bottom = -10.0 - lift
	bubble.position.y = size.y - 100.0 - lift
	bar.visible = Chat.show_chat and not Chat.minimized
	bubble.visible = Chat.show_chat and Chat.minimized
	if bubble.visible:
		_place_dot()


## Red dot = new messages; red "@N" = messages that name you.
func _place_dot() -> void:
	dot.visible = Chat.unread > 0 or Chat.mentions > 0
	if Chat.mentions > 0:
		at_lbl.text = "@%d" % Chat.mentions
		var w := maxf(46.0, 22.0 + 13.0 * at_lbl.text.length())
		dot.position = Vector2(88.0 - w * 0.55, -10)
		dot.size = Vector2(w, 36)
		dot.add_theme_stylebox_override("panel", m._box(Color("d85a48"), 18, Color.WHITE))
	else:
		at_lbl.text = ""
		dot.position = Vector2(62, 2)
		dot.size = Vector2(24, 24)
		dot.add_theme_stylebox_override("panel", m._box(Color("d85a48"), 12, Color.WHITE))


func refresh() -> void:
	if text == null:
		return
	var shown := Chat.visible_msgs().filter(func(x): return not x.get("hidden", false))
	var lines: Array = []
	for msg in shown.slice(maxi(0, shown.size() - 2)):
		lines.append("[b][color=%s]%s[/color][/b] %s" % [ChatUI.name_color(str(msg.u)), ChatUI.esc(str(msg.n)), ChatUI.esc(Chat.mask(str(msg.t)))])
	if lines.is_empty():
		lines.append(tr("Chat is offline") if not Chat.online else (tr("Connecting...") if not Chat.connected else tr("No messages yet. Say hello!")))
		lines.append("[color=#c9ccd1]%s[/color]" % tr("Tap to open the chat"))
	text.text = "\n".join(lines)
	_sync()
