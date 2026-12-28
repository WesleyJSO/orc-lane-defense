class_name Thanks
extends RefCounted
## What happens after a real-money purchase (approved by Wesley, 2026-12-27): the card "It's yours!"
## (thanks_card.gd), and once it is closed the screen reacts at the place of what was bought. Called
## after the item was given, only for a purchase made now: never for purchases restored on another phone.
## Diamonds, Sigils and the like fly to their counters once the card is closed (counters.gd). The screens
## ask here for the few other things that wait for the card (`hold_x`...).

var m: Control                 # main.gd
var card: ThanksCard = null
var event_gold_lag := 0.0      # gold of a time skip that has not landed in the counter yet
var hold_x := false            # the event's counters turn golden when the xN lands on them
var hold_banner := false       # the ad banner stays until it dissolves
var new_tab := ""              # tab with something new: lit until it is opened
var _tag: Control = null


func _init(main: Control) -> void:
	m = main


func _show(o: Dictionary, after: Callable) -> void:
	m._close_popup()
	card = ThanksCard.new(m, o)
	m.popup = card
	m.add_child(card)
	var told := [false]
	card.done = func():
		told[0] = true
		m._close_popup()
		m.counters.aim(_center())
		if after.is_valid():
			after.call()
	card.tree_exiting.connect(func():
		if not told[0]:   # closed by something else: nothing stays waiting
			_release())


func _release() -> void:
	event_gold_lag = 0.0
	hold_x = false
	hold_banner = false


func _fx() -> Sparkle:
	var fx := Sparkle.new()
	m.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fx


func _rect(c: Control) -> Rect2:
	var r := c.get_global_rect()
	r.position -= m.global_position
	return r


func _mid(c: Control) -> Vector2:
	return _rect(c).get_center()


## The icon's end of a money plate.
func _coin(c: Control) -> Vector2:
	var r := _rect(c)
	return Vector2(r.position.x + (15.0 if c.has_meta("small") else 28.0), r.get_center().y)


func _center() -> Vector2:
	return Vector2(m.size.x / 2.0, m.size.y * 0.4)


## [[icon, text]] from the lists the shops show.
func _plain(items: Array) -> Array:
	return items.map(func(e): return [e[0], e[1]])


# ---------- main shop ----------

## An item of balance.json `shop` (the Hero Pass has its own).
func item(it: Dictionary) -> void:
	var o := {"look": "crest", "icon": m._shop_icon(it), "name": m.tr(str(it.name)), "tiles": _plain(m._item_gets(it))}
	if it.get("no_ads", false):
		o.look = "teal"
		o.name = m.tr("No ads")
		o.line = m.tr("Thank you! From now on, only battle.")
		hold_banner = true
		_show(o, _banner_gone)
	elif it.has("name_tickets"):
		o.look = "lux"
		o.line = m.tr("Name change ticket added")
		o.tiles = [["ticket", "+%d" % int(it.name_tickets)]]
		_show(o, Callable())
	elif it.has("boost_hours"):
		o.look = "supreme"
		o.line = m.tr("Double gold for %d hours, starting now!") % int(it.boost_hours)
		_show(o, _boost_on)
	else:
		o.line = m.tr("Your diamonds are here!")
		_show(o, Callable())


## The gold counter goes up while the coins fall.
func _count_up(fx: Sparkle, t0: float) -> void:
	fx.at(t0, func():
		if not m.is_inside_tree():
			event_gold_lag = 0.0
			return
		var tw := m.create_tween()
		tw.tween_method(func(v: float): event_gold_lag = v, event_gold_lag, 0.0, 1.0))


func _boost_on() -> void:
	var fx := _fx()
	for c in [m.gold_lbl.get_parent().get_parent(), m.boost_btn]:
		if c.is_visible_in_tree():
			fx.ring(0.1, _mid(c), 130.0)
			fx.burst(0.1, _mid(c), 16, 160.0)
	fx.frame(0.1, _rect(m.boost_btn), 2.0)
	fx.say(0.1, m, m.tr("Gold doubled!"), m.size.y * 0.42)


## The ad banner is wiped off from left to right, then the screen takes its room.
func _banner_gone() -> void:
	if not m.banner.visible:
		hold_banner = false
		return
	var fx := _fx()
	var r := _rect(m.banner)
	fx._add(1.3, func():
		var k := Sparkle.seg(fx.t, 0.3, 0.9)
		fx.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), m.PANEL)
		if k > 0.0 and k < 1.0:
			for i in 12:
				Sparkle.draw_spark(fx, Vector2(r.size.x * k + (Sparkle.rnd(i) - 0.5) * 60.0, r.position.y + r.size.y * Sparkle.rnd(i + 5)), 20.0 + 22.0 * Sparkle.rnd(i + 3 + int(fx.t * 12.0))))
	fx.at(1.3, func(): hold_banner = false)
	fx.say(0.5, m, m.tr("No ads"), m.size.y * 0.42)


# ---------- Hero Pass ----------

func hero_pass() -> void:
	var hp := Game.hero_pass
	var waiting: Array = []
	for n in range(1, hp.steps_done() + 1):
		if hp.can_claim("paid", n):
			waiting.append(HeroPassUI.show_reward(hp.reward("paid", n)))
	var line: String = m.tr("Extra reward every %d maps") % int(hp.cfg().step_maps) + "."
	if not waiting.is_empty():
		line += "\n" + m.tr("%d waiting for you already!") % waiting.size()
	_show({"look": "lux", "icon": "heropass", "name": m.tr("Hero Pass"), "line": line,
		"tiles": waiting.slice(0, 4) if not waiting.is_empty() else _plain(m.pass_ui._gets(hp.totals()))}, _locks_open)


## The track opens and the locks of the paid side fall off one by one.
func _locks_open() -> void:
	m.pass_ui.open()
	var track: Control = m.popup
	for i in 4:   # the track needs its place in the list first
		await m.get_tree().process_frame
	if not is_instance_valid(track) or not track.is_inside_tree():
		return
	var cells: Array = track.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("pass_cell") and b.get_meta("pass_cell")[0] == "paid")
	if cells.is_empty():
		return
	var list: Rect2 = _rect(cells[0].get_parent().get_parent().get_parent())   # the scrolling part
	var fx := _fx()
	var i := 0
	for c: Control in cells:
		var r := _rect(c)
		if not list.encloses(r.grow(-6)):
			continue
		var t0 := 0.35 + i * 0.13
		i += 1
		fx._add(t0 + 0.7, func():
			var k := Sparkle.seg(fx.t, t0, 0.6)
			var p := Vector2(r.end.x - 19.0 + 60.0 * k, r.position.y + 19.0 - 90.0 * k + 190.0 * k * k)
			fx.draw_set_transform(p, k * 2.8)
			fx.draw_texture_rect(Art.icon("lock"), Rect2(-15, -15, 30, 30), false, Color(1, 1, 1, 1.0 - Sparkle.seg(fx.t, t0 + 0.25, 0.35)))
			fx.draw_set_transform(Vector2.ZERO)
			var f := 1.0 - Sparkle.seg(fx.t, t0, 0.4)
			if fx.t >= t0 and f > 0.0:
				fx.draw_colored_polygon(ShopLook.round_shape(r, 11.0), Color(Sparkle.CREAM, 0.8 * f)))
		fx.burst(t0, Vector2(r.end.x - 19.0, r.position.y + 19.0), 5, 70.0, 0.5)


# ---------- offer packs ----------

## o: an offer just bought: its title, head colour, unit ("" = Sigil pack), kind and what it gave.
func pack(o: Dictionary) -> void:
	var c := {"look": o.look, "name": o.name, "tiles": _plain(o.gets)}
	if o.unit == "":
		c.icon = "sigil"
		c.line = m.tr("Your Sigils are here!")
		_show(c, light_tab.bind("heroes", false))
	else:
		c.unit = o.unit
		c.line = m.tr("The hero is yours for good.") if o.kind == "hero" else m.tr("The tower is yours for good.")
		_show(c, _unlocked.bind(str(o.unit), "heroes" if o.kind == "hero" else "towers"))


## The new hero or tower over the whole screen, as when it is bought with diamonds; then its tab shines.
func _unlocked(id: String, tab: String) -> void:
	var d: Dictionary = (Game.B.heroes + Game.B.towers).filter(func(x): return x.id == id)[0]
	m._celebrate(StarParty.for_new_unit(m, d)).done = light_tab.bind(tab)


## The tab of something new shines, with "New!" over it, until it is opened.
func light_tab(t: String, tag := true) -> void:
	seen(new_tab)
	var b: Button = m.tab_btns[t]
	var fx := _fx()
	fx.burst(0.05, _mid(b), 16, 170.0, 1.1)
	fx.ring(0.05, _mid(b), 120.0)
	if m.tab == t:
		fx.frame(0.05, _rect(b), 1.6)
		return
	new_tab = t
	Glow.lit(b, true, 6.0)
	if not tag:
		return
	var p := PanelContainer.new()
	var s: StyleBoxFlat = m._box(Glow.RIM, 11, m.INK)
	s.set_content_margin_all(5)
	s.content_margin_left = 16
	s.content_margin_right = 16
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = m._label(m.tr("New!"), 26)
	l.add_theme_color_override("font_color", Color("14110a"))
	p.add_child(l)
	b.add_child(p)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = -40
	p.z_index = 1
	_tag = p


## A tab was opened.
func seen(t: String) -> void:
	if t == "" or t != new_tab:
		return
	new_tab = ""
	Glow.lit(m.tab_btns[t], false)
	if is_instance_valid(_tag):
		_tag.queue_free()
	_tag = null


# ---------- event shop ----------

## A multiplier offer (x2, x3, x5) or a time skip of the event shop. gold: what the skip gave.
func event_item(ui: EventUI, it: Dictionary, gold := 0.0) -> void:
	if it.has("gold_x"):
		var x := int(it.gold_x)
		var every: bool = it.has("sigil_x")
		var line: String = m.tr("All event gold doubled until the event ends!")
		if every:
			line = m.tr("Everything doubled until the event ends!") if x == 2 else m.tr("Everything tripled until the event ends!") if x == 3 else m.tr("Everything x%d until the event ends!") % x
		var tiles: Array = []
		for k in [["sigil", "sigil_x"], ["coin", "crest_x"], ["gold", "gold_x"]]:
			if it.has(k[1]):
				tiles.append([k[0], "", int(it[k[1]])])
		if int(it.get("diamonds", 0)) > 0:
			tiles.append(["diamond", "+" + Game.grouped(int(it.diamonds))])
		hold_x = true
		_show({"look": EventUI.OFFER_LOOK[it.id][2], "icon": ui._offer_icon(it), "name": ui._offer_name(it), "x": x, "line": line, "tiles": tiles},
			_seals.bind(ui, x, every, bool(it.get("crown", false))))
	elif it.has("skip_h"):
		var h := int(it.skip_h)
		var long: String = m.tr("%d h") % h if h < 48 else m.tr("%d d") % (h / 24)
		event_gold_lag = gold
		_show({"look": "gold", "icon": "timeskip", "name": m.tr("Skip %s") % long, "line": m.tr("%s of event gold, all at once!") % long,
			"tiles": [["gold", "+" + Game.fmt(gold)]]}, _gold_rain.bind(ui))


## The xN flies to all it multiplies, which turns golden.
func _seals(ui: EventUI, x: int, every: bool, crown: bool) -> void:
	if not is_instance_valid(ui) or not ui.is_inside_tree():
		hold_x = false
		return
	var fx := _fx()
	var spots: Array = [_mid(ui.chips[0])]
	if every:
		spots += [_mid(ui.chips[2]), _mid(ui.chips[3]), _mid(ui.acts_btn)]
	for i in spots.size():
		var t0 := 0.6 + i * 0.2
		fx.seal(t0, m, x, _center(), spots[i])
		var close: bool = every and i in [1, 2]   # in the row under the life bar: the others are beside it
		fx.ring(t0, spots[i], 60.0 if close else 125.0)
		fx.burst(t0, spots[i], 9 if close else 16, 80.0 if close else 160.0)
	fx.at(0.6, func():
		hold_x = false
		if is_instance_valid(ui):
			ui._update())
	var words: String = m.tr("Gold doubled!") if not every else m.tr("Everything doubled!") if x == 2 else m.tr("Everything tripled!") if x == 3 else m.tr("Everything x%d!") % x
	fx.say(0.6, m, words, m.size.y * 0.42)
	if crown:
		_crown(fx, ui)


## x5: a crown appears and falls on the player's own row of the ranking.
func _crown(fx: Sparkle, ui: EventUI) -> void:
	ui.tab = "ranking"
	ui.refresh()
	fx._add(3.9, func(): pass)   # stays until the row is found
	for i in 6:
		await m.get_tree().process_frame
	if not is_instance_valid(fx) or not fx.is_inside_tree() or not is_instance_valid(ui):
		return
	var rows: Array = ui.list.find_children("*", "PanelContainer", true, false).filter(func(p): return p.has_meta("own_row"))
	var from := Vector2(m.size.x / 2.0, m.size.y * 0.3)
	var to: Vector2 = from if rows.is_empty() else Vector2(_rect(rows[0]).position.x + 110.0, _mid(rows[0]).y)
	const T := 2.0
	fx._add(T + 1.4, func():
		var k := Sparkle.seg(fx.t, T + 0.8, 0.5)
		var grow := Sparkle.back(Sparkle.seg(fx.t, T, 0.4))
		var a := 1.0 if not rows.is_empty() else 1.0 - k
		if grow <= 0.0 or k >= 1.0:
			return
		Sparkle.draw_halo(fx, from, 280.0, fx.t * 0.25, 0.8 * grow * (1.0 - k))
		var s := lerpf(190.0, 44.0, k) * grow
		var p := from.lerp(to, k * k)
		fx.draw_texture_rect(Art.icon("crown"), Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color(1, 1, 1, a)))
	fx.burst(T + 0.1, from, 24, 300.0, 1.2)
	if not rows.is_empty():
		fx.burst(T + 1.3, to, 14, 130.0)
		fx.frame(T + 1.3, _rect(rows[0]), 1.2)


func _gold_rain(ui: EventUI) -> void:
	if not is_instance_valid(ui) or not ui.is_inside_tree():
		event_gold_lag = 0.0
		return
	var fx := _fx()
	fx.rain(0.0, "gold", 40, 2.2, ui.stage.size.y)
	fx.ring(0.5, _coin(ui.chips[0]), 120.0)
	fx.burst(0.5, _coin(ui.chips[0]), 12, 150.0, 1.2)
	fx.glow(0.5, _coin(ui.chips[0]), 64.0, Color("ffe08a"), 1.2)
	m.counters.pulse("ev_gold", 0.5)
	_count_up(fx, 0.4)
