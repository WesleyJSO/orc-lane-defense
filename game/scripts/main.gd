extends Control
## Main screen, built in code: battle lane on top, HUD over it, tabbed panel below
## (Army | Heroes | Towers | Shop). Quick-purchase icons (Boost) sit on the left of the lane,
## the menu (sound, language, Google Play Games) on the top right.

# Button colour = what you pay with: gold, violet = diamonds, orange = glory, green = real money or
# a reward to collect, bone = watch an ad, grey = everything else.
const SKY_NAMES := ["rain", "snow", "fog", "sand", "leaves", "ash"]   # Settings > Test map (development)
const BG := Color("15181c")
const PANEL := Color("1d2126")
const CARD := Color("2b3037")
const INK := Color("0d0f12")
const TEXT := Color("f1ede3")
const BTN := Color("59616b")
const BTN_ON := Color("f0b03a")
const BTN_GOLD := Color("f0b03a")
const BTN_GEM := Color("b3a0f2")
const BTN_GLORY := Color("f5923a")
const BTN_MONEY := Color("8fc673")
const BTN_AD := Color("e9e4d6")
const BTN_RED := Color("c9574a")
const BTN_OFF := Color("363c44")
const GOLD := Color("f0b03a")
const GEM := Color("f0596a")
const GREEN := Color("8fc673")
const DIM := Color(0.75, 0.77, 0.8)
const RED := Color("d85a48")
## Boxes over the battle (gold; level, map and orcs under it): almost clear, so the fight shows (Wesley 2026-12-28).
const HUD_PLATE := Color(0.05, 0.06, 0.07, 0.1)
const HUD_EDGE := Color(1, 1, 1, 0.025)
## Places over the battle, in px under the camera cutout; the events use the same ones.
const HUD_TOP := 12.0
const HUD_PLATE_Y := 70.0       # level, map and orcs, under the gold
const HUD_STEP := 68.0          # between the squares on the right
const HUD_SQUARE := 64.0
const HUD_MID_Y := 399.0        # offer (right), event / back (left)
const HUD_BOOST_Y := 293.0      # gold x2, above the event
const SCROLL_DEADZONE := 28     # px a finger must move before the list scrolls
const HOLD_DELAY := 0.4         # s before hold-to-buy starts repeating
const HOLD_GAP_START := 0.3     # first gap between repeated buys
const HOLD_GAP_MIN := 0.05      # fastest repeat
const HOLD_SPEEDUP := 0.85      # each repeat the gap shrinks by this factor
const TIP_INFO_S := 12.0       # s the last tip (diamonds, nothing to do) stays on screen
const TIPS := [
	"Your army marches up on its own. Defeat the orcs counted at the top, or reach the top of the lane, to clear the map.",
	"Tap a troop in the Army tab to upgrade it with gold. Upgrades raise damage and units per second. Hold the button to buy fast.",
	"Diamonds unlock new troops, heroes and towers. You earn them on maps 10, 20, 30 and so on.",
]

var battle: BattleView
var fps_lbl: Label         # test builds only, see _show_fps
var title_font: Font
var label_font: Font
var gold_lbl: Label
var money_row: HBoxContainer      # diamonds, Glory and Sigils in head_box, on every tab
var gem_lbl: Label
var glory_lbl: Label
var sigil_lbl: Label
var level_lbl: Label
var map_lbl: Label
var map_gem: TextureRect       # beside the map number when winning it pays diamonds
var orcs_lbl: Label
var hint_box: PanelContainer
var _names := {}               # icon id -> [name, meaning], for _show_hint
var _top_hud: Array = []        # top HUD controls, moved below the camera notch / status bar
var _boost_offer_until := 0.0   # boost button shows for a minute after opening/returning to the app
var boost_btn: TimedButton
var banner: ColorRect
var daily_dot: Control
var hp_bar: ProgressBar
var hp_lbl: Label
var scroll: ScrollContainer
var list: VBoxContainer
var head_box: HBoxContainer       # counts and buttons above the list, always in view
var tab := "army"
var tab_btns: Dictionary = {}
var popup: Control
var tip_lbl: Label
var _pop_dyn: Array = []        # same, for the open popup (cleared when it closes)
var _dyn: Array = []            # Callables that refresh texts and buttons in the list
var _refresh_t := 0.0
var _last_kills := 0             # orcs counted toward the "defeat orcs" mission
var missions_dot: Control
var pass_ui := HeroPassUI.new(self)
var offers_ui := OffersUI.new(self)
var daily_ui := DailyUI.new(self)
var next_event_ui := NextEventUI.new(self)
var missions_ui := MissionsUI.new(self)
var boost_ui := BoostUI.new(self)
var prestige_ui := PrestigeUI.new(self)
var prestige_dot: Panel
var _glory_seen := -1             # Glory when the Prestige tab was last open: the dot waits for more
var choice_ui := ChoiceUI.new(self)
var look := ShopLook.new(self)
var _party = null   # the last full-screen celebration (StarParty)
var counters := Counters.new(self)   # what is earned flies to its counter, what is spent runs down
var thanks := Thanks.new(self)   # card and reaction of the screen after a real-money purchase
var saver := BatterySaver.new(self)   # dims the screen after minutes without a touch
var pass_dot: Control
var event_btn: TimedButton
var event_pic: TextureRect   # the event's own icon: castle (siege), hunt, horde
var _event_pic_id := ""
var alarm_at := -1.0         # shots: a fixed clock for the blink and the beat (-1 = real time)
var _event_alarm := false    # last 30 min before an event starts / last hour before it ends: time blinks, button pulses
var event_dot: Control
var _hold_btn: Button = null
var _holding := false   # a freed button compares equal to null, so the hold keeps its own flag
var _hold_action: Callable
var _hold_t := 0.0
var _hold_gap := HOLD_GAP_START
var chat_bar: Button
var chat_bar_text: RichTextLabel
var chat_dock: ChatDock      # bar or bubble over the battle (also used by the event screen)
var _packs: Control = null      # first diamond pack in the shop list
var chat_ui: ChatUI = null
var event_ui: EventUI = null
var ev_result_popup: Control = null
var _shown_results: Dictionary = {}


var _ads_offer_due := false   # show the Remove ads offer once the start popups are closed


func _ready() -> void:
	theme = Theme.new()
	theme.default_font = I18n.ui_font()
	title_font = I18n.ui_font(true, true)
	label_font = I18n.ui_font(false, true)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("default_color", "RichTextLabel", TEXT)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	battle = BattleView.new()
	battle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle.size_flags_stretch_ratio = 1.6
	root.add_child(battle)
	battle.map_ended.connect(_on_map_ended)
	_build_hud()

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _box(PANEL, 0))
	root.add_child(panel)
	var pv := VBoxContainer.new()
	panel.add_child(pv)
	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(0, 34)
	pv.add_child(hp_wrap)
	hp_bar = _bar(RED, Color("14171b"))
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_wrap.add_child(hp_bar)
	hp_lbl = _bar_text(hp_wrap, "base")

	head_box = _head_bar()
	pv.add_child(head_box)
	gem_lbl = _label("", 25)
	glory_lbl = _label("", 25)
	sigil_lbl = _label("", 25)
	money_row = _money_row([["diamond", gem_lbl], ["glory", glory_lbl], ["sigil", sigil_lbl]])
	head_box.add_child(money_row)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = SCROLL_DEADZONE
	pv.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size = Vector2(0, 100)
	tabs.add_theme_constant_override("separation", 0)
	pv.add_child(tabs)
	for t in ["army", "heroes", "prestige", "towers", "shop"]:   # Prestige in the middle, like in the events (Wesley, 2026-12-24)
		var b := _tab_button("glory" if t == "prestige" else t)   # the button shows only the Glory sign (Wesley, 2026-12-24)
		b.pressed.connect(_on_tab.bind(t))
		tabs.add_child(b)
		tab_btns[t] = b
	prestige_dot = _dot(tab_btns.prestige)
	prestige_dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	prestige_dot.offset_left = -34
	prestige_dot.offset_right = -12
	prestige_dot.offset_top = 10
	prestige_dot.offset_bottom = 32

	# fixed banner ad at the bottom (test build: grey placeholder; AdMob banner at launch)
	banner = ColorRect.new()
	banner.color = Color("0f1114")
	banner.custom_minimum_size = Vector2(0, float(Game.B.ads.banner_px))
	banner.visible = not Game.no_ads()
	root.add_child(banner)
	var ad_l := _label(tr("Ad banner (test)"), 20)
	ad_l.modulate = DIM
	ad_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	ad_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_child(ad_l)
	if banner.visible:
		Ads.show_banner()

	add_child(counters)
	counters.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(saver)
	_boost_offer_until = _now() + float(Game.B.boost.offer_seconds)
	Game.changed.connect(_update_dynamic)
	Game.offline_ready.connect(_on_offline_ready)
	Events.toast.connect(func(t: String): _toast(t))
	_refresh()
	_ads_offer_due = Game.consent >= 0 and not Game.no_ads()  # not on the very first launch
	if Game.consent < 0:
		_consent_popup()
	elif Game.pending_offline > 1.0:
		_offline_popup()
	elif Game.daily_ready():
		_daily_popup()
	if Game.tutorial_step < TIPS.size():
		_show_tip()


# ---------- HUD ----------

func _build_hud() -> void:
	gold_lbl = _label("", 34)
	var gold_chip := _chip("gold", gold_lbl)
	gold_chip.position = Vector2(16, HUD_TOP)
	battle.add_child(gold_chip)
	# level, map and the orcs still to come, one under the other below the gold (Wesley, 2026-12-28)
	var plate := _plate(battle, HUD_PLATE_Y, ["level", "map"])
	level_lbl = plate.get_meta("level")
	map_lbl = plate.get_meta("map")
	map_gem = _icon("diamond", 26)
	map_lbl.get_parent().add_child(map_gem)
	orcs_lbl = plate.get_meta("orcs")

	# right side, top down: settings, daily missions, daily rewards, Hero Pass (Wesley, 2026-12-28)
	var menu := _square(battle, "settings", HUD_TOP)
	menu.pressed.connect(_menu_popup)
	var mis := _square(battle, "missions", HUD_TOP + HUD_STEP)
	missions_dot = _dot(mis)
	missions_dot.visible = false
	mis.pressed.connect(_missions_popup)
	var daily := _square(battle, "daily", HUD_TOP + HUD_STEP * 2)
	daily_dot = _dot(daily)
	daily.pressed.connect(_daily_popup)
	var pass_btn := _square(battle, "heropass", HUD_TOP + HUD_STEP * 3)
	pass_dot = _dot(pass_btn)
	pass_btn.pressed.connect(pass_ui.open)
	var offer_btn := offers_ui.build_button()

	# gold x2 on the left side; the time shows while it runs
	boost_btn = TimedButton.make(self, Color("a86f17"))
	boost_btn.position = Vector2(16, HUD_BOOST_Y)
	boost_btn.pressed.connect(_boost_popup)
	battle.add_child(boost_btn)
	_place_icon(boost_btn, "boost", TimedButton.pic_rect())

	# events (Tue-Thu, Fri-Sun, 60 h): below the boost, with the time left and the room rank; it
	# switches the whole screen to the event
	event_btn = TimedButton.make(self, Color("3f5f34"))
	event_btn.position = Vector2(16, HUD_MID_Y)
	event_btn.pressed.connect(open_events)
	battle.add_child(event_btn)
	event_pic = _place_icon(event_btn, "castle", TimedButton.pic_rect())
	event_btn.note.move_to_front()
	event_dot = _dot(event_btn)
	event_btn.visible = false

	for c in [gold_chip, plate, menu, daily, mis, pass_btn, offer_btn, boost_btn, event_btn]:
		c.set_meta("base_y", c.position.y)
		_top_hud.append(c)
	battle.hud = _top_hud
	_apply_safe_area.call_deferred()
	get_viewport().size_changed.connect(_apply_safe_area)

	tip_lbl = _outlined(_label("", 26))
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tip_lbl.visible = false
	tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(tip_lbl)
	_build_chat_bar()
	if Game.DEV_TOOLS:
		fps_lbl = _outlined(_label("", 17))
		fps_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fps_lbl.z_index = 60   # over the event screen too
		add_child(fps_lbl)


## Test builds only: frames per second, units on the field and ms per battle step, at the right end of
## the life bar (of the main game or the event).
func _show_fps() -> void:
	var s: BattleSim = Events.sim if Events.viewing and Events.sim != null else battle.sim
	fps_lbl.text = "%d fps · %d · %.1f ms" % [int(Engine.get_frames_per_second()), s.units.size(), s.step_ms]
	fps_lbl.size = Vector2(300, 24)
	fps_lbl.position = Vector2(size.x - 320.0, battle.get_global_rect().end.y - global_position.y + 13.0)


## Plate on the left under the gold: icons with numbers (level, map) and the orcs still to come, one under
## the other. Its labels are metas.
func _plate(on: Control, y: float, ids: Array) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _box(HUD_PLATE, 10, HUD_EDGE)
	s.set_content_margin_all(6)
	s.content_margin_left = 9
	s.content_margin_right = 12
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(p)
	p.position = Vector2(16, y)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	p.add_child(v)
	for id in ids + ["orcs"]:
		var st := _stat_box(id, 27, 31)
		_outlined(st.get_child(1))
		v.add_child(st)
		p.set_meta(id, st.get_child(1))
	return p


## An icon and its number (child 1). Tapping it shows what the icon means.
func _stat_box(id: String, fs: int, px: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(_icon(id, px))
	var l := _label("", fs)
	l.remove_theme_font_override("font")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	_hint_on(h, id)
	return h


## Icon and number in the middle of a bar.
func _bar_text(on: Control, id: String) -> Label:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(c)
	var st := _stat_box(id, 24, 32)
	c.add_child(st)
	return _outlined(st.get_child(1))


func _process(delta: float) -> void:
	var s := battle.sim
	if not Game.prestige_told and Game.map >= int(Game.B.prestige.min_map) and popup == null and event_ui == null:
		Game.prestige_told = true
		Game.save_game()
		_prestige_intro()
	if _ads_offer_due and popup == null and not Game.daily_ready() and Game.pending_offline <= 1.0:
		_ads_offer_due = false
		_no_ads_offer()
	counters.tick(delta)
	gold_lbl.text = counters.text("gold")
	gem_lbl.text = counters.text("diamond")
	glory_lbl.text = counters.text("glory")
	sigil_lbl.text = counters.text("sigil")
	_fit_money(money_row)
	level_lbl.text = str(Game.level())
	map_lbl.text = str(Game.map)
	map_gem.visible = Game.pays_diamonds(Game.map)
	orcs_lbl.text = str(s.orcs_to_come())
	hp_bar.max_value = float(Game.B.base_hp)
	hp_bar.value = s.base_hp
	hp_lbl.text = "%d / %d" % [ceili(s.base_hp - 0.001), int(Game.B.base_hp)]
	var left := Game.boost_left()
	boost_btn.set_time(_clock(left) if left > 0 else "")
	# offer for a minute after opening/returning to the app; always while a boost runs
	boost_btn.visible = left > 0 or _now() < _boost_offer_until
	daily_dot.visible = Game.daily_ready()
	banner.visible = not Game.no_ads() or thanks.hold_banner
	_process_hold(delta)
	_pulse_event_btn()
	_refresh_t += delta
	if _refresh_t > 0.25:
		_refresh_t = 0.0
		if fps_lbl != null:
			_show_fps()
		if s.kills < _last_kills:
			_last_kills = 0
		if s.kills > _last_kills:
			Game.mission_add("kill_orcs", s.kills - _last_kills)
			_last_kills = s.kills
		missions_dot.visible = Game.missions_ready() or Game.weekly_ready()
		Game.hero_pass.roll()
		if Game.hero_pass.rolled:
			Game.hero_pass.rolled = false
			_toast(tr("New season! The rewards you had not claimed were added."))
		pass_dot.visible = Game.hero_pass.any_ready()
		Glow.rim(pass_dot.get_parent(), Game.hero_pass.bought)   # the pass is on until the season ends
		Glow.chip(self, gold_lbl.get_parent().get_parent(), roundi(Game.gold_mult()))
		if tab == "prestige" or Game.points < _glory_seen:
			_glory_seen = Game.points
		prestige_dot.visible = Game.points > _glory_seen and Game.can_buy_glory_up()
		offers_ui.update()
		var ei := Events.info()
		event_btn.visible = not ei.is_empty()
		if event_btn.visible:
			var live := Events.playing()
			if not live:   # once play ends the button points at the next event (Wesley, 2026-12-24)
				ei = Events.next_info()
			var ev_left: float = (float(Events.st.play_end) if live else (float(ei.play_end) if ei.phase == "play" else float(ei.start))) - Events.now()
			event_btn.set_time(_days_clock(maxf(0.0, ev_left)))
			event_btn.note.text = "#%d" % Events.my_rank if live and Events.my_rank > 0 else ""
			event_dot.visible = Events.any_ready()
			var pic := event_icon(str(Events.st.type) if live else str(ei.type))
			if pic != _event_pic_id:
				_event_pic_id = pic
				event_pic.texture = Art.icon(pic)
			_event_alarm = ev_left > 0.0 and ev_left <= float(Events.cfg().get("alert_end_s" if live else "alert_start_s", 0))
			# blink red / white once a second (Wesley, 2026-12-24)
			event_btn.time_lbl.modulate = Color(1.0, 0.3, 0.25) if _event_alarm and posmod(int(floor(_alarm_clock())), 2) == 0 else Color.WHITE
		else:
			_event_alarm = false
		_check_event_result()
		_update_dynamic()


# ---------- chat ----------

## Live chat bar over the bottom of the lane: the last 2 messages and an unread count. Tap to open.
func _build_chat_bar() -> void:
	chat_dock = ChatDock.new(self)
	battle.add_child(chat_dock)
	chat_bar = chat_dock.bar
	chat_bar_text = chat_dock.text


func _update_chat_bar() -> void:
	if chat_dock != null:
		chat_dock.refresh()


func open_chat() -> void:
	if chat_ui != null and is_instance_valid(chat_ui):
		return
	_close_popup()
	chat_ui = ChatUI.new(self)
	chat_ui.tree_exited.connect(func(): chat_ui = null)
	add_child(chat_ui)


## Push the top HUD below the phone's camera cutout (safe area), in canvas units.
func _apply_safe_area() -> void:
	var inset := _safe_top()
	for c in _top_hud:
		var y := float(c.get_meta("base_y")) + inset
		if not is_equal_approx(c.position.y, y):
			c.position.y = y
			battle.hud_moved()


func _safe_top() -> float:
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	var sa := DisplayServer.get_display_safe_area()
	var px := float(sa.position.y - DisplayServer.window_get_position().y)
	return clampf(px * get_viewport_rect().size.y / float(win.y), 0.0, 200.0)


var _event_opened := 0.0   # when the main lane last started counting event time (open_events)
var _event_acc := 0.0      # main lane gold for event time before the app went away


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and event_ui != null:
		# the main lane's gold for the time in the event so far; the time away comes as pending_offline
		_event_acc += Game.compute_offline(Game.now() - _event_opened)
		_event_opened = Game.now()
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_boost_offer_until = _now() + float(Game.B.boost.offer_seconds)


## "2d 5h" for long times, else the clock.
func _days_clock(sec: float) -> String:
	if sec >= 86400.0:
		return tr("%dd %dh") % [int(sec / 86400.0), int(fmod(sec, 86400.0) / 3600.0)]
	return _clock(sec)


static func _clock(sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


# ---------- tabs ----------

func _on_tab(t: String) -> void:
	tab = t
	thanks.seen(t)
	Game.ui_tab = t
	Analytics.event("tab_open", {"tab": t, "map": Game.map})
	Analytics.crash_log("tab " + t)
	scroll.scroll_vertical = 0
	_refresh()


## Rebuild the list for the current tab (after a tab switch or anything that adds/removes rows).
func _refresh() -> void:
	for k in tab_btns:
		_paint_tab(tab_btns[k], k == tab)
	for c in list.get_children():
		c.queue_free()
	_clear_row(head_box)
	_dyn.clear()
	match tab:
		"army":
			# above the list: army rate, troops alive, then the next army slot
			var rate := _stat_box("rate", 28, 42)
			head_box.add_child(rate)
			var alive := _stat_box("troops", 28, 42)
			head_box.add_child(alive)
			_dyn.append(func():
				rate.get_child(1).text = "%.1f/s" % _army_rate()
				alive.get_child(1).text = str(battle.sim.troops_alive()))
			if Game.troop_slot_cost() >= 0 and Game.empty_slots() == 0:
				head_box.add_child(_spacer())
				head_box.add_child(_slot_button())
			if Game.empty_slots() > 0:
				list.add_child(_empty_slot_row())  # one card at a time; the next appears after a pick
			for id in Game.owned_troops:
				list.add_child(_troop_row(Game.troop_def(id)))
		"heroes":
			_build_squad(Game.all_heroes(), "heroes")
		"towers":
			_build_squad(Game.B.towers, "towers")
		"prestige":
			prestige_ui.build_tab(list, _dyn)
		"shop":
			_build_shop()
	_place_money(head_box, money_row)
	_let_touches_scroll(list)
	_update_dynamic()


## Strip above a list, outside the scroll.
func _head_bar() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 54)
	h.add_theme_constant_override("separation", 14)
	return h


func _spacer() -> Control:
	var c := _gap(0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.set_meta("spacer", true)
	return c


## Small button of that strip: icons, then a price or amount.
func _top_button(icons: Array, face: Color, text: Callable, off: Callable, cb: Callable, into: Array) -> Button:
	var b := _button("", 24)
	b.custom_minimum_size = Vector2(0, 54)
	_paint(b, face)
	b.pressed.connect(cb)
	var h := _button_row(b)
	h.add_theme_constant_override("separation", 7)
	var pics: Array = []
	for id in icons:
		var i := _icon(id, 32)
		h.add_child(i)
		pics.append(i)
	var l := _label("", 24)
	l.remove_theme_font_override("font")
	h.add_child(l)
	into.append(func():
		var dead: bool = off.call()
		b.disabled = dead
		l.text = text.call()
		l.add_theme_color_override("font_color", Color("9aa2ab") if dead else Color("14110a"))
		for i in pics:
			i.modulate.a = 0.55 if dead else 1.0
		b.custom_minimum_size.x = h.get_combined_minimum_size().x + 28.0)
	return b


func _army_rate() -> float:
	var total := 0.0
	for id in Game.unlocked_troop_ids():
		total += battle.sim.troop_rate(id)
	return total


func _row(title: String, sub: Variant, icon: Control = null) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(CARD, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	if icon:
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icon)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var t := _label(title, 28)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var s := _label("", 20)
	s.modulate = DIM
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(s)
	if sub is Callable:
		_dyn.append(func():
			s.text = sub.call()
			s.visible = s.text != "")
	else:
		s.text = str(sub)
	return card


func _add_btn(row: PanelContainer, b: Control) -> void:
	row.get_child(0).add_child(b)


func _role_icon(d: Dictionary) -> String:
	return {"m": "melee", "r": "ranged", "s": "support"}[d.role]


## Stats as [[icon id, text, more icon ids after the text ...], ...]: short ones in columns, long ones
## on a line of their own. The text can be empty. Tapping one shows what its icon means (hints).
## Call it again to update: the nodes stay while the icons stay the same.
const STAT_SHORT := 18

func _fill_stats(box: VBoxContainer, items: Array, fs: int, cols := 2, centered := false, hints := true) -> void:
	var key := "#"  # never the empty default, so an empty list still builds (and clears) the box
	cols = maxi(1, cols)
	for it in items:
		key += "%s%s%d|" % [it[0], str(it.slice(2)), int(str(it[1]).length() > STAT_SHORT)]
	if str(box.get_meta("stats_key", "")) != key:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
		box.add_theme_constant_override("separation", 6)
		var grid := GridContainer.new()
		grid.columns = cols
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 6)
		box.add_child(grid)
		var labels: Array = []
		for it in items:
			var long: bool = str(it[1]).length() > STAT_SHORT
			var h := HBoxContainer.new()
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_theme_constant_override("separation", 8)
			h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(_icon(it[0], fs * 1.5))
			var l := _label("", fs)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(l)
			for more in it.slice(2):
				h.add_child(_icon(more, fs * 1.5))
			if hints:
				_hint_on(h, it[0])
			if long:
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				box.add_child(h)
			else:
				if centered:
					h.alignment = BoxContainer.ALIGNMENT_CENTER
				grid.add_child(h)
			labels.append(l)
		grid.visible = grid.get_child_count() > 0
		box.set_meta("stats_key", key)
		box.set_meta("stats_labels", labels)
	var ls: Array = box.get_meta("stats_labels")
	for i in items.size():
		if ls[i].text != str(items[i][1]):
			ls[i].text = str(items[i][1])
		ls[i].visible = ls[i].text != ""


## Army row: the picture opens the troop card, the button only buys (hold to buy fast).
func _troop_row(t: Dictionary) -> Control:
	var level_up := func():
		if Game.buy_troop_level(t):
			Game.setup_sim(battle.sim)
			_advance_tip(1)
			return true
		return false
	var row := UnitRow.make(self, t, "troop", _troop_popup.bind(t), _gold_button(func(): return Game.troop_cost(t), level_up))
	_dyn.append(func():
		var lv := Game.troop_level(t.id)
		var now := {"damage": _troop_dmg(t), "life": _troop_hp(t), "rate": battle.sim.troop_rate(t.id)}
		var k := BattleSim.troop_mult_for(Game.B, lv + 1) / BattleSim.troop_mult_for(Game.B, lv)
		var next := {"damage": now.damage * k, "life": now.life * k,
			"rate": now.rate * BattleSim.rate_mult_for(Game.B, lv + 1) / BattleSim.rate_mult_for(Game.B, lv)}
		row.show_level(tr("Lv %d") % (lv + 1))  # level shown from 1
		# attack, life, then troops per second (Wesley, 2026-12-23)
		var buffs := BuffLook.now(battle.sim, str(t.id))
		var v := BuffLook.applied(now, buffs)
		row.show_stats(_tiles_of([["damage", _amount(v.damage)], ["life", _amount(v.life)], ["rate", "%.2f/s" % v.rate]], now, next), buffs))
	return row


## A gain with its sign; small ones keep their decimal.
func _plus(x: float) -> String:
	return "" if x <= 1e-6 else "+" + (Game.fmt(x) if x >= 10.0 else Game.num(x, 1 if x >= 0.1 else 2 if x >= 0.005 else 3))


## Damage or life: under 10 it keeps a decimal, so the first levels show their small gains.
func _amount(x: float) -> String:
	return Game.num(x, 1) if x < 10.0 else Game.fmt(x)


const BUFFS := {"heal": "heal", "haste": "haste", "slow": "slow", "shield": "guard"}   # level_gains stat -> icon


const PERCENT := ["heal", "haste", "slow", "guard", "armybonus"]


## Every number of a hero or tower by its icon, percents as 25.0. ld: its numbers at its level
## (BattleSim.leveled); life 0 and army bonus -1 = it has none.
func _values(ld: Dictionary, dmg: float, life: float, shots: float, army: float) -> Dictionary:
	var v := {"damage": dmg, "life": life, "attackspeed": shots, "armybonus": army * 100.0, "range": float(ld.range),
		"area": float(ld.get("splash", 0.0)), "chain": float(ld.get("spikes", ld.get("chain", 0)))}
	for stat in BUFFS:
		v[BUFFS[stat]] = float(ld.get(stat, 0.0)) * 100.0
	return v


## The stats of a hero or tower, the most important first (a row shows three): what it is for
## (attack, or its help to the others), then what its levels raise, then the rest (Wesley, 2026-12-24).
func _unit_items(ld: Dictionary, v: Dictionary) -> Array:
	var shots := "%.2f/s" % v.attackspeed
	var grow := _gain_stats(ld)
	for x in grow:
		if x[0] == "attackspeed":
			x[1] = shots
	var all: Array = grow.filter(func(x): return BUFFS.values().has(x[0]))
	var hits: bool = v.damage > 0.0
	if all.is_empty():
		if hits:
			all.append(["damage", _amount(v.damage)])
		else:   # the Warden: help that his levels don't raise
			all = _power(ld).filter(func(x): return BUFFS.values().has(x[0]))
	all.append_array(grow)
	if v.life > 0.0:
		all.append(["life", _amount(v.life)])
	if v.armybonus >= 0.0:
		all.append(["armybonus", "+%d%%" % int(round(v.armybonus))])
	if hits:
		all.append(["damage", _amount(v.damage)])
		all.append(["attackspeed", shots])
	all.append_array(_power(ld))
	all.append(["range", Game.num(v.range)])
	var out: Array = []
	var seen := {}
	for x in all:
		if not seen.has(x[0]):
			seen[x[0]] = true
			out.append(x)
	return out


## Colours a label, null = back to its own colour; only touches it when that changes.
func _tint_label(l: Label, col: Variant) -> void:
	if BuffLook.has_col(l, col):
		return
	if col == null:
		l.remove_theme_color_override("font_color")
		l.remove_meta("buff")
	else:
		l.add_theme_color_override("font_color", col)
		l.set_meta("buff", col)


## The base value over a buffed number in a card, "" for a stat no buff changes.
func _base_text(id: String, v: Dictionary) -> String:
	return "%.2f" % v.attackspeed if id == "attackspeed" else _amount(float(v[id]))


## Buffs of a unit with the text of the number under them, for StatTiles.
func _tile_buffs(buffs: Dictionary, v: Dictionary) -> Dictionary:
	for id in buffs:
		buffs[id].base = _base_text(id, v)
	return buffs


## What a stat gains from values a to b, "" when nothing.
func _gain_of(id: String, a: Dictionary, b: Dictionary) -> String:
	var t := _plus(float(b.get(id, 0.0)) - float(a.get(id, 0.0)))
	if id == "slow":   # shown as -40%, so more of it is a bigger minus
		t = t.replace("+", "-")
	return t + "%" if t != "" and PERCENT.has(id) else t


## Numbers of a unit's row or the tiles of its card: items with what each gains (next empty: no gains).
func _tiles_of(items: Array, now: Dictionary, next: Dictionary) -> Array:
	var out: Array = []
	for it in items:
		out.append([it[0], it[1], "" if next.is_empty() else _gain_of(it[0], now, next)] + it.slice(2))
	return out


## "Lv N" in the bottom-right corner of a unit's picture (the attack type sits bottom-left).
func _corner_level(icon: Control, fs: int) -> Label:
	var l: Label = _outlined(_label("", fs))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_right = -icon.custom_minimum_size.x * 0.06
	l.offset_bottom = -icon.custom_minimum_size.x * 0.02
	icon.add_child(l)
	return l


## In a unit card, a tap on the attack type in the picture's corner shows its name.
func _role_hint(icon: UnitIcon) -> void:
	var t := Control.new()
	var r := icon.role_rect()
	t.position = r.position
	t.size = r.size
	icon.add_child(t)
	_hint_on(t, icon.role_id())


func _troop_dmg(t: Dictionary) -> float:
	var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id), t)
	return float(t.atk) * battle.sim.troop_mult(t.id) * (1.0 + g.atk) * (1.0 + battle.sim.army_bonus) * (1.0 + Game.glory_up_value("atk"))


func _troop_hp(t: Dictionary) -> float:
	var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id), t)
	return float(t.hp) * battle.sim.troop_mult(t.id) * (1.0 + g.hp) * (1.0 + battle.sim.army_bonus) * (1.0 + Game.glory_up_value("hp"))


## Troop card: every number in a tile, with what the next diamond rank adds.
func _troop_popup(t: Dictionary) -> void:
	var stage := Art.stage_of(t.id)
	var lv_l := _label("", 28)
	var bar := _level_bar(Color("8f6fe0"))
	var v := _unit_card(t, "troop", ["steel", "bronze", "steel", "gold", "lux", "supreme"][stage], [lv_l, bar])
	var tiles := StatTiles.make(self, t, true)
	v.add_child(tiles)
	var most := int(Game.B.gem_upgrade.max)
	var at := func(r: int) -> Dictionary:
		var g := BattleSim.gem_bonus(Game.B, r, t)
		var k: float = battle.sim.troop_mult(t.id) * (1.0 + battle.sim.army_bonus)
		return {"damage": float(t.atk) * k * (1.0 + g.atk) * (1.0 + Game.glory_up_value("atk")), "life": float(t.hp) * k * (1.0 + g.hp) * (1.0 + Game.glory_up_value("hp")), "rate": battle.sim.troop_rate(t.id),
			"attackspeed": (1.0 + float(g.atk_speed)) / float(t.cd), "movespeed": float(t.speed) * (1.0 + float(g.speed)),
			"range": float(t.range), "area": maxf(float(t.get("splash", 0.0)), float(g.area))}
	var b := _button("", 32)
	_paint(b, BTN_GEM)
	b.custom_minimum_size = Vector2(0, 84)
	v.add_child(b)
	var price := _button_row(b)
	price.add_child(_icon("levelup", 42))
	price.add_child(_icon("diamond", 42))
	var n := _label("", 32)
	n.add_theme_color_override("font_color", Color("14110a"))
	price.add_child(n)
	b.pressed.connect(func():
		var c := Game.rank_cost(t.id)
		if c < 0 or need_gems(c):
			return
		var pic: UnitIcon = popup.find_children("*", "UnitIcon", true, false)[0]
		pic.hold = Art.stage_of(t.id)
		if Game.buy_rank(t.id):
			Game.setup_sim(battle.sim)
			if Art.stage_of(t.id) != stage:
				_rank_party(t, b, pic)
				return
			pic.hold = -1
			_update_dynamic()
			_shine_card(tiles))
	_pop_dyn.append(func():
		var r := Game.troop_rank(t.id)
		var c := Game.rank_cost(t.id)
		lv_l.text = tr("Lv %d") % (Game.troop_level(t.id) + 1)
		_set_bar(bar, r, most, "%d / %d" % [r, most])
		var now: Dictionary = at.call(r)
		var buffs := _tile_buffs(BuffLook.now(battle.sim, str(t.id)), now)
		var live := BuffLook.applied(now, buffs)
		var items := [["damage", _amount(live.damage)], ["life", _amount(live.life)], ["rate", "%.2f/s" % now.rate],
			["attackspeed", "%.2f/s" % live.attackspeed], ["movespeed", Game.num(now.movespeed, 1)], ["range", Game.num(now.range)]]
		var next: Dictionary = at.call(r + 1) if c >= 0 else {}
		if now.area > 0.0 or float(next.get("area", 0.0)) > 0.0:
			items.append(["area", Game.num(now.area)])
		tiles.show_items(_tiles_of(items, now, next), buffs)
		price.visible = c >= 0
		n.text = str(c)
		b.text = tr("Max") if c < 0 else ""
		b.disabled = c < 0
		_dim_poor(b, maxi(c, 0)))
	_update_dynamic()


## A unit's card: coloured head with its framed picture, name and the given controls; returns the box
## under it.
func _unit_card(d: Dictionary, kind: String, colour: String, under: Array) -> VBoxContainer:
	var pic := UnitIcon.make(d, 172, kind == "tower", kind == "hero")
	var v := look.popup(tr(d.name), colour, "card", {"pic": pic, "left": 214.0, "h": 206.0, "under": under})
	_role_hint(pic)
	v.set_meta("pic", pic)
	popup.set_meta("shine_head", v.get_parent().get_parent().get_child(0))   # the coloured head
	return v


## The short shine of a card whose unit went up with Glory or diamonds: its head and its numbers.
func _shine_card(tiles: StatTiles) -> void:
	if popup != null and popup.has_meta("shine_head") and is_instance_valid(tiles):
		Glow.shine(popup.get_meta("shine_head"), tiles.get_children().map(func(p): return p.get_meta("text")) + tiles.get_children())


## Colour of the card's head by rarity.
func _tier_look(d: Dictionary) -> String:
	return ["steel", "steel", "lux", "supreme"][clampi(int(d.get("tier", 0)), 0, 3)]


func _level_bar(fill: Color) -> ProgressBar:
	var b := _bar(fill, Color("14171b"))
	b.custom_minimum_size = Vector2(0, 30)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _outlined(_label("", 21))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	return b


func _set_bar(b: ProgressBar, x: int, most: int, text: String) -> void:
	b.max_value = most
	b.value = x
	(b.get_child(0) as Label).text = text


## A centred row of icons and labels filling a button.
func _button_row(b: Button) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_bottom = -4
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return h


## Prestige card: what you get, what goes back to the start, what you keep, then Cancel / Confirm.
func _reset_popup() -> void:
	prestige_ui.open_main()


## Once, when Prestige first opens (map min_map reached): what it is and how it works.
func _prestige_intro() -> void:
	prestige_ui.intro(tr("You can now start again from map 1 for Glory (★). The farther you got, the more Glory you get. Glory buys upgrades that last forever and levels up heroes and towers, so every run goes farther. Gold and troop levels start over; diamonds, slots, ranks, heroes and towers stay. Find it in the Prestige tab."))


## Empty army slot: "Add" offers 1 of 3 random troops.
func _empty_slot_row() -> Control:
	var r := _row(tr("Add"), tr("Add a troop: choose 1 of 3"))
	var b := _button(tr("Add"), 24)
	b.pressed.connect(func():
		if Game.open_slot_offer():
			_troop_choice_popup())
	_add_btn(r, b)
	return r


## The next army slot, for diamonds.
func _slot_button() -> Button:
	# a choice closed without picking (tap outside) stays open: the button shows it again,
	# and the list gets the slot's Add row (Wesley's stuck Add, 2026-12-23)
	var add := func():
		if not Game.troop_offer.is_empty():
			_troop_choice_popup()
		elif not need_gems(Game.troop_slot_cost()) and Game.buy_troop_slot():
			_advance_tip(3)
			_refresh()
			_troop_choice_popup()
	# while a bought slot waits for its troop, the same button says Choose and costs nothing
	var b := _top_button(["plus", "diamond"], BTN_GEM, func(): return tr("Choose") if not Game.troop_offer.is_empty() else str(Game.troop_slot_cost()), func(): return false, add, _dyn)
	b.set_meta("add_slot", true)
	var gem: TextureRect = b.find_children("*", "TextureRect", true, false)[1]
	_dyn.append(func():
		gem.visible = Game.troop_offer.is_empty()
		_dim_poor(b, 0 if not Game.troop_offer.is_empty() else Game.troop_slot_cost()))
	return b


## Heroes / towers, one row each. Up to 3 join the battle; a new choice starts on the next map.
func _build_squad(defs: Array, icon_id: String) -> void:
	var head := _stat_box(icon_id, 28, 42)
	head.set_meta("hint", icon_id + "_on")
	head_box.add_child(head)
	_dyn.append(func():
		var n := 0
		for d in defs:
			if Game.is_selected(d) and not Game.is_warden(d):
				n += 1
		head.get_child(1).text = "%d / %d" % [n, Game.MAX_SQUAD])
	for d in defs:
		list.add_child(_squad_row(d))


## The picture opens the card. Owned: the button levels it up with Glory. Not owned: the button shows
## the price and opens the card, where it is bought (diamonds are never spent from the list).
func _squad_row(d: Dictionary) -> Control:
	var hero := Game.is_hero(d)
	var owned := Game.owns(d)
	var b := _button("", 26)
	var row := UnitRow.make(self, d, "hero" if hero else "tower", _squad_popup.bind(d), b)
	row.icon.locked = not owned
	if owned:
		_paint(b, BTN_GLORY)
		b.pressed.connect(func():
			if Game.level_squad(d):
				row.shine())
	else:
		_paint(b, BTN_GEM)
		b.pressed.connect(_squad_popup.bind(d))
	_dyn.append(func():
		var lv := Game.squad_level(d)
		var now := _squad_at(d, lv)
		row.show_level(tr("Lv %d") % (lv + 1) if owned else "")  # shown from 1, like troops
		row.show_on(Game.is_selected(d))
		var buffs := BuffLook.now(battle.sim, str(d.id))
		var items := _unit_items(now[0], BuffLook.applied(now[1], buffs))
		var top: bool = lv >= Game.level_cap(d)
		row.show_stats(_tiles_of(items, now[1], _squad_at(d, lv + 1)[1] if owned and not top else {}), buffs)
		if not owned:
			var sig := Game.is_warden(d)
			var price := int(Game.B.stars.warden_sigils) if sig else int(d.diamonds)
			_side_icon(b, "sigil" if sig else "diamond", 38)
			b.text = str(price)
			b.modulate.a = 0.55 if (Game.sigils if sig else Game.diamonds) < price else 1.0
			return
		if top:
			b.icon = null
			b.text = tr("Max")
			b.disabled = true
			return
		_side_icon(b, "glory", 38)
		b.text = Game.fmt(Game.level_cost(d))
		b.disabled = Game.points < Game.level_cost(d))
	return row


## Attack (and a hero's life) from the Glory upgrades: Hero training, Strong towers; a tower's also from the towers owned.
func _glory_k(d: Dictionary) -> float:
	if Game.is_hero(d):
		return 1.0 + Game.glory_up_value("heroes")
	return (1.0 + Game.glory_up_value("walls")) * (1.0 + Game.tower_owned_bonus())


## BattleSim.leveled, a tower with its star passives.
func _led(d: Dictionary, lv: int) -> Dictionary:
	var ld := BattleSim.leveled(Game.B, d, lv)
	return ld if Game.is_hero(d) else TowerPowers.starred(Game.B, ld, Game.stars(d))


## A main-lane hero or tower at a level: [BattleSim.leveled, _values].
func _squad_at(d: Dictionary, lv: int) -> Array:
	var ld := _led(d, lv)
	var mult := BattleSim.hero_mult(Game.B, lv) if Game.is_hero(d) else BattleSim.squad_mult(Game.B, lv) * float(ld.dmg_k)
	mult *= _glory_k(d)
	return [ld, _values(ld, float(d.atk) * mult, float(d.get("hp", 0.0)) * mult, 1.0 / float(ld.cd),
		BattleSim.army_bonus_for(Game.B, lv) if Game.owns(d) else 0.0)]


func _squad_stats(d: Dictionary) -> Array:
	var tower := not Game.is_hero(d)
	var lv := Game.squad_level(d)
	var mult := BattleSim.squad_mult(Game.B, lv) if tower else BattleSim.hero_mult(Game.B, lv)
	var gk := _glory_k(d)
	mult *= gk
	var ld := _led(d, lv)
	var k: float = float(ld.dmg_k) if tower else 1.0
	var items: Array = [["levelup", (tr("Lv %d") % (lv + 1)) + (" / %d" % (Game.level_cap(d) + 1) if Game.owns(d) else "")]]
	if not tower:
		var hps := int(round(float(d.get("hp_share", 0.0)) * 100.0 * gk * (1.0 + float(Game.B.prestige.share_per_level) * lv)))
		items.append(["life", "%s + %d%%" % [Game.fmt(float(d.hp) * mult), hps], "army"] if hps > 0 else ["life", Game.fmt(float(d.hp) * mult)])  # + a share of the army's life
	items.append(["range", Game.num(float(ld.range))])
	if float(d.atk) > 0:
		var share := int(float(d.share) * 100.0 * gk * k * (1.0 + float(Game.B.prestige.share_per_level) * lv))
		var own := Game.fmt(float(d.atk) * mult * k)
		items.append(["damage", "%s + %d%%" % [own, share], "army"] if share > 0 else ["damage", own])
	if Game.B.get("level_gains", {}).get(str(d.id), {}).has("atk_speed"):
		items.append(["attackspeed", "%.2f/s" % (1.0 / float(ld.cd))])
	# what this unit's level adds to the whole army's damage and life right now
	items.append(["armybonus", "+%d%%" % int(round(BattleSim.army_bonus_for(Game.B, lv) * 100)), "damage", "life"])
	return items + _power(ld)


## The five stars of a hero or tower, for its card.
func star_line(d: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in HeroPowers.MAX_STARS:
		row.add_child(HeroStar.make(i < Game.stars(d), 40))
	return row


## Card of a hero or tower: level (and stars), numbers with the next level's gains, buttons.
func _squad_popup(d: Dictionary) -> void:
	var hero := Game.is_hero(d)
	var owned := Game.owns(d)
	var bar := _level_bar(BTN_GLORY)
	bar.visible = owned
	var under: Array = [bar]
	under.push_front(star_line(d))
	var v := _unit_card(d, "hero" if hero else "tower", _tier_look(d), under)
	(v.get_meta("pic") as UnitIcon).locked = not owned
	var tiles := StatTiles.make(self, d, hero)
	v.add_child(tiles)
	_pop_dyn.append(func():
		var lv := Game.squad_level(d)
		var cap := Game.level_cap(d)
		_set_bar(bar, lv + 1, cap + 1, "%s / %d" % [tr("Lv %d") % (lv + 1), cap + 1])
		var now := _squad_at(d, lv)
		var buffs := _tile_buffs(BuffLook.now(battle.sim, str(d.id)), now[1])
		var items := _unit_items(now[0], BuffLook.applied(now[1], buffs))
		# damage and life: its own, plus a share of the army's
		var grow_k := 1.0 + float(Game.B.prestige.share_per_level) * lv
		for it in items:
			var share := 0
			if it[0] == "damage":
				share = int(float(d.share) * 100.0 * (1.0 if hero else float(now[0].dmg_k)) * grow_k)
			elif it[0] == "life":
				share = int(round(float(d.get("hp_share", 0.0)) * 100.0 * grow_k))
			if share > 0:
				it[1] += " + %d%%" % share
				it.append("army")
		tiles.show_items(_tiles_of(items, now[1], _squad_at(d, lv + 1)[1] if owned and lv < cap else {}), buffs))
	if owned:
		var ob := _label(tr("Owned bonus +%d%%") % int(round(HeroPowers.owned_bonus(Game.B, Game.stars(d)) * 100.0)) if hero \
			else tr("Owned bonus: all towers +%d%% damage") % int(round(HeroPowers.tower_owned(Game.B, Game.stars(d)) * 100.0)), 20)
		ob.name = "owned_bonus"
		ob.add_theme_color_override("font_color", GREEN)
		ob.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ob)
	v.add_child(_stars_box(d))
	if not owned:
		v.add_child(_unlock_button(d))
		if Game.is_warden(d):
			look.note(v, tr("Sigils come from events, the Hero Pass and offers. The Warden takes a 4th hero spot.")).add_theme_font_size_override("font_size", 19)
		_update_dynamic()
		return
	var up := _button("", 32)
	_paint(up, BTN_GLORY)
	up.pressed.connect(func():
		if Game.level_squad(d):
			_shine_card(tiles))
	var why := look.note(v, "")
	why.add_theme_font_size_override("font_size", 20)
	_pop_dyn.append(func():
		var capped: bool = Game.squad_level(d) >= Game.level_cap(d)
		var poor: bool = Game.points < Game.level_cost(d)
		up.disabled = capped or poor
		up.text = tr("Max") if capped else Game.fmt(Game.level_cost(d))
		up.icon = null
		if not capped:
			_side_icon(up, "glory", 42)
		why.text = (tr("This is the highest level for now: a star raises it.") if Game.star_cost(d) >= 0 else "") if capped else tr("Get more Glory in the Prestige tab.") if poor else ""
		why.visible = why.text != "")
	if Game.is_warden(d):   # always in battle
		up.custom_minimum_size = Vector2(0, 84)
		v.add_child(up)
	else:
		var sel := Game.is_selected(d)
		var full: bool = not sel and Game.selection(d).size() >= Game.MAX_SQUAD
		var join := _button(tr("Remove from battle") if sel else tr("Add to battle"), 25)
		join.disabled = full
		join.pressed.connect(func():
			Game.toggle_select(d)
			_toast(tr("Changes start on the next map"))
			_refresh()
			_squad_popup(d))
		_pair(v, join, up)
		if full:
			look.note(v, tr("Max %d in battle. Remove one first.") % Game.MAX_SQUAD).add_theme_font_size_override("font_size", 20)
	_update_dynamic()


## Buys a hero or tower with diamonds (the Warden: Hero Sigils).
func _unlock_button(d: Dictionary) -> Button:
	var sig := Game.is_warden(d)
	var cost := int(Game.B.stars.warden_sigils) if sig else int(d.diamonds)
	var b := _cost_button(tr("Unlock") if sig else tr("Buy"), "sigil" if sig else "diamond", cost, BTN_GEM, sig and Game.sigils < cost, 30)
	b.custom_minimum_size = Vector2(0, 84)
	if not sig:
		_dim_poor(b, cost)
	b.pressed.connect(func():
		if not sig and need_gems(cost):
			return
		if Game.buy_squad(d):
			var party := _celebrate(StarParty.for_new_unit(self, d))
			party.behind = func():
				_refresh()
				_squad_popup(d)
				move_child(party, -1))
	return b


## The five stars of a hero or tower in one line: a tap on one shows what it gives (it opens on the next one),
## and the Hero Sigils button buys the next.
func _stars_box(d: Dictionary) -> PanelContainer:
	var st := Game.stars(d)
	var owned := Game.owns(d)
	var rows := _star_rows(d)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(CARD, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	v.add_child(line)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	var text := _label("", 21)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(1, 82)   # three lines, so the card keeps its height
	foot.add_child(text)
	var tabs: Array = []
	var pick := func(i: int):
		text.text = "%s: %s" % [rows[i][0], rows[i][1]]
		for k in tabs.size():
			tabs[k].add_theme_stylebox_override("normal", _box(Color("4b4224") if k == i else Color("1d2126"), 9, Color("ffd65a") if k == i else INK))
	for i in rows.size():
		var b := Button.new()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(72, 54)
		if i == 0:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s in ["hover", "pressed"]:
			b.add_theme_stylebox_override(s, _box(Color("4b4224"), 9, Color("ffd65a")))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var h := _button_row(b)
		h.offset_bottom = 0
		h.add_theme_constant_override("separation", 5)
		h.add_child(HeroStar.make(i < st, 27))
		h.add_child(_label(rows[0][0] if i == 0 else str(i + 1), 21))
		b.pressed.connect(pick.bind(i))
		line.add_child(b)
		tabs.append(b)
	if not rows.is_empty():
		pick.call(mini(st, rows.size() - 1))
	var cost := Game.star_cost(d)
	if owned and cost >= 0:
		var up := _button("%d / %d" % [Game.sigils, cost], 24)
		up.custom_minimum_size = Vector2(150, 66)
		_paint(up, BTN_GEM)
		_side_icon(up, "sigil", 36)
		up.disabled = Game.sigils < cost
		up.pressed.connect(func(): _star_up(d, up))
		foot.add_child(up)
	return p


## Buys the next star of a hero or tower and celebrates it over the whole screen (star_party.gd). The card behind
## keeps the old look until the screen is dark.
func _star_up(d: Dictionary, b: Control) -> StarParty:
	var pic: UnitIcon = popup.find_children("*", "UnitIcon", true, false)[0]
	var line: Array = popup.find_children("*", "HeroStar", true, false)
	pic.hold = Game.stars(d)
	if not Game.star_up(d):
		pic.hold = -1
		return null
	var party := StarParty.new(self, d, Game.stars(d))
	party.from = b.get_global_rect().get_center() - global_position
	party.slot = (line[Game.stars(d) - 1] as Control).get_global_rect().get_center() - global_position
	party.behind = func():
		_refresh()
		_squad_popup(d)
		move_child(party, -1)
	party.done = func():
		if popup != null and popup.has_meta("shine_head"):
			Glow.shine(popup.get_meta("shine_head"), popup.find_children("owned_bonus", "Label", true, false))
	return _celebrate(party)


## Every tenth diamond level of a troop: its new look, over the whole screen like a hero's star (Wesley,
## 2026-12-28).
func _rank_party(t: Dictionary, b: Control, pic: Control) -> StarParty:
	var party := StarParty.for_rank(self, t, Game.troop_rank(t.id))
	party.from = b.get_global_rect().get_center() - global_position
	party.slot = pic.get_global_rect().get_center() - global_position
	party.behind = func():
		_refresh()
		_troop_popup(t)   # the head takes the new colour
		move_child(party, -1)
	party.done = func():
		if popup != null:
			for tiles in popup.find_children("*", "StatTiles", true, false):
				_shine_card(tiles)
	return _celebrate(party)


func _celebrate(party: StarParty) -> StarParty:
	add_child(party)
	party.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_party = party
	return party


## A celebration covers the screen.
func celebrating() -> bool:
	return is_instance_valid(_party) and _party.is_inside_tree() and not _party.is_queued_for_deletion()


## The name of a number of a unit's card, as its label says it.
func stat_name(id: String, d: Dictionary) -> String:
	return _icon_names()[Glossary.stat_place(id, d)][0]


func _cost_button(what: String, icon_id: String, cost: int, face: Color, off: bool, fs := 26) -> Button:
	var b := _button("", fs)
	_paint(b, face)
	b.disabled = off
	var h := _button_row(b)
	var ink := Color("9aa2ab") if off else (Color("14110a") if face.get_luminance() > 0.5 else TEXT)
	var w := _label(what, fs)
	w.add_theme_color_override("font_color", ink)
	h.add_child(w)
	if icon_id != "":
		var i := _icon(icon_id, fs * 1.5)
		if off:
			i.modulate = Color(1, 1, 1, 0.55)
		h.add_child(i)
		var n := _label(Game.fmt(cost), fs)
		n.add_theme_color_override("font_color", ink)
		h.add_child(n)
	return b


## The five star rows of a hero or tower: [title, text], numbers from balance.stars.powers.
func _star_rows(d: Dictionary) -> Array:
	var p: Dictionary = HeroPowers.spec(Game.B, d.id)
	if p.is_empty():
		return []
	var pct := func(x) -> int: return int(round(float(x) * 100.0))
	var a: Array = []
	match String(d.id):
		"captain":
			a = [tr("Shield Bash"), tr("Every %d s stuns the orcs in front for %s s.") % [int(p.cd), str(p.stun)],
				tr("The bash hits a wide arc."), tr("After a bash, nearby troops deal +%d%% damage for %d s.") % [pct.call(p.buff), int(p.buff_t)]]
		"ranger":
			a = [tr("Volley"), tr("Every %d s, arrows rain on a group of orcs for %dx damage.") % [int(p.cd), int(p.mult)],
				tr("Bigger area, and the arrows burn (+%d%% damage).") % pct.call(p.burn3), tr("Two volleys at once.")]
		"chaplain":
			a = [tr("Blessing"), tr("Every %d s heals nearby troops by %d%%.") % [int(p.cd), pct.call(p.heal)],
				tr("Blessed troops also take %d%% less damage for %d s.") % [pct.call(p.armor3), int(p.armor_t)], tr("Once a map, the first hero that falls comes back at once.")]
		"warlord":
			a = [tr("Cleave Leap"), tr("Every %d s leaps into the biggest group of orcs for %dx damage.") % [int(p.cd), int(p.mult)],
				tr("The leap stuns the orcs for %s s.") % str(p.stun3), tr("Two leaps at once.")]
		"sharpshooter":
			a = [tr("Headshot"), tr("Every %dth shot hits the strongest orc for %dx damage.") % [int(p.every), int(p.mult)],
				tr("Headshots also hit the orc behind."), tr("A headshot every %dth shot.") % int(p.every5)]
		"sage":
			a = [tr("Time Ward"), tr("Every %d s, nearby troops attack %d%% faster for %d s.") % [int(p.cd), pct.call(p.haste), int(p.t)],
				tr("Also slows nearby orcs by %d%%.") % pct.call(p.slow3), tr("All troops attack %d%% faster, always.") % pct.call(p.always5)]
		"champion":
			a = [tr("Whirlwind"), tr("Every %d s spins for %d s, hitting every orc around.") % [int(p.cd), int(p.t)],
				tr("The spin pulls orcs in."), tr("Each orc hit heals the Champion %d%%.") % pct.call(p.heal5)]
		"stormcaller":
			a = [tr("Thunderstrike"), tr("Every %d s lightning hits the %d strongest orcs for %dx damage.") % [int(p.cd), int(p.count), int(p.mult)],
				tr("The lightning stuns for %s s.") % str(p.stun3), tr("Strikes twice.")]
		"oracle":
			a = [tr("Aegis"), tr("Every %d s shields nearby troops for %d%% of their life.") % [int(p.cd), pct.call(p.shield)],
				tr("When the shield ends it bursts and hurts the orcs around."), tr("Once a map, the first Aegis freezes every orc for %s s.") % str(p.freeze5)]
		"arrow":
			a = [tr("Arrow Fan"), tr("Every %d s fires %d arrows at once, each at one orc, for %dx damage.") % [int(p.cd), int(p.count), int(p.mult)],
				tr("Each arrow goes through and hits the orc behind."), tr("Two fans in a row.")]
		"spike":
			a = [tr("Spike Floor"), tr("Every %d s, spikes come out under the biggest group of orcs for %d s.") % [int(p.cd), int(p.t)],
				tr("Orcs on the spikes are %d%% slower.") % pct.call(p.slow3), tr("Two spike floors at once.")]
		"drum":
			a = [tr("War Call"), tr("Every %d s a loud beat gives troops in range +%d%% damage for %d s.") % [int(p.cd), pct.call(p.buff), int(p.t)],
				tr("The beat pushes nearby orcs back."), tr("The beat reaches the whole map.")]
		"ballista":
			a = [tr("Giant Spear"), tr("Every %d s a huge spear goes through the whole line of orcs for %dx damage.") % [int(p.cd), int(p.mult)],
				tr("Orcs it hits are pinned for %s s.") % str(p.stun3), tr("A second spear flies in another direction.")]
		"catapult":
			a = [tr("Rolling Rock"), tr("Every %d s a huge rock rolls along the road for %dx damage.") % [int(p.cd), int(p.mult)],
				tr("The rock dazes orcs for %s s.") % str(p.stun3), tr("At the end it splits into three that keep rolling.")]
		"frost":
			a = [tr("Blizzard"), tr("Every %d s a wave of ice freezes the orcs in range for %d s.") % [int(p.cd), int(p.stun)],
				tr("Frozen orcs take %d%% more damage.") % pct.call(p.frail3), tr("An orc that dies frozen bursts into ice and hurts the ones around.")]
		"cannon":
			a = [tr("Shrapnel Bomb"), tr("Every %d s a bomb explodes for %dx damage and throws %d small bombs around.") % [int(p.cd), int(p.mult), int(p.count)],
				tr("The blast pushes orcs back."), tr("Now it throws %d small bombs.") % int(p.count5)]
		"fire":
			a = [tr("Fire Wall"), tr("Every %d s a wall of fire closes the road for %d s and burns whoever passes.") % [int(p.cd), int(p.t)],
				tr("Whoever leaves the fire keeps burning for %d s.") % int(p.burn3), tr("The wall lasts %d s.") % int(p.t5)]
		"lightning":
			a = [tr("Electric Wave"), tr("Every %d s a ring of lightning hits every orc in range for %dx damage.") % [int(p.cd), int(p.mult)],
				tr("The wave paralyses orcs for %d s.") % int(p.stun3), tr("A second wave right after.")]
		"warden":
			a = [tr("Rally Banner"), tr("Every %d s plants a banner: troops near it deal +%d%% damage for %d s.") % [int(p.cd), pct.call(p.buff), int(p.t)],
				tr("The banner also heals troops %d%% per second.") % pct.call(p.heal3), tr("Plants two banners at once.")]
	return [[a[0], a[1]], [tr("Passive"), _passive_text(p.p2)], [tr("Ability improvement"), a[2]],
		[tr("Passive"), _passive_text(p.p4)], [tr("Ability improvement"), a[3]]]


func _passive_text(e: Dictionary) -> String:
	var n := int(round(float(e.v) * 100.0))
	match String(e.k):
		"hp":
			return tr("Health +%d%%") % n
		"atk":
			return tr("Damage +%d%%") % n
		"atk_speed":
			return tr("Attack speed +%d%%") % n
		"range":
			return tr("Range +%d%%") % n
		"heal":
			return tr("Healing +%d%%") % n
		"aura":
			return tr("Aura range +%d%%") % n
		"chain":
			return tr("Lightning jumps to %d more orcs") % int(e.v)
		"cdr":
			return tr("Ability cooldown -%d%%") % n
		"shield":
			return tr("Shield +%d%%") % n
		"army_hp":
			return tr("Army health +%d%%") % n
		"spikes":
			return tr("%d more spikes") % int(e.v)
		"splash":
			return tr("Area +%d%%") % n
	return ""


## A hero's or tower's special powers, for _fill_stats.
func _power(d: Dictionary) -> Array:
	var items: Array = []
	if d.has("heal"):
		items.append(["heal", Game.pct(float(d.heal))])
	if d.has("haste"):
		items.append(["haste", "+" + Game.pct(float(d.haste))])
	if d.has("shield"):
		items.append(["guard", "-" + Game.pct(float(d.shield))])
	if d.has("slow"):
		items.append(["slow", "-" + Game.pct(float(d.slow))])
	if d.has("spikes"):
		items.append(["chain", str(int(d.spikes))])  # spikes per volley, each hits an orc
	if d.has("splash") or (d.has("spikes") and not d.has("slow")):   # the ice only goes to the orcs it hits
		items.append(["area", Game.num(float(d.get("splash", d.range)))])  # how wide the hit is, in S like the range
	if d.has("chain"):
		items.append(["chain", "+%d" % int(d.chain)])
	return items


## The stats a unit's levels raise besides damage and life (balance.json level_gains), with
## their value at the unit's level; `d` comes from BattleSim.leveled.
func _gain_stats(d: Dictionary) -> Array:
	var items: Array = []
	var g: Dictionary = Game.B.get("level_gains", {}).get(str(d.get("id", "")), {})
	for stat in g:
		match str(stat):
			"atk_speed":
				items.append(["attackspeed", "%.2f/s" % (1.0 / float(d.cd))])
			"spikes":
				items.append(["chain", str(int(d.spikes))])
			"chain":
				items.append(["chain", "+%d" % int(d.chain)])
			"range":
				items.append(["range", Game.num(float(d.range))])
			"splash":
				items.append(["area", Game.num(float(d.splash))])
			"haste":
				items.append(["haste", "+" + Game.pct(float(d.haste))])
			"slow":
				items.append(["slow", "-" + Game.pct(float(d.slow))])
			"heal":
				items.append(["heal", Game.pct(float(d.heal))])
			"shield":
				items.append(["guard", "-" + Game.pct(float(d.shield))])
	return items


# ---------- shop ----------

const ITEM_LOOK := {   # card, picture box, head of the pop-up
	"starter": [Color("8a3f35"), Color("d9a441"), "red"],
	"no_ads": [Color("23625f"), Color("3f9a94"), "teal"],
}


## Shop, in the event shop's look: the offers, the diamonds, then gold and the rest.
func _build_shop() -> void:
	_packs = null
	Analytics.event("shop_view", {"map": Game.map, "diamonds": Game.diamonds})
	look.title(list, tr("Offers"))
	if Game.offers.active():
		list.add_child(offers_ui.shop_row())
	list.add_child(pass_ui.shop_row())
	for item in Game.B.shop:
		if item.get("once", false) and not Game.bought_once.has(item.id):
			var l: Array = ITEM_LOOK[item.id]
			var b := look.money_button(float(item.usd), 26)
			b.pressed.connect(_buy_item.bind(item))
			var text: String = tr("No banner. Ad rewards come at once.") if item.get("no_ads", false) else tr("Double gold for %d hours.") % int(item.boost_hours)
			list.add_child(look.card(l[0], look.pic(l[1], _shop_icon(item)), tr(item.name), text + " " + tr("One-time purchase") + ".", _item_gets(item), b))

	look.title(list, tr("Diamonds"))
	_packs = look.grid(list, 3)
	for item in Game.B.shop:
		if item.has("diamonds") and not item.get("once", false):
			var b := look.money_button(float(item.usd), 26)
			b.pressed.connect(_buy_item.bind(item))
			var id := _shop_icon(item)
			look.tile(_packs, id, {"pouch": 74, "bag": 88, "chest": 102}[id], tr({"pouch": "Pouch", "bag": "Bag", "chest": "Chest"}[id]), "diamond", Game.grouped(int(item.diamonds)), 32, b)

	look.title(list, tr("Gold and more"))
	var g := look.grid(list, 3)
	var ad := _button("", 26)
	_paint(ad, BTN_AD)
	var in_ad := _button_row(ad)
	in_ad.add_child(_icon("watchad", 36))
	var ad_l := _label(tr("Ad"), 26)
	ad_l.add_theme_color_override("font_color", Color("14110a"))
	in_ad.add_child(ad_l)
	ad.pressed.connect(_watch_boost_ad)
	look.tile(g, "boost", 84, tr("All gold x2"), "timer", tr("%d h") % int(Game.B.boost.seconds / 3600.0), 24, ad)
	for item in Game.B.shop:
		if item.has("gold_minutes"):
			var cost := int(item.cost_diamonds)
			var b := _button("", 26)
			_paint(b, BTN_GEM)
			var in_b := _button_row(b)
			in_b.add_child(_icon("diamond", 38))
			var n := look.number(str(cost), 28)
			n.add_theme_color_override("font_color", Color("14110a"))
			in_b.add_child(n)
			b.pressed.connect(func():
				if not need_gems(cost) and Game.shop_buy(item):
					_toast(tr("Gold added")))
			var gold := look.tile(g, "goldchest", 90, tr(item.name), "gold", "", 24, b)
			_dyn.append(func():
				gold.text = "+" + Game.fmt(Game.gold_chest_amount(item))
				_dim_poor(b, cost))
		elif item.has("name_tickets"):
			var b := look.money_button(float(item.usd), 26)
			b.pressed.connect(_buy_item.bind(item))
			look.tile(g, "ticket", 88, tr("Name change"), "", tr("You have %d") % Game.name_tickets, 24, b)
	var note := _label(tr("Test build: purchases are free."), 20)
	note.modulate = DIM
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(note)


func _buy_item(item: Dictionary) -> void:
	_close_popup()
	if Game.shop_buy(item):
		_refresh()
		thanks.item(item)


## What a real-money item gives, diamonds last (Wesley, 2026-12-23).
func _item_gets(item: Dictionary) -> Array:
	var a: Array = []
	if item.has("boost_hours"):
		a.append(["boost", tr("%d h") % int(item.boost_hours), Glossary.boost_words(int(item.boost_hours))])
	if int(item.get("diamonds", 0)) > 0:
		a.append(["diamond", "+" + Game.grouped(int(item.diamonds))])
	return a


func _shop_icon(item: Dictionary) -> String:
	if item.get("no_ads", false):
		return "noads"
	if item.has("name_tickets"):
		return "ticket"
	if item.has("boost_hours"):
		return "starter"
	var d := int(item.get("diamonds", 0))
	return "pouch" if d < 500 else ("bag" if d < 1000 else "chest")


# ---------- buy buttons ----------

## Gold buy button: disabled without enough gold; hold it to buy faster and faster.
## action returns true when something was bought.
func _gold_button(cost: Callable, action: Callable, into: Variant = null) -> Button:
	var b := _button("", 30)
	_paint(b, BTN_GOLD)
	_side_icon(b, "gold")
	b.set_meta("gold_buy", true)
	b.pressed.connect(func(): action.call())
	b.button_down.connect(_on_hold_start.bind(b, action))
	hold_wire(b, action)
	b.button_up.connect(_on_hold_end)
	(_dyn if into == null else into).append(func():
		var c: float = cost.call()
		b.text = Game.fmt(c)
		b.disabled = Game.gold < c)
	return b


## True when the player has too few diamonds for a price: then the shop opens at the diamond packs.
func need_gems(cost: int) -> bool:
	if Game.diamonds >= cost:
		return false
	_close_popup()
	if event_ui != null and is_instance_valid(event_ui):
		event_ui.close()
	_on_tab("shop")
	_toast(tr("Not enough diamonds"))
	Analytics.event("short_of_diamonds", {"cost": cost, "have": Game.diamonds})
	_show_packs()
	return true


func _show_packs() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_packs):
		scroll.scroll_vertical = int(_packs.position.y)


## A diamond price the player can't pay looks pale, but the button still works: it opens the shop.
func _dim_poor(b: Button, cost: int) -> void:
	b.modulate.a = 0.55 if Game.diamonds < cost else 1.0


## Diamond button for unlocks: without enough diamonds it leads to the shop.
func _gem_button(cost: Callable, action: Callable, prefix := "", into: Variant = null) -> Button:
	var b := _button("", 26)
	_paint(b, BTN_GEM)
	_side_icon(b, "diamond")
	b.pressed.connect(func():
		if not need_gems(cost.call()):
			action.call())
	(_dyn if into == null else into).append(func():
		var c: int = cost.call()
		var pre := (prefix + "  ") if prefix != "" else ""
		b.text = pre + (tr("Max") if c < 0 else str(c))
		b.disabled = c < 0
		_dim_poor(b, c))
	return b


## Marks a hold-to-buy button, so a hold can move to the new copy of it when its list is rebuilt
## under the finger (end of a map, a level bought, gold arriving).
func hold_wire(b: Button, action: Callable) -> void:
	b.set_meta("hold_buy", action)
	b.add_to_group("hold_buy")


## Where the first finger (or the mouse) is and whether it is down, from the events themselves:
## a disabled button forgets its press, and Input's mouse state is not reliable on every phone.
var ptr_down := false
var ptr_pos := Vector2.ZERO


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.index == 0:
		ptr_down = e.pressed
		ptr_pos = e.position
		counters.tapped(ptr_pos - global_position)
	elif e is InputEventScreenDrag and e.index == 0:
		ptr_pos = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		ptr_down = e.pressed
		ptr_pos = e.position
		counters.tapped(ptr_pos - global_position)
	elif e is InputEventMouseMotion:
		ptr_pos = e.position


func _on_hold_start(b: Button, action: Callable) -> void:
	_hold_btn = b
	_holding = true
	_hold_action = action
	_hold_t = -HOLD_DELAY
	_hold_gap = HOLD_GAP_START


func _on_hold_end() -> void:
	_hold_btn = null
	_holding = false


func _process_hold(delta: float) -> void:
	if not _holding:
		return
	if not is_instance_valid(_hold_btn) or not _hold_btn.is_inside_tree() or _hold_btn.is_queued_for_deletion():
		_hold_btn = _hold_twin()   # the list was rebuilt: keep holding its new button
		if _hold_btn == null:
			if not ptr_down:
				_on_hold_end()
			return
		_hold_action = _hold_btn.get_meta("hold_buy")
	if not _finger_on(_hold_btn):
		_on_hold_end()
		return
	if _hold_btn.disabled:   # out of gold: wait under the finger, at the speed reached (Wesley, 2026-12-24)
		_hold_t = minf(_hold_t + delta, _hold_gap)
		return
	_hold_tick(delta)


## The finger (or mouse) is still down on b. A button that goes disabled forgets its press, so the
## pointer itself is checked too.
func _finger_on(b: Button) -> bool:
	if b.is_pressed() and not b.disabled:
		return true
	return ptr_down and b.is_visible_in_tree() and _under_ptr(b)


func _under_ptr(b: Control) -> bool:
	return b.get_global_rect().has_point(b.get_canvas_transform().affine_inverse() * ptr_pos)


## The hold-to-buy button now under the finger, or null.
func _hold_twin() -> Button:
	if not ptr_down:
		return null
	for n in get_tree().get_nodes_in_group("hold_buy"):
		var b := n as Button
		if b != null and not b.is_queued_for_deletion() and b.is_visible_in_tree() and _under_ptr(b):
			return b
	return null


## Repeat the held buy, faster each time down to HOLD_GAP_MIN.
func _hold_tick(delta: float) -> void:
	_hold_t += delta
	while _hold_t >= _hold_gap:
		_hold_t -= _hold_gap
		if not _hold_action.call():
			_hold_t = _hold_gap   # not enough gold now: buy as soon as there is, same speed
			break
		_hold_gap = max(HOLD_GAP_MIN, _hold_gap * HOLD_SPEEDUP)
	_update_dynamic()


func _update_dynamic() -> void:
	for f in _dyn:
		f.call()
	for f in _pop_dyn:
		f.call()


# ---------- map flow ----------

func _on_map_ended(cleared: bool) -> void:
	if cleared:
		var gems := Game.diamonds
		var done := Game.map
		var level := Game.level()
		Game.map_cleared()
		var up := Game.level() > level
		var band := ResultBand.new(self, true, tr("LEVEL %d!") % Game.level() if up else tr("VICTORY!"),
			tr("Map %d cleared") % done, "level" if up else "army")
		band.add_prize(self, battle.won_gold, Game.diamonds - gems, roundi(Game.gold_mult()))
		ResultBand.show_on(battle, band, 1.5)
		if Game.diamonds > gems:   # they leave from the plate under the band
			counters.aim(Vector2(size.x / 2.0 + 90.0, battle.global_position.y - global_position.y + band.offset_bottom + 40.0), 0.45)
		await get_tree().create_timer(1.2).timeout
		battle.start()
		_refresh()
	else:
		_defeat_popup()


## The base fell: the red band with the two answers under it. The battle has stopped, so a tap
## outside does nothing.
func _defeat_popup() -> void:
	_close_popup()
	popup = Control.new()
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(popup)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.035, 0.045, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_TOP_WIDE)
	v.offset_top = ResultBand.Y + _safe_top()
	v.add_theme_constant_override("separation", 26)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(v)
	var band := ResultBand.new(self, false, tr("DEFEAT"), tr("The orcs broke through"), "orcs")
	v.add_child(band)
	var side := MarginContainer.new()
	side.add_theme_constant_override("margin_left", 50)
	side.add_theme_constant_override("margin_right", 50)
	v.add_child(side)
	var row := VBoxContainer.new()
	side.add_child(row)
	var retry := _button(tr("Retry"), 28)
	retry.pressed.connect(func():
		_close_popup()
		battle.start())
	var revive := _button(tr("Revive"), 28)
	_paint(revive, BTN_AD)
	_side_icon(revive, "watchad")
	revive.pressed.connect(func():
		_close_popup()
		Ads.show_rewarded("revive", func(ok):
			if ok:
				battle.sim.base_hp = float(Game.B.base_hp)
				battle.sim.state = "running"))
	_pair(row, retry, revive)
	band.open()


## Offline gold is worked out after the clock check (a moment after start or return on phones).
func _on_offline_ready() -> void:
	if event_ui != null:
		_event_opened = Game.now()  # the time away is in pending_offline: count it once
		return   # in the event: the main game's card waits until you come back
	if popup == null and Game.consent >= 0 and Game.pending_offline > 1.0:
		_offline_popup()


## Each time the game starts (not the first launch), after the other start popups: offer Remove ads.
func _no_ads_offer() -> void:
	if Game.no_ads():
		return
	for item in Game.B.shop:
		if item.get("no_ads", false):
			_item_popup(item)
			return


## One real-money item on its own card: what it gives and the price.
func _item_popup(item: Dictionary) -> void:
	if item.get("hero_pass", false):
		pass_ui.buy_popup()
		return
	var once: bool = item.get("once", false)
	var v := look.popup(tr(str(item.name)), ITEM_LOOK[item.id][2] if once else "crest", "noads" if item.get("no_ads", false) else _shop_icon(item), {"under": [look.once_tag()] if once else []})
	look.tiles(v, _item_gets(item))
	if item.get("no_ads", false):
		look.note(v, tr("No banner. Ad rewards come at once, without watching the ad."))
	elif item.has("boost_hours"):
		look.note(v, tr("Double gold for %d hours.") % int(item.boost_hours))
	look.pay_buttons(v, tr("Later"), float(item.usd), _buy_item.bind(item))


## First launch: ask before any analytics or crash report leaves the phone.
func _consent_popup() -> void:
	var v := look.popup(tr("Help improve the game?"), "green", "privacy", {"outside": func(): pass, "no_x": true, "h": 190})  # needs a yes or a no
	var b := _label(tr("May we send anonymous gameplay statistics and crash reports (Google Firebase)? They help us fix bugs and balance the game."), 25)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	for e in [["check", tr("Anonymous statistics and crash reports")], ["block", tr("No name, email or location")], ["settings", tr("You can change this any time in Settings")]]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _box(CARD, 12))
		v.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		p.add_child(h)
		h.add_child(_icon(e[0], 40))
		var l := _label(e[1], 24)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
	var link := _button(tr("Privacy policy"), 24)
	_paint(link, CARD)
	link.pressed.connect(func(): OS.shell_open(Analytics.PRIVACY_URL))
	v.add_child(link)
	var answers: Array = []
	for spec in [[tr("No, thanks"), false], [tr("Yes, send"), true]]:
		var btn := _button(spec[0], 26)
		var yes: bool = spec[1]
		if yes:
			_paint(btn, BTN_MONEY)
		btn.pressed.connect(func():
			Analytics.set_consent(yes)
			_close_popup()
			if Game.pending_offline > 1.0:
				_offline_popup()
			elif Game.daily_ready():
				_daily_popup())
		answers.append(btn)
	_pair(v, answers[0], answers[1])


## First visit to the events: what the game wants to notify, before Android's own question.
func _alerts_popup(then: Callable) -> void:
	var done := func(yes: bool):
		Alerts.answer_offer(yes)
		_close_popup()
		then.call()
	var v := look.popup(tr("Know when an event starts?"), "green", "timer", {"outside": done.bind(false), "h": 190})
	var b := _label(tr("Your phone can notify you as soon as each event starts, two times a week. Nothing late at night, and you can turn it off in Settings."), 25)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var no := _button(tr("Not now"), 26)
	no.pressed.connect(done.bind(false))
	var yes := _button(tr("Notify me"), 26)
	_paint(yes, BTN_MONEY)
	yes.pressed.connect(done.bind(true))
	_pair(v, no, yes)


func _offline_popup() -> void:
	var gained: float = Game.pending_offline
	if gained < Game.away_card_min():
		# too little to be worth a card (Wesley, 2026-12-23): add it with the small message
		Game.collect_offline(1.0)
		if gained >= 1.0:
			_toast(tr("+ ● %s while you were away") % Game.fmt(gained))
		if Game.daily_ready():
			_daily_popup()
		return
	# only the gold and the two ways to collect it (Wesley, 2026-12-23); one shop offer follows
	# on a card of its own once the gold is collected
	# Remove ads bought: the double comes at once, so one button and the big number already doubled
	# (Wesley, 2026-12-23); a tap outside gives the double too
	var free_x2 := Game.no_ads()
	var mult := 2.0 if free_x2 else 1.0
	var v := look.welcome(gained * mult, tr("Double gold: you removed the ads") if free_x2 else tr("Gold your army earned while you were away"), func():  # a tap outside collects too, so no gold is lost
		_close_popup()
		Game.collect_offline(mult)
		_offer_card.call_deferred())
	if free_x2:
		var both := _button(tr("Collect x2"), 26)
		_paint(both, BTN_GOLD)
		both.custom_minimum_size = Vector2(0, 84)
		both.pressed.connect(func():
			_close_popup()
			Game.collect_offline(2.0)
			_offer_card.call_deferred())
		v.add_child(both)
		return
	var keep := _button(tr("Collect"), 26)
	_paint(keep, BTN_GOLD)
	keep.pressed.connect(func():
		_close_popup()
		Game.collect_offline(1.0)
		_offer_card.call_deferred())
	var twice := _cost_button(tr("Collect x2"), "", 0, BTN_AD, false)
	var in_twice: Control = twice.get_child(0)
	in_twice.add_child(_icon("watchad", 38))
	in_twice.move_child(in_twice.get_child(1), 0)
	twice.pressed.connect(func():
		_close_popup()
		Ads.show_rewarded("offline_x2", func(ok):
			Game.collect_offline(2.0 if ok else 1.0)
			_offer_card.call_deferred()))
	_pair(v, keep, twice)


## After Welcome back: ONE real-money offer on its own card, a different one each return
## (balance offline_offers; owned once-items and a bought Hero Pass are skipped).
func _offer_card() -> void:
	if popup != null or not Game.B.get("offline_offer_card", false):
		return
	var left: Array = []
	for id in Game.B.get("offline_offers", []):
		for it in Game.B.shop:
			if str(it.id) == str(id) and not (it.get("once", false) and Game.bought_once.has(it.id)) and not (it.get("hero_pass", false) and Game.hero_pass.bought):
				left.append(it)
	if left.is_empty():
		return
	var item: Dictionary = left[Game.offer_turn % left.size()]
	Game.offer_turn += 1
	Game.save_game()
	_item_popup(item)
	Analytics.event("offline_offer_show", {"item": str(item.id)})


## Daily rewards: 7-day streak. One day asks for 3 rewarded ads.
func _daily_popup() -> void:
	daily_ui.open()


func _missions_popup(show_weekly := false) -> void:
	missions_ui.open(show_weekly)


## After an event ends and its final rank is known: the results popup with CLAIM (once per start).
func _check_event_result() -> void:
	var i := Events.first_result()
	if i < 0 or (ev_result_popup != null and is_instance_valid(ev_result_popup)) or _shown_results.has(str(Events.results[i].id)):
		return
	_shown_results[str(Events.results[i].id)] = true
	ev_result_popup = EventUI.results_popup(self, i)
	add_child(ev_result_popup)


## The castle event: switches the whole screen to the castle ("Main game" comes back).
## The main lane pauses while it is open and pays offline gold when it closes.
## Between two events it opens the pop-up about the next one instead.
func open_events() -> void:
	if event_ui != null and is_instance_valid(event_ui):
		return
	if Alerts.should_offer():
		_alerts_popup(open_events)
		return
	if not Events.playing():
		Events.tick()   # it may have started this very second
	if not Events.playing():
		next_event_ui.open()
		return
	_close_popup()
	battle.paused = true
	_event_opened = Game.now()
	_event_acc = 0.0
	event_ui = EventUI.new(self)
	event_ui.tree_exited.connect(func():
		event_ui = null
		battle.paused = false
		var g := _event_acc + Game.compute_offline(Game.now() - _event_opened)
		if g >= 1.0:
			Game.gold += g
			_toast(tr("+ ● %s from the main lane") % Game.fmt(g))
		if popup == null and Game.pending_offline > 1.0:
			_offline_popup.call_deferred())  # the app was away while in the event
	add_child(event_ui)
	event_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _daily_text(r: Dictionary) -> String:
	var parts: Array = []
	if r.has("ads") and not Game.no_ads():
		parts.append(tr("Watch %d ads") % int(r.ads))
	if r.has("gold_minutes"):
		parts.append("● " + Game.fmt(Game.gold_chest_amount(r)))
	if r.has("diamonds"):
		parts.append("◆ %d" % int(r.diamonds))
	if r.has("boost_seconds"):
		parts.append(tr("Boost %d h") % int(float(r.boost_seconds) / 3600.0))
	return "\n".join(parts)


func _boost_popup() -> void:
	boost_ui.open()


## then: what to do once the hour is added (the pop-up draws itself again).
func _watch_boost_ad(then := Callable()) -> void:
	if Game.boost_left() + 3600.0 > float(Game.B.boost.max_seconds):
		_toast(tr("Boost is already at the maximum"))
		return
	Ads.show_rewarded("boost", func(ok):
		if ok:
			Game.add_boost(float(Game.B.boost.seconds))
			_toast(tr("Gold x2 for 1 hour!"))
			if then.is_valid():
				then.call())


func _troop_choice_popup() -> void:
	if Game.troop_offer.is_empty():
		return
	var opts: Array = []
	for id in Game.troop_offer:
		var t := Game.troop_def(id)
		var stats := [["damage", _amount(float(t.atk))], ["life", _amount(float(t.hp))], ["rate", "%.2f/s" % float(t.rate)]]
		opts.append([t, false, false, stats, func():
			Game.pick_troop(id)
			Game.setup_sim(battle.sim)
			_refresh()
			_celebrate(StarParty.for_new_troop(self, t))])
	var title := tr("Choose a new troop")
	if Game.troop_slots > 1:
		title += "  %d / %d" % [Game.owned_troops.size() + 1, Game.troop_slots]
	_choice_cards(title, tr("Pick one. It joins your army right away."), opts)


## Pick 1 of 3 (ChoiceUI).
## opts: [[def, is_tower, is_hero, stats as for _fill_stats, on_pick], ...]
func _choice_cards(title: String, body: String, opts: Array) -> void:
	choice_ui.open(title, body, opts)


# ---------- menu ----------

func _menu_popup() -> void:
	# long list: it scrolls, the title and Close stay
	var outer := _popup_box(tr("Settings"))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = SCROLL_DEADZONE
	sc.custom_minimum_size = Vector2(0, maxf(400.0, size.y - _safe_top() - 420.0))
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	sc.add_child(v)
	v.add_child(_label(tr("Sound volume"), 26))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = I18n.volume
	slider.custom_minimum_size = Vector2(0, 56)
	slider.value_changed.connect(func(x): I18n.set_volume(x))
	v.add_child(slider)

	var alert := CheckButton.new()
	alert.text = tr("Notify me when an event starts")
	alert.add_theme_font_size_override("font_size", 22)
	alert.button_pressed = Alerts.active()
	alert.toggled.connect(Alerts.set_wanted)
	Alerts.changed.connect(alert.set_pressed_no_signal)
	v.add_child(alert)

	# battery saver: name, what it does and its switch
	var bat := HBoxContainer.new()
	bat.add_theme_constant_override("separation", 14)
	v.add_child(bat)
	bat.add_child(_icon("battery", 48))
	var bat_txt := VBoxContainer.new()
	bat_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bat_txt.add_theme_constant_override("separation", 2)
	bat.add_child(bat_txt)
	bat_txt.add_child(_label(tr("Save battery"), 22))
	var bat_sub := _label(tr("After %d min without a touch the screen dims, after %d min it goes black. The battle goes on.")
		% [int(Game.B.battery.dim_s) / 60, int(Game.B.battery.black_s) / 60], 18)
	bat_sub.modulate = DIM
	bat_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bat_txt.add_child(bat_sub)
	var bat_sw := CheckButton.new()
	bat_sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bat_sw.button_pressed = saver.enabled()
	bat_sw.toggled.connect(saver.set_enabled)
	bat.add_child(bat_sw)

	var dbg := CheckButton.new()
	dbg.text = tr("Show target and movement lines")
	dbg.add_theme_font_size_override("font_size", 22)
	dbg.button_pressed = Game.debug_lines
	dbg.toggled.connect(func(on):
		Game.debug_lines = on
		Game.save_game())
	v.add_child(dbg)
	if Game.DEV_TOOLS:
		# development only (Game.DEV_TOOLS off before the store): start a local test event now
		v.add_child(_label(tr("Test event (development)"), 22))
		var tv := HBoxContainer.new()
		tv.add_theme_constant_override("separation", 6)
		v.add_child(tv)
		for ty in ["siege", "hunt", "horde", ""]:
			var tb := _button(Events.type_name(ty) if ty != "" else tr("Stop"), 18)
			tb.custom_minimum_size = Vector2(0, 64)
			tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var t_: String = ty
			tb.pressed.connect(func():
				Events.test_event(t_)
				_close_popup()
				_toast(tr("Test event started") if t_ != "" else tr("Test event stopped")))
			tv.add_child(tb)
		# development only: a real event notification in 20 seconds (leave the game to see it)
		var ta := _button("Test event notification (development)", 22)
		ta.custom_minimum_size = Vector2(0, 64)
		ta.pressed.connect(func():
			Alerts.test_at = Events.now() + 20.0
			_close_popup()
			_toast("Leave the game now: the notification comes in about 20 seconds"))
		v.add_child(ta)
		# development only: wipe the save, events, chat name and settings, like a fresh install
		var wipe := _button(tr("Reset all data (development)"), 22)
		_paint(wipe, BTN_RED)
		wipe.pressed.connect(func():
			_popup(tr("Reset all data?"), tr("Everything on this phone is erased: progress, diamonds, test purchases, event progress, chat name and settings. The game closes; open it again to start fresh."), [
				[tr("Cancel"), func(): pass], [tr("Erase"), func(): Game.wipe_all_data(), BTN_RED]]))
		v.add_child(wipe)
		# development only: restart the current map on any of the 90 maps, in any light and weather (Auto = the normal one)
		v.add_child(_label("Test map (development)", 22))
		var pick := {"place": -1, "map": 0, "time": "day", "sky": "clear"}
		var show := func() -> void:
			battle.sim.force_layout = -1 if pick.place < 0 else pick.place * 10 + pick.map
			battle.force_look = "" if pick.place < 0 else "%s-%s-%s" % [Looks.ORDER[pick.place], pick.time, pick.sky]
			battle.start()
		var row := func(cols: int, names: Array, press: Callable) -> void:
			var g := GridContainer.new()
			g.columns = cols
			g.add_theme_constant_override("h_separation", 6)
			g.add_theme_constant_override("v_separation", 6)
			v.add_child(g)
			for i in names.size():
				var b := _button(str(names[i]).capitalize(), 20)
				b.custom_minimum_size = Vector2(0, 56)
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.pressed.connect(func() -> void:
					press.call(i)
					show.call())
				g.add_child(b)
		row.call(5, ["Auto"] + Looks.ORDER, func(i: int) -> void:
			pick.place = i - 1
			pick.sky = "clear")
		row.call(5, range(1, 11), func(i: int) -> void:
			pick.map = i
			pick.place = maxi(pick.place, 0))
		row.call(4, ["day", "night", "clear"] + SKY_NAMES, func(i: int) -> void:
			pick.place = maxi(pick.place, 0)
			var n: String = (["day", "night", "clear"] + SKY_NAMES)[i]
			pick["time" if i < 2 else "sky"] = n)

	v.add_child(_label(tr("Language"), 26))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var opts: Array = ["auto"]
	opts.append_array(I18n.LANGS)
	for code in opts:
		var lname: String = tr("Phone language") if code == "auto" else I18n.NAMES[code]
		var b := _button(lname, 22)
		b.custom_minimum_size = Vector2(260, 60)
		if code == I18n.choice:
			_paint(b, BTN_ON)
		else:
			_paint(b, BTN_OFF)
		b.pressed.connect(func():
			I18n.set_choice(code)
			Game.save_game()
			get_tree().reload_current_scene())
		grid.add_child(b)

	v.add_child(_label(tr("Chat"), 26))
	var chat_on := CheckButton.new()
	chat_on.text = tr("Show chat (off hides the bar in battle)")
	chat_on.add_theme_font_size_override("font_size", 22)
	chat_on.button_pressed = Chat.show_chat
	chat_on.toggled.connect(func(on): Chat.set_show(on))
	v.add_child(chat_on)
	var chat_set := _button(tr("Chat settings"), 22)
	_paint(chat_set, BTN_OFF)
	chat_set.pressed.connect(func():
		open_chat()
		chat_ui.settings_sheet.call_deferred())
	v.add_child(chat_set)

	v.add_child(_label(tr("Privacy"), 26))
	var stats := CheckButton.new()
	stats.text = tr("Send anonymous statistics and crash reports")
	stats.add_theme_font_size_override("font_size", 22)
	stats.button_pressed = Game.consent == 1
	stats.toggled.connect(func(on): Analytics.set_consent(on))
	v.add_child(stats)
	var pol := _button(tr("Privacy policy"), 22)
	_paint(pol, BTN_OFF)
	pol.pressed.connect(func(): OS.shell_open(Analytics.PRIVACY_URL))
	v.add_child(pol)

	v.add_child(_label(tr("Account"), 26))
	var status := _label(tr("Signed in with Google Play Games") if PlayGames.signed_in else tr("Not signed in. Sign in to keep your progress on a new phone."), 20)
	status.modulate = DIM
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	var g := _button(tr("Sign in with Google Play Games"), 24)
	_paint(g, BTN_MONEY)
	_side_icon(g, "account")
	g.pressed.connect(func():
		if not PlayGames.sign_in():
			status.text = tr("Google Play Games sign-in arrives when the game is set up on Google Play. Purchases use your phone's Google account and do not need it."))
	v.add_child(g)
	var glo := _button(tr("Icon glossary"), 24)
	_paint(glo, BTN_OFF)
	_side_icon(glo, "info")
	glo.pressed.connect(_glossary_popup)
	v.add_child(glo)
	var close := _button(tr("Close"), 26)
	close.pressed.connect(_close_popup)
	close.size_flags_horizontal = Control.SIZE_FILL
	outer.add_child(close)
	for b in v.find_children("*", "BaseButton", true, false):
		b.mouse_filter = Control.MOUSE_FILTER_PASS  # a drag that starts on a button scrolls


# ---------- popups, tips ----------

## A card over the game. A tap outside closes it; `outside` replaces that where the card needs an answer.
func _popup_box(title: String, outside := Callable()) -> VBoxContainer:
	_close_popup()
	popup = Control.new()
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(popup)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.035, 0.045, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	if not outside.is_valid():
		outside = func():
			_close_popup()
			_update_dynamic()
	_on_tap(center, outside)
	var box := PanelContainer.new()
	var frame := _box(PANEL, 12, Color("4a515a"))
	frame.set_content_margin_all(22)
	box.add_theme_stylebox_override("panel", frame)
	box.custom_minimum_size = Vector2(600, 0)
	center.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	box.add_child(v)
	v.add_child(_label(title, 42))
	return v


## A card with its title and an X in one row, and a back arrow where another card opened it.
func _popup_head(title: String, back := Callable()) -> VBoxContainer:
	var v := _popup_box(title)
	var t: Label = v.get_child(0)
	v.remove_child(t)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	if back.is_valid():
		h.add_child(_icon_button("back", back))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	h.add_child(_icon_button("close", func():
		_close_popup()
		_update_dynamic()))
	return v


func _icon_button(id: String, cb: Callable) -> Button:
	var b := _button("", 20)
	b.custom_minimum_size = Vector2(72, 72)
	_paint(b, BTN_OFF)
	_place_icon(b, id, Rect2(14, 12, 44, 44))
	b.pressed.connect(cb)
	return b


## Every icon of the game with its name and meaning (from Settings).
func _glossary_popup() -> void:
	var v := look.popup(tr("Icon glossary"), "gold", "info", {"back": _menu_popup, "h": 180,
		"under": [look.under(tr("Tap any icon in the game to see what it does."))]})
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = SCROLL_DEADZONE
	sc.custom_minimum_size = Vector2(0, maxf(400.0, size.y - _safe_top() - 440.0))
	v.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	sc.add_child(rows)
	var n := 0
	for g in Glossary.new().groups():
		var face: String = ["glory", "gold", "red", "lux", "teal", "green"][n % 6]
		n += 1
		var head := _label(g[0], 34)
		head.add_theme_color_override("font_color", GOLD)
		rows.add_child(head)
		for it in g[1]:
			var p := PanelContainer.new()
			var sb := _box(CARD, 12)
			sb.set_content_margin_all(2)
			sb.content_margin_right = 12
			p.add_theme_stylebox_override("panel", sb)
			rows.add_child(p)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 16)
			p.add_child(h)
			h.add_child(look.ray_pic(it[0], face, 56, Vector2(88, 84)))
			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tv.add_theme_constant_override("separation", -2)
			h.add_child(tv)
			tv.add_child(_label(it[1], 26))
			var what := _label(it[2], 21)
			what.modulate = DIM
			what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(what)
	_let_touches_scroll(rows)


## Tapping c shows the name and meaning of its icon for a moment. A drag still scrolls the list.
## id: an icon, or a place of Glossary.places() where the icon alone says too little. words: [name,
## meaning] of its own, for texts with numbers. A tap on a button inside c is only the button's.
func _hint_on(c: Control, id: String, words := []) -> void:
	id = Art.coin_id(id)
	c.set_meta("hint", id)
	if not words.is_empty():
		c.set_meta("hint_words", words)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var from := [Vector2.INF]
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				from[0] = e.global_position
			elif from[0].distance_to(e.global_position) < SCROLL_DEADZONE and not _on_button_in(c, e.global_position):
				_show_hint(c, str(c.get_meta("hint", id))))


func _on_button_in(c: Control, at: Vector2) -> bool:
	return c.find_children("*", "BaseButton", true, false).any(func(b): return b.is_visible_in_tree() and b.get_global_rect().has_point(at))


## Icon or place id -> [name, meaning].
func _icon_names() -> Dictionary:
	if _names.is_empty():
		_names = Glossary.new().by_id()
		_names.merge(Glossary.new().places())
	return _names


func _show_hint(at: Control, id: String) -> void:
	if hint_box != null and is_instance_valid(hint_box):
		hint_box.queue_free()
	var words: Array = at.get_meta("hint_words", _icon_names().get(id, []))
	if words.is_empty():
		return
	var p := PanelContainer.new()
	hint_box = p
	p.add_theme_stylebox_override("panel", _box(Color("f0ece2"), 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate.a = 0.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	add_child(p)
	for i in 2:
		var l := _label(words[i], [28, 22][i])
		l.add_theme_color_override("font_color", [Color("14171b"), Color("454b52")][i])
		v.add_child(l)
		l.custom_minimum_size.x = minf(ceilf(l.get_minimum_size().x) + 4.0, 440.0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_let_touches_scroll(p)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(p) or not is_instance_valid(at):
		return
	var r := at.get_global_rect()
	var y := r.position.y - p.size.y - 10.0
	p.position = Vector2(clampf(r.get_center().x - p.size.x / 2.0, 12.0, size.x - p.size.x - 12.0), y if y > 8.0 else r.end.y + 10.0)
	p.modulate.a = 1.0
	var tw := p.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)


func _close_popup() -> void:
	_pop_dyn.clear()
	if popup:
		popup.queue_free()
		popup = null


## Calls cb when the free area of c is tapped (what lies on it takes its own taps).
func _on_tap(c: Control, cb: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var down := [false]
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed and down[0]:
				cb.call()
			down[0] = e.pressed)


func _close_button() -> Button:
	var b := _button(tr("Close"), 26)
	b.pressed.connect(func():
		_close_popup()
		_update_dynamic())
	return b


## The two choices of a popup side by side, same size: the way out on the left, the main one on the right.
func _pair(v: VBoxContainer, left: Button, right: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for b in [left, right]:
		b.custom_minimum_size = Vector2(0, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(b)
	v.add_child(row)


## buttons: [text, callback, face colour (optional, grey if left out)]. Two go side by side.
func _popup(title: String, body: String, buttons: Array, outside := Callable()) -> void:
	var v := _popup_box(title, outside)
	var b := _label(body, 26)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var made: Array[Button] = []
	for spec in buttons:
		var btn := _button(spec[0], 26)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if spec.size() > 2:
			_paint(btn, spec[2])
		if spec.size() > 3:
			_side_icon(btn, spec[3])  # what you get, as its icon before the number
		var cb: Callable = spec[1]
		btn.pressed.connect(func():
			_close_popup()
			cb.call())
		made.append(btn)
	if made.size() == 2:
		var main_first: bool = buttons[0].size() > 2 and buttons[1].size() < 3
		_pair(v, made[1] if main_first else made[0], made[0] if main_first else made[1])
	else:
		for btn in made:
			v.add_child(btn)


func _toast(text: String) -> void:
	var l := _outlined(_label(text, 30))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.position = Vector2(-300, 160)
	l.size = Vector2(600, 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(l)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _show_tip() -> void:
	tip_lbl.text = tr(TIPS[Game.tutorial_step])
	tip_lbl.visible = true
	tip_lbl.position = Vector2(-320, -290 if Chat.show_chat else -170)
	tip_lbl.size = Vector2(640, 140)
	# the diamonds tip only explains: a player without diamonds to spend could never end it
	# (Wesley 2026-12-24: it stayed on the screen), so it goes by itself after a while
	if Game.tutorial_step == TIPS.size() - 1:
		get_tree().create_timer(TIP_INFO_S).timeout.connect(func():
			if Game.tutorial_step == TIPS.size() - 1:
				_advance_tip(TIPS.size()))


## Upgrading a troop completes tips 0 and 1; buying a troop slot completes tip 2.
func _advance_tip(done_step: int) -> void:
	var next := 2 if done_step == 1 else TIPS.size()
	if Game.tutorial_step < next:
		Game.tutorial_step = next
		Analytics.event("tutorial_step", {"step": next, "map": Game.map})
		if Game.tutorial_step < TIPS.size():
			_show_tip()
		else:
			tip_lbl.visible = false
		Game.save_game()


# ---------- widgets ----------

## Rows default to MOUSE_FILTER_STOP, which keeps a touch-drag from scrolling the list.
## Buttons pass touches on; everything else ignores them.
func _let_touches_scroll(node: Node) -> void:
	for c in node.get_children():
		if c is BaseButton:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		elif c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_PASS if c.has_meta("hint") else Control.MOUSE_FILTER_IGNORE
		_let_touches_scroll(c)


## Text; titles (34 px and up) use the title font.
func _label(text: String, fs: int) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	var f := title_font if fs >= 34 else label_font
	if f != null:
		l.add_theme_font_override("font", f)
	l.draw.connect(_draw_signs.bind(l))
	return l


const SIGNS := {"◆": "diamond", "★": "glory", "●": "gold", "✦": "sigil", "⚑": "coin"}


## Paints the diamond, glory, gold, Hero Sigil and Crest icons over the ◆, ★, ●, ✦ and ⚑ signs in a label's text.
func _draw_signs(l: Label) -> void:
	for k in SIGNS:
		var at := l.text.find(k)
		while at >= 0:
			var r := l.get_character_bounds(at)
			if r.size.x > 0.0:
				var s := r.size.x * 1.2
				l.draw_texture_rect(Art.icon(SIGNS[k]), Rect2(r.get_center() - Vector2(s, s) / 2.0, Vector2(s, s)), false)
			at = l.text.find(k, at + 1)


## For text over the battle.
func _outlined(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 8)
	return l


func _bar(fill: Color, back: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	var f := _box(fill, 6)
	f.border_color = fill.lightened(0.18)
	f.set_border_width_all(0)
	f.border_width_top = 5
	f.border_blend = true
	p.add_theme_stylebox_override("fill", f)
	p.add_theme_stylebox_override("background", _box(back, 6))
	return p


func _button(text: String, fs: int) -> Button:
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = text
	b.custom_minimum_size = Vector2(140, 76)  # prices are short (1.35K, 13.5K, 135K), so buttons can be narrow
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", fs)
	_paint(b, BTN)
	return b


## Colour of a button in every state: ink outline, darker lower edge, dark text on bright colours.
func _paint(b: Button, c: Color, radius := 10) -> void:
	b.add_theme_stylebox_override("normal", _key_box(c, radius))
	b.add_theme_stylebox_override("hover", _key_box(c.lightened(0.08), radius))
	b.add_theme_stylebox_override("pressed", _key_box(c.darkened(0.15), radius, true))
	b.add_theme_stylebox_override("disabled", _key_box(BTN_OFF, radius))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ink := Color("14110a") if c.get_luminance() > 0.5 else TEXT
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color("9aa2ab"))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.55))


## Button face: a tinted 9-slice picture (ink outline, darker lower edge), or flat for tabs (radius 0).
func _key_box(c: Color, radius: int, down := false) -> StyleBox:
	if radius == 0:
		var f := _box(c, 0)
		f.set_content_margin_all(6)
		f.border_color = INK
		f.border_width_top = 3
		f.border_width_right = 3
		return f
	var s := StyleBoxTexture.new()
	s.texture = preload("res://art/button_down.png") if down else preload("res://art/button.png")
	s.set_texture_margin_all(16)
	s.modulate_color = c
	s.set_content_margin_all(10)
	s.content_margin_top = 10 if down else 7
	s.content_margin_bottom = 11 if down else 13
	return s


func _paint_tab(b: Button, on: bool) -> void:
	_paint(b, BTN_ON if on else Color("181b20"), 0)


## Card or panel: flat colour with an ink outline (or the given border). Radius 0 = plain strip.
func _box(c: Color, radius: int, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	if border.a > 0:
		s.set_border_width_all(3)
		s.border_color = border
	elif radius > 0:
		s.set_border_width_all(2)
		s.border_color = INK
	return s


func _icon(id: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return t


func _gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, 0)
	return c


## Icon at a fixed place on a control.
func _alarm_clock() -> float:
	return alarm_at if alarm_at >= 0.0 else Events.now()


## Event button near a start or an end: it beats once a second, a little bigger and brighter.
func _pulse_event_btn() -> void:
	if event_btn == null:
		return
	var k := 0.0
	if _event_alarm and event_btn.visible:
		var ph := fposmod(_alarm_clock(), 1.0)
		k = pow(1.0 - ph, 3.0)   # quick swell at each second, slow fade
	event_btn.pivot_offset = event_btn.size * 0.5
	event_btn.scale = Vector2.ONE * (1.0 + 0.08 * k)
	event_pic.modulate = Color(1.0 + 0.45 * k, 1.0 + 0.4 * k, 1.0 + 0.2 * k)
	event_btn.self_modulate = Color(1.0 + 0.5 * k, 1.0 + 0.45 * k, 1.0 + 0.1 * k)


## Icon of an event type on the main screen's event button (on rest days: the next event's).
static func event_icon(type: String) -> String:
	return type if type in ["hunt", "horde"] else "castle"


func _place_icon(on: Control, id: String, r: Rect2) -> TextureRect:
	var t := _icon(id, 0)
	on.add_child(t)
	t.position = r.position
	t.size = r.size
	return t


## Icon right before a button's text (what it costs or does), the two together in the middle
## (Wesley, 2026-12-26). A Button only puts its icon at the edge, so an empty one keeps the room there,
## which also puts the text where it belongs, and _draw_side_icon paints the real one beside the text.
func _side_icon(b: Button, id: String, px := 46) -> void:
	if _no_icon == null:
		_no_icon = ImageTexture.create_from_image(Image.create_empty(88, 88, false, Image.FORMAT_RGBA8))
	if not b.has_meta("side_icon"):
		b.add_theme_constant_override("h_separation", 8)
		b.draw.connect(_draw_side_icon.bind(b))
	if str(b.get_meta("side_icon", "")) != id:
		b.set_meta("side_icon", id)
		b.queue_redraw()
	b.icon = _no_icon
	b.add_theme_constant_override("icon_max_width", px)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


var _no_icon: ImageTexture


func _draw_side_icon(b: Button) -> void:
	if b.icon != _no_icon:   # taken off: "Max"
		return
	b.draw_texture_rect(Art.icon(str(b.get_meta("side_icon"))), side_icon_rect(b), false,
		b.get_theme_color("icon_disabled_color") if b.disabled else Color.WHITE)


## Where the icon of _side_icon stands on its button.
func side_icon_rect(b: Button) -> Rect2:
	var px := float(b.get_theme_constant("icon_max_width"))
	var gap := float(b.get_theme_constant("h_separation"))
	var sb := b.get_theme_stylebox({BaseButton.DRAW_PRESSED: "pressed", BaseButton.DRAW_HOVER_PRESSED: "pressed", BaseButton.DRAW_DISABLED: "disabled"}.get(b.get_draw_mode(), "normal"))
	var left := sb.get_margin(SIDE_LEFT)
	var top := sb.get_margin(SIDE_TOP)
	var room := b.size - Vector2(left + sb.get_margin(SIDE_RIGHT), top + sb.get_margin(SIDE_BOTTOM))
	var w := px
	if b.text != "":
		var wrap := room.x - px - gap if b.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
		w += gap + b.get_theme_font("font").get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, wrap, b.get_theme_font_size("font_size")).x
	return Rect2(left + maxf(0.0, (room.x - w) / 2.0), top + (room.y - px) / 2.0, px, px)


## Tab at the bottom: only its icon.
func _tab_button(id: String, px := 72) -> Button:
	var b := _button("", 20)
	b.custom_minimum_size = Vector2(0, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.icon = Art.icon(id)
	b.add_theme_constant_override("icon_max_width", px)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


## Button text that starts with ◆ or ★ shows the diamond or glory icon instead of the sign.
func set_price(b: Button, text: String) -> void:
	b.icon = null
	for k in ["◆", "★"]:
		if text.contains(k):
			_side_icon(b, "diamond" if k == "◆" else "glory")
			text = text.replace(k + " ", "").replace(k, "")
	b.text = text


## Dark plate with an icon and a number, over the battle.
func _chip(id: String, l: Label) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _box(HUD_PLATE, 10, HUD_EDGE)
	s.set_content_margin_all(6)
	s.content_margin_right = 16
	p.add_theme_stylebox_override("panel", s)
	_hint_on(p, id)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	h.add_child(_icon(id, 40))
	l.remove_theme_font_override("font")
	_outlined(l)
	h.add_child(l)
	return p


## The other moneys, in the row under the life bar (Wesley, 2026-12-28): a chip without a plate.
func _small_chip(id: String, l: Label) -> PanelContainer:
	var p := _chip(id, l)
	var s := _box(Color(0, 0, 0, 0), 0)
	s.set_content_margin_all(0)
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.set_meta("small", true)
	var h: HBoxContainer = p.get_child(0)
	h.add_theme_constant_override("separation", 5)
	(h.get_child(0) as Control).custom_minimum_size = Vector2(30, 30)
	return p


## [[icon id, label], ...] side by side for that row. It lives in the row (head_box) through every refresh.
func _money_row(items: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	for it in items:
		h.add_child(_small_chip(it[0], it[1]))
	h.set_meta("stays", true)
	return h


## Puts the moneys in their place of a row just built: at the right end, or in the middle when a button
## is there. Long numbers get smaller, so everything fits.
func _place_money(row: HBoxContainer, money: Control) -> void:
	var here := row.get_children().filter(func(c): return c != money and not c.is_queued_for_deletion())
	var last: Node = null if here.is_empty() else here[-1]
	if not here.any(func(c): return c.has_meta("spacer")):
		row.add_child(_spacer())
	elif last is Button:
		row.add_child(_spacer())
		row.move_child(last, -1)
		row.move_child(money, -3)
		return
	row.move_child(money, -1)


func _fit_money(money: Control) -> void:
	var n := 0
	for c in money.get_children():
		n += str(c.get_child(0).get_child(1).text).length()
	var fs := 25 if n <= 13 else 22 if n <= 17 else 19
	if int(money.get_meta("fs", 0)) != fs:
		money.set_meta("fs", fs)
		for c in money.get_children():
			c.get_child(0).get_child(1).add_theme_font_size_override("font_size", fs)


## Frees what a row held for the last tab, never the moneys.
func _clear_row(row: Control) -> void:
	for c in row.get_children():
		if not c.has_meta("stays"):
			c.queue_free()


## Square HUD button on the right side of the battle, only a picture.
func _square(on: Control, id: String, y: float) -> Button:
	var b := _button("", 20)
	b.custom_minimum_size = Vector2(HUD_SQUARE, HUD_SQUARE)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.position = Vector2(-16 - HUD_SQUARE, y)
	b.size = b.custom_minimum_size
	_paint(b, BTN_OFF)
	on.add_child(b)
	_place_icon(b, id, Rect2(8, 6, 48, 48))
	return b


## Red dot on the corner of a button: something is waiting.
func _dot(on: Control) -> Panel:
	var d := Panel.new()
	d.add_theme_stylebox_override("panel", _box(Color("e2503f"), 11))
	d.position = Vector2(on.custom_minimum_size.x - 18, -6)
	d.size = Vector2(22, 22)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.set_meta("on_top", true)
	on.add_child(d)
	return d
