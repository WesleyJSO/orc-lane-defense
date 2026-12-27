class_name HeroPassUI
extends RefCounted
## Screens of the Hero Pass (rules in hero_pass.gd), built with main.gd's widgets: the track with a
## free and a paid reward per step, and the card shown before paying. Look of the track: model "Next
## big prize" approved by Wesley, 2026-12-24.

const PAID := Color("40306b")
const RIM := Color("a986f5")
const TODAY := Color("ffd65a")
const CELL_H := 66.0
const ROW_H := 76.0
const NODE_W := 72.0
const NODE := 50.0
const BIG := 5                 # every 5th step has a bigger prize

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func _pass() -> HeroPass:
	return Game.hero_pass


## at < 0 scrolls to the step the player is on; otherwise the place the list had before.
func open(at := -1) -> void:
	var hp := _pass()
	hp.roll()
	# in the head: time left, and maps toward the next step
	var time: HBoxContainer = m.look.timer(hp.season_left, "ends_season")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.add_child(m._icon("map", 42))
	var bar: ProgressBar = m._bar(m.GOLD, Color("0f1114"))
	bar.custom_minimum_size = Vector2(0, 36)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = int(hp.cfg().step_maps)
	line.add_child(bar)
	var bar_l: Label = m._outlined(m._label("", 24))
	bar_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(bar_l)
	line.add_child(_node(mini(hp.steps(), hp.steps_done() + 1), hp.steps_done() >= hp.steps(), false))
	var v: VBoxContainer = m.look.popup(m.tr("Hero Pass"), "lux", "pass", {"under": [time, line]})
	v.add_theme_constant_override("separation", 10)
	var note: Label = m.look.note(v, "")
	note.add_theme_font_size_override("font_size", 22)
	if hp.steps_done() < hp.steps():
		v.add_child(_big_prize())

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	cols.add_child(_col_head(m.tr("Free"), []))
	cols.add_child(m._gap(NODE_W))
	cols.add_child(_col_head(m.tr("Hero Pass"), ["heropass"] if hp.bought else ["heropass", "lock"]))

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = m.SCROLL_DEADZONE
	sc.custom_minimum_size = Vector2(0, clampf(m.size.y - m._safe_top() - 850.0, 250.0, ROW_H * 9))
	v.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 0)
	sc.add_child(rows)
	for n in range(1, hp.steps() + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.custom_minimum_size.y = ROW_H
		row.add_child(_cell("free", n, sc))
		row.add_child(_node(n, n <= hp.steps_done(), true))
		row.add_child(_cell("paid", n, sc))
		rows.add_child(row)
	m._let_touches_scroll(rows)

	var claim: Button = m._button(m.tr("Claim all"), 28)
	m._paint(claim, m.BTN_MONEY if hp.bought else m.BTN)
	claim.disabled = not hp.any_ready()
	claim.pressed.connect(func():
		if hp.claim_all() > 0:
			m._toast(m.tr("Rewards added"))
			open(sc.scroll_vertical))
	if hp.bought:
		claim.custom_minimum_size = Vector2(0, 84)
		v.add_child(claim)
	else:
		var buy: Button = m._button(Game.local_price(float(item().usd)), 30)
		m._paint(buy, m.BTN_MONEY)
		m._side_icon(buy, "heropass")
		buy.pressed.connect(buy_popup.bind(true))
		m._pair(v, claim, buy)
		buy.size_flags_stretch_ratio = 1.25

	var shown := hp.steps_done()
	var shown_season := hp.season
	var live := func():
		bar.value = hp.step_progress()
		bar_l.text = "%d / %d" % [hp.step_progress(), int(hp.cfg().step_maps)]
		note.text = m.tr("All steps done. The next season starts on the 1st.") if hp.steps_done() >= hp.steps() \
			else m.tr("Clear %d maps for each step. Today: %d / %d maps") % [int(hp.cfg().step_maps), hp.maps_today(), int(hp.cfg().day_maps)]
		if hp.steps_done() != shown or hp.season != shown_season:
			open.call_deferred(sc.scroll_vertical)
	live.call()
	m._pop_dyn.append(live)
	if at < 0:
		at = int(maxf(0.0, (_first_open() - 3) * ROW_H))
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = at


## The next step with a bigger paid prize, and beside it the prize of the last step.
func _big_prize() -> Control:
	var hp := _pass()
	var n := mini(hp.steps(), (hp.steps_done() / BIG + 1) * BIG)
	var r := show_reward(hp.reward("paid", n))
	var p := ShopLook.RayPanel.new()
	p.look = "lux"
	p.light_x = 78.0
	var s: StyleBoxFlat = m._box(m.CARD, 13, RIM)
	s.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.y = 150
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	h.add_child(m._gap(2))
	h.add_child(m._icon(r[0], 104))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", -2)
	h.add_child(tv)
	var name: Label = m._label(m.tr("Next big prize"), 23)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l: Label in [name, m._label(r[1], 48), m._label(m.tr("Step %d") % n, 22)]:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 3)
		tv.add_child(l)
	if n < hp.steps():
		var last := show_reward(hp.reward("paid", hp.steps()))
		var box := PanelContainer.new()
		var sb: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.72), 12)
		sb.set_content_margin_all(6)
		box.add_theme_stylebox_override("panel", sb)
		box.custom_minimum_size.x = 150
		h.add_child(box)
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", 0)
		box.add_child(bv)
		var i: TextureRect = m._icon(last[0], 58)
		i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bv.add_child(i)
		bv.add_child(m.look.number(last[1], 27))
		var at: Label = m.look.number(m.tr("Step %d") % hp.steps(), 20)
		at.modulate = m.DIM
		bv.add_child(at)
	return p


## The step to show first: the oldest one to claim, or the next one to reach.
func _first_open() -> int:
	var hp := _pass()
	for n in range(1, hp.steps_done() + 1):
		if hp.can_claim("free", n) or hp.can_claim("paid", n):
			return n
	return hp.steps_done() + 1


func item() -> Dictionary:
	for it in Game.B.shop:
		if it.get("hero_pass", false):
			return it
	return {}


func _col_head(text: String, icons: Array) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_stretch_ratio = 1.0
	h.custom_minimum_size.x = 1
	h.add_theme_constant_override("separation", 8)
	if not icons.is_empty():
		h.add_child(m._icon(icons[0], 38))
	var l: Label = m._label(text, 26)
	h.add_child(l)
	if icons.size() > 1:
		h.add_child(m._icon(icons[1], 30))
	return h


## Step number in a circle, with the line that joins the steps behind it.
func _node(n: int, done: bool, with_line: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(NODE_W if with_line else NODE, ROW_H if with_line else NODE)
	var w := c.custom_minimum_size.x
	var h := c.custom_minimum_size.y
	var face: Color = TODAY if done else Color("3b424b")
	if with_line:
		var l := ColorRect.new()
		l.color = face
		l.position = Vector2(w / 2.0 - 5.0, 0)
		l.size = Vector2(10, h)
		c.add_child(l)
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", m._box(face, int(NODE / 2.0), m.INK))
	p.position = Vector2(w / 2.0 - NODE / 2.0, h / 2.0 - NODE / 2.0)
	p.size = Vector2(NODE, NODE)
	c.add_child(p)
	var t: Label = m._label(str(n), 24)
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if done:
		t.add_theme_color_override("font_color", Color("14110a"))
	p.add_child(t)
	return c


## [icon, text] of a reward.
static func show_reward(r: Dictionary) -> Array:
	if r.has("diamonds"):
		return ["diamond", "+%d" % int(r.diamonds)]
	if r.has("sigils"):
		return ["sigil", "+%d" % int(r.sigils)]
	if r.has("glory"):
		return ["glory", "+%d" % int(r.glory)]
	if r.has("gold_minutes"):
		return ["goldchest", TranslationServer.translate("%d h") % int(r.gold_minutes / 60.0)]
	return ["boost", TranslationServer.translate("%d h") % int(r.boost_hours)]


## Button of a reward, with light rays when there is something to look at.
class Cell extends Button:
	var look := ""

	func _draw() -> void:
		if look == "":
			return
		var all := Rect2(Vector2.ZERO, size)
		var rim: StyleBoxFlat = get_theme_stylebox("normal").duplicate()
		ShopLook.draw_rays(self, ShopLook.round_shape(all.grow(-1), float(rim.corner_radius_top_left)), size / 2.0, size.length() / 2.0, look, 0.17)
		rim.draw_center = false
		rim.shadow_size = 0
		draw_style_box(rim, all)


## One reward. Gold = tap to claim, check = claimed, lock = needs the pass.
func _cell(side: String, n: int, sc: ScrollContainer) -> Button:
	var hp := _pass()
	var ready := hp.can_claim(side, n)
	var got := hp.is_claimed(side, n)
	var locked := side == "paid" and not hp.bought
	var b := Cell.new()
	b.look = "supreme" if ready else ("lux" if side == "paid" and n % BIG == 0 and not got else "")
	b.custom_minimum_size = Vector2(1, CELL_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s: StyleBoxFlat = m._box(PAID if side == "paid" else m.CARD, 12, TODAY if ready else m.INK)
	if ready:
		s.shadow_color = Color(1.0, 0.79, 0.29, 0.4)
		s.shadow_size = 7
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_meta("pass_cell", [side, n])
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(mid)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	mid.add_child(h)
	var r := show_reward(hp.reward(side, n))
	h.add_child(m._icon(r[0], 48 if n % BIG == 0 else 40))
	var l: Label = m._label(r[1], 26)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if b.look != "":   # readable on the light rays
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.75))
		l.add_theme_constant_override("outline_size", 7)
	h.add_child(l)
	mid.modulate.a = 0.35 if got else 1.0
	if got or locked:
		var badge: TextureRect = m._place_icon(b, "check" if got else "lock", Rect2(0, 0, 30, 30))
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -34
		badge.offset_right = -4
		badge.offset_top = 4
		badge.offset_bottom = 34
	b.disabled = not (ready or locked)
	b.pressed.connect(func():
		if locked:
			buy_popup(true)
		elif hp.claim(side, n):
			m._toast(m.tr("Rewards added"))
			open(sc.scroll_vertical))
	return b


## What the pass gives, before paying. From the track there is an arrow back to it.
func buy_popup(from_track := false) -> void:
	var hp := _pass()
	var t := hp.totals()
	var v: VBoxContainer = m.look.popup(m.tr("Hero Pass"), "lux", "pass", {"under": [m.look.timer(hp.season_left, "ends_season")], "back": open if from_track else Callable()})
	m.look.tiles(v, _gets(t))
	m.look.tiles(v, [
		["goldchest", m.tr("%d h") % int(t.gold_minutes / 60.0), [m.tr("Gold chest"), m.tr("The gold of %d h of battle, at once.") % int(t.gold_minutes / 60.0)]],
		["boost", m.tr("%d h") % t.boost_hours, Glossary.boost_words(int(t.boost_hours))]])
	var text: String = m.tr("Extra reward every %d maps, %d steps a season.") % [int(hp.cfg().step_maps), hp.steps()]
	if hp.steps_done() > 0:
		text += " " + m.tr("You also get the rewards of the steps you already finished.")
	m.look.note(v, text + " " + m.tr("One payment for this season. It does not renew."))
	m.look.pay_buttons(v, m.tr("Later"), float(item().usd), func():
		if Game.shop_buy(item()):
			m._refresh()
			open()
			m._toast(m.tr("Hero Pass is yours for this season!")))


## The main rewards of the paid side, diamonds last.
func _gets(t: Dictionary) -> Array:
	return [["sigil", "+%d" % t.sigils], ["glory", "+%d" % t.glory], ["diamond", "+" + Game.grouped(t.diamonds)]]


## Shop card: opens the card with everything it gives, or the track once bought.
func shop_row() -> PanelContainer:
	var hp := _pass()
	var b: Button = m._button(m.tr("Open"), 26) if hp.bought else m.look.money_button(float(item().usd), 26)
	b.pressed.connect(func():
		if hp.bought:
			open()
		else:
			buy_popup())
	return m.look.card(Color("5f479c"), m.look.pic(Color("33235f"), "heropass"), m.tr("Hero Pass"), m.tr("Extra reward every %d maps") % int(hp.cfg().step_maps) + ".", _gets(hp.totals()), b, {"left": hp.season_left, "left_place": "ends_season"})
