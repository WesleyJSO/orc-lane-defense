class_name EventUI
extends Control
## The castle event screen, full screen over the game (built in code with main.gd's widgets):
## header ("Main game" back button, event, time left, room rank), event gold / Keystones / diamonds,
## the castle level bar, the castle (EventView) and 5 tabs: Towers, Heroes, Rebuild (event prestige
## and Keystone upgrades), Shop (event-only items), Ranking (milestones, the room of 50, results).
## The main lane pauses while this is open (main.gd pays it as offline gold); the castle runs in Events.

const GREEN := Color("8fc673")

var m: Control                 # main.gd
var view: EventView
var title_lbl: Label
var time_lbl: Label
var rank_btn: Button
var gold_lbl: Label
var ks_lbl: Label
var gem_lbl: Label
var lvl_lbl: Label
var lvl_bar: ProgressBar
var pct_lbl: Label
var list: VBoxContainer
var scroll: ScrollContainer
var tab := "towers"
var tab_btns: Dictionary = {}
var _dyn: Array = []
var _t := 0.0
var _shown_id := ""
var _shown_offer := false


func _init(main: Control) -> void:
	m = main


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = m.BG
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_top = m._safe_top() + 6
	root.offset_left = 10
	root.offset_right = -10
	root.add_theme_constant_override("separation", 4)

	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 96)
	head.add_theme_constant_override("separation", 10)
	root.add_child(head)
	var back: Button = m._button(tr("Main game"), 24)
	m._side_icon(back, "back")
	back.custom_minimum_size = Vector2(200, 76)
	back.pressed.connect(close)
	head.add_child(back)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	head.add_child(tv)
	title_lbl = m._label("", 34)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", m.GOLD)
	tv.add_child(title_lbl)
	time_lbl = m._label("", 20)
	time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_lbl.modulate = m.DIM
	tv.add_child(time_lbl)
	rank_btn = m._button("", 22)
	rank_btn.custom_minimum_size = Vector2(150, 64)
	m._paint(rank_btn, m.BTN_OFF)
	m._side_icon(rank_btn, "ranking")
	rank_btn.add_theme_color_override("font_color", m.GOLD)
	rank_btn.pressed.connect(func():
		tab = "ranking"
		refresh())
	head.add_child(rank_btn)

	var res := HBoxContainer.new()
	res.add_theme_constant_override("separation", 10)
	root.add_child(res)
	res.add_child(m._icon("gold", 30))
	gold_lbl = m._label("", 24)
	gold_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res.add_child(gold_lbl)
	res.add_child(m._icon("keystone", 30))
	ks_lbl = m._label("", 24)
	ks_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ks_lbl.add_theme_color_override("font_color", GREEN)
	res.add_child(ks_lbl)
	res.add_child(m._icon("diamond", 30))
	gem_lbl = m._label("", 24)
	gem_lbl.add_theme_color_override("font_color", m.GEM)
	res.add_child(gem_lbl)

	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	root.add_child(lv)
	lvl_lbl = m._label("", 24)
	lv.add_child(lvl_lbl)
	lvl_bar = m._bar(m.GOLD, m.PANEL)
	lvl_bar.custom_minimum_size = Vector2(0, 18)
	lvl_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_bar.max_value = 1.0
	lv.add_child(lvl_bar)
	pct_lbl = m._label("", 20)
	pct_lbl.modulate = m.DIM
	lv.add_child(pct_lbl)

	view = EventView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_stretch_ratio = 1.0
	root.add_child(view)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = m.SCROLL_DEADZONE
	root.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size = Vector2(0, 100)
	tabs.add_theme_constant_override("separation", 0)
	root.add_child(tabs)
	for t in [["towers", tr("Towers")], ["heroes", tr("Heroes")], ["rebuild", tr("Rebuild")], ["shop", tr("Shop")], ["ranking", tr("Ranking")]]:
		var b: Button = m._button(t[1], 22)
		b.custom_minimum_size = Vector2(0, 96)
		m._top_icon(b, t[0], 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			tab = t[0]
			refresh())
		tabs.add_child(b)
		tab_btns[t[0]] = b

	Events.viewing = true
	Events.changed.connect(_on_changed)
	Events.toast.connect(_toast)
	Events.tick()
	var off := Events.apply_offline()
	if off >= 1.0:
		_toast(tr("+%s event gold while you were away") % Game.fmt(off))
	Analytics.event("event_open", {"event": str(Events.st.get("type", "")), "phase": str(Events.info().get("phase", ""))})
	refresh()


func close() -> void:
	Events.viewing = false
	Events.save()
	queue_free()


func _toast(text: String) -> void:
	var l: Label = m._outlined(m._label(text, 28))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = Vector2(40, 60)
	l.size = Vector2(maxf(200.0, view.size.x - 80.0), 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(l)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _on_changed() -> void:
	if not is_inside_tree():
		return
	var offer: bool = not Events.st.get("offer", {}).is_empty()
	if tab == "ranking" or Events.st.get("id", "") != _shown_id or offer != _shown_offer:
		refresh()
	else:
		_update()


func _process(delta: float) -> void:
	_t += delta
	if _t >= 0.25:
		_t = 0.0
		_update()


func _update() -> void:
	var i := Events.info()
	var st: Dictionary = Events.st
	var live := Events.playing()
	title_lbl.text = Events.type_name(st.type) if live else tr("Events")
	if live:
		time_lbl.text = tr("Ends in %s") % m._days_clock(float(st.play_end) - Events.now())
	elif not i.is_empty():
		var nxt: float = float(i.start) if i.phase == "rest" else float(i.end)
		time_lbl.text = tr("Next event in %s") % m._days_clock(maxf(0.0, nxt - Events.now()))
	rank_btn.visible = live
	rank_btn.text = tr("#%d of %d") % [Events.my_rank, Events.board.size()] if Events.my_rank > 0 else tr("Ranking")
	gem_lbl.text = str(Game.diamonds)
	for c in [gold_lbl, ks_lbl, lvl_lbl, lvl_bar, pct_lbl, view]:
		c.visible = live
	if live:
		gold_lbl.text = tr("Event gold %s") % Game.fmt(float(st.gold))
		ks_lbl.text = tr("%d Keystones") % int(st.keystones)
		var s := Events.sim
		var lv: int = int(st.level) if s == null else s.map_index
		var p := 0.0 if s == null else s.progress()
		lvl_lbl.text = tr("Level %d") % lv
		lvl_bar.value = p
		var extra := ""
		if s != null:
			extra = "   " + tr("orcs %d/%d") % [s.kills, s.kill_target] + "   " + tr("gate %d%%") % int(100.0 * clampf(s.gate_hp / maxf(1.0, s.gate_max), 0.0, 1.0))
		if Events.drums_left() > 0:
			extra += "   x2 " + m._clock(Events.drums_left())
		pct_lbl.text = "%d%%" % int(floor(p * 100.0)) + extra
	for f in _dyn:
		f.call()


# ---------- tabs ----------

func refresh() -> void:
	_shown_id = str(Events.st.get("id", ""))
	_shown_offer = not Events.st.get("offer", {}).is_empty()
	_dyn.clear()
	for c in list.get_children():
		c.queue_free()
	for k in tab_btns:
		m._paint_tab(tab_btns[k], k == tab)
	if Events.st.is_empty() or not Events.playing():
		_build_rest()
	else:
		match tab:
			"towers":
				_build_units("tower")
			"heroes":
				_build_units("hero")
			"rebuild":
				_build_rebuild()
			"shop":
				_build_shop()
			"ranking":
				_build_ranking()
	m._let_touches_scroll(list)
	_update()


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
	b.custom_minimum_size = Vector2(180, 72)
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


func _build_rest() -> void:
	var i := Events.info()
	if not i.is_empty():
		_card(tr("Next: %s") % Events.type_name(i.type) + "\n" + _goal_text(i.type), 24)
		_note(tr("Events run Tuesday to Thursday and Friday to Sunday. Monday is a rest day."))
	_build_results()


func _goal_text(t: String) -> String:
	match t:
		"siege":
			return tr("Hold the castle against endless orcs. Your best castle level counts.")
		"hunt":
			return tr("Every level ends with a giant warlord. Your best castle level counts.")
		"horde":
			return tr("Twice the orcs, half as tough. Your best castle level counts.")
	return ""


## Towers or heroes tab: owned ones with hold-to-buy levels, then the next pad / spot to build.
func _build_units(kind: String) -> void:
	var st: Dictionary = Events.st
	var ids: Array = st.pads if kind == "tower" else st.heroes
	var total: int = Events.cfg().castle.pad_costs.size() if kind == "tower" else Events.cfg().castle.hero_costs.size()
	_head((tr("Wall towers (%d of %d pads)") if kind == "tower" else tr("Gate heroes (%d of %d)")) % [ids.size(), total])
	for id in ids:
		var d := Events.def_of(id)
		var c := _card("", 22)
		var l: Label = c.get_child(0).get_child(0)
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.get_child(0).remove_child(l)
		c.get_child(0).add_child(tv)
		l.text = tr(d.name)
		tv.add_child(l)
		var stats := VBoxContainer.new()
		tv.add_child(stats)
		var ib := VBoxContainer.new()
		ib.alignment = BoxContainer.ALIGNMENT_CENTER
		ib.add_theme_constant_override("separation", 0)
		var icon := UnitIcon.make(d, 84, kind == "tower", kind == "hero")
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ib.add_child(icon)
		var lv_lbl: Label = m._label("", 20)
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ib.add_child(lv_lbl)
		c.get_child(0).add_child(ib)
		c.get_child(0).move_child(ib, 0)
		var b: Button = m._button("", 24)
		m._paint(b, m.BTN_GOLD)
		m._side_icon(b, "gold")
		var uid: String = id
		b.pressed.connect(func(): Events.buy_level(uid))
		b.button_down.connect(Callable(m, "_on_hold_start").bind(b, func(): return Events.buy_level(uid)))
		b.button_up.connect(Callable(m, "_on_hold_end"))
		_btn_on(c, b)
		_dyn.append(func():
			lv_lbl.text = tr("Lv.%d") % Events.level(uid)
			m._fill_stats(stats, _stats(d, kind), 22)
			var cost := Events.level_cost(uid)
			b.text = tr("Lv +1") + "\n" + Game.fmt(cost)
			b.disabled = float(Events.st.gold) < cost)
	var offer: Dictionary = st.offer
	if not offer.is_empty() and offer.kind == kind:
		var c := _card(tr("Choose a tower for the new pad") if kind == "tower" else tr("Choose a hero for the gate"), 22)
		var ob: Button = m._button(tr("Choose"), 24)
		m._paint(ob, m.BTN_ON)
		ob.pressed.connect(_show_offer)
		_btn_on(c, ob)
	elif Events.build_cost(kind) >= 0:
		var c := _card((tr("Build on pad %d (choose 1 of 3)") if kind == "tower" else tr("Hire hero %d (choose 1 of 3)")) % (ids.size() + 1), 22)
		var b: Button = m._button("", 26)
		m._paint(b, m.BTN_GOLD)
		m._side_icon(b, "gold")
		b.pressed.connect(func():
			if Events.build(kind):
				_show_offer())
		_btn_on(c, b)
		_dyn.append(func():
			var cost := Events.build_cost(kind)
			b.text = Game.fmt(cost)
			b.disabled = cost < 0 or float(Events.st.gold) < cost or not Events.st.offer.is_empty())
	_note(tr("Hold to buy faster. Levels go back to 0 on Rebuild and when the event ends. Event towers and heroes are apart from your main game."))


## The 1-of-3 choice for a new pad or hero spot, as cards side by side (main.gd's popup).
func _show_offer() -> void:
	var offer: Dictionary = Events.st.get("offer", {})
	if offer.is_empty():
		return
	var kind: String = offer.kind
	var opts: Array = []
	for id in offer.ids:
		var d := Events.def_of(id)
		var oid: String = id
		opts.append([d, kind == "tower", kind == "hero", _stats(d, kind), func(): Events.pick_offer(oid)])
	m._choice_cards(tr("Choose a tower for the new pad") if kind == "tower" else tr("Choose a hero for the gate"), tr("Pick one. It starts at Lv %d.") % Events.head_start(), opts)


## Stats of an event tower or hero, for main.gd's _fill_stats.
func _stats(d: Dictionary, kind: String) -> Array:
	var c := Events.castle_cfg()
	var lv := Events.level(str(d.id))
	var mult := BattleSim.castle_mult(c, lv)
	var parts: Array = []
	if kind == "tower":
		mult *= float(c.tower_atk) * (1.0 + Events.up_value("walls") + Events.veteran_bonus())
	else:
		mult *= 1.0 + Events.up_value("heroes") + Events.veteran_bonus()
		parts.append(["life", Game.fmt(float(d.hp) * mult)])
	if float(d.atk) > 0:
		parts.insert(0, ["damage", tr("DPS %s") % Game.fmt(float(d.atk) * mult / float(d.cd))])
	if d.has("heal"):
		parts.append(["heal", tr("heals")])
	if d.has("haste"):
		parts.append(["haste", tr("+%d%% attack speed nearby") % int(float(d.haste) * 100)])
	if d.has("slow"):
		parts.append(["slow", tr("slows orcs %d%%") % int(float(d.slow) * 100)])
	if d.has("shield"):
		parts.append(["guard", tr("shield %d%%") % int(float(d.shield) * 100)])
	return parts


func _build_rebuild() -> void:
	var rc := _card("", 22)
	rc.add_theme_stylebox_override("panel", m._box(m.PANEL, 10, GREEN))
	var rl: Label = rc.get_child(0).get_child(0)
	var rb: Button = m._button("", 22)
	m._paint(rb, m.BTN_GLORY)
	m._side_icon(rb, "keystone")
	rb.pressed.connect(func():
		if Events.rebuild():
			_toast(tr("Castle rebuilt"))
			refresh())
	_btn_on(rc, rb)
	_dyn.append(func():
		var g := Events.rebuild_gain()
		rl.text = tr("Rebuild the castle: back to Level 1, towers and heroes to Lv %d, event gold to 0. Your best level stays for the ranking.") % Events.head_start()
		if g > 0:
			rb.text = tr("Rebuild") + "\n+%d" % g
		else:
			rb.text = tr("Level %d") % int(Events.cfg().castle.rebuild_min)
		rb.disabled = g <= 0)
	_note(tr("More Keystones the higher you got this run (from Level %d)." ) % int(Events.cfg().castle.rebuild_min))
	_head(tr("Keystone upgrades (kept until the event ends)"))
	for u in Events.cfg().castle.upgrades:
		var pc := _card("", 22)
		var pl: Label = pc.get_child(0).get_child(0)
		var pb: Button = m._button("", 22)
		m._paint(pb, Color("a9b3bd"))
		m._side_icon(pb, "keystone")
		var pid: String = u.id
		pb.pressed.connect(func(): Events.buy_up(pid))
		_btn_on(pc, pb)
		_dyn.append(func():
			pl.text = _up_text(pid) + "   " + "%d/%d" % [Events.up_level(pid), int(Events.up_def(pid).max)]
			var cost := Events.up_cost(pid)
			pb.text = tr("Max") if cost < 0 else tr("%d Keystones") % cost
			pb.disabled = cost < 0 or int(Events.st.keystones) < cost)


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
			return tr("Head start: Rebuild with +%d levels on every tower and hero") % int(step)
	return id


func _build_shop() -> void:
	_note(tr("Event items are gone when the event ends. Fixed contents, no random boxes."))
	for it in Events.shop_items():
		var c := _card(_item_text(it), 22)
		var b: Button = m._button("", 22)
		var item: Dictionary = it
		if it.get("pass", false):
			c.add_theme_stylebox_override("panel", m._box(m.PANEL, 10, m.GOLD))
		if it.has("usd"):
			b.text = Game.local_price(float(it.usd))
			m._paint(b, m.BTN_MONEY)
		elif it.get("ad", false):
			b.text = tr("Watch ad")
			m._paint(b, m.BTN_AD)
			m._side_icon(b, "watchad")
		else:
			m._paint(b, m.BTN_GEM)
			m.set_price(b, "◆ %d" % int(it.cost_diamonds))
		b.pressed.connect(func():
			if item.get("ad", false):
				if Events.can_buy(item):
					Ads.show_rewarded("event_speed", func(ok: bool):
						if ok and Events.buy(item):
							_toast(tr("x2 speed on")))
			elif Events.buy(item):
				_toast(tr("Bought"))
				refresh())
		_btn_on(c, b)
		_dyn.append(func(): b.disabled = not Events.can_buy(item))


func _item_text(it: Dictionary) -> String:
	var t := ""
	match str(it.id):
		"ev_pass":
			t = tr("Castle Pass: +50% event gold all event, plus extra milestone rewards ( ◆ +30, +3 Sigils)")
		"ev_ks_s", "ev_ks_l":
			t = tr("%d Keystones") % int(it.keystones)
		"ev_gold":
			t = tr("Gold chest: %s event gold (%d minutes of your income)") % [Game.fmt(Events.gold_amount(it)), int(it.gold_minutes)]
		"ev_drums":
			t = tr("War Drums: the castle fights at x2 speed for %d hours") % int(float(it.drums_s) / 3600.0)
		"ev_ad":
			t = tr("x2 speed for %d minutes (%d left today)") % [int(float(it.drums_s) / 60.0), Events.ads_left(it)]
	if it.has("limit"):
		t += "\n" + tr("%d of %d left") % [int(it.limit) - Events.bought(it.id), int(it.limit)]
	return t


func _build_ranking() -> void:
	var st: Dictionary = Events.st
	_head(tr("Milestones"))
	var ms: Array = Events.milestones()
	var rw: Array = Events.cfg().milestone_rewards
	for i in ms.size():
		var c := _card(tr("Level %d: %s") % [int(ms[i]), _reward_text(rw[i])], 22)
		var b: Button = m._button("", 22)
		var idx: int = i
		m._paint(b, m.BTN_MONEY)
		b.pressed.connect(func():
			if Events.claim_milestone(idx):
				_toast(tr("Reward claimed")))
		_btn_on(c, b)
		_dyn.append(func():
			var done: bool = Events.st.claimed.has(idx)
			b.text = "✓" if done else tr("Claim")
			b.disabled = not Events.milestone_ready(idx))
	if not st.get("pass_on", false):
		_note(tr("Castle Pass adds ◆ +30 and +3 Sigils to these milestones."))
	var rel := CheckButton.new()
	rel.text = tr("Relaxed: hide my ranking, milestones only")
	rel.add_theme_font_size_override("font_size", 22)
	rel.button_pressed = bool(st.get("relaxed", false))
	rel.toggled.connect(func(on: bool): Events.set_relaxed(on))
	list.add_child(rel)
	if st.get("relaxed", false):
		_note(tr("Relaxed mode: your ranking is hidden."))
		_build_results()
		return
	if st.get("test", false):
		_note(tr("Test event: no room or ranking."))
	elif not Events.online:
		_note(tr("Ranking needs an internet connection."))
	elif st.room == "":
		_note(tr("Joining a room..."))
	var b: Array = Events.board
	var from := 1
	for r in Events.cfg().ranks:
		var to := int(r.to)
		_head(_band_title(from, to, r))
		for k in range(from - 1, mini(to, b.size())):
			var e: Dictionary = b[k]
			var row := _card("%d · %s" % [k + 1, e.n], 22)
			var sl: Label = m._label(Events.score_text(int(e.s)), 22)
			row.get_child(0).add_child(sl)
			if e.me:
				row.add_theme_stylebox_override("panel", m._box(m.CARD.lightened(0.15), 10, m.GOLD))
		from = to + 1
	_note(tr("Room %s · %d players. Score = your best castle level. Ties: whoever got there first. Updated every minute.") % [str(st.room), b.size()])
	_build_results()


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
			txt += tr("Rank #%d") % int(r.rank) + "  ·  " + _reward_text(Events.rank_reward(int(r.rank), int(r.score)))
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


static func _reward_text(r: Dictionary) -> String:
	var parts: Array = []
	if int(r.get("diamonds", 0)) > 0:
		parts.append("◆ %d" % int(r.diamonds))
	if int(r.get("glory", 0)) > 0:
		parts.append("★ %d" % int(r.glory))
	if int(r.get("sigils", 0)) > 0:
		parts.append(str(TranslationServer.translate("%d Sigils")) % int(r.sigils))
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
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(dim)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", main._box(main.PANEL, 16, main.GOLD))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-300, -380)
	p.size = Vector2(600, 0)
	p.custom_minimum_size = Vector2(600, 0)
	o.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var lines: Array = [
		[tr_.call("RESULTS"), 36, main.GOLD],
		[Events.type_name(r.type), 22, main.DIM],
		[tr_.call("FINAL RANK"), 22, main.DIM],
		["#%d" % int(r.rank) if int(r.rank) > 0 else "-", 72, Color.WHITE],
		[Events.score_text(int(r.score)), 28, Color.WHITE],
		[tr_.call("REWARDS"), 22, main.DIM],
	]
	for ln in lines:
		var l: Label = main._label(ln[0], ln[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", ln[2])
		v.add_child(l)
	var rw: Dictionary = {} if r.get("relaxed", false) else Events.rank_reward(int(r.rank), int(r.score))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	for it in [["diamond", int(rw.get("diamonds", 0))], ["glory", int(rw.get("glory", 0))], ["sigil", int(rw.get("sigils", 0))]]:
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(150, 140)
		box.add_theme_stylebox_override("panel", main._box(main.BG, 12))
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(bv)
		var ic: TextureRect = main._icon(it[0], 60)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bv.add_child(ic)
		var n: Label = main._label(str(it[1]), 32)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(n)
		row.add_child(box)
	var b: Button = main._button(tr_.call("CLAIM"), 32)
	b.custom_minimum_size = Vector2(0, 96)
	main._paint(b, main.BTN_MONEY)
	b.pressed.connect(func():
		Events.claim_result(i)
		o.queue_free())
	v.add_child(b)
	return o
