class_name NextEventUI
extends RefCounted
## What the event button opens between two events (model "battle scene on top" picked by Wesley,
## 2026-12-24): a picture of the next event's battle, the time left, when it runs, how it works, the
## prizes of the first three, and the results of past events that are still kept.
## Pictures: res://tools/event_posters.tscn.

const POSTERS := {
	"siege": preload("res://art/poster_siege.webp"),
	"hunt": preload("res://art/poster_hunt.webp"),
	"horde": preload("res://art/poster_horde.webp"),
}
const POSTER_H := 330.0
const DAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const PLACES := ["supreme", "silver", "copper"]   # ShopLook.COLORS

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func open() -> void:
	var ev := Events.next_info()
	if ev.is_empty():
		return
	var v: VBoxContainer = m._popup_box("")
	var empty: Node = v.get_child(0)
	v.remove_child(empty)
	empty.free()
	v.add_theme_constant_override("separation", 0)
	var box: PanelContainer = v.get_parent()
	box.custom_minimum_size.x = ShopLook.POP_W
	var frame: StyleBoxFlat = m._box(m.PANEL, 14, Color("4a515a"))
	frame.set_content_margin_all(3)
	box.add_theme_stylebox_override("panel", frame)
	v.add_child(_poster(str(ev.type)))

	var list: VBoxContainer = m.look.body(v)
	list.add_child(_clock(float(ev.start)))
	list.add_child(_line(when_text(float(ev.start), float(ev.play_end)), m.DIM, 25))
	list.add_child(_rules(str(ev.type)))
	list.add_child(_line(_score_rule(str(ev.type)), Color("a5dc8a"), 26))
	list.add_child(_prizes())
	for i in _shown_results():
		list.add_child(_result(i))
	var shut: Button = m._close_button()
	shut.custom_minimum_size = Vector2(0, 84)
	list.add_child(shut)

	# the event starts: nothing to wait for any more. A final rank arrives: show it.
	var was := _results_key()
	m._pop_dyn.append(func():
		if Events.now() >= float(ev.start):
			m._close_popup.call_deferred()
		elif _results_key() != was:
			open.call_deferred())
	if m.ev_result_popup != null and is_instance_valid(m.ev_result_popup):
		m.move_child(m.ev_result_popup, -1)


func _poster(type: String) -> Control:
	var p := Poster.new()
	p.pic = POSTERS[type]
	p.custom_minimum_size = Vector2(0, POSTER_H)
	var t: Label = m._label(Events.type_name(type), 46)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	t.add_theme_constant_override("line_spacing", -8)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 3)
	p.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_left = 16
	t.offset_right = -16
	t.offset_bottom = -14
	m.look._corner(p, m._icon_button("close", func():
		m._close_popup()
		m._update_dynamic()), Vector2(-78, 14))
	return p


## The time left, big, in a gold frame.
func _clock(start: float) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color("0f1114"), 13, Color("ffd65a"))
	sb.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.y = 84
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	h.add_child(m._icon("timer", 48))
	var words: PackedStringArray = m.tr("Starts in %s").split("%s")   # the time stands where the language wants it
	var time: Label = m._label("", 48)
	time.add_theme_font_override("font", m.label_font)
	time.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	time.add_theme_color_override("font_color", Color("ffd65a"))
	for part in [words[0].strip_edges(), null, words[1].strip_edges() if words.size() > 1 else ""]:
		if part == null:
			h.add_child(time)
		elif part != "":
			var l: Label = m._label(part, 27)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			h.add_child(l)
	var tick := func(): time.text = m._days_clock(maxf(0.0, start - Events.now()))
	tick.call()
	m._pop_dyn.append(tick)
	return p


func _line(text: String, color: Color, fs: int) -> Label:
	var l: Label = m._label(text, fs)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	return l


## "Friday 7:00 to Sunday 19:00", in the phone's time zone.
func when_text(from: float, to: float) -> String:
	var s: String = m.tr("%s to %s") % [_moment(from), _moment(to)]
	return s.left(1).to_upper() + s.substr(1)


func _moment(at: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(at) + int(Time.get_time_zone_from_system().bias) * 60)
	var clock: String = m.tr("%d:00") % int(d.hour) if int(d.minute) == 0 else "%d:%02d" % [d.hour, d.minute]
	return "%s %s" % [m.tr(DAYS[int(d.weekday)]), clock]


## Three rows: icon, what happens, what it means for the player.
func _rules(type: String) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(m.CARD, 12)
	sb.set_content_margin_all(0)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	for r in _rule_texts(type):
		if v.get_child_count() > 0:
			var cut := ColorRect.new()
			cut.color = Color("0d0f12")
			cut.custom_minimum_size.y = 3
			v.add_child(cut)
		var pad := MarginContainer.new()
		for k in [["left", 16], ["right", 14], ["top", 12], ["bottom", 12]]:
			pad.add_theme_constant_override("margin_" + k[0], k[1])
		v.add_child(pad)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		pad.add_child(h)
		var ic: TextureRect = m._icon(r[0], 68)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_theme_constant_override("separation", 0)
		h.add_child(words)
		for k in [[r[1], 28, Color.WHITE], [r[2], 23, m.DIM]]:
			var l: Label = m._label(k[0], k[1])
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_constant_override("line_spacing", -3)
			l.modulate = k[2]
			words.add_child(l)
	return p


func _rule_texts(type: String) -> Array:
	match type:
		"siege":
			var c: Dictionary = Events.cfg().castle
			return [["siege", m.tr("Three roads, one gate"), m.tr("Orcs come down all three and hit your gate.")],
				["drums", m.tr("Orc drummers"), m.tr("Their drums make every orc faster.")],
				["towers", m.tr("Build your defense"), m.tr("Up to %d towers and %d heroes, only for this event.") % [c.pad_costs.size(), c.hero_costs.size()]]]
		"hunt":
			return [["hunt_boss", m.tr("One giant boss at a time"), m.tr("Beat him before time runs out. The next one is stronger.")],
				["hunt_break", m.tr("Your heroes break his armor"), m.tr("Without it he gets stunned and loses more life.")],
				["hunt_dodge", m.tr("Watch the red area"), m.tr("That is where the big blow lands. Upgrade Dodge to escape.")]]
		"horde":
			return [["horde", m.tr("Orcs from every side"), m.tr("The night ends only when all of them fall.")],
				["campfire", m.tr("Keep the bonfire burning"), m.tr("Towers only hit what it lights.")],
				["up_flame", m.tr("Great Flame"), m.tr("Defeat many orcs and a ring of fire goes off by itself.")]]
	return []


func _score_rule(type: String) -> String:
	match type:
		"siege":
			return m.tr("Your best castle level counts.")
		"hunt":
			return m.tr("Your best boss counts.")
	return m.tr("Your best night counts.")


## The first three places: trophy, diamonds and Hero Sigils.
func _prizes() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var ranks: Array = Events.cfg().ranks
	for i in PLACES.size():
		var p := ShopLook.RayPanel.new()
		p.look = PLACES[i]
		var sb: StyleBoxFlat = m._box(m.CARD, 12)
		sb.set_content_margin_all(4)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size.y = 96
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(p)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		p.add_child(row)
		var cup := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = PrizesUI.CUPS
		at.region = Rect2(i * 512, 0, 512, 512)
		cup.texture = at
		cup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cup.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cup.custom_minimum_size = Vector2(84, 84)
		cup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cup)
		var gives := VBoxContainer.new()
		gives.alignment = BoxContainer.ALIGNMENT_CENTER
		gives.add_theme_constant_override("separation", 2)
		row.add_child(gives)
		for k in [["diamond", "diamonds"], ["sigil", "sigils"]]:
			var g := HBoxContainer.new()
			g.add_theme_constant_override("separation", 6)
			g.add_child(m._icon(k[0], 32))
			g.add_child(m.look.number(Game.grouped(int(ranks[i].get(k[1], 0))), 27))
			m._hint_on(g, k[0])
			gives.add_child(g)
	return h


# ---------- past events ----------

## The last event, and older ones with a prize still to take.
func _shown_results() -> Array:
	var a: Array = []
	for i in Events.results.size():
		if i == Events.results.size() - 1 or not Events.results[i].claimed:
			a.append(i)
	return a


func _results_key() -> String:
	return str(Events.results.map(func(r): return [r.id, r.rank, r.claimed]))


func _result(i: int) -> Control:
	var r: Dictionary = Events.results[i]
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(m.CARD, 12)
	sb.content_margin_left = 16
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.y = 84
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	h.add_child(m._icon(m.event_icon(str(r.type)), 52))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	h.add_child(words)
	var state: String
	if int(r.rank) < 0:
		state = m.tr("Waiting for the final ranking...")
	elif int(r.rank) == 0:
		state = Events.score_text(int(r.score))
	else:
		state = m.tr("#%s") % str(int(r.rank))
		if not r.get("relaxed", false):
			state += "   " + EventUI._reward_text(Events.result_reward(r))
	for k in [[Events.type_name(str(r.type)), 22, m.DIM], [state, 26, Color.WHITE]]:
		var l: Label = m._label(k[0], k[1])
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.modulate = k[2]
		words.add_child(l)
	if r.claimed:
		h.add_child(m._icon("check", 44))
	elif int(r.rank) >= 0:
		var b: Button = m._button(m.tr("Claim"), 26)
		m._paint(b, m.BTN_MONEY)
		b.custom_minimum_size = Vector2(170, 68)
		b.pressed.connect(func():
			if Events.claim_result(i):
				m._toast(m.tr("Reward claimed"))
				open())
		h.add_child(b)
	return p


## The battle picture with rounded top corners, darker at the bottom where the name stands.
class Poster extends Control:
	const R := 11.0
	var pic: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var shape := PackedVector2Array([Vector2(0, size.y)])
		for k in 7:
			shape.append(Vector2(R, R) + Vector2.from_angle(PI + k * PI / 12.0) * R)
		for k in 7:
			shape.append(Vector2(size.x - R, R) + Vector2.from_angle(-PI / 2.0 + k * PI / 12.0) * R)
		shape.append(size)
		var uvs := PackedVector2Array()
		for p in shape:
			uvs.append(p / size)
		draw_colored_polygon(shape, Color.WHITE, uvs, pic)
		var top := size.y * 0.35
		var dark := Color(0.05, 0.06, 0.07, 0.95)
		draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), size, Vector2(0, size.y)]),
			PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
		draw_rect(Rect2(0, size.y - 3, size.x, 3), Color("0d0f12"))
