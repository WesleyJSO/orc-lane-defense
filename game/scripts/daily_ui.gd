class_name DailyUI
extends RefCounted
## Daily rewards pop-up (model "Cards" approved by Wesley, 2026-12-24): the shared pop-up head, then a
## card per day. Today = gold, day 7 = violet and two cards wide, taken = faded with a green check.
## Rules stay in game.gd.

const CELL := Vector2(144, 172)   # four and three gaps fill the pop-up
const GAP := 10

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func open() -> void:
	var intro: Label = m._label(m.tr("Come back every day. Missing a day starts over at day 1."), 23)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var v: VBoxContainer = m.look.popup(m.tr("Daily rewards"), "gold", "daily", {"under": [intro]})
	var days: Array = Game.B.daily
	var idx := Game.daily_index()
	var can_claim := Game.daily_ready()
	# after the last day is taken the streak already points at day 1: show the whole week as taken
	var taken := days.size() if idx == 0 and not can_claim else idx
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", GAP)
	v.add_child(rows)
	var row: HBoxContainer
	for i in days.size():
		if i % 4 == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", GAP)
			rows.add_child(row)
		var c := Day.new()
		c.font = m.label_font
		c.items = _items(days[i])
		c.ads = 0 if Game.no_ads() else int(days[i].get("ads", 0))
		c.last = i == days.size() - 1
		c.taken = i < taken
		c.today = i == idx and can_claim
		c.title = m.tr("Today") if c.today else m.tr("Day %d") % (i + 1)
		c.custom_minimum_size = CELL
		if c.last:
			c.custom_minimum_size.x += CELL.x + GAP
		m._hint_on(c, c.items[0][0], _words(days[i], i + 1, c.taken))
		row.add_child(c)
	_buttons(v, idx, can_claim)


## The label of a day: what it gives and how to get it.
func _words(r: Dictionary, day: int, taken: bool) -> Array:
	if taken:
		return [m.tr("Received"), m.tr("This reward is already yours.")]
	var a: Array = []
	if r.has("gold_minutes"):
		a.append(m.tr("%s gold") % Game.fmt(Game.gold_chest_amount(r)))
	if r.has("diamonds"):
		a.append(m.tr("%d diamonds") % int(r.diamonds))
	if r.has("boost_seconds"):
		a.append(m.tr("%d h of gold x2") % int(float(r.boost_seconds) / 3600.0))
	var ads := 0 if Game.no_ads() else int(r.get("ads", 0))
	var how: String = m.tr("Watch %d ads to get it.") % ads if ads > 0 else m.tr("A reward for each day you come back.")
	return [m.tr("Day %d") % day + ": " + " + ".join(a), how]


## [[icon, amount, how many of the icon to draw], ...]
func _items(r: Dictionary) -> Array:
	var a: Array = []
	if r.has("gold_minutes"):
		a.append(["gold", "+" + Game.fmt(Game.gold_chest_amount(r)), 1 if float(r.gold_minutes) < 60.0 else 3])
	if r.has("diamonds"):
		var n := int(r.diamonds)
		a.append(["diamond", "+%d" % n, 1 if n < 15 else (2 if n < 30 else 3)])
	if r.has("boost_seconds"):
		a.append(["boost", m.tr("%d h") % int(float(r.boost_seconds) / 3600.0), 1])
	return a


func _buttons(v: VBoxContainer, idx: int, can_claim: bool) -> void:
	if not can_claim:
		m.look.note(v, m.tr("Come back tomorrow for day %d.") % (idx + 1))
		var shut: Button = m._close_button()
		shut.custom_minimum_size = Vector2(0, 84)
		v.add_child(shut)
		return
	var need := Game.daily_ads_needed()
	var main_btn: Button
	if Game.daily_ads < need:
		main_btn = m._button(m.tr("Watch ad (%d/%d)") % [Game.daily_ads, need], 28)
		m._paint(main_btn, m.BTN_AD)
		m._side_icon(main_btn, "watchad")
		main_btn.pressed.connect(func():
			Ads.show_rewarded("daily", func(ok):
				if ok:
					Game.daily_ad_watched()
				open()))
	else:
		main_btn = m._button(m.tr("Claim"), 32)
		m._paint(main_btn, m.BTN_MONEY)
		main_btn.pressed.connect(func():
			var day := Game.daily_index() + 1
			var txt: String = m._daily_text(Game.B.daily[day - 1])
			if Game.claim_daily():
				m._toast(m.tr("Day %d reward: %s") % [day, txt.replace("\n", "  ")])
				open())
	m._pair(v, m._close_button(), main_btn)
	main_btn.size_flags_stretch_ratio = 1.25


## One day of the week, all drawn: strip with the day, picture, amount.
class Day extends Control:
	const R := 12.0
	const STRIP := 36.0
	const BORDER := 3.0
	const TODAY := Color("ffd65a")
	const INK := Color("0d0f12")
	const LIGHT := Color("f1ede3")
	var font: Font
	var title := ""
	var items: Array = []
	var ads := 0
	var today := false
	var taken := false
	var last := false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var all := Rect2(Vector2.ZERO, size)
		if today:
			_box(all.grow(3), INK, R + 3, 0.0, INK, Color(1.0, 0.79, 0.29, 0.5), 14)
		_box(all, Color("2b3037"), R)
		if today or (last and not taken):
			var mid := Vector2(size.x / 2.0, STRIP + (size.y - STRIP) * 0.45)
			ShopLook.draw_rays(self, ShopLook.round_shape(all.grow(-1), R), mid, mid.distance_to(size), "supreme" if today else "lux", 0.18 if today else 0.13)
		var strip := StyleBoxFlat.new()
		strip.bg_color = TODAY if today else Color(INK, 0.56)
		strip.corner_radius_top_left = int(R)
		strip.corner_radius_top_right = int(R)
		draw_style_box(strip, Rect2(0, 0, size.x, STRIP))
		_box(all, Color.TRANSPARENT, R, BORDER, TODAY if today else INK)
		_text(title, size.x / 2.0, 27, 22, Color("14110a") if today else (LIGHT if last else Color("c9cdd4")))

		var fade := 0.35 if taken else 1.0
		var tag := ads > 0 and not taken
		var step := size.x / (items.size() + 1.0) if items.size() > 1 else 0.0
		for i in items.size():
			var x := size.x / 2.0 if items.size() == 1 else size.x / 2.0 + (i - (items.size() - 1) / 2.0) * step * 1.15
			_pile(items[i][0], int(items[i][2]), Vector2(x, 92.0 if tag else 86.0), 60.0 if tag else 70.0, fade)
			_text(items[i][1], x, size.y - 17, 29, Color(LIGHT, fade), fade)
		if tag:
			var w := 34.0 + font_w(str(ads), 21) + 12.0
			var r := Rect2(size.x - w - 6, STRIP + 5, w, 32)
			_box(r, Color("e9e4d6"), 8, 2.0, INK)
			draw_texture_rect(Art.icon("watchad"), Rect2(r.position + Vector2(6, 3), Vector2(26, 26)), false)
			_text(str(ads), r.end.x - 7 - font_w(str(ads), 21) / 2.0, r.position.y + 23, 21, Color("14110a"), 0.0)
		if taken:
			draw_texture_rect(Art.icon("check"), Rect2(size.x / 2.0 - 29, 69, 58, 58), false)

	## One, two or three of the same picture around a point; s = height of the pile.
	func _pile(id: String, n: int, at: Vector2, s: float, fade: float) -> void:
		var one: Array = [[0.0, 0.0, 1.0, 0.0]]
		if n == 2:
			one = [[-0.3, 0.02, 0.8, -10.0], [0.3, 0.06, 0.8, 10.0]]
		elif n >= 3:
			one = [[-0.39, 0.17, 0.66, -12.0], [0.39, 0.17, 0.66, 12.0], [0.0, -0.07, 0.86, 0.0]]
		for shadow in [true, false]:
			for o in one:
				var px := Vector2(s, s) * float(o[2])
				draw_set_transform(at + Vector2(o[0], o[1]) * s + Vector2(0, 5 if shadow else 0), deg_to_rad(o[3]))
				draw_texture_rect(Art.icon(id), Rect2(-px / 2.0, px), false, Color(0, 0, 0, 0.4 * fade) if shadow else Color(1, 1, 1, fade))
		draw_set_transform(Vector2.ZERO)

	func font_w(t: String, fs: int) -> float:
		return _font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

	func _font() -> Font:
		return font if font != null else get_theme_default_font()

	## Centred on x, made smaller if it does not fit the card.
	func _text(t: String, x: float, base: float, fs: int, c: Color, shade := 0.0) -> void:
		var room := size.x / maxf(items.size(), 1.0) - 10.0
		while fs > 14 and font_w(t, fs) > room:
			fs -= 1
		var at := Vector2(x - font_w(t, fs) / 2.0, base)
		if shade > 0.0:
			draw_string(_font(), at + Vector2(0, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.5 * shade))
		draw_string(_font(), at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

	func _box(r: Rect2, c: Color, radius: float, border := 0.0, line := INK, glow := Color.TRANSPARENT, glow_px := 0) -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.draw_center = c.a > 0.0
		s.set_corner_radius_all(int(radius))
		s.set_border_width_all(int(border))
		s.border_color = line
		s.shadow_color = glow
		s.shadow_size = glow_px
		draw_style_box(s, r)
