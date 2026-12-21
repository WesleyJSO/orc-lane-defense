class_name EventUI
extends Control
## The event screen, full screen over the game (built in code with main.gd's widgets):
## header (back, event, time left), the event battle, and 4 tabs: Army (slots, levels, Regroup,
## perks), Ranking (the room of 50 and its prizes), Shop (event-only items), Rewards (milestones,
## results of past events). The main lane pauses while this is open (main.gd pays it as offline gold).

var m: Control                 # main.gd
var view: EventView
var title_lbl: Label
var time_lbl: Label
var info_lbl: Label
var score_lbl: Label
var start_btn: Button
var list: VBoxContainer
var scroll: ScrollContainer
var tab := "army"
var tab_btns: Dictionary = {}
var _dyn: Array = []
var _t := 0.0
var _shown_id := ""


func _init(main: Control) -> void:
	m = main


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = m.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 96)
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back: Button = m._button("‹ " + tr("Back"), 26)
	back.custom_minimum_size = Vector2(150, 80)
	back.pressed.connect(close)
	head.add_child(back)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	head.add_child(tv)
	title_lbl = m._label("", 32)
	tv.add_child(title_lbl)
	time_lbl = m._label("", 22)
	time_lbl.modulate = m.DIM
	tv.add_child(time_lbl)
	info_lbl = m._label("", 22)
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_lbl.custom_minimum_size = Vector2(220, 0)
	head.add_child(info_lbl)

	view = EventView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_stretch_ratio = 1.1
	root.add_child(view)
	score_lbl = m._label("", 26)
	score_lbl.position = Vector2(16, 10)
	score_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(score_lbl)
	start_btn = m._button("", 30)
	start_btn.set_anchors_preset(Control.PRESET_CENTER)
	start_btn.custom_minimum_size = Vector2(440, 96)
	start_btn.position = Vector2(-220, -48)
	start_btn.size = Vector2(440, 96)
	start_btn.add_theme_stylebox_override("normal", m._box(m.GOLD.darkened(0.35), 10))
	start_btn.pressed.connect(_start)
	view.add_child(start_btn)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = m.SCROLL_DEADZONE
	root.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size = Vector2(0, 92)
	tabs.add_theme_constant_override("separation", 4)
	root.add_child(tabs)
	for t in [["army", tr("Army")], ["ranking", tr("Ranking")], ["shop", tr("Shop")], ["rewards", tr("Rewards")]]:
		var b: Button = m._button(t[1], 24)
		b.custom_minimum_size = Vector2(0, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			tab = t[0]
			refresh())
		tabs.add_child(b)
		tab_btns[t[0]] = b

	Events.changed.connect(_on_changed)
	Events.tick()
	var off := Events.apply_offline()
	if off >= 1.0:
		m._toast(tr("+%s Supplies while you were away") % Game.fmt(off))
	Analytics.event("event_open", {"event": str(Events.st.get("type", "")), "phase": str(Events.info().get("phase", ""))})
	refresh()


func close() -> void:
	Events.sim_battle = null
	Events.save()
	queue_free()


func _on_changed() -> void:
	if not is_inside_tree():
		return
	if tab == "ranking" or tab == "rewards" or Events.st.get("id", "") != _shown_id:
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
	title_lbl.text = Events.type_name(st.type) if Events.playing() else tr("Events")
	if Events.playing():
		time_lbl.text = tr("Ends in %s") % m._days_clock(float(st.play_end) - Events.now())
	elif not i.is_empty():
		var nxt: float = float(i.start) if i.phase == "rest" else float(i.end)
		time_lbl.text = tr("Next event in %s") % m._days_clock(maxf(0.0, nxt - Events.now()))
	if st.is_empty():
		info_lbl.text = ""
	else:
		var rk := ("#%d" % Events.my_rank) if Events.my_rank > 0 else ""
		info_lbl.text = tr("Supplies %s") % Game.fmt(float(st.supplies)) + "\n" + tr("Banners %d") % int(st.banners) + ("   " + rk if rk != "" else "")
	var s := Events.sim_battle
	var running := s != null and s.state == "running"
	start_btn.visible = Events.playing() and not running
	start_btn.disabled = false
	if start_btn.visible:
		match str(st.type):
			"siege":
				start_btn.text = tr("Defend the outpost")
			"hunt":
				start_btn.text = tr("Start a hunt (%d left today)") % Events.hunts_left()
				start_btn.disabled = Events.hunts_left() <= 0
			"run":
				start_btn.text = tr("Start the supply run")
	score_lbl.text = _score_text()
	for f in _dyn:
		f.call()


func _score_text() -> String:
	var st: Dictionary = Events.st
	if st.is_empty():
		return ""
	var s := Events.sim_battle
	var lines: Array = []
	match str(st.type):
		"siege":
			lines.append(tr("Best: wave %d") % int(st.score))
			if s != null:
				lines.append(tr("Wave %d  ·  Camp %d / %d") % [s.wave, maxi(0, s.camp_hp), int(Events.type_cfg().camp_hp)])
		"hunt":
			lines.append(tr("Warlords felled: %d") % int(st.score))
			if s != null and s.state == "running":
				lines.append(tr("Warlord level %d  ·  %ds left") % [s.boss_level, int(ceil(s.hunt_left))])
		"run":
			lines.append(tr("Score %d  ·  Wagons %d") % [int(st.score), int(st.total)])
	if Events.drums_left() > 0:
		lines.append(tr("War Drums %s") % m._clock(Events.drums_left()))
	return "\n".join(lines)


func _start() -> void:
	if Events.start_battle() == null:
		m._toast(tr("No hunts left today"))
	_update()


# ---------- tabs ----------

func refresh() -> void:
	_shown_id = str(Events.st.get("id", ""))
	_dyn.clear()
	for c in list.get_children():
		c.queue_free()
	for k in tab_btns:
		tab_btns[k].add_theme_stylebox_override("normal", m._box(m.BTN if k == tab else m.BTN_OFF, 8))
	if Events.st.is_empty() or not Events.playing():
		_build_rest()
	else:
		match tab:
			"army":
				_build_army()
			"ranking":
				_build_ranking()
			"shop":
				_build_shop()
			"rewards":
				_build_rewards()
	m._let_touches_scroll(list)
	_update()


func _card(text: String, fs := 24) -> PanelContainer:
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
	b.custom_minimum_size = Vector2(190, 72)
	card.get_child(0).add_child(b)


func _note(text: String) -> void:
	var l: Label = m._label(text, 20)
	l.modulate = m.DIM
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
			return tr("Keep the camp alive. Your best wave counts.")
		"hunt":
			return tr("Hurt the giant warlord. Every warlord felled counts. %d hunts a day.") % int(Events.cfg().hunt.free_per_day)
		"run":
			return tr("Escort supply wagons to the top. Every wagon delivered counts.")
	return ""


func _build_army() -> void:
	var st: Dictionary = Events.st
	_note(_goal_text(st.type) + " " + tr("This army is only for this event and starts from zero."))
	for id in st.slots:
		var t := Game.troop_def(id)
		var c := _card("", 24)
		var l: Label = c.get_child(0).get_child(0)
		var b: Button = m._button("", 24)
		var tid: String = id
		b.pressed.connect(func(): Events.buy_level(tid))
		b.button_down.connect(Callable(m, "_on_hold_start").bind(b, func(): return Events.buy_level(tid)))
		b.button_up.connect(Callable(m, "_on_hold_end"))
		_btn_on(c, b)
		_dyn.append(func():
			l.text = tr(t.name) + "   " + tr("Lv %d") % Events.level(tid)
			var cost := Events.level_cost(tid)
			b.text = Game.fmt(cost)
			b.disabled = float(Events.st.supplies) < cost)
	if not st.offer.is_empty():
		var c := _card(tr("Choose a troop for the new slot"), 24)
		for id in st.offer:
			var ob: Button = m._button(tr(Game.troop_def(id).name), 22)
			ob.custom_minimum_size = Vector2(150, 72)
			var oid: String = id
			ob.pressed.connect(func(): Events.pick_offer(oid))
			c.get_child(0).add_child(ob)
	elif Events.slot_cost() >= 0:
		var c := _card(tr("New troop slot (choose 1 of 3)"), 24)
		var b: Button = m._button("", 24)
		b.pressed.connect(func():
			Events.buy_slot()
			refresh())
		_btn_on(c, b)
		_dyn.append(func():
			b.text = Game.fmt(Events.slot_cost())
			b.disabled = float(Events.st.supplies) < Events.slot_cost())
	var rc := _card("", 22)
	var rl: Label = rc.get_child(0).get_child(0)
	var rb: Button = m._button(tr("Regroup"), 24)
	rb.pressed.connect(func():
		if Events.regroup():
			m._toast(tr("Regrouped: Banners added"))
			refresh())
	_btn_on(rc, rb)
	_dyn.append(func():
		var g := Events.regroup_gain()
		rl.text = tr("Regroup: event troop levels back to 0 for %d Banners. Your score stays.") % g if g > 0 else tr("Regroup unlocks at score %d.") % int(Events.cfg().regroup_min[Events.st.type])
		rb.disabled = g <= 0)
	for p in Events.cfg().perks:
		var pc := _card("", 22)
		var pl: Label = pc.get_child(0).get_child(0)
		var pb: Button = m._button("", 24)
		var pid: String = p.id
		pb.pressed.connect(func(): Events.buy_perk(pid))
		_btn_on(pc, pb)
		_dyn.append(func():
			pl.text = _perk_text(pid) + "  (" + tr("Lv %d") % Events.perk_level(pid) + ")"
			var cost := Events.perk_cost(pid)
			pb.text = tr("Max") if cost < 0 else tr("%d Banners") % cost
			pb.disabled = cost < 0 or int(Events.st.banners) < cost)
	var vb := Events.veteran_bonus()
	if vb > 0:
		_note(tr("Veteran bonus: +%d%% damage and life from your main level.") % int(round(vb * 100)))
	var rel := CheckButton.new()
	rel.text = tr("Relaxed: hide my ranking, milestones only")
	rel.add_theme_font_size_override("font_size", 22)
	rel.button_pressed = bool(st.get("relaxed", false))
	rel.toggled.connect(func(on: bool): Events.set_relaxed(on))
	list.add_child(rel)


func _perk_text(id: String) -> String:
	match id:
		"dmg":
			return tr("+10% damage and life")
		"sup":
			return tr("+10% Supplies")
		"spd":
			return tr("+5% attack speed")
		"slot6":
			return tr("6th troop slot")
	return id


func _build_ranking() -> void:
	var st: Dictionary = Events.st
	if st.get("relaxed", false):
		_note(tr("Relaxed mode: your ranking is hidden. Turn it off in the Army tab to compete."))
		return
	if not Events.online:
		_note(tr("Ranking needs an internet connection."))
	elif st.room == "":
		_note(tr("Joining a room..."))
	var b: Array = Events.board
	var bands: Array = Events.cfg().ranks
	var from := 1
	for r in bands:
		var to := int(r.to)
		var head: Label = m._label(_band_title(from, to, r), 20)
		head.add_theme_color_override("font_color", m.GOLD)
		list.add_child(head)
		for k in range(from - 1, mini(to, b.size())):
			var e: Dictionary = b[k]
			var row := _card("%d · %s" % [k + 1, e.n], 22)
			var sl: Label = m._label(_fmt_score(int(e.s)), 22)
			row.get_child(0).add_child(sl)
			if e.me:
				row.add_theme_stylebox_override("panel", m._box(m.CARD.lightened(0.15), 10, m.GOLD))
		from = to + 1
	_note(tr("Room %s · %d players. Ties: whoever got there first. Updated every minute.") % [str(st.room), b.size()])


func _band_title(from: int, to: int, r: Dictionary) -> String:
	var who := tr("Rank %d") % from if from == to else tr("Ranks %d-%d") % [from, to]
	var parts: Array = ["◆%d" % int(r.get("diamonds", 0)), "★%d" % int(r.get("glory", 0))]
	if int(r.get("sigils", 0)) > 0:
		parts.append(tr("%d Sigils") % int(r.sigils))
	return who + "  ·  " + "  ".join(parts)


func _fmt_score(s: int) -> String:
	match str(Events.st.get("type", "")):
		"siege":
			return tr("wave %d") % s
		"hunt":
			return tr("%d felled") % s
	return str(s)


func _build_shop() -> void:
	_note(tr("Event items are gone when the event ends. Fixed contents, no random boxes."))
	for it in Events.shop_items():
		var c := _card(_item_text(it), 22)
		var b: Button = m._button("", 24)
		if it.has("usd"):
			b.text = Game.local_price(float(it.usd))
		else:
			b.text = "◆ %d" % int(it.cost_diamonds)
			b.add_theme_stylebox_override("normal", m._box(m.BTN_GEM, 8))
		var item: Dictionary = it
		b.pressed.connect(func():
			if Events.buy(item):
				m._toast(tr("Bought"))
				refresh())
		_btn_on(c, b)
		_dyn.append(func(): b.disabled = not Events.can_buy(item))


func _item_text(it: Dictionary) -> String:
	var t := ""
	match str(it.id):
		"ev_pass":
			t = tr("Event Pass: +50% Supplies all event, plus extra milestone rewards (+◆30, +3 Sigils)")
		"ev_crate_s", "ev_crate_m", "ev_crate_l":
			t = tr("Supply crate: %s Supplies (%d minutes of your income)") % [Game.fmt(Events.supply_amount(it)), int(it.supply_minutes)]
		"ev_drums":
			t = tr("War Drums: 2x Supplies and 2x battle speed for 1 hour")
		"ev_banners":
			t = tr("Banner bundle: +%d Banners") % int(it.banners)
		"ev_hunt":
			t = tr("One more hunt today")
	if it.has("limit"):
		t += "\n" + tr("%d of %d left") % [int(it.limit) - Events.bought(it.id), int(it.limit)]
	return t


func _build_rewards() -> void:
	var ms: Array = Events.milestones()
	var rw: Array = Events.cfg().milestone_rewards
	for i in ms.size():
		var c := _card(tr("Score %d: %s") % [int(ms[i]), _reward_text(rw[i])], 22)
		var b: Button = m._button("", 24)
		var idx: int = i
		b.pressed.connect(func():
			if Events.claim_milestone(idx):
				m._toast(tr("Reward claimed"))
				refresh())
		_btn_on(c, b)
		_dyn.append(func():
			var done: bool = Events.st.claimed.has(idx)
			b.text = "✓" if done else tr("Claim")
			b.disabled = not Events.milestone_ready(idx))
	if not Events.st.get("pass_on", false):
		_note(tr("Event Pass adds +◆30 and +3 Sigils to these milestones."))
	_build_results()


func _build_results() -> void:
	for i in Events.results.size():
		var r: Dictionary = Events.results[i]
		var txt := Events.type_name(r.type) + "  ·  "
		if int(r.rank) < 0:
			txt += tr("Waiting for the final ranking...")
		elif int(r.rank) == 0:
			txt += tr("Score %d (no room)") % int(r.score)
		else:
			txt += tr("Rank #%d") % int(r.rank) + "  ·  " + _reward_text(Events.rank_reward(int(r.rank), int(r.score)))
			if int(r.rank) > 20 and int(r.rank) <= 21:
				txt += "\n" + tr("1 rank from a bigger prize!")
		var c := _card(txt, 22)
		if int(r.rank) >= 0 and not r.claimed:
			var b: Button = m._button(tr("Claim"), 24)
			var idx: int = i
			b.pressed.connect(func():
				if Events.claim_result(idx):
					m._toast(tr("Reward claimed"))
					refresh())
			_btn_on(c, b)


func _reward_text(r: Dictionary) -> String:
	var parts: Array = []
	if int(r.get("diamonds", 0)) > 0:
		parts.append("◆%d" % int(r.diamonds))
	if int(r.get("glory", 0)) > 0:
		parts.append("★%d" % int(r.glory))
	if int(r.get("sigils", 0)) > 0:
		parts.append(tr("%d Sigils") % int(r.sigils))
	if r.has("supply_minutes"):
		parts.append(tr("Supply crate"))
	return "  ".join(parts) if not parts.is_empty() else "-"
