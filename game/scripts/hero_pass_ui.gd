class_name HeroPassUI
extends RefCounted
## Screens of the Hero Pass (rules in hero_pass.gd), built with main.gd's widgets: the track with a
## free and a paid reward per step, and the card shown before paying.

const PAID := Color("332c47")
const CELL_H := 84.0
const ROW_H := 98.0
const NODE_W := 84.0

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func _pass() -> HeroPass:
	return Game.hero_pass


## at < 0 scrolls to the step the player is on; otherwise the place the list had before.
func open(at := -1) -> void:
	var hp := _pass()
	hp.roll()
	var v: VBoxContainer = m._popup_head(m.tr("Hero Pass"))
	v.add_theme_constant_override("separation", 12)
	v.get_parent().custom_minimum_size.x = 648
	var head: HBoxContainer = v.get_child(0)
	var time: HBoxContainer = m._stat_box("timer", 26, 36)
	head.add_child(time)
	head.move_child(time, head.get_child_count() - 2)

	# maps toward the next step
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	v.add_child(line)
	var map_icon: TextureRect = m._icon("map", 44)
	line.add_child(map_icon)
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
	var note: Label = m._label("", 22)
	note.modulate = m.DIM
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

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
	sc.custom_minimum_size = Vector2(0, clampf(m.size.y - m._safe_top() - 560.0, 300.0, 960.0))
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

	var shown := hp.steps_done()
	var shown_season := hp.season
	var live := func():
		time.get_child(1).text = m._days_clock(hp.season_left())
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
	c.custom_minimum_size = Vector2(NODE_W if with_line else 58.0, ROW_H if with_line else 58.0)
	var w := c.custom_minimum_size.x
	var h := c.custom_minimum_size.y
	var face: Color = m.GOLD if done else Color("3b424b")
	if with_line:
		var l := ColorRect.new()
		l.color = face
		l.position = Vector2(w / 2.0 - 5.0, 0)
		l.size = Vector2(10, h)
		c.add_child(l)
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", m._box(face, 29, m.INK))
	p.position = Vector2(w / 2.0 - 29.0, h / 2.0 - 29.0)
	p.size = Vector2(58, 58)
	c.add_child(p)
	var t: Label = m._label(str(n), 26)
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
		return ["diamond", str(int(r.diamonds))]
	if r.has("sigils"):
		return ["sigil", str(int(r.sigils))]
	if r.has("glory"):
		return ["glory", str(int(r.glory))]
	if r.has("gold_minutes"):
		return ["goldchest", TranslationServer.translate("%d h") % int(r.gold_minutes / 60.0)]
	return ["boost", TranslationServer.translate("%d h") % int(r.boost_hours)]


## One reward. Gold frame = tap to claim, check = claimed, lock = needs the pass.
func _cell(side: String, n: int, sc: ScrollContainer) -> Button:
	var hp := _pass()
	var ready := hp.can_claim(side, n)
	var got := hp.is_claimed(side, n)
	var locked := side == "paid" and not hp.bought
	var b := Button.new()
	b.custom_minimum_size = Vector2(1, CELL_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s: StyleBoxFlat = m._box(PAID if side == "paid" else m.CARD, 10, m.GOLD if ready else m.INK)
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
	h.add_child(m._icon(r[0], 54 if n % 5 == 0 else 44))
	var l: Label = m._label(r[1], 28)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	mid.modulate.a = 0.35 if got else 1.0
	if not ready:
		l.modulate = m.DIM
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
	var v: VBoxContainer = m.look.popup(m.tr("Hero Pass"), "lux", "pass", {"under": [m.look.timer(hp.season_left)], "back": open if from_track else Callable()})
	m.look.tiles(v, _gets(t))
	m.look.tiles(v, [["goldchest", m.tr("%d h") % int(t.gold_minutes / 60.0)], ["boost", m.tr("%d h") % t.boost_hours]])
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
	return m.look.card(Color("5f479c"), m.look.pic(Color("33235f"), "heropass"), m.tr("Hero Pass"), m.tr("Extra reward every %d maps") % int(hp.cfg().step_maps) + ".", _gets(hp.totals()), b, {"left": hp.season_left})
