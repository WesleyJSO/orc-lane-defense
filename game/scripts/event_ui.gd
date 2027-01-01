class_name EventUI
extends Control
## The castle event screen, full screen over the game (built in code with main.gd's widgets):
## the castle (EventView) as big as the main game's battle, with "Main game", event name, room rank,
## money and orcs over it, then a panel as high as the main game's: gate health and 5 tabs: Towers,
## Heroes, Rebuild (event prestige and Keystone upgrades), Shop (event-only items), Ranking
## (milestones, the room of 50, results).
## The main lane pauses while this is open (main.gd pays it as offline gold); the castle runs in Events.

const GREEN := Color("8fc673")
const HEAD_H := 84.0          # title row over the castle

var m: Control                 # main.gd
var view: EventView
var title_lbl: Label
var head: HBoxContainer      # title and clock
var time_lbl: Label
var back_btn: Button
var acts_btn: Button
var acts_dot: Control
var gold_lbl: Label
var ks_lbl: Label
var gem_lbl: Label
var sigil_lbl: Label   # Sigils at the top like in the main game (Wesley 2026-12-28)
var chips: Array = []
var lvl_lbl: Label
var orcs_lbl: Label
var drums_box: HBoxContainer
var money_row: HBoxContainer   # diamonds, the event's own currency and Sigils in head_box, on every tab
var rank_box: HBoxContainer    # under it on the ranking tab: prizes and the own place
var plate: PanelContainer
var chat: ChatDock             # same chat bar / bubble as the main game's battle
var gate_bar: ProgressBar
var gate_lbl: Label
var hunt_clock: PanelContainer   # Warlord Hunt: time left for this boss, and his three pieces of armour
var hunt_time: Label
var armour: HBoxContainer
var hunt_bar: Control             # his name and life, where the other modes show the gate
var hunt_lbl: Label
var stage: Control             # castle and what lies over it
var picker: SpotPicker          # open while a tower waits for its spot
var root: VBoxContainer
var bg: ColorRect
var head_box: HBoxContainer   # count and Build above the list, always in view
var list: VBoxContainer
var scroll: ScrollContainer
var tab := "heroes"
var tab_btns: Dictionary = {}
var _dyn: Array = []
var _t := 0.0
var _shown_id := ""
var _shown_offer := false
var _shown_results := 0   # ranking tab: rebuilt when past results arrive
var _shown_tab := ""
var _find_me := false     # ranking tab just opened: bring the player's own row to the middle


func _init(main: Control) -> void:
	m = main


var _idle := 0.0   # seconds without a tap, for the offer card


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = ColorRect.new()
	bg.color = m.PANEL
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root = VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	stage = Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.size_flags_stretch_ratio = m.battle.size_flags_stretch_ratio
	root.add_child(stage)
	_build_stage()
	_build_panel()

	Events.viewing = true
	Events.changed.connect(_on_changed)
	Events.toast.connect(_toast)
	Events.level_ended.connect(_on_level_ended)
	Events.tick()
	# away_pending is already in st.gold (castle_step paid it while the main game showed), so on the
	# first visit of a session it must come off the starting point, or the card says +0 (0.19.11 bug)
	var before: float = float(Events.st.get("gold", 0.0)) - Events.away_pending if Events.gold_on_leave < 0.0 else Events.gold_on_leave
	var away: float = Events.apply_offline() + Events.away_pending
	Events.away_pending = 0.0
	# what the castle earned while you were in the main game or away. The Welcome back card only
	# after time out of the app and from card_min_minutes of income (Wesley, 2026-12-23); coming
	# from the main game, or less than that, only the small message
	var gained: float = maxf(float(Events.st.get("gold", 0.0)) - before, away)
	if away >= 1.0 and away >= Events.away_card_min() and gained >= 1.0:
		_away_popup.call_deferred(gained)
	else:
		if gained >= 1.0:
			_away_pill.call_deferred(gained)
		_offer_popup.call_deferred()
	Events.away_gold.connect(_on_away_gold)
	if Events.playing() and Events.st.pads.is_empty():
		tab = "towers"   # a new castle: pick the first tower (free), then the first hero
	Analytics.event("event_open", {"event": str(Events.st.get("type", "")), "phase": str(Events.info().get("phase", ""))})
	refresh()


## The app came back to the open castle screen after a while.
func _on_away_gold(got: float) -> void:
	if got >= Events.away_card_min() and m.popup == null:
		_away_popup(got)
	else:
		_away_pill(got)


## Small return to the event: the gold earned meanwhile in a dark pill just below the clock, so it
## covers neither the clock, the title nor the counters (Wesley's pick, 2026-12-27).
func _away_pill(got: float) -> void:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.9), 26, m.GOLD)
	sb.content_margin_left = 16
	sb.content_margin_right = 20
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(m._icon("gold", 32))
	var l: Label = m._label(tr("+%s while away") % Game.fmt(got), 26)
	h.add_child(l)
	stage.add_child(p)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = view.top + 66.0 + view.title_down
	p.set_meta("away_pill", true)
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


## Back in the event after a while: the gold earned meanwhile, big, with an offer to double it
## for diamonds (events.away_x2_diamonds).
func _away_popup(gained: float) -> void:
	if not is_inside_tree():
		return
	var cost := int(Events.cfg().get("away_x2_diamonds", 20))
	var v: VBoxContainer = m.look.welcome(gained, tr("Event gold earned while you were away"), func(): m._close_popup())
	var keep: Button = m._button(tr("Collect"), 26)
	m._paint(keep, m.BTN_GOLD)
	keep.pressed.connect(func(): m._close_popup())
	var twice: Button = m._cost_button(tr("Double"), "diamond", cost, m.BTN_GEM, false)
	twice.pressed.connect(func():
		if m.need_gems(cost):
			return
		Game.diamonds -= cost
		Game.save_game()
		Events.st.gold = float(Events.st.gold) + gained
		Events.save()
		Analytics.event("event_away_x2", {"gold": int(gained), "diamonds": cost})
		m._close_popup()
		Events.changed.emit())
	m._pair(v, keep, twice)


## Offer card (events.offer_popup): on entering the event and after a few idle minutes.
## Takes turns between the multiplier offers that can still be bought.
func _offer_popup() -> void:
	_idle = 0.0
	if not is_inside_tree() or m.popup != null or not Events.playing() or Events.st.pads.is_empty():
		return
	var oc: Dictionary = Events.cfg().get("offer_popup", {})
	var left: Array = []
	for id in oc.get("items", []):
		for it in Events.shop_items():
			if str(it.id) == str(id) and Events.can_buy(it, false):
				left.append(it)
	if left.is_empty():
		return
	var n := int(Events.st.get("offer_turn", 0))
	Events.st.offer_turn = n + 1
	var item: Dictionary = left[n % left.size()]
	Analytics.event("event_offer_show", {"item": str(item.id)})
	_offer_card(item)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		_idle = 0.0


## The castle and, over it, the title row, money (left) and level with the orc counter (right).
func _build_stage() -> void:
	var y: float = m._safe_top()
	view = EventView.new()
	view.top = y + HEAD_H
	stage.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	stage.add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 16
	head.offset_right = -16
	head.offset_top = y + 10
	head.offset_bottom = y + HEAD_H - 10
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", -4)
	head.add_child(tv)
	title_lbl = m._outlined(m._label("", 34))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", m.GOLD)
	tv.add_child(title_lbl)
	var tm: HBoxContainer = m._stat_box("timer", 22, 28)
	tm.alignment = BoxContainer.ALIGNMENT_CENTER
	tm.set_meta("hint", "ends_event")
	time_lbl = m._outlined(tm.get_child(1))
	# while the battle runs faster (drums): its own time beside the event's
	drums_box = m._stat_box("drums", 22, 28)
	drums_box.set_meta("hint", "ev_drums")
	m._outlined(drums_box.get_child(1))
	drums_box.visible = false
	var times := HBoxContainer.new()
	times.alignment = BoxContainer.ALIGNMENT_CENTER
	times.add_theme_constant_override("separation", 12)
	times.add_child(tm)
	times.add_child(drums_box)
	tv.add_child(times)
	# back to the main game: a red square where the main game has its event button
	back_btn = Button.new()
	back_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	back_btn.custom_minimum_size = Vector2(m.HUD_SQUARE, m.HUD_SQUARE)
	back_btn.position = Vector2(16, y + m.HUD_MID_Y)
	back_btn.size = back_btn.custom_minimum_size
	m._paint(back_btn, Color("9a3a30"))
	back_btn.pressed.connect(close)
	stage.add_child(back_btn)
	m._place_icon(back_btn, "back", Rect2(11, 9, 42, 42))

	# same places and sizes as the main game's HUD (main._build_hud), so nothing jumps
	gold_lbl = m._label("", 34)
	var gold_chip: PanelContainer = m._chip("gold", gold_lbl)
	gold_chip.set_meta("hint", "ev_gold")
	gold_chip.position = Vector2(16, y + m.HUD_TOP)
	stage.add_child(gold_chip)
	chips.append(gold_chip)

	plate = m._plate(stage, y + m.HUD_PLATE_Y, ["level"])
	lvl_lbl = plate.get_meta("level")
	lvl_lbl.get_parent().set_meta("hint", "ev_level")
	orcs_lbl = plate.get_meta("orcs")
	_build_hunt_stage()
	acts_btn = m._square(stage, "activities", y + m.HUD_TOP)
	acts_dot = m._dot(acts_btn)
	acts_btn.pressed.connect(_activities_popup)
	chat = ChatDock.new(m)
	stage.add_child(chat)


## Gate health, the list of the open tab, the tabs. Same sizes as the main game's panel.
func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", m._box(m.PANEL, 0))
	root.add_child(panel)
	var pv := VBoxContainer.new()
	panel.add_child(pv)
	gate_bar = m._bar(m.RED, Color("14171b"))
	gate_bar.custom_minimum_size = Vector2(0, 34)
	pv.add_child(gate_bar)
	gate_lbl = m._bar_text(gate_bar, "base")
	gate_lbl.get_parent().set_meta("hint", "gate")
	hunt_lbl = m._bar_text(gate_bar, "hunt_boss")
	hunt_bar = hunt_lbl.get_parent()

	head_box = m._head_bar()
	pv.add_child(head_box)
	gem_lbl = m._label("", 25)
	ks_lbl = m._label("", 25)
	sigil_lbl = m._label("", 25)
	money_row = m._money_row([["diamond", gem_lbl], ["coin", ks_lbl], ["sigil", sigil_lbl]])
	head_box.add_child(money_row)
	chips += money_row.get_children()
	rank_box = m._head_bar()
	pv.add_child(rank_box)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = m.SCROLL_DEADZONE
	pv.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size = Vector2(0, 100)
	tabs.add_theme_constant_override("separation", 0)
	pv.add_child(tabs)
	for t in ["ranking", "heroes", "rebuild", "towers", "fire", "shop"]:
		# the ranking tab shows the trophy and the prizes button the medal (Wesley, 2026-12-23)
		var b: Button = m._tab_button({"rebuild": "coin", "ranking": "prizes", "fire": "campfire"}.get(t, t), 68)
		b.pressed.connect(func():
			tab = t
			_shown_tab = ""   # tapping the open ranking tab goes back to the own row
			refresh())
		tabs.add_child(b)
		tab_btns[t] = b


func close() -> void:
	Events.gold_on_leave = float(Events.st.get("gold", 0.0))
	Events.viewing = false
	Events.save()
	queue_free()


func _leave() -> void:
	if is_queued_for_deletion():
		return
	m._close_popup()
	close()
	m.next_event_ui.open()


## Level passed or lost. Short, because the event's battle goes on meanwhile.
func _on_level_ended(won: bool, text: String, gold: float) -> void:
	var icon: String = str(Events.st.get("type", "siege")) if won else "orcs"
	var band := ResultBand.new(m, won, tr("VICTORY!") if won else tr("DEFEAT"), text, icon)
	if won:
		band.add_prize(m, gold, 0, roundi(Events.offer_x("gold_x") * Events.boost_x()))
	ResultBand.show_on(stage, band, 1.0 if won else 1.5)


func _toast(text: String) -> void:
	var l: Label = m._outlined(m._label(text, 30))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# same place and size as the main game's toast: one line across the top of the road.
	# The stage may not have its size yet when the event opens, so use the screen width.
	var w: float = maxf(stage.size.x, get_viewport_rect().size.x)
	l.position = Vector2((w - 600.0) / 2.0, 160.0)
	l.size = Vector2(600, 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(l)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _on_changed() -> void:
	if not is_inside_tree():
		return
	var offer: bool = not Events.st.get("offer", {}).is_empty()
	if (tab == "ranking" and Events.results.size() != _shown_results) or Events.st.get("id", "") != _shown_id or offer != _shown_offer:
		refresh()
	else:
		_update()


func _process(delta: float) -> void:
	_t += delta
	_idle += delta
	if _idle >= float(Events.cfg().get("offer_popup", {}).get("idle_s", 300)):
		_offer_popup()
	if _t >= 0.25:
		_t = 0.0
		_update()


func _update() -> void:
	if not Events.playing():   # time is up: back to the main game, with what comes next
		_leave()
		return
	var st: Dictionary = Events.st
	title_lbl.text = Events.type_name(st.type)
	title_lbl.add_theme_font_size_override("font_size", clampi(680 / maxi(1, title_lbl.text.length()), 22, 34))  # long names stay between the buttons
	time_lbl.text = m._days_clock(float(st.play_end) - Events.now())
	var y := view.top - HEAD_H
	view.title_down = maxf(0.0, Ground.GATE_LOW * view.sc - y - 10.0) if str(st.type) == "siege" else 0.0
	head.offset_top = y + 10.0 + view.title_down
	head.offset_bottom = y + HEAD_H - 10.0 + view.title_down
	acts_dot.visible = _activity_ready()
	gem_lbl.text = m.counters.text("diamond")
	sigil_lbl.text = m.counters.text("sigil")
	# the main game's banner stays in view, so both panels have the same height
	root.offset_bottom = -m.banner.size.y if m.banner.visible else 0.0
	bg.offset_bottom = root.offset_bottom
	stage.custom_minimum_size.y = view.top
	var s := Events.sim
	gold_lbl.text = m.counters.text("ev_gold")
	if not m.thanks.hold_x:   # what is multiplied shines as long as the offer or the boost lasts
		var sx := roundi(Events.offer_x("sigil_x"))
		Glow.chip(m, chips[0], roundi(Events.offer_x("gold_x") * Events.boost_x()))
		Glow.chip(m, chips[2], roundi(Events.offer_x("crest_x")))
		Glow.chip(m, chips[3], sx)
		Glow.corner(m, acts_btn, sx, true)
	ks_lbl.text = m.counters.text("ev_coin")
	m._fit_money(money_row)
	lvl_lbl.text = str(int(st.level) if s == null else s.map_index)
	drums_box.visible = Events.drums_left() > 0
	if drums_box.visible:
		drums_box.get_child(1).text = m._clock(Events.drums_left())
	if s != null:
		orcs_lbl.text = str(s.orcs_to_come())
	var hunting := s != null and s.is_hunt()
	hunt_clock.visible = hunting
	armour.visible = hunting
	chat.lift = 64.0 if hunting else 0.0
	hunt_bar.visible = hunting
	gate_lbl.get_parent().visible = not hunting
	orcs_lbl.get_parent().visible = not hunting   # one boss: nothing to count
	if hunting:
		_update_hunt(s)
	elif s != null:
		gate_bar.max_value = maxf(1.0, s.gate_max)
		gate_bar.value = s.gate_hp
		gate_lbl.text = "%s / %s" % [Game.fmt(maxf(0.0, s.gate_hp)), Game.fmt(s.gate_max)]
	for f in _dyn:
		f.call()


# ---------- tabs ----------

func refresh() -> void:
	_shown_id = str(Events.st.get("id", ""))
	_shown_offer = not Events.st.get("offer", {}).is_empty()
	_shown_results = Events.results.size()
	if tab != _shown_tab:
		_find_me = tab == "ranking"
		if _find_me:
			scroll.scroll_vertical = 0
	_shown_tab = tab
	_dyn.clear()
	# Horde Night: a tab with the bonfire's upgrades, and the bonfire instead of the gate in the bar
	var camp := Events.playing() and not Events.fire_ups().is_empty()
	# the bonfire upgrades sit above the rows, as the Hunt's do (Wesley, 2026-12-24): no tab of their own
	tab_btns.fire.visible = false
	if tab == "fire":
		tab = "towers"
	_bar_icon("campfire" if camp else "base")
	for c in list.get_children() + rank_box.get_children():
		c.queue_free()
	m._clear_row(head_box)
	rank_box.visible = tab == "ranking"
	for k in tab_btns:
		m._paint_tab(tab_btns[k], k == tab)
	if not Events.playing():
		_leave()
		return
	match tab:
		"towers":
			_build_units("tower")
		"heroes":
			_build_units("hero")
		"rebuild":
			_build_rebuild()
		"fire":
			_build_fire()
		"shop":
			_build_shop()
		"ranking":
			_build_ranking()
	m._place_money(head_box, money_row)
	m._let_touches_scroll(list)
	_update()


## Icon in the bar with the life of what the player defends.
func _bar_icon(id: String) -> void:
	var st: Node = gate_lbl.get_parent()
	if st.get_child(0).texture == Art.icon(id):
		return
	(st.get_child(0) as TextureRect).texture = Art.icon(id)
	st.set_meta("hint", "gate" if id == "base" else id)


func _card(text: String, fs := 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", m._box(m.CARD, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var l: Label = m._label(text, fs)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	list.add_child(p)
	return p


func _btn_on(card: PanelContainer, b: Button) -> void:
	b.custom_minimum_size = Vector2(150, 72)
	card.get_child(0).add_child(b)


func _note(text: String) -> void:
	var l: Label = m._label(text, 20)
	l.modulate = m.DIM
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(l)


func _head(text: String) -> void:
	var l: Label = m._label(text, 22)
	l.add_theme_color_override("font_color", m.GOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(l)


## Towers or heroes tab: the next pad / spot to build in the strip on top, then the owned ones,
## with hold-to-buy levels.
func _build_units(kind: String) -> void:
	var st: Dictionary = Events.st
	var ids: Array = st.pads if kind == "tower" else st.heroes
	var total: int = Events.cfg().castle.pad_costs.size() if kind == "tower" else Events.cfg().castle.hero_costs.size()
	var n: HBoxContainer = m._stat_box("towers" if kind == "tower" else "heroes", 28, 42)
	n.set_meta("hint", "towers_on" if kind == "tower" else "heroes_on")
	n.get_child(1).text = "%d / %d" % [ids.size(), total]
	head_box.add_child(n)
	var offer: Dictionary = st.offer
	# a choice of the other kind left open (tap outside) comes back first, so the build button
	# never looks stuck (Wesley 2026-12-24)
	var build := func():
		if not Events.st.offer.is_empty():
			m._toast(tr("Finish choosing your tower first") if Events.st.offer.kind == "tower" else tr("Finish choosing your hero first"))
			_show_offer()
		elif Events.build(kind):
			_show_offer()
	if not offer.is_empty() and offer.kind == kind and not ids.is_empty():
		# a choice left open stays where the build button was, so nothing jumps (Wesley 2026-12-28)
		var ch: Button = m._top_button(["plus"], m.BTN_ON, func(): return tr("Choose"), func(): return false, _show_offer, _dyn)
		ch.set_meta("choose", true)
		head_box.add_child(m._spacer())
		head_box.add_child(ch)
	elif not offer.is_empty() and offer.kind == kind:
		var c := _card(_offer_title(kind), 22)
		var ob: Button = m._button(tr("Choose"), 24)
		m._paint(ob, m.BTN_ON)
		ob.pressed.connect(_show_offer)
		_btn_on(c, ob)
	elif Events.build_cost(kind) >= 0 and (ids.is_empty() or Events.build_cost(kind) == 0.0):
		# the first one, or a free one: a whole row, so the way to start is plain to see
		var c := _card((tr("Build on pad %d (choose 1 of 3)") if kind == "tower" else tr("Hire hero %d (choose 1 of 3)")) % (ids.size() + 1), 22)
		var b: Button = m._button("", 26)
		m._paint(b, m.BTN_GOLD)
		m._side_icon(b, "gold")
		b.pressed.connect(build)
		b.set_meta("build", true)
		_btn_on(c, b)
		_dyn.append(func():
			var cost := Events.build_cost(kind)
			b.text = Game.fmt(cost)
			b.disabled = Events.st.offer.is_empty() and (cost < 0 or float(Events.st.gold) < cost))
	elif Events.build_cost(kind) >= 0:
		var b: Button = m._top_button(["plus", "gold"], m.BTN_GOLD, func(): return Game.fmt(Events.build_cost(kind)),
			func(): return Events.st.offer.is_empty() and (Events.build_cost(kind) < 0 or float(Events.st.gold) < Events.build_cost(kind)), build, _dyn)
		b.set_meta("build", true)
		head_box.add_child(m._spacer())
		head_box.add_child(b)
	var ups := _is_hunt() or not Events.fire_ups().is_empty()
	if ups:
		if ups_style >= 1:
			var t: Label = m._label(tr("Hunt upgrades") if _is_hunt() else tr("Bonfire upgrades"), 24)
			t.add_theme_color_override("font_color", m.GOLD)
			list.add_child(t)
		if _is_hunt():
			_build_hunt_ups()
		else:
			_build_fire_ups()
		var cards: Control = list.get_child(list.get_child_count() - 1)
		if ups_style == 2:   # the fixed upgrades in a warm frame, apart from the units
			var t: Label = list.get_child(list.get_child_count() - 2)
			var fr := PanelContainer.new()
			var sb: StyleBoxFlat = m._box(Color("3a2a1c"), 12, Color("c98a3a"))
			sb.set_content_margin_all(10)
			fr.add_theme_stylebox_override("panel", sb)
			var fv := VBoxContainer.new()
			fv.add_theme_constant_override("separation", 6)
			fr.add_child(fv)
			list.add_child(fr)
			for c in [t, cards]:
				list.remove_child(c)
				fv.add_child(c)
		# the count and Build go down to the list they belong to (Wesley, 2026-12-25)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		if ups_style >= 1:
			var line := ColorRect.new()
			line.color = Color("4a515a")
			line.custom_minimum_size = Vector2(0, 3)
			list.add_child(line)
		list.add_child(row)
		for c in head_box.get_children():
			if c != money_row and not c.is_queued_for_deletion():
				head_box.remove_child(c)
				row.add_child(c)
	for id in ids:
		list.add_child(_unit_row(id, kind))


func _unit_row(uid: String, kind: String) -> Control:
	var d := Events.def_of(uid)
	var b := _level_button(uid, kind, 26, _dyn)
	var row := UnitRow.make(m, d, kind, func(): _unit_popup(d, kind), b)
	_dyn.append(func():
		var lv := Events.level(uid)
		row.show_level(tr("Lv %d") % (lv + 1))
		var buffs := BuffLook.now(Events.sim, uid)
		var items: Array = _no_hunt_range(m._unit_items(_ld(d), BuffLook.applied(_values(d, kind), buffs))).slice(0, UnitRow.STATS)
		var next := {} if Events.level_maxed(uid) else _values(d, kind, lv + 1)
		row.show_stats(m._tiles_of(items, _values(d, kind), next), buffs))
	return row


## Levels a unit up with event gold (hold to buy more), on its row and in its card.
func _level_button(uid: String, kind: String, fs: int, into: Array) -> Button:
	var d := Events.def_of(uid)
	var b: Button = m._button("", fs)
	m._paint(b, m.BTN_GOLD)
	m._side_icon(b, "gold")
	var buy := func() -> bool:
		var before := _row_stats(d, kind)
		if not Events.buy_level(uid):
			return false
		_pop_gain(uid, before, _row_stats(d, kind))
		m._update_dynamic()
		return true
	b.pressed.connect(buy)
	b.button_down.connect(Callable(m, "_on_hold_start").bind(b, buy))
	m.hold_wire(b, buy)
	b.button_up.connect(Callable(m, "_on_hold_end"))
	into.append(func():
		var cost := Events.level_cost(uid)
		# drum / frost with effect and reach at their cap: Max, so no gold goes to nothing
		var maxed := Events.level_maxed(uid)
		b.text = tr("Max") if maxed else Game.fmt(cost)
		b.disabled = maxed or float(Events.st.gold) < cost)
	return b


# ---------- Warlord Hunt ----------

func _is_hunt() -> bool:
	return Events.castle_cfg().has("hunt")


## Over the crater: the clock of this boss under the title, his armour at the bottom.
func _build_hunt_stage() -> void:
	hunt_clock = PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.86), 12, m.GOLD)
	sb.set_content_margin_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	hunt_clock.add_theme_stylebox_override("panel", sb)
	stage.add_child(hunt_clock)
	hunt_clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hunt_clock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hunt_clock.offset_top = view.top + 2.0
	var st: HBoxContainer = m._stat_box("timer", 34, 36)
	st.set_meta("hint", "hunt_clock")
	hunt_time = st.get_child(1)
	hunt_time.custom_minimum_size.x = 66
	hunt_clock.add_child(st)
	armour = HBoxContainer.new()
	armour.add_theme_constant_override("separation", 8)
	stage.add_child(armour)
	armour.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	armour.grow_horizontal = Control.GROW_DIRECTION_BOTH
	armour.grow_vertical = Control.GROW_DIRECTION_BEGIN
	armour.offset_top = -6
	armour.offset_bottom = -6
	for p in HuntBattle.PARTS:
		var tile := Panel.new()
		tile.custom_minimum_size = Vector2(68, 52)
		armour.add_child(tile)
		m._place_icon(tile, "hunt_" + p, Rect2(18, 3, 32, 32))
		var back := ColorRect.new()   # too thin for a ProgressBar with the panel's margins
		back.color = Color("14171b")
		back.position = Vector2(8, 38)
		back.size = Vector2(52, 8)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(back)
		var bar := ColorRect.new()
		bar.color = m.GOLD
		bar.size = back.size
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(bar)
		tile.set_meta("part", p)
		tile.set_meta("bar", bar)
		m._hint_on(tile, "hunt_" + p)


func _update_hunt(s: BattleSim) -> void:
	var h: Dictionary = s.hunt
	var left := int(ceil(float(h.clock)))
	hunt_time.text = "%d:%02d" % [left / 60, left % 60]
	hunt_time.modulate = m.RED.lightened(0.25) if left <= 10 else Color.WHITE
	gate_bar.max_value = maxf(1.0, float(h.boss.maxhp))
	gate_bar.value = float(h.boss.hp)
	hunt_lbl.text = "%s  %s / %s" % [Events.boss_name(s), Game.fmt(maxf(0.0, float(h.boss.hp))), Game.fmt(float(h.boss.maxhp))]
	for tile in armour.get_children():
		var p := str(tile.get_meta("part"))
		var part: Dictionary = h.parts[p]
		var bar: ColorRect = tile.get_meta("bar")
		bar.size.x = 52.0 * clampf(float(part.hp) / float(part.max), 0.0, 1.0)
		tile.modulate.a = 0.45 if HuntBattle.broken(s, p) else 1.0
		var on := str(h.focus) == p
		if not tile.has_meta("on") or bool(tile.get_meta("on")) != on:
			tile.set_meta("on", on)
			tile.add_theme_stylebox_override("panel", m._box(Color("3a2f14"), 10, m.GOLD) if on else m._box(Color(0.05, 0.06, 0.07, 0.86), 10))


## Break, Dodge and Time: bought with event gold like the levels under them (hold to buy).
func _build_hunt_ups() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)
	for u in Events.castle_cfg().hunt.upgrades:
		var uid := str(u.id)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", m._box(m.CARD, 10))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_stretch_ratio = 1.0
		row.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)
		# same card as the bonfire upgrades: name on top, icon left, Lv below-right of it
		var nl: Label = m._label({"break": tr("Break"), "dodge": tr("Dodge"), "time": tr("Time")}[uid], 22)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.resized.connect(_fit_one_line.bind(nl, 22))
		v.add_child(nl)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		v.add_child(h)
		var icon_id: String = "timer" if uid == "time" else "hunt_" + uid
		var icon: TextureRect = m._icon(icon_id, 60)
		h.add_child(icon)
		m._hint_on(p, "hunt_more_time" if uid == "time" else icon_id)
		var lv: Label = _up_level(icon)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", -2)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tv)
		var val: Label = m._label("", 24)
		val.add_theme_color_override("font_color", GREEN)
		tv.add_child(val)
		var b: Button = m._button("", 24)
		b.custom_minimum_size = Vector2(0, 68)
		m._paint(b, m.BTN_GOLD)
		m._side_icon(b, "gold")
		b.set_meta("hunt_up", uid)
		var buy := func() -> bool: return Events.buy_hunt_up(uid)
		b.pressed.connect(buy)
		b.button_down.connect(Callable(m, "_on_hold_start").bind(b, buy))
		m.hold_wire(b, buy)
		b.button_up.connect(Callable(m, "_on_hold_end"))
		v.add_child(b)
		_dyn.append(func():
			lv.text = tr("Lv %d") % Events.hunt_up_level(uid)   # from 0: nothing bought yet (Wesley, 2026-12-25)
			var x := Events.hunt_up_value(uid)
			val.text = {"break": "x%.1f" % x, "dodge": "%d%%" % int(round(x * 100)), "time": "+%d s" % int(x)}[uid]
			var cost := Events.hunt_up_cost(uid)
			b.text = tr("Max") if cost < 0.0 else Game.fmt(cost)
			b.disabled = cost < 0.0 or float(Events.st.gold) < cost)


## Horde Night: the bonfire upgrades as small cards above the heroes and towers, two in a row,
## like the Hunt's upgrades.
static var ups_style := 2   # 0 plain, 1 titles + line, 2 framed upgrades (Wesley picked 2, 2026-12-25)
static var fire_cols := 4   # cards per row (shots try 2 and 4 for Wesley to pick)


func _build_fire_ups() -> void:
	var grid := GridContainer.new()
	grid.columns = fire_cols
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for u in Events.fire_ups():
		var id: String = u.id
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", m._box(m.CARD, 10))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		p.add_child(v)
		# the name on top, across the card, so it stays on one line (Wesley, 2026-12-24)
		var nl: Label = m._label(_fire_name(id), 19)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nl.resized.connect(_fit_one_line.bind(nl, 19))   # long names (pt "Tochas mais rápidas") get a smaller font
		v.add_child(nl)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		v.add_child(h)
		var icon_id: String = {"fire_reach": "up_reach", "fire_torches": "up_torches", "fire_speed": "up_torchfast", "fire_flame": "up_flame"}[id]
		var icon: TextureRect = m._icon(icon_id, 60)
		var iv := VBoxContainer.new()   # Lv below the picture, so it does not cover the ruler or the sword
		iv.add_theme_constant_override("separation", -4)
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(iv)
		iv.add_child(icon)
		m._hint_on(p, icon_id)
		var lv: Label = m._outlined(m._label("", 19))
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		iv.add_child(lv)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", -2)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tv)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vals: Array = []
		for st in _fire_stats(id):   # torches: how many, and their burn with a small sword
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_END
			row.add_theme_constant_override("separation", 3)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tv.add_child(row)
			if not vals.is_empty():
				row.add_child(m._icon(st[0], 20))
			var val: Label = m._label("", 24 if vals.is_empty() else 21)
			val.add_theme_color_override("font_color", GREEN)
			row.add_child(val)
			vals.append(val)
		var b: Button = m._button("", 24)
		b.custom_minimum_size = Vector2(0, 68)
		m._paint(b, m.BTN_GOLD)
		m._side_icon(b, "gold")
		b.set_meta("fire_up", id)
		var buy := func() -> bool: return Events.buy_fire(id)
		b.pressed.connect(buy)
		b.button_down.connect(Callable(m, "_on_hold_start").bind(b, buy))
		m.hold_wire(b, buy)
		b.button_up.connect(Callable(m, "_on_hold_end"))
		v.add_child(b)
		_dyn.append(func():
			lv.text = tr("Lv %d") % Events.level(id)   # from 0, like the Hunt's
			var got := _fire_stats(id)
			for i in vals.size():
				vals[i].text = str(got[i][1]).split("  ")[0]
			var maxed := Events.fire_maxed(id)
			var cost := Events.fire_cost(id)
			b.text = tr("Max") if maxed else Game.fmt(cost)
			b.disabled = maxed or float(Events.st.gold) < cost)


## Lv of an event upgrade card: below and right of its icon, so it covers no part of it (Wesley, 2026-12-25).
## lv_pos picks how far right and down from the icon's corner; Wesley picked 0, on the corner (2026-12-25).
static var lv_pos := 0
const LV_POS := [Vector2(12, 6), Vector2(6, 2), Vector2(0, -3)]


func _up_level(icon: Control) -> Label:
	var l: Label = m._corner_level(icon, 19)
	l.offset_right = LV_POS[lv_pos].x
	l.offset_bottom = LV_POS[lv_pos].y
	return l


## The largest font size, from `fs` down to 14, at which the label's text fits its width.
func _fit_one_line(l: Label, fs: int) -> void:
	var f: Font = l.get_theme_font("font")
	var w := l.size.x - 4.0
	if f == null or w <= 0.0:
		return
	l.custom_minimum_size.y = f.get_height(fs)   # as tall with a smaller font, so cards side by side stay in line
	var k := fs
	while k > 14 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > w:
		k -= 1
	if l.get_theme_font_size("font_size") != k:
		l.add_theme_font_size_override("font_size", k)


func _offer_title(kind: String) -> String:
	if kind == "tower":
		return tr("Choose a tower for the new pad")
	if _is_hunt():
		return tr("Choose a hero for the hunt")
	return tr("Choose a hero for the camp") if not Events.fire_ups().is_empty() else tr("Choose a hero for the gate")


## The 1-of-3 choice for a new pad or hero spot, as cards side by side (main.gd's popup).
func _show_offer() -> void:
	if picker != null and is_instance_valid(picker):
		picker.queue_free()
	var offer: Dictionary = Events.st.get("offer", {})
	if offer.is_empty():
		return
	var kind: String = offer.kind
	var opts: Array = []
	for id in offer.ids:
		var d := Events.def_of(id)
		var oid: String = id
		var after := func(): Events.pick_offer(oid)
		if kind == "tower":
			after = func(): _pad_popup(oid)
		opts.append([d, kind == "tower", kind == "hero", _choice_stats(d, kind), after])
	m._choice_cards(_offer_title(kind), tr("Pick one. It starts at Lv %d.") % (Events.head_start() + 1), opts)


## After choosing a tower: the free wall spots glow on the castle and a tap near one puts the tower
## there (Wesley, 2026-12-24: tap the place itself, no list). Back returns to the 1-of-3 choice.
func _pad_popup(id: String) -> void:
	if not is_inside_tree():
		return
	var d := Events.def_of(id)
	var pads: Array = Events.castle_cfg().pads   # each mode may have its own spots (rocks, camp)
	var free := Events.free_pads()
	var spots: Array = []
	for i in free:
		spots.append(Vector2(float(pads[i][0]), float(pads[i][1])))
	if spots.is_empty():
		return
	m._close_popup()
	picker = SpotPicker.open(stage, m, view, spots, free, tr("Tap where %s goes.") % tr(d.name),
		func(pad): Events.pick_offer(id, int(pad)),
		func(): _show_offer())


## Level, then the three stats of the unit's row (main._unit_items), at its event level.
func _row_stats(d: Dictionary, kind: String) -> Array:
	return [["levelup", str(Events.level(str(d.id)) + 1)]] + _no_hunt_range(m._unit_items(_ld(d), _values(d, kind))).slice(0, UnitRow.STATS)


## In the Warlord Hunt every tower and hero reaches the boss: no range stat anywhere (Wesley, 2026-12-25).
func _no_hunt_range(items: Array) -> Array:
	return items.filter(func(it): return it[0] != "range") if Events.is_hunt() else items


## Its numbers by icon (main._values) at an event level (-1: the current one).
func _values(d: Dictionary, kind: String, lv := -1) -> Dictionary:
	var ld := _ld(d, lv)
	return m._values(ld, _damage(d, kind, lv), 0.0 if kind == "tower" else float(d.hp) * _mult(d, kind, lv), _shots(d, ld), -1.0)


## Damage per hit at an event level (-1: the current one).
func _damage(d: Dictionary, kind: String, lv := -1) -> float:
	return float(d.atk) * _mult(d, kind, lv) * float(_ld(d, lv).dmg_k)


## The unit's numbers at an event level (BattleSim.leveled), a tower with what its star passives give
## there; -1: the current one.
func _ld(d: Dictionary, lv := -1) -> Dictionary:
	var ld := BattleSim.leveled(Game.B, d, lv if lv >= 0 else Events.level(str(d.id)), Events.is_hunt())
	return ld if d.has("hp") else TowerPowers.starred(Game.B, ld, Game.stars(d), Events.is_hunt(), float(Events.castle_cfg().stars.passive))


## Attacks per second in the event, the same on the row and in the pop-up: arrows and bullets fire
## faster in the castle (events.castle.shot_haste).
func _shots(d: Dictionary, ld: Dictionary) -> float:
	var haste := float(Events.castle_cfg().get("shot_haste", 1.0)) if BattleSim.single_shot(d) else 1.0
	return haste / float(ld.cd)


func _mult(d: Dictionary, kind: String, lv := -1) -> float:
	var c := Events.castle_cfg()
	var mult := BattleSim.castle_mult(c, lv if lv >= 0 else Events.level(str(d.id)))
	if kind == "tower":
		return mult * float(c.tower_atk) * (1.0 + Events.up_value("walls") + Events.veteran_bonus())
	return mult * (1.0 + Events.up_value("heroes") + Events.veteran_bonus())


## Tap a tower or hero: its numbers with the next level's gains, and the level button.
func _unit_popup(d: Dictionary, kind: String) -> void:
	var uid := str(d.id)
	var lv_l: Label = m._label("", 30)
	var starry := Game.stars(d) > 0
	var v: VBoxContainer = m._unit_card(d, kind, m._tier_look(d), [m.star_line(d), lv_l] if starry else [lv_l])
	var tiles := StatTiles.make(m, d, kind != "tower")
	v.add_child(tiles)
	m._pop_dyn.append(func():
		var lv := Events.level(uid)
		lv_l.text = tr("Lv %d") % (lv + 1)
		var now := _values(d, kind)
		var buffs: Dictionary = m._tile_buffs(BuffLook.now(Events.sim, uid), now)
		var items: Array = _no_hunt_range(m._unit_items(_ld(d), BuffLook.applied(now, buffs)))
		if kind != "tower":
			items.append(["movespeed", Game.num(float(d.get("speed", 0.0)), 1)])
		if now.area <= 0.0 and now.chain <= 0.0 and now.damage > 0.0 and items.size() % 3 > 0:
			items.append(["single", "1"])   # one target per hit, in the place left over
		tiles.show_items(m._tiles_of(items, now, {} if Events.level_maxed(uid) else _values(d, kind, lv + 1)), buffs))
	if starry:
		m.look.note(v, tr("Its stars and abilities work here too, with less strength than in the main game."))
	if Events.st.pads.has(uid) or Events.st.heroes.has(uid):
		var b := _level_button(uid, kind, 32, m._pop_dyn)
		b.custom_minimum_size = Vector2(0, 84)
		v.add_child(b)
	m._update_dynamic()


## The three numbers of a choice card, per hit like in the lists (picture approved by Wesley, 2026-12-27):
## tower = damage (or its help), attack speed, range; hero = damage, attack speed, life, or help, life, damage.
func _choice_stats(d: Dictionary, kind: String) -> Array:
	var by := {}
	for it in _no_hunt_range(m._unit_items(_ld(d), _values(d, kind))):
		by[it[0]] = it
	var help := ["heal", "haste", "slow", "guard"].filter(func(k): return by.has(k)).slice(0, 1)
	var want: Array
	if kind == "tower":
		want = (["damage"] if help.is_empty() else help) + ["attackspeed", "range"]
	else:
		want = ["damage", "attackspeed", "life"] if help.is_empty() else help + ["life", "damage"]
	return want.filter(func(k): return by.has(k)).map(func(k): return by[k])


## The Prestige banner, then the Crest upgrades as cards, three in a row (picked by Wesley, 2026-12-24).
func _build_rebuild() -> void:
	_dyn.append(UpCard.banner(m, list, {"icon": "coin_again", "pay": "coin", "gain": Events.rebuild_gain, "x": func(): return roundi(Events.offer_x("crest_x")),
		"text": func(): return I18n.coin_tr("Start the event over and get Crests."),
		"go": func(): m.prestige_ui.open_event(func():
			_toast(tr("Prestige! Back to Level 1"))
			refresh())}))
	_head(I18n.coin_tr("Crest upgrades (kept until the event ends)"))
	var g3: GridContainer = m.look.grid(list, 3)
	for u in Events.cfg().castle.upgrades:
		_up_card(g3, str(u.id))


const UP_LOOK := {"walls": "gold", "heroes": "lux", "chest": "supreme", "gate": "red", "start": "steel", "away": "teal"}

## One Crest upgrade: picture on light rays with its level, name, what it gives now and (green) the next step.
func _up_card(g: GridContainer, id: String) -> void:
	_dyn.append(UpCard.make(m, g, {"id": id, "place": "ev_hunt" if id == "gate" and _is_hunt() else "ev_fire" if _is_camp_gate(id) else "ev_" + id, "look": UP_LOOK.get(id, "steel"), "name": _up_name(id), "pay": "coin",
		"icon": "timer" if id == "away" else "up_hunt" if id == "gate" and _is_hunt() else "up_fire" if _is_camp_gate(id) else "up_start_ev" if id == "start" else "up_" + id,
		"stats": _up_stats.bind(id), "level": Events.up_level.bind(id), "top": int(Events.up_def(id).get("max", 0)),
		"cost": Events.up_cost.bind(id), "money": func(): return int(Events.st.keystones), "buy": Events.buy_up.bind(id)}))


## A row of an upgrade list: picture, name over its numbers, buy button. [name label, stats box, button]
func _up_row(icon: String, pay: String, col: Color) -> Array:
	var h: HBoxContainer = _card("", 22).get_child(0)
	var name_l: Label = h.get_child(0)
	var ic: TextureRect = m._icon(icon, 64)
	h.add_child(ic)
	h.move_child(ic, 0)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.remove_child(name_l)
	h.add_child(v)
	v.add_child(name_l)
	var stats := VBoxContainer.new()
	v.add_child(stats)
	var b: Button = m._button("", 22)
	m._paint(b, col)
	m._side_icon(b, pay)
	_btn_on(h.get_parent(), b)
	return [name_l, stats, b]


## Horde Night: the bonfire's upgrades, for event gold like tower levels (hold to buy more).
func _build_fire() -> void:
	for u in Events.fire_ups():
		var id: String = u.id
		var row := _up_row({"fire_reach": "up_reach", "fire_torches": "up_torches", "fire_speed": "up_torchfast", "fire_flame": "up_flame"}[id], "gold", m.BTN_GOLD)
		var name_l: Label = row[0]
		var stats: VBoxContainer = row[1]
		var b: Button = row[2]
		var buy := func() -> bool: return Events.buy_fire(id)
		b.pressed.connect(buy)
		b.button_down.connect(Callable(m, "_on_hold_start").bind(b, buy))
		m.hold_wire(b, buy)
		b.button_up.connect(Callable(m, "_on_hold_end"))
		_dyn.append(func():
			var maxed := Events.fire_maxed(id)
			var cost := Events.fire_cost(id)
			name_l.text = _fire_name(id) + "   " + tr("Lv %d") % Events.level(id)
			m._fill_stats(stats, _fire_stats(id), 22)
			b.text = tr("Max") if maxed else Game.fmt(cost)
			b.disabled = maxed or float(Events.st.gold) < cost)


func _fire_name(id: String) -> String:
	match id:
		"fire_reach":
			return tr("Bonfire reach")
		"fire_torches":
			return tr("More torches")
		"fire_speed":
			return tr("Faster torches")
	return tr("Great Flame")


## What a bonfire upgrade gives now, and the next step: [[stat icon, text]].
func _fire_stats(id: String) -> Array:
	var c := Events.castle_cfg()
	var now := Camp.value(c, id, Events.level(id))
	var more := Camp.value(c, id, Events.level(id) + 1) - now
	var end := Events.fire_maxed(id)
	match id:
		"fire_reach":
			return [["range", "%.1f" % now + ("" if end else "  (+%.2f)" % more)]]
		"fire_torches":
			var hot := Camp.value(c, "burn", Events.level(id)) * (1.0 + Events.up_value("walls") + Events.veteran_bonus())
			return [["up_torches", "%d" % int(now) + ("  (+%d)" % int(more) if more > 0.0 else "")], ["damage", _per_s(hot)]]
		"fire_speed":
			return [["timer", "%.1f s" % now + ("" if end else "  (%.1f)" % more)]]
	var k := 1.0 + Events.up_value("walls") + Events.veteran_bonus()
	return [["damage", Game.fmt(now * k) + "  (+%s)" % Game.fmt(more * k)]]


func _per_s(x: float) -> String:
	return ("%.1f/s" % x) if x < 100.0 else Game.fmt(x) + "/s"


## The Crest upgrade of the gate's life is the bonfire's life at the camp.
func _is_camp_gate(id: String) -> bool:
	return id == "gate" and not Events.fire_ups().is_empty()


func _up_name(id: String) -> String:
	match id:
		"walls":
			return tr("Strong towers")
		"heroes":
			return tr("Hero training")
		"chest":
			return tr("War chest")
		"gate":
			if _is_hunt():
				return tr("Longer hunt")
			return tr("Dry wood") if _is_camp_gate(id) else tr("Iron gate")
		"start":
			return tr("Head start")
		"away":
			return tr("Offline time")
	return id


## What an upgrade gives at its level now, and the next step: [[stat icon, text]].
func _up_stats(id: String) -> Array:
	var step := Events.up_next(id)
	var now := Events.up_value(id)
	if id == "start":
		return [["levelup", "+%d  (+%d)" % [int(now), int(step)]]]
	if id == "away":
		return [["timer", tr("%d h") % int(Events.away_cap_h()) + "  (+%d)" % int(step)]]
	if id == "gate" and _is_hunt():
		var more := float(Events.castle_cfg().hunt.gate_time)
		return [["timer", "+%d%%" % int(round(more * Events.up_level(id) * 100)) + "  (+%d%%)" % int(round(more * 100))]]
	var pct := "+%d%%" % int(round(now * 100)) + "  (+%d%%)" % int(round(step * 100))
	match id:
		"walls":
			return [["damage", pct]]
		"heroes":
			return [["damage", pct], ["life", pct]]
		"chest":
			return [["gold", pct]]
		"gate":
			return [["campfire" if _is_camp_gate(id) else "base", pct]]
	return []


func _up_text(id: String) -> String:
	var step := float(Events.up_def(id).step)
	match id:
		"walls":
			return tr("Stronger walls: +%d%% tower damage") % int(round(step * 100))
		"heroes":
			return tr("Hero training: +%d%% hero damage and life") % int(round(step * 100))
		"chest":
			return tr("War chest: +%d%% event gold") % int(round(step * 100))
		"gate":
			return tr("Iron gate: +%d%% gate health") % int(round(step * 100))
		"start":
			return tr("Head start: Prestige with +%d levels on every tower and hero") % int(step)
		"away":
			return tr("Offline time: +%d hours of event gold while you are away") % int(step)
	return id


## Card, picture box and head of the pop-up of each offer; names and pictures are the event's own
## (approved by Wesley, 2026-12-24).
const OFFER_LOOK := {
	"ev_x2g": [Color("2d5f8f"), Color("3f83c0"), "gold"],
	"ev_x2": [Color("8a3f35"), Color("b85a4b"), "crest"],
	"ev_x3": [Color("5f479c"), Color("33235f"), "lux"],
	"ev_x5": [Color("7a5313"), Color("b98120"), "supreme"],
}


func _offer_name(it: Dictionary) -> String:
	return tr(str(it.names[Events.st.get("type", "siege")]))


func _offer_icon(it: Dictionary) -> String:
	return "offer_%s%d" % [Events.st.get("type", "siege"), OFFER_LOOK.keys().find(it.id) + 1]


func _offer_text(id: String) -> String:
	match id:
		"ev_x2g":
			return _by_event(tr("All gold of the siege doubled."), tr("All gold of the hunt doubled."), tr("All gold of the night doubled."))
		"ev_x2":
			return I18n.coin_tr("Crests, Sigils and gold doubled.")
		"ev_x3":
			return I18n.coin_tr("Crests, Sigils and gold tripled.")
		"ev_x5":
			return I18n.coin_tr("Crests, Sigils and gold x5, and a crown in the ranking.")
	return ""


func _by_event(siege: String, hunt: String, horde: String) -> String:
	return {"hunt": hunt, "horde": horde}.get(Events.st.get("type", ""), siege)


## What an offer gives, most important first (Wesley, 2026-12-23): Sigils, Crests, gold, diamonds.
func _offer_items(it: Dictionary, with_gems := true) -> Array:
	var a: Array = []
	for k in [["sigil", "sigil_x", tr("Sigils"), tr("The Sigils you win in this event count x%d.")],
			["coin", "crest_x", I18n.coin_tr("Crests"), I18n.coin_tr("Each Prestige in this event gives x%d Crests.")],
			["gold", "gold_x", tr("Event gold"), tr("All the gold of this event counts x%d.")]]:
		if it.has(k[1]):
			var x := int(it[k[1]])
			a.append([k[0], "x%d" % x, ["%s x%d" % [k[2], x], k[3] % x]])
	if with_gems and int(it.get("diamonds", 0)) > 0:
		a.append(["diamond", "+" + Game.grouped(int(it.diamonds))])
	return a


## The offer's picture with its multiplier in the corner.
func _offer_pic(it: Dictionary) -> Control:
	var p: Panel = m.look.pic_box(OFFER_LOOK[it.id][1])
	m._place_icon(p, _offer_icon(it), Rect2(8, 22, 78, 78))
	var x: Label = m._outlined(m._label("x%d" % int(it.gold_x), 30))
	x.remove_theme_font_override("font")
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	x.position = Vector2(20, 0)
	x.size = Vector2(78, 34)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(x)
	return p


## An offer the player has, in the texts about the discount: "x3", or "gold x2" for the gold-only one.
func _offer_mult(it: Dictionary) -> String:
	return "x%d" % int(it.gold_x) if it.has("crest_x") else tr("gold x%d") % int(it.gold_x)


## Why a bigger offer costs less now (Wesley, 2026-12-27). Never shows how much was spent so far.
func _discount_box(v: VBoxContainer, it: Dictionary, own: Dictionary) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", m._box(Color("202a20"), 12, Color("8fc673")))
	v.add_child(p)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	p.add_child(bv)
	var why: Label = m._label(tr("You already have the %s in this event, so the %s costs less.") % [_offer_mult(own), _offer_mult(it)], 25)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.add_theme_color_override("font_color", Color("bfe6a5"))
	bv.add_child(why)
	var line := ColorRect.new()
	line.color = Color("46583d")
	line.custom_minimum_size.y = 2
	bv.add_child(line)
	var off := Game.local_value(float(it.usd)) - Game.local_value(Events.price(it))
	for r in [[tr("Price of the %s") % _offer_mult(it), Game.local_price(float(it.usd)), Color.WHITE],
			[tr("Discount for having the %s") % _offer_mult(own), "-" + Game.money_text(off), Color("a9dc8c")]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var l: Label = m._label(r[0], 25)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		h.add_child(m.look.number(r[1], 25))
		for c in h.get_children():
			c.add_theme_color_override("font_color", r[2])
		bv.add_child(h)


## shown = the price on the button: a promotion that ended meanwhile never charges more than that.
func _bought_offer(it: Dictionary, shown := -1.0) -> void:
	m._close_popup()
	if shown >= 0.0 and Events.price(it) > shown + 0.001:
		_toast(tr("This offer has ended."))
		refresh()
		return
	var gold := Events.skip_gold(it) if it.has("skip_h") else 0.0
	m.thanks.hold_x = it.has("gold_x")   # before buying: the counters redraw at once
	if Events.buy(it):
		refresh()
		m.thanks.event_item(self, it, gold)
	else:
		m.thanks.hold_x = false


## An offer on its own card, before paying. With a smaller offer already bought it shows what
## changes, the discount, and that they do not add up (Wesley, 2026-12-23 and 2026-12-27).
func _offer_card(it: Dictionary) -> void:
	var face: String = OFFER_LOOK[it.id][2]
	var own := Events.top_offer()
	var cheaper := not Events.upgrade_from(it).is_empty()
	var promo := Events.promo(it)
	var under: Array = [m.look.once_tag(), m.look.timer(Events.promo_left.bind(it), "ends_promo")] if promo else []
	if cheaper:
		var off: PanelContainer = m.look.sale_tag(Events.price(it), float(it.usd), 34)
		off.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		under = [off]
	var v: VBoxContainer = m.look.popup(_offer_name(it), face, _offer_icon(it), {"x": "x%d" % int(it.gold_x), "h": 252.0 if face == "supreme" else 226.0,
			"under": under})
	if own.is_empty():
		m.look.tiles(v, _offer_items(it))
		m.look.note(v, _offer_text(str(it.id)))
	else:
		var gems := [["diamond", "+" + Game.grouped(int(it.diamonds))]]
		for r in [[tr("Now"), _offer_items(own, false)], [tr("After"), _offer_items(it, false)], [tr("You get"), gems]]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			var l: Label = m._label(r[0], 25)
			l.custom_minimum_size.x = 110
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
			row.add_child(m.look.chips(r[1], 27))
			v.add_child(row)
		v.get_child(v.get_child_count() - 3).modulate.a = 0.6
		if cheaper:
			_discount_box(v, it, own)
		m.look.note(v, tr("The %s takes the place of the %s. They do not add up.") % [_offer_mult(it), _offer_mult(own)])
	if promo:
		m._pop_dyn.append(func():
			if not Events.promo(it):
				m._close_popup.call_deferred()
				refresh.call_deferred())
		var when: Label = m.look.note(v, _promo_when(it))
		when.modulate = Color.WHITE
		when.add_theme_color_override("font_color", Color("a9dc8c"))
		var was := HBoxContainer.new()
		was.alignment = BoxContainer.ALIGNMENT_CENTER
		was.add_theme_constant_override("separation", 14)
		was.add_child(m.look.old_price(float(it.usd), 34))
		was.add_child(m.look.sale_tag(Events.price(it), float(it.usd), 30))
		v.add_child(was)
	m.look.pay_buttons(v, tr("Not now"), Events.price(it), _bought_offer.bind(it, Events.price(it)))


func _promo_when(it: Dictionary) -> String:
	return tr("Only in the first %d hours of the event.") % int(it.first_hours)


## Under a promotion's text in the shop: when it is on sale, once per player, and the time left.
func _promo_lines(it: Dictionary) -> VBoxContainer:
	var v := VBoxContainer.new()
	var l: Label = m._label(_promo_when(it), 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color("a9dc8c"))
	v.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	h.add_child(m.look.once_tag())
	var time: HBoxContainer = m._stat_box("timer", 24, 30)
	time.set_meta("hint", "ends_promo")
	h.add_child(time)
	var tick := func(): time.get_child(1).text = m._days_clock(Events.promo_left(it))
	tick.call()
	_dyn.append(tick)
	return v


func _shop_offer_row(it: Dictionary) -> void:
	var shown := Events.price(it)
	var b: Button = m.look.money_button(shown, 26)
	b.pressed.connect(func():
		if Events.top_offer().is_empty():
			_bought_offer(it, shown)
		else:
			_offer_card(it))
	var o := {"badge": "crown", "rim": m.GOLD} if it.get("crown", false) else {}
	if Events.promo(it):
		o = {"tag": m.look.sale_tag(Events.price(it), float(it.usd)), "under": _promo_lines(it), "was": float(it.usd), "rim": Color("ff6a55")}
	var own := Events.upgrade_from(it)
	if not own.is_empty():
		var why: Label = m._label(tr("Discount for having the %s") % _offer_mult(own), 22)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.add_theme_color_override("font_color", Color("bfe6a5"))
		o = {"tag": m.look.sale_tag(Events.price(it), float(it.usd)), "under": why, "was": float(it.usd), "rim": m.GOLD}
	list.add_child(m.look.card(OFFER_LOOK[it.id][0], _offer_pic(it), _offer_name(it), _offer_text(str(it.id)), _offer_items(it), b, o))


## A small shop card: big line (icon and text), a dim line under it, the button. words: its label
## [name, meaning], for a tap anywhere but the button. Returns the dim line's label.
func _shop_tile(grid: GridContainer, big: Array, small_icon: String, words: Array, b: Button) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", m._box(m.CARD, 12))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(m._icon(big[0], 48))
	var t: Label = m._label(big[1], 32)
	t.remove_theme_font_override("font")
	h.add_child(t)
	m._hint_on(p, big[0], words)
	var s: HBoxContainer = m._stat_box(small_icon, 22, 28)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a tap is for the card's own label
	s.remove_meta("hint")
	s.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(s)
	b.custom_minimum_size = Vector2(0, 68)
	v.add_child(b)
	return s.get_child(1)


## The offer the player has: a golden bar with its xN, in view until the event ends.
func _own_offer(it: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Glow.box(13, 10.0, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	h.add_child(m._icon(_offer_icon(it), 70))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	for t in [[_offer_name(it), 28, Color.WHITE], [_offer_text(str(it.id)), 21, Color("e2cf9a")]]:
		var l: Label = m._label(t[0], t[1])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.modulate = t[2]
		v.add_child(l)
	h.add_child(Glow.x_label(m, int(it.gold_x), 56))
	var tag := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(GREEN, 8)
	sb.set_content_margin_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	tag.add_theme_stylebox_override("panel", sb)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tl: Label = m._label(tr("Active"), 22)
	tl.add_theme_color_override("font_color", Color("14110a"))
	tag.add_child(tl)
	h.add_child(tag)
	Glow.light(p, 13.0, -1.0, 0.35)
	return p


## Shop: the multiplier offers, the time skips (from events.skip_level on), the diamond boosts.
func _build_shop() -> void:
	var items := Events.shop_items()
	var offers := items.filter(func(it): return it.has("gold_x") and Events.can_buy(it, false))
	var own := Events.top_offer()
	m.look.title(list, tr("Event offers"))
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 12)
	list.add_child(line)
	if not own.is_empty():
		list.add_child(_own_offer(own))
	if not offers.is_empty():
		line.add_child(m._label(tr("Not cumulative: only the highest one counts."), 22))
	for it in offers:
		_shop_offer_row(it)
	for it in items.filter(Events.promo):   # the promotion ends: normal price, the gold offer is back
		_dyn.append(func():
			if not Events.promo(it):
				refresh.call_deferred())

	var open := Events.skips_open()
	if open:
		m.look.title(list, _by_event(tr("Fast-forward the siege"), tr("Fast-forward the hunt"), tr("Fast-forward the night")))
		var g: GridContainer = m.look.grid(list, 3)
		for it in items.filter(func(x): return x.has("skip_h")):
			var h := int(it.skip_h)
			var b: Button = m.look.money_button(float(it.usd), 25)
			var long: String = tr("%d h") % h if h < 48 else tr("%d d") % (h / 24)
			var gold := _shop_tile(g, ["timeskip", long], "gold", [tr("Skip %s") % long, tr("Get the gold of %s of the event at once.") % long], b)
			b.pressed.connect(_bought_offer.bind(it))
			_dyn.append(func(): gold.text = "+" + Game.fmt(Events.skip_gold(it)))
	_dyn.append(func():
		if Events.skips_open() != open:
			refresh.call_deferred())

	m.look.title(list, _by_event(tr("Drums of the siege"), tr("Fury of the hunt"), tr("Fire of the night")))
	var bg_: GridContainer = m.look.grid(list, 2)
	for it in items.filter(func(x): return x.has("boost_x") or x.has("drums_s")):
		var ad: bool = it.get("ad", false)
		var drums: bool = it.has("drums_s")
		var b: Button = m._cost_button(tr("Watch ad"), "", 0, m.BTN_AD, false) if ad else m._button("", 26)
		if not ad:
			m._paint(b, m.BTN_GEM)
		# icon and text side by side in the middle
		var in_b: HBoxContainer = b.get_child(0) if ad else m._button_row(b)
		in_b.add_child(m._icon("watchad" if ad else "diamond", 40))
		if ad:
			in_b.move_child(in_b.get_child(in_b.get_child_count() - 1), 0)
		else:
			var n: Label = m._label(str(int(it.cost_diamonds)), 28)
			n.add_theme_color_override("font_color", Color("14110a"))
			in_b.add_child(n)
		var x := int(Events.cfg().drums_mult) if drums else int(it.boost_x)
		var secs := int(it.drums_s if drums else it.boost_s)
		var time := _shop_tile(bg_, ["attackspeed" if drums else "gold", "x%d" % x], "timer",
			[tr("Speed x%d") % x, tr("The event battle runs x%d as fast for the time shown.") % x] if drums
			else ["%s x%d" % [tr("Battle gold"), x], tr("Gold from the event battles counts x%d for the time shown.") % x], b)
		b.pressed.connect(func():
			if Events.drums_full(it):
				_toast(tr("Boost is already at the maximum"))
			elif ad:
				if Events.can_buy(it):
					Ads.show_rewarded("event_speed", func(ok: bool):
						if ok and Events.buy(it):
							_toast(tr("x2 speed on")))
			elif m.need_gems(int(it.cost_diamonds)):
				pass  # the main shop is open now
			elif Events.buy(it):
				_toast(tr("Bought")))
		_dyn.append(func():
			var left: float = Events.drums_left() if drums else Events.boost_left(x)
			var length: String = tr("%d h") % (secs / 3600) if secs >= 3600 else tr("%d min") % (secs / 60)
			# running: the clock, in green; the ad shows how many are left today
			time.text = m._days_clock(left) if left > 0.0 and not ad else length + ("  %d/%d" % [Events.ads_left(it), int(it.day_limit)] if ad else "")
			time.modulate = GREEN if left > 0.0 and not ad else Color.WHITE
			var full := Events.drums_full(it)   # stays tappable to say why
			b.disabled = not full and not Events.can_buy(it, false)
			m._dim_poor(b, int(it.get("cost_diamonds", 0)))
			if full:
				b.modulate = Color(1, 1, 1, 0.5))
	_note(tr("Event items are gone when the event ends. Fixed contents, no random boxes."))


## Ranking tab: the live leaderboard right in the tab (no popup). The prizes button and the player's
## place stay above the list. The first place is large, second and third side by side under it
## (picked by Wesley, 2026-12-24), and it opens with the player's own row in the middle.
func _build_ranking() -> void:
	var st: Dictionary = Events.st
	var pz: Button = m._button("", 20)
	pz.custom_minimum_size = Vector2(72, 72)
	m._paint(pz, m.BTN_GLORY)
	m._place_icon(pz, "ranking", Rect2(10, 8, 52, 52))  # the medal: what each place wins
	pz.pressed.connect(_prizes_popup)
	rank_box.add_child(pz)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", -4)
	rank_box.add_child(tv)
	var place: Label = m._label(tr("Ranking"), 32)
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(place)
	var live: Label = m._label("", 20)
	live.modulate = m.DIM
	live.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(live)
	if Events.playing():
		if st.get("test", false):
			_note(tr("Test event: made-up players on this phone only, no prizes."))
		var edge := MarginContainer.new()   # room for the glow around the player's own row
		for k in ["left", "right", "top"]:
			edge.add_theme_constant_override("margin_" + k, 6)
		list.add_child(edge)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 8)
		edge.add_child(rows)
		var first := VBoxContainer.new()
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 8)
		var rest := VBoxContainer.new()
		rest.add_theme_constant_override("separation", 8)
		for c in [first, pair, rest]:
			rows.add_child(c)
		# where place k (from 0) goes: [its box, its index there]
		var seat := func(k: int) -> Array:
			return [first, 0] if k == 0 else ([pair, k - 1] if k < 3 else [rest, k - 3])
		var shown := []   # one key per row, so a live change redraws only the rows it touches
		var empty := [null]
		var fill := func():
			live.text = tr("Live · %s · ends in %s") % [Events.type_name(str(Events.st.get("type", ""))), m._days_clock(maxf(0.0, float(Events.st.get("play_end", 0)) - Events.now()))]
			var b: Array = Events.board
			place.text = tr("Your place: #%d of %d") % [Events.my_rank, b.size()] if _my_row() >= 0 else tr("Ranking")
			if empty[0] != null and not b.is_empty():
				empty[0].queue_free()
				empty[0] = null
			elif empty[0] == null and b.is_empty() and not st.get("test", false):
				empty[0] = m._label(tr("Joining a room...") if Events.online else tr("Ranking needs an internet connection."), 24)
				empty[0].modulate = m.DIM
				list.add_child(empty[0])
				list.move_child(empty[0], edge.get_index())
			while shown.size() > b.size():
				shown.pop_back()
				var from: Array = seat.call(shown.size())
				var gone: Node = from[0].get_child(from[1])
				from[0].remove_child(gone)
				gone.queue_free()
			for k in b.size():
				var key := str([b[k].n, b[k].s, b[k].me, b[k].get("crown", false), _own_x() if b[k].me else 1])
				if k < shown.size() and shown[k] == key:
					continue
				var row := _rank_row(k, b[k])
				row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				m._let_touches_scroll(row)
				var at: Array = seat.call(k)
				at[0].add_child(row)
				if k < shown.size():
					var old: Node = at[0].get_child(at[1])
					at[0].remove_child(old)
					old.queue_free()
					at[0].move_child(row, at[1])
					shown[k] = key
				else:
					shown.append(key)
			pair.visible = b.size() > 1
			rest.visible = b.size() > 3
			var mine := _my_row()
			if _find_me and mine >= 0:
				_find_me = false
				var my_seat: Array = seat.call(mine)
				_scroll_to_me(my_seat[0].get_child(my_seat[1]), mine)
		fill.call()
		_dyn.append(fill)
	_build_results()


func _my_row() -> int:
	for k in Events.board.size():
		if Events.board[k].me:
			return k
	return -1


## The list opens on the player's own row, in the middle. For the top 3 it stays at the top.
func _scroll_to_me(row: Control, k: int) -> void:
	for i in 2:   # the new rows need their places first
		await get_tree().process_frame
	if not is_instance_valid(row) or not row.is_inside_tree() or tab != "ranking":
		return
	var y := row.global_position.y - list.global_position.y
	# a top card: from the top of the list, moved only as far as a short screen needs to show it whole
	var to := y + row.size.y + 8.0 - scroll.size.y if k < 3 else y + (row.size.y - scroll.size.y) / 2.0
	scroll.scroll_vertical = int(maxf(0.0, to))


const ME := Color("7fe05a")   # green around the player's own row (Wesley, 2026-12-24)
const CUPS := preload("res://art/trophies.png")   # 512 px cells: 1st, 2nd, 3rd, the rest
const TOP_LOOKS := ["supreme", "silver", "copper"]   # ShopLook.COLORS


func _rank_row(k: int, e: Dictionary) -> Control:
	return _top_card(k, e) if k < 3 else _plain_row(k, e)


func _mark_me(sb: StyleBoxFlat) -> void:
	sb.set_border_width_all(4)
	sb.border_color = ME
	sb.shadow_color = Color(ME, 0.35)
	sb.shadow_size = 5
	if _own_x() > 1:   # golden while an offer of this event helps the player
		sb.border_color = Glow.RIM
		sb.shadow_color = Color(Glow.HALO, 0.45)
		sb.shadow_size = 8


## The multiplier of the player's own offer. Only they see it in the ranking; everyone sees the crown.
func _own_x() -> int:
	return int(Events.top_offer().get("gold_x", 1))


## The golden xN and the passing light on the player's own row.
func _bless(p: PanelContainer, line: HBoxContainer, px: int, radius: float) -> void:
	p.set_meta("own_row", true)
	if _own_x() > 1:
		line.add_child(Glow.x_label(m, _own_x(), px))
		Glow.light(p, radius, -1.0, 0.35)


## The green "You" on the player's own row.
func _me_tag() -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(ME, 8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = m._label(tr("You"), 20)
	l.add_theme_color_override("font_color", Color("10240b"))
	p.add_child(l)
	return p


## The crown of the x5 offer, on a dark plate: it is gold like the first card.
func _crown_plate(px: float) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(m.PANEL, 10)
	sb.set_content_margin_all(px / 8.0)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(m._icon("crown", px))
	return p


func _name_label(e: Dictionary, fs: int) -> Label:
	var l: Label = m.look.number(str(e.n), fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _level_label(e: Dictionary, fs: int) -> Label:
	var l: Label = m._label(tr("Lv %d · %d%%") % [int(e.s) / 100, int(e.s) % 100], fs)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _level_bar(e: Dictionary) -> ProgressBar:
	var bar: ProgressBar = m._bar(GREEN, Color("15181c"))
	bar.custom_minimum_size = Vector2(100, 14)
	for k in ["fill", "background"]:   # thin: no room inside
		bar.get_theme_stylebox(k).set_content_margin_all(0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = 100
	bar.value = int(e.s) % 100
	return bar


func _shade(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("outline_size", 4)
	return l


## Places 1 to 3: light rays, the place's trophy, name and level. The first is the large one.
func _top_card(k: int, e: Dictionary) -> Control:
	var big := k == 0
	var cup := 136.0 if big else 108.0
	var p := ShopLook.RayPanel.new()
	p.look = TOP_LOOKS[k]
	p.light_x = 6.0 + cup / 2.0
	var sb: StyleBoxFlat = m._box(ShopLook.COLORS[TOP_LOOKS[k]][1], 12)
	sb.set_border_width_all(3)
	if e.me:
		_mark_me(sb)
	sb.set_content_margin_all(6)
	sb.content_margin_right = 12
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(1, 146 if big else 128)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12 if big else 6)
	p.add_child(h)
	var pic := TextureRect.new()
	var cell := AtlasTexture.new()
	cell.atlas = CUPS
	cell.region = Rect2(k * 512, 0, 512, 512)
	pic.texture = cell
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.custom_minimum_size = Vector2(cup, cup)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	v.add_child(line)
	line.add_child(_shade(m._label(tr("#%s") % str(k + 1), 38 if big else 30)))
	if e.get("crown", false):
		line.add_child(_crown_plate(30.0 if big else 24.0))
	if e.me:
		line.add_child(_me_tag())
		_bless(p, line, 38 if big else 30, 12.0)
	v.add_child(_shade(_name_label(e, 32 if big else 23)))
	if big:
		var dark := PanelContainer.new()
		var db: StyleBoxFlat = m._box(Color(0.05, 0.06, 0.07, 0.77), 10)
		db.set_border_width_all(0)
		db.content_margin_top = 4
		db.content_margin_bottom = 4
		dark.add_theme_stylebox_override("panel", db)
		v.add_child(dark)
		var low := HBoxContainer.new()
		low.add_theme_constant_override("separation", 14)
		dark.add_child(low)
		low.add_child(_level_label(e, 23))
		var bar := _level_bar(e)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		low.add_child(bar)
	else:
		v.add_child(_shade(_level_label(e, 20)))
		v.add_child(_level_bar(e))
	return p


## Place 4 and down: place, name, level and how far through it, all alike (Wesley, 2026-12-23).
func _plain_row(k: int, e: Dictionary) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(Color("27432b") if e.me else m.CARD, 12)
	if e.me:
		_mark_me(sb)
	sb.set_content_margin_all(8)
	sb.content_margin_right = 12
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size.y = 72
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var n: Label = m._label(str(k + 1), 26)
	n.custom_minimum_size.x = 56
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not e.me:
		n.modulate = m.DIM
	h.add_child(n)
	if e.get("crown", false):
		h.add_child(_crown_plate(36.0))
	h.add_child(_name_label(e, 26))
	if e.me:
		_bless(p, h, 34, 12.0)
		h.add_child(_me_tag())
	h.add_child(_level_label(e, 22))
	h.add_child(_level_bar(e))
	return p


## What each place wins, the top 3 on the same banners as the ranking.
func _prizes_popup() -> void:
	PrizesUI.new(m).open()


## Event activities (castle levels to reach, with rewards): the main game's daily rewards spot. Looks
## like the missions (picked by Wesley, 2026-12-24); your level and the time left are in the head.
func _activities_popup() -> void:
	var level := Events.score() / 100
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 14)
	var lv: HBoxContainer = m._stat_box("level", 25, 34)
	lv.get_child(1).text = tr("Level %d") % level
	line.add_child(lv)
	lv.set_meta("hint", "ev_level")
	line.add_child(m.look.timer(func(): return maxf(0.0, float(Events.st.get("play_end", 0)) - Events.now()), "ends_event"))
	var v: VBoxContainer = m.look.popup(tr("Event activities"), "crest", "activities", {"under": [line]})
	var ms: Array = Events.milestones()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	v.add_child(rows)
	for i in ms.size():
		var goal := int(ms[i])
		var prize := _prize(Events.with_sigils(Events.cfg().milestone_rewards[i], Events.offer_x("sigil_x")))
		var claim := func():
			if Events.claim_milestone(i):
				_toast(tr("Reward claimed"))
				_activities_popup()
		var row: Control = m.look.task_row(prize[0], tr("Reach Level %d") % goal, mini(level, goal), goal, prize, Events.st.claimed.has(i), "", claim, 102.0)
		rows.add_child(row)
		if prize[0] == "sigil" and Events.offer_x("sigil_x") > 1.0:
			_golden_claim(row, prize, roundi(Events.offer_x("sigil_x")))
	var shut: Button = m._close_button()
	shut.custom_minimum_size = Vector2(0, 84)
	v.add_child(shut)


## The button of an activity whose Hero Sigils are multiplied: golden, with the xN after the amount.
func _golden_claim(row: Control, prize: Array, mult: int) -> void:
	for b: Button in row.find_children("*", "Button", true, false):
		b.icon = null
		b.text = ""
		b.custom_minimum_size.x = 150
		var h: HBoxContainer = m._button_row(b)
		h.add_theme_constant_override("separation", 5)
		h.offset_bottom = 0
		h.add_child(m._icon(prize[0], 34))
		var n: Label = m.look.number(str(prize[1]), 27)
		n.add_theme_color_override("font_color", Glow.NUMBER)
		h.add_child(n)
		h.add_child(Glow.x_label(m, mult, 29))
		for s in ["normal", "hover", "pressed", "disabled"]:
			var sb := Glow.box(10, 6.0, 8)
			if s == "pressed":
				sb.bg_color = Glow.FACE.darkened(0.3)
			elif s != "disabled":
				sb.bg_color = Color("7a5514")
			b.add_theme_stylebox_override(s, sb)
		Glow.light(b, 10.0)


## [icon, amount] of an activity's reward.
func _prize(r: Dictionary) -> Array:
	for k: Array in [["sigils", "sigil"], ["diamonds", "diamond"], ["glory", "glory"], ["keystones", "coin"]]:
		if int(r.get(k[0], 0)) > 0:
			return [k[1], "+%d" % int(r[k[0]])]
	return ["goldchest", tr("%d h") % int(float(r.get("gold_minutes", 0)) / 60.0)]


func _activity_ready() -> bool:
	for i in Events.milestones().size():
		if Events.milestone_ready(i) and not Events.st.claimed.has(i):
			return true
	return false


## "+12" floating up over the tower or hero that was just levelled, for the stat that grew most.
func _pop_gain(id: String, before: Array, after: Array) -> void:
	var s := Events.sim
	if s == null or before.is_empty():
		return
	var at: Variant = null
	for t in s.towers:
		if str(t.def.id) == id:
			at = t
	for u in s.units:
		if u.team == 1 and str(u.def.id) == id:
			at = u
	if at == null:
		return
	# what went up, as on the list row: damage per hit (sword), else the stat that rose (heroes: life)
	var txt := ""
	var icon_id := ""
	for k in range(1, mini(before.size(), after.size())):
		var a := _num(str(before[k][1]))
		var b := _num(str(after[k][1]))
		if b > a + 1e-6:
			var diff := b - a
			# small gains keep their decimal: "+0.5%" on the drum, "+0.12" range, "+0.03/s"
			txt = "+" + (Game.fmt(diff) if diff >= 10.0 else Game.num(diff))
			if str(after[k][1]).ends_with("%"):
				txt += "%"
			icon_id = str(after[k][0])
			break
	if txt == "":
		return
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size = Vector2(160, 56)
	var l: Label = m._outlined(m._label(txt, 30))
	l.add_theme_color_override("font_color", GREEN)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(160, 40)
	box.add_child(l)
	# a small icon at the number's lower right (Wesley, 2026-12-23)
	var w: float = l.get_theme_font("font").get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var ic: TextureRect = m._icon(icon_id, 26)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(80.0 + w / 2.0 - 4.0, 24)
	box.add_child(ic)
	box.position = view.position + view.to_screen(float(at.x), float(at.y)) - Vector2(80, 70)
	stage.add_child(box)
	var tw := create_tween().set_parallel()
	tw.tween_property(box, "position:y", box.position.y - 60.0, 1.0)
	tw.tween_property(box, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tw.chain().tween_callback(box.queue_free)


## The number in a stat text like "DPS 1.25K" or "340".
static func _num(t: String) -> float:
	var units := {"K": 1e3, "M": 1e6, "B": 1e9, "T": 1e12}
	var r := RegEx.create_from_string("([0-9]+(?:\\.[0-9]+)?)([KMBT]?)")
	var mt := r.search(t)
	if mt == null:
		return 0.0
	return float(mt.get_string(1)) * float(units.get(mt.get_string(2), 1.0))


func _band_title(from: int, to: int, r: Dictionary) -> String:
	var who := tr("Rank %d") % from if from == to else tr("Ranks %d-%d") % [from, to]
	return who + "  ·  " + _reward_text(r)


func _build_results() -> void:
	for i in Events.results.size():
		var r: Dictionary = Events.results[i]
		var txt := Events.type_name(r.type) + "  ·  "
		if int(r.rank) < 0:
			txt += tr("Waiting for the final ranking...")
		elif int(r.rank) == 0:
			txt += Events.score_text(int(r.score)) + " " + tr("(no room)")
		else:
			txt += tr("Rank #%d") % int(r.rank) + "  ·  " + _reward_text(Events.result_reward(r))
		var c := _card(txt, 22)
		if int(r.rank) >= 0 and not r.claimed:
			var b: Button = m._button(tr("Claim"), 24)
			m._paint(b, m.BTN_MONEY)
			var idx: int = i
			b.pressed.connect(func():
				if Events.claim_result(idx):
					_toast(tr("Reward claimed"))
					refresh())
			_btn_on(c, b)


## A reward as icons and numbers (Wesley, 2026-12-23: icon then amount, never the word):
## "◆ 10  ✦ 1"; plus = "◆ +10".
static func _reward_text(r: Dictionary, plus := false) -> String:
	var parts: Array = []
	var f := "%s +%d" if plus else "%s %d"
	if int(r.get("diamonds", 0)) > 0:
		parts.append(f % ["◆", int(r.diamonds)])
	if int(r.get("glory", 0)) > 0:
		parts.append(f % ["★", int(r.glory)])
	if int(r.get("sigils", 0)) > 0:
		parts.append(f % ["✦", int(r.sigils)])
	if int(r.get("keystones", 0)) > 0:
		parts.append(f % ["⚑", int(r.keystones)])
	if r.has("gold_minutes"):
		parts.append(str(TranslationServer.translate("Gold chest")))
	return "  ".join(parts) if not parts.is_empty() else "-"


## The results popup for Events.results[i] (main.gd shows it after an event ends): final rank,
## score, the rewards and CLAIM.
static func results_popup(main: Control, i: int) -> Control:
	var r: Dictionary = Events.results[i]
	var tr_ := func(t: String) -> String: return str(TranslationServer.translate(t))
	var o := Control.new()
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	var claim := func():
		Events.claim_result(i)
		o.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(dim)
	main._on_tap(dim, claim)  # a tap outside claims too, so no reward is lost
	# the green band with the final rank and its trophy, then the rewards and CLAIM
	var p := VBoxContainer.new()
	p.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.add_theme_constant_override("separation", 24)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(p)
	var rank := int(r.rank)
	p.add_child(ResultBand.new(main, true, "#%d" % rank if rank > 0 else tr_.call("RESULTS"),
		"%s · %s" % [Events.type_name(r.type), Events.score_text(int(r.score))],
		"prizes", rank))
	if r.get("crown", false):   # the x5 crown beside the final place (Wesley 2026-12-28)
		var cp := PanelContainer.new()
		var csb: StyleBoxFlat = main._box(main.PANEL, 12)
		csb.set_content_margin_all(8)
		cp.add_theme_stylebox_override("panel", csb)
		cp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cp.add_child(main._icon("crown", 64))
		p.add_child(cp)
	var side := MarginContainer.new()
	side.add_theme_constant_override("margin_left", 60)
	side.add_theme_constant_override("margin_right", 60)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(v)
	var rw: Dictionary = {} if r.get("relaxed", false) else Events.result_reward(r)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	for it in [["diamond", int(rw.get("diamonds", 0))], ["glory", int(rw.get("glory", 0))], ["sigil", int(rw.get("sigils", 0))]]:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(150, 140)
		var gold: bool = it[0] == "sigil" and int(it[1]) > 0 and float(r.get("sigil_x", 1.0)) > 1.0
		box.add_theme_stylebox_override("panel", Glow.box(12, 6.0, 14) if gold else main._box(main.BG, 12))
		if gold:
			box.custom_minimum_size = Vector2(210, 156)
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(bv)
		var ic: TextureRect = main._icon(it[0], 60)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bv.add_child(ic)
		var n: Label = main._label(str(it[1]), 32)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(box)
		if not gold:
			bv.add_child(n)
			continue
		# what the offer of that event gave: the amount is already multiplied
		var x := roundi(float(r.sigil_x))
		var nh := HBoxContainer.new()
		nh.alignment = BoxContainer.ALIGNMENT_CENTER
		nh.add_theme_constant_override("separation", 10)
		bv.add_child(nh)
		n.add_theme_color_override("font_color", Glow.NUMBER)
		n.add_theme_font_size_override("font_size", 38)
		nh.add_child(n)
		nh.add_child(Glow.x_label(main, x, 46))
		Glow.light(box, 12.0)
		var names: Array = Events.cfg().shop.filter(func(e): return roundi(float(e.get("sigil_x", 0))) == x).map(func(e): return tr_.call(str(e.names[r.type])))
		var more: Label = main._outlined(main._label(tr_.call("%s: +%d Sigils") % [names[0] if not names.is_empty() else "x%d" % x, int(it[1]) - int(it[1]) / x], 26))
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		more.add_theme_color_override("font_color", Glow.X_FACE)
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(more)
	var b: Button = main._button(tr_.call("CLAIM"), 32)
	b.custom_minimum_size = Vector2(0, 96)
	main._paint(b, main.BTN_MONEY)
	b.pressed.connect(claim)
	v.add_child(b)
	return o
