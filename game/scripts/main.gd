extends Control
## Main screen, built in code: battle lane on top, HUD over it, tabbed panel below
## (Army | Heroes | Towers | Shop). Quick-purchase icons (Boost) sit on the left of the lane,
## the menu (sound, language, Google Play Games) on the top right.

# Button colour = what you pay with: gold, violet = diamonds, orange = glory, green = real money or
# a reward to collect, bone = watch an ad, grey = everything else.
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
const SCROLL_DEADZONE := 28     # px a finger must move before the list scrolls
const HOLD_DELAY := 0.4         # s before hold-to-buy starts repeating
const HOLD_GAP_START := 0.3     # first gap between repeated buys
const HOLD_GAP_MIN := 0.05      # fastest repeat
const HOLD_SPEEDUP := 0.85      # each repeat the gap shrinks by this factor
const TIPS := [
	"Your army marches up on its own. Defeat the orcs counted at the top, or reach the top of the lane, to clear the map.",
	"Tap a troop in the Army tab to upgrade it with gold. Upgrades raise damage and units per second. Hold the button to buy fast.",
	"Diamonds unlock new troops, heroes and towers. You earn them by clearing new maps.",
]

var battle: BattleView
var title_font: Font
var label_font: Font
var gold_lbl: Label
var gem_lbl: Label
var glory_lbl: Label
var sigil_lbl: Label
var level_lbl: Label
var map_lbl: Label
var orcs_lbl: Label
var hint_box: PanelContainer
var _names := {}               # icon id -> [name, meaning], for _show_hint
var _top_hud: Array = []        # top HUD controls, moved below the camera notch / status bar
var _boost_offer_until := 0.0   # boost button shows for a minute after opening/returning to the app
var boost_btn: Button
var banner: ColorRect
var daily_dot: Control
var boost_lbl: Label
var hp_bar: ProgressBar
var hp_lbl: Label
var scroll: ScrollContainer
var list: VBoxContainer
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
var pass_lbl: Label
var pass_dot: Control
var event_btn: Button
var event_lbl: Label
var event_dot: Control
var _hold_btn: Button = null
var _hold_action: Callable
var _hold_t := 0.0
var _hold_gap := HOLD_GAP_START
var chat_bar: Button
var chat_bar_text: RichTextLabel
var chat_badge: Label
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
	for t in ["army", "heroes", "towers", "shop"]:
		var b := _tab_button(t)
		b.pressed.connect(_on_tab.bind(t))
		tabs.add_child(b)
		tab_btns[t] = b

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
	gold_chip.position = Vector2(16, 12)
	battle.add_child(gold_chip)
	gem_lbl = _label("", 30)
	var gem_chip := _chip("diamond", gem_lbl)
	gem_chip.position = Vector2(16, 78)
	battle.add_child(gem_chip)
	glory_lbl = _label("", 30)
	var glory_chip := _chip("glory", glory_lbl)
	glory_chip.position = Vector2(16, 144)
	battle.add_child(glory_chip)
	# Hero Sigils, always in view under Glory (Wesley, 2026-12-23)
	sigil_lbl = _label("", 30)
	var sigil_chip := _chip("sigil", sigil_lbl)
	sigil_chip.position = Vector2(16, 210)
	battle.add_child(sigil_chip)
	# level, map and the orcs to defeat
	var plate := _plate(battle, 12.0, ["level", "map"])
	level_lbl = plate.get_meta("level")
	map_lbl = plate.get_meta("map")
	orcs_lbl = plate.get_meta("orcs")

	# settings: gear icon below level and map (top right)
	var menu := _square("settings", 126)
	menu.pressed.connect(_menu_popup)
	# daily rewards and missions below the gear, red dot when a reward is waiting
	var daily := _square("daily", 208)
	daily_dot = _dot(daily)
	daily.pressed.connect(_daily_popup)
	var mis := _square("missions", 290)
	missions_dot = _dot(mis)
	missions_dot.visible = false
	mis.pressed.connect(_missions_popup)
	# Hero Pass below the missions, with the maps toward the next step under it
	var pass_btn := _square("heropass", 372)
	pass_dot = _dot(pass_btn)
	pass_btn.pressed.connect(pass_ui.open)
	pass_lbl = _outlined(_label("", 20))
	pass_lbl.position = Vector2(-14, 72)
	pass_lbl.size = Vector2(100, 30)
	pass_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pass_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_btn.add_child(pass_lbl)
	var offer_btn := offers_ui.build_button()

	# quick purchases (left side of the lane)
	# gold button with a lightning bolt; shows the time left while a boost runs
	boost_btn = Button.new()
	boost_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	boost_btn.custom_minimum_size = Vector2(92, 92)
	boost_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	boost_btn.position = Vector2(16, -90)
	boost_btn.size = Vector2(92, 92)
	_paint(boost_btn, Color("a86f17"))
	boost_btn.pressed.connect(_boost_popup)
	battle.add_child(boost_btn)
	_place_icon(boost_btn, "boost", Rect2(12, 8, 68, 68))
	boost_lbl = _outlined(_label("", 22))
	boost_lbl.position = Vector2(-10, 92)
	boost_lbl.size = Vector2(112, 30)
	boost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boost_btn.add_child(boost_lbl)

	# 3-day castle events (Tue-Thu, Fri-Sun): green castle button below Boost with the time left
	# and the room rank; it switches the whole screen to the castle
	event_btn = Button.new()
	event_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	event_btn.custom_minimum_size = Vector2(92, 92)
	event_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	event_btn.position = Vector2(16, 44)
	event_btn.size = Vector2(92, 92)
	_paint(event_btn, Color("3f5f34"))
	event_btn.pressed.connect(open_events)
	battle.add_child(event_btn)
	_place_icon(event_btn, "castle", Rect2(13, 9, 66, 66))
	event_lbl = _outlined(_label("", 20))
	event_lbl.position = Vector2(-14, 90)
	event_lbl.size = Vector2(120, 60)
	event_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_btn.add_child(event_lbl)
	event_dot = _dot(event_btn)
	event_btn.visible = false

	for c in [gold_chip, gem_chip, glory_chip, sigil_chip, plate, menu, daily, mis, pass_btn, offer_btn]:
		c.set_meta("base_y", c.position.y)
		_top_hud.append(c)
	_apply_safe_area.call_deferred()
	get_viewport().size_changed.connect(_apply_safe_area)

	tip_lbl = _outlined(_label("", 26))
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tip_lbl.visible = false
	tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(tip_lbl)
	_build_chat_bar()


## Dark plate at the top right: icons with numbers (level, map) and the orcs under them. Its labels are metas.
func _plate(on: Control, y: float, ids: Array) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _box(Color(0.05, 0.06, 0.07, 0.8), 10)
	s.set_content_margin_all(8)
	s.content_margin_left = 14
	s.content_margin_right = 14
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(p)
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_left = -16
	p.offset_right = -16
	p.offset_top = y
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	for id in ids:
		var st := _stat_box(id, 28, 36)
		h.add_child(st)
		p.set_meta(id, st.get_child(1))
	var o := _stat_box("orcs", 24, 34)
	o.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(o)
	p.set_meta("orcs", o.get_child(1))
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
	gold_lbl.text = Game.fmt(Game.gold)
	gem_lbl.text = Game.grouped(Game.diamonds)
	glory_lbl.text = Game.grouped(Game.points)
	sigil_lbl.text = Game.grouped(Game.sigils)
	level_lbl.text = str(Game.level())
	map_lbl.text = str(Game.map)
	orcs_lbl.text = "%d / %d" % [s.kills, s.kill_target]
	hp_bar.max_value = float(Game.B.base_hp)
	hp_bar.value = s.base_hp
	hp_lbl.text = "%d / %d" % [ceili(s.base_hp - 0.001), int(Game.B.base_hp)]
	var left := Game.boost_left()
	boost_lbl.text = _clock(left) if left > 0 else ""
	# offer for a minute after opening/returning to the app; always while a boost runs
	boost_btn.visible = left > 0 or _now() < _boost_offer_until
	daily_dot.visible = Game.daily_ready()
	banner.visible = not Game.no_ads()
	chat_bar.visible = Chat.show_chat
	chat_badge.get_parent().visible = Chat.unread > 0
	_process_hold(delta)
	_refresh_t += delta
	if _refresh_t > 0.25:
		_refresh_t = 0.0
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
		pass_lbl.text = ""   # progress shows inside the pass card (Wesley, 2026-12-23)
		offers_ui.update()
		var ei := Events.info()
		event_btn.visible = not ei.is_empty()
		if event_btn.visible:
			var live := Events.playing()
			var ev_left: float = (float(Events.st.play_end) if live else (float(ei.start) if ei.phase == "rest" else float(ei.end))) - Events.now()
			event_lbl.text = _days_clock(maxf(0.0, ev_left)) + ("\n#%d" % Events.my_rank if live and Events.my_rank > 0 else "")
			event_dot.visible = Events.any_ready()
		_check_event_result()
		_update_dynamic()


# ---------- chat ----------

## Live chat bar over the bottom of the lane: the last 2 messages and an unread count. Tap to open.
func _build_chat_bar() -> void:
	chat_bar = _button("", 20)
	chat_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	chat_bar.offset_left = 12
	chat_bar.offset_right = -12
	chat_bar.offset_top = -104
	chat_bar.offset_bottom = -10
	for st in ["normal", "hover", "pressed", "focus"]:
		chat_bar.add_theme_stylebox_override(st, _box(Color(0.05, 0.06, 0.07, 0.8), 14))
	chat_bar.pressed.connect(open_chat)
	battle.add_child(chat_bar)
	_place_icon(chat_bar, "chat", Rect2(14, 25, 44, 44))
	chat_bar_text = RichTextLabel.new()
	chat_bar_text.bbcode_enabled = true
	chat_bar_text.scroll_active = false
	chat_bar_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	chat_bar_text.clip_contents = true
	chat_bar_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_bar_text.add_theme_font_size_override("normal_font_size", 22)
	chat_bar_text.add_theme_font_size_override("bold_font_size", 22)
	chat_bar_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	chat_bar_text.offset_left = 70
	chat_bar_text.offset_right = -64
	chat_bar_text.offset_top = 14
	chat_bar_text.offset_bottom = -8
	chat_bar.add_child(chat_bar_text)
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", _box(RED, 20))
	dot.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dot.position = Vector2(-56, -20)
	dot.size = Vector2(44, 40)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_bar.add_child(dot)
	chat_badge = _label("", 20)
	chat_badge.set_anchors_preset(Control.PRESET_FULL_RECT)
	chat_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chat_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.add_child(chat_badge)
	Chat.messages_changed.connect(_update_chat_bar)
	_update_chat_bar()


func _update_chat_bar() -> void:
	if chat_bar_text == null:
		return
	chat_badge.text = str(Chat.unread) if Chat.unread < 99 else "99+"
	var shown := Chat.visible_msgs().filter(func(x): return not x.get("hidden", false))
	var lines: Array = []
	for msg in shown.slice(maxi(0, shown.size() - 2)):
		lines.append("[b][color=%s]%s[/color][/b] %s" % [ChatUI.name_color(str(msg.u)), ChatUI.esc(str(msg.n)), ChatUI.esc(Chat.mask(str(msg.t)))])
	if lines.is_empty():
		lines.append(tr("Chat is offline") if not Chat.online else (tr("Connecting...") if not Chat.connected else tr("No messages yet. Say hello!")))
		lines.append("[color=#9ea3aa]%s[/color]" % tr("Tap to open the chat"))
	chat_bar_text.text = "\n".join(lines)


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
		c.position.y = float(c.get_meta("base_y")) + inset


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
	_dyn.clear()
	match tab:
		"army":
			# header: army rate on the left, troops alive on the right
			var hh := HBoxContainer.new()
			hh.add_child(_gap(6))
			var rate := _stat_box("rate", 30, 46)
			hh.add_child(rate)
			var mid := _gap(0)
			mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hh.add_child(mid)
			var alive := _stat_box("troops", 30, 46)
			hh.add_child(alive)
			hh.add_child(_gap(10))
			_dyn.append(func():
				rate.get_child(1).text = "%.1f" % _army_rate()
				alive.get_child(1).text = str(battle.sim.troops_alive()))
			list.add_child(hh)
			list.add_child(_reset_row())
			for id in Game.owned_troops:
				list.add_child(_troop_row(Game.troop_def(id)))
			if Game.empty_slots() > 0:
				list.add_child(_empty_slot_row())  # one card at a time; the next appears after a pick
			if Game.troop_slot_cost() >= 0 and Game.empty_slots() == 0:
				list.add_child(_troop_slot_row())
		"heroes":
			_build_squad(Game.all_heroes(), "heroes")
		"towers":
			_build_squad(Game.B.towers, "towers")
		"shop":
			_build_shop()
	_let_touches_scroll(list)
	_update_dynamic()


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


## Army row: tap it to open the troop card (details and upgrades).
func _troop_row(t: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 0)  # as tall as the picture: the level sits inside it
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(CARD, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	# only the troop icon opens the troop card (ranks and stats)
	var ib := Button.new()
	ib.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ib.custom_minimum_size = Vector2(108, 108)
	ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib.add_theme_stylebox_override("normal", _box(CARD.lightened(0.06), 10))
	ib.add_theme_stylebox_override("hover", _box(CARD.lightened(0.12), 10))
	ib.add_theme_stylebox_override("pressed", _box(CARD.darkened(0.1), 10))
	h.add_child(ib)
	# "Lv N" inside the picture frame, so the row is only as tall as the picture (Wesley, 2026-12-23)
	var ic := VBoxContainer.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.alignment = BoxContainer.ALIGNMENT_CENTER
	ic.add_theme_constant_override("separation", -4)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ib.add_child(ic)
	var icon := UnitIcon.make(t, 96)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.add_child(icon)
	var lv_l := _corner_level(icon, 19)   # attack type bottom-left, level bottom-right
	ib.pressed.connect(_troop_popup.bind(t))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(tr(t.name), 28))
	var sub := VBoxContainer.new()
	v.add_child(sub)
	# gold level up: only buys (hold to buy fast)
	var level_up := func():
		if Game.buy_troop_level(t):
			Game.setup_sim(battle.sim)
			_advance_tip(1)
			return true
		return false
	var up := _gold_button(func(): return Game.troop_cost(t), level_up)
	up.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(up)
	_dyn.append(func():
		lv_l.text = tr("Lv %d") % (Game.troop_level(t.id) + 1)  # level shown from 1
		# attack, life, then troops per second (Wesley, 2026-12-23)
		_fill_stats(sub, [["damage", Game.fmt(_troop_dmg(t))], ["life", Game.fmt(_troop_hp(t))], ["rate", "%.2f/s" % battle.sim.troop_rate(t.id)]], 22, 3))
	return card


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


## "Lv N" shown under a unit's picture in lists (instead of the level icon).
func _level_label(fs: int) -> Label:
	var l := _label("", fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _troop_dmg(t: Dictionary) -> float:
	var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id), t)
	return float(t.atk) * battle.sim.troop_mult(t.id) * (1.0 + g.atk) * (1.0 + battle.sim.army_bonus)


func _troop_hp(t: Dictionary) -> float:
	var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id), t)
	return float(t.hp) * battle.sim.troop_mult(t.id) * (1.0 + g.hp) * (1.0 + battle.sim.army_bonus)


const RANK_ICON := {"atk": "damage", "hp": "life", "speed": "movespeed", "atk_speed": "attackspeed", "area": "area"}


## Troop card: every number as an icon, and the next diamond rank with what it adds.
func _troop_popup(t: Dictionary) -> void:
	var v := _popup_head(tr(t.name))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	v.add_child(top)
	var big := UnitIcon.make(t, 190)
	top.add_child(big)
	_role_hint(big)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 14)
	top.add_child(side)
	var lines: Array = []
	for i in 3:
		lines.append(VBoxContainer.new())
		side.add_child(lines[i])
	var plate := PanelContainer.new()
	var pb := _box(CARD, 12)
	pb.set_content_margin_all(16)
	plate.add_theme_stylebox_override("panel", pb)
	v.add_child(plate)
	var info := VBoxContainer.new()
	plate.add_child(info)
	var foot := HBoxContainer.new()
	v.add_child(foot)
	var next := VBoxContainer.new()
	next.alignment = BoxContainer.ALIGNMENT_CENTER
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(next)
	_pop_dyn.append(func():
		var r := Game.troop_rank(t.id)
		var g := BattleSim.gem_bonus(Game.B, r, t)
		var area: float = max(float(t.get("splash", 0.0)), float(g.area))
		_fill_stats(lines[0], [["levelup", tr("Lv %d") % (Game.troop_level(t.id) + 1)]], 32)
		_fill_stats(lines[1], [["rank", "%d / %d" % [r, int(Game.B.gem_upgrade.max)]]], 32)
		_fill_stats(lines[2], [["area", "%.2f" % area] if area > 0.0 else ["single", ""]], 32)
		_fill_stats(info, [
			["life", Game.fmt(_troop_hp(t))],
			["damage", Game.fmt(_troop_dmg(t))],
			["attackspeed", "%.2f" % ((1.0 + float(g.atk_speed)) / float(t.cd))],
			["rate", "%.2f" % battle.sim.troop_rate(t.id)],
			["movespeed", "%.1f" % (float(t.speed) * (1.0 + float(g.speed)))],
			["range", str(t.range)],
		], 28, 3)
		next.visible = Game.rank_cost(t.id) >= 0
		if next.visible:
			var e := Game.next_rank_stat(t.id)
			var step: String = ("+%.2f" % float(e[1])) if e[0] == "area" else ("+%d%%" % int(round(float(e[1]) * 100)))
			_fill_stats(next, [["rank", "%d :" % (r + 1)], [RANK_ICON[e[0]], step]], 26))
	var rank := _button("", 28)
	_paint(rank, BTN_GEM)
	rank.custom_minimum_size = Vector2(230, 80)
	rank.size_flags_horizontal = Control.SIZE_SHRINK_END
	foot.add_child(rank)
	var price := _button_row(rank)
	price.add_child(_icon("levelup", 44))
	price.add_child(_icon("diamond", 44))
	var n := _label("", 28)
	n.add_theme_color_override("font_color", Color("14110a"))
	price.add_child(n)
	rank.pressed.connect(func():
		var c := Game.rank_cost(t.id)
		if c >= 0 and not need_gems(c) and Game.buy_rank(t.id):
			Game.setup_sim(battle.sim)
			_update_dynamic())
	_pop_dyn.append(func():
		var c := Game.rank_cost(t.id)
		price.visible = c >= 0
		n.text = str(c)
		rank.text = tr("Max") if c < 0 else ""
		rank.disabled = c < 0
		_dim_poor(rank, maxi(c, 0)))
	_update_dynamic()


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


## Reset (prestige): start again from map 1 with troop levels at 0, for points that level heroes and towers.
func _reset_row() -> Control:
	# no text: the button shows the Glory you would get now; its card explains the rest
	var row := _row(tr("Prestige"), func(): return "", _icon("prestige", 72))
	var b := _button("", 28)
	_paint(b, BTN_GLORY)
	b.pressed.connect(_reset_popup)
	_side_icon(b, "glory")
	_dyn.append(func():
		var g := Game.reset_gain()
		b.disabled = g <= 0   # on only when there is Glory to take
		b.text = "+%s" % Game.fmt(g))
	_add_btn(row, b)
	return row


## Prestige card: what you get, what goes back to the start, what you keep, then Cancel / Confirm.
func _reset_popup() -> void:
	var g := Game.reset_gain()
	var v := _popup_box(tr("Prestige"))
	var big: Label = _outlined(_label("+ ★ %s" % Game.grouped(g), 60))
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(big)
	var gl := _label(tr("Glory to level up heroes and towers"), 22)
	gl.modulate = DIM
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(gl)
	for part in [[tr("Goes back to the start"), [tr("Map 1"), tr("Gold to 0"), tr("Troops: you choose them again, 1 of 3 for each slot, at Lv 1")], Color("e07a5f")],
			[tr("You keep"), [tr("Diamonds"), tr("Troop slots and ranks"), tr("Heroes and towers with their levels"), tr("Glory")], GREEN]]:
		var t := _label(part[0], 26)
		t.add_theme_color_override("font_color", part[2])
		v.add_child(t)
		for line in part[1]:
			var l := _label("•  " + line, 22)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
	var no := _button(tr("Cancel"), 26)
	_paint(no, BTN_OFF)
	no.pressed.connect(_close_popup)
	var yes := _button("+%s" % Game.grouped(g), 26)  # icon then amount, like everywhere (Wesley, 2026-12-23)
	_paint(yes, BTN_GLORY)
	_side_icon(yes, "glory")
	yes.pressed.connect(func():
		_close_popup()
		if Game.do_reset():
			battle.start()
			_refresh()
			_toast("★ +%d" % g))
	_pair(v, no, yes)


## Once, when Prestige first opens (map min_map reached): what it is and how it works.
func _prestige_intro() -> void:
	_popup(tr("Prestige is open"), tr("You can now start again from map 1 for Glory (★). The farther you got, the more Glory you get. Glory levels up heroes and towers, and their levels stay forever, so every run goes farther. Gold and troop levels start over; diamonds, slots, ranks, heroes and towers stay. Find it in the Army tab."), [
		[tr("Got it"), func(): pass, BTN_GLORY],
	])


## Empty army slot: "Add" offers 1 of 3 random troops.
func _empty_slot_row() -> Control:
	var r := _row(tr("Add"), tr("Add a troop: choose 1 of 3"))
	var b := _button(tr("Add"), 24)
	b.pressed.connect(func():
		if Game.open_slot_offer():
			_troop_choice_popup())
	_add_btn(r, b)
	return r


## Buy a new army slot with diamonds.
func _troop_slot_row() -> Control:
	var row := _row(tr("New troop"), "")
	# a choice closed without picking (tap outside) stays open: the button shows it again,
	# and the list turns this row into the slot's Add row (Wesley's stuck Add, 2026-12-23)
	var add := func():
		if not Game.troop_offer.is_empty():
			_troop_choice_popup()
		elif Game.buy_troop_slot():
			_advance_tip(3)
			_refresh()
			_troop_choice_popup()
	_add_btn(row, _gem_button(func(): return Game.troop_slot_cost(), add, tr("Add")))
	return row


## Heroes / towers: 3x3 grid (rows = tiers). Tap a card for details, buying and levelling
## (diamonds). Up to 3 join the battle; a new choice starts on the next map.
func _build_squad(defs: Array, icon_id: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_child(_gap(6))
	var head := _stat_box(icon_id, 30, 46)
	hb.add_child(head)
	_dyn.append(func():
		var n := 0
		for d in defs:
			if Game.is_selected(d) and not Game.is_warden(d):
				n += 1
		head.get_child(1).text = "%d / %d" % [n, Game.MAX_SQUAD])
	list.add_child(hb)
	var note := _label(tr("Tap a card for details. Changes start on the next map."), 20)
	note.modulate = DIM
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(grid)
	for d in defs:
		grid.add_child(_squad_card(d))


func _squad_card(d: Dictionary) -> Control:
	var tower := not Game.is_hero(d)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 200)   # shorter: the level sits in the top corner (Wesley, 2026-12-23)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_stylebox_override("hover", _box(CARD.lightened(0.08), 10))
	b.add_theme_stylebox_override("pressed", _box(CARD.darkened(0.1), 10))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var icon := UnitIcon.make(d, 120, tower, not tower)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var lv_l := _level_label(20)
	lv_l.position = Vector2(10, 6)
	lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lv_l)   # top-left corner of the card, beside the picture
	var name_l := _label(tr(d.name), 20)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_l)
	var st := VBoxContainer.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(st)
	_dyn.append(func():
		icon.locked = not Game.owns(d)
		icon.queue_redraw()
		var items: Array = []
		if not Game.owns(d):
			items = [["sigil", str(int(Game.B.stars.warden_sigils))] if Game.is_warden(d) else ["diamond", str(int(d.diamonds))]]
		lv_l.visible = Game.owns(d)
		lv_l.text = tr("Lv %d") % (Game.squad_level(d) + 1)  # shown from 1, like troops
		if Game.owns(d):
			if not tower and Game.stars(d) > 0:
				items.append(["star", str(Game.stars(d))])
			if Game.is_selected(d):
				items.append(["check", ""])
		_fill_stats(st, items, 20, items.size(), true, false)  # the whole card is a button
		b.add_theme_stylebox_override("normal", _box(CARD, 10, GREEN if Game.is_selected(d) else Color(0, 0, 0, 0))))
	b.pressed.connect(_squad_popup.bind(d))
	return b


func _squad_stats(d: Dictionary) -> Array:
	var tower := not Game.is_hero(d)
	var lv := Game.squad_level(d)
	var mult := BattleSim.squad_mult(Game.B, lv) if tower else BattleSim.hero_mult(Game.B, lv)
	var ld := BattleSim.leveled(Game.B, d, lv)
	var k: float = float(ld.dmg_k) if tower else 1.0
	var items: Array = [["levelup", (tr("Lv %d") % (lv + 1)) + (" / %d" % (Game.level_cap(d) + 1) if Game.owns(d) else "")]]
	if not tower:
		var hps := int(round(float(d.get("hp_share", 0.0)) * 100.0 * (1.0 + float(Game.B.prestige.share_per_level) * lv)))
		items.append(["life", "%s + %d%%" % [Game.fmt(float(d.hp) * mult), hps], "army"] if hps > 0 else ["life", Game.fmt(float(d.hp) * mult)])  # + a share of the army's life
	items.append(["range", Game.num(float(ld.range))])
	if float(d.atk) > 0:
		var share := int(float(d.share) * 100.0 * k * (1.0 + float(Game.B.prestige.share_per_level) * lv))
		items.append(["damage", "%s + %d%%" % [Game.fmt(float(d.atk) * mult * k), share], "army"])
	if Game.B.get("level_gains", {}).get(str(d.id), {}).has("atk_speed"):
		items.append(["attackspeed", "%.2f/s" % (1.0 / float(ld.cd))])
	# what this unit's level adds to the whole army's damage and life right now
	items.append(["armybonus", "+%d%%" % int(round(BattleSim.army_bonus_for(Game.B, lv) * 100)), "damage", "life"])
	return items + _power(ld)


func _squad_popup(d: Dictionary) -> void:
	var tower := not Game.is_hero(d)
	if not tower:
		_hero_popup(d)
		return
	var v := _popup_box(tr(d.name))
	var icon := UnitIcon.make(d, 180, tower, not tower)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	_role_hint(icon)
	var info := VBoxContainer.new()
	v.add_child(info)
	_fill_stats(info, _squad_stats(d), 26)
	if not Game.owns(d):
		var buy := _button(tr("Buy") + "  %d" % int(d.diamonds), 28)
		_paint(buy, BTN_GEM)
		_side_icon(buy, "diamond")
		_dim_poor(buy, int(d.diamonds))
		buy.pressed.connect(func():
			if not need_gems(int(d.diamonds)) and Game.buy_squad(d):
				_refresh()
				_squad_popup(d))
		_pair(v, _close_button(), buy)
	else:
		var capped: bool = Game.squad_level(d) >= Game.level_cap(d)
		v.add_child(_wallet(false))
		var up := _cost_button(tr("Max level %d") % (Game.level_cap(d) + 1) if capped else tr("Level up"), "" if capped else "glory", Game.level_cost(d), BTN_GLORY, capped or Game.points < Game.level_cost(d))
		v.add_child(_glory_hint(d))
		up.pressed.connect(func():
			if Game.level_squad(d):
				_squad_popup(d))
		v.add_child(up)
		var sel := Game.is_selected(d)
		var join := _button(tr("Remove from battle") if sel else tr("Add to battle"), 26)
		join.disabled = not sel and Game.selection(d).size() >= Game.MAX_SQUAD
		join.pressed.connect(func():
			Game.toggle_select(d)
			_toast(tr("Changes start on the next map"))
			_squad_popup(d))
		v.add_child(join)
		if join.disabled:
			var full := _label(tr("Max %d in battle. Remove one first.") % Game.MAX_SQUAD, 20)
			full.modulate = DIM
			v.add_child(full)
		v.add_child(_close_button())


# ---------- hero card: level, stars and their five rows ----------

func _hero_popup(d: Dictionary) -> void:
	var v := _popup_box(tr(d.name))
	v.add_theme_constant_override("separation", 10)
	v.add_child(_wallet(true))
	var owned := Game.owns(d)
	var st := Game.stars(d)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	var icon := UnitIcon.make(d, 150, false, true)
	icon.locked = not owned
	top.add_child(icon)
	_role_hint(icon)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 6)
	top.add_child(side)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in HeroPowers.MAX_STARS:
		row.add_child(HeroStar.make(i < st, 44))
	side.add_child(row)
	var cost := Game.star_cost(d)
	if Game.is_warden(d) and not owned:
		cost = int(Game.B.stars.warden_sigils)
	var to := _label(tr("All stars") if cost < 0 else (tr("Hero Sigils to unlock") if not owned else tr("Hero Sigils for star %d") % (st + 1)), 20)
	to.modulate = DIM
	to.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(to)
	if cost > 0:
		var bar := _bar(BTN_GEM, Color("14171b"))
		bar.custom_minimum_size = Vector2(0, 26)
		bar.max_value = cost
		bar.value = mini(Game.sigils, cost)
		side.add_child(bar)
		var n := _label("%d / %d" % [Game.sigils, cost], 18)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bar.add_child(n)
		n.set_anchors_preset(Control.PRESET_FULL_RECT)
		if owned:
			var sb := _cost_button(tr("Star up"), "sigil", cost, BTN_GEM, Game.sigils < cost, 22)
			sb.custom_minimum_size = Vector2(0, 58)
			sb.pressed.connect(func():
				if Game.star_up(d):
					_toast(tr("%s reached star %d") % [tr(d.name), Game.stars(d)])
					_refresh()
					_hero_popup(d))
			side.add_child(sb)
	var info := VBoxContainer.new()
	v.add_child(info)
	_fill_stats(info, _squad_stats(d), 24)
	if owned:
		var ob := _label(tr("Owned bonus +%d%%") % int(round(HeroPowers.owned_bonus(Game.B, st) * 100.0)), 20)
		ob.modulate = GREEN
		v.add_child(ob)
	v.add_child(_section(tr("STARS")))
	var rows := _star_rows(d)
	for i in rows.size():
		var on := i < st
		var card := PanelContainer.new()
		var cb := _box(CARD, 8, GOLD if on else Color(0, 0, 0, 0))
		cb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", cb)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		h.add_child(HeroStar.make(on, 30))
		var num := _label(str(i + 1), 20)
		num.modulate = DIM
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(num)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		h.add_child(tv)
		var t := _label(rows[i][0], 21)
		if on:
			t.modulate = GOLD
		tv.add_child(t)
		var dl := _label(rows[i][1], 17)
		dl.modulate = DIM
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(dl)
		v.add_child(card)
	if Game.is_warden(d) and not owned:
		var ub := _cost_button(tr("Unlock"), "sigil", cost, BTN_GEM, Game.sigils < cost)
		ub.pressed.connect(func():
			if Game.unlock_warden():
				_toast(tr("The Warden joins your heroes"))
				_refresh()
				_hero_popup(d))
		_pair(v, _close_button(), ub)
		var where := _label(tr("Hero Sigils come from event ranks, event activities and the Hero Pass. The Warden takes a 4th hero spot."), 18)
		where.modulate = DIM
		where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(where)
		return
	if not owned:
		var buy := _button(tr("Buy") + "  %d" % int(d.diamonds), 26)
		_paint(buy, BTN_GEM)
		_side_icon(buy, "diamond")
		_dim_poor(buy, int(d.diamonds))
		buy.pressed.connect(func():
			if not need_gems(int(d.diamonds)) and Game.buy_squad(d):
				_refresh()
				_hero_popup(d))
		_pair(v, _close_button(), buy)
		return
	var capped: bool = Game.squad_level(d) >= Game.level_cap(d)
	v.add_child(_glory_hint(d))
	var up := _cost_button(tr("Max level: star up to raise it") if capped else tr("Level up"), "" if capped else "glory", Game.level_cost(d), BTN_GLORY, capped or Game.points < Game.level_cost(d))
	up.pressed.connect(func():
		if Game.level_squad(d):
			_hero_popup(d))
	if Game.is_warden(d):
		_pair(v, _close_button(), up)
		return
	v.add_child(up)
	var sel := Game.is_selected(d)
	var join := _button(tr("Remove from battle") if sel else tr("Add to battle"), 24)
	join.disabled = not sel and Game.selection(d).size() >= Game.MAX_SQUAD
	join.pressed.connect(func():
		Game.toggle_select(d)
		_toast(tr("Changes start on the next map"))
		_hero_popup(d))
	_pair(v, _close_button(), join)


## What Level up spends and gives: Glory you have, and the next level's gains.
func _glory_hint(d: Dictionary) -> Label:
	var lv := Game.squad_level(d)
	var txt := ""
	if lv >= Game.level_cap(d):
		if Game.is_hero(d):
			txt = tr("This is the highest level for now: a star raises it.")
	else:
		var hero := Game.is_hero(d)
		var gain := BattleSim.hero_mult(Game.B, lv + 1) - BattleSim.hero_mult(Game.B, lv) if hero else BattleSim.squad_mult(Game.B, lv + 1) - BattleSim.squad_mult(Game.B, lv)
		var a := BattleSim.leveled(Game.B, d, lv)
		var b := BattleSim.leveled(Game.B, d, lv + 1)
		var parts: Array = []
		if hero:
			parts.append(tr("+%s life") % Game.fmt(float(d.hp) * gain))
		if float(d.atk) > 0:
			var m0 := BattleSim.hero_mult(Game.B, lv) if hero else BattleSim.squad_mult(Game.B, lv) * float(a.dmg_k)
			var m1 := BattleSim.hero_mult(Game.B, lv + 1) if hero else BattleSim.squad_mult(Game.B, lv + 1) * float(b.dmg_k)
			parts.append(tr("+%s damage") % Game.fmt(float(d.atk) * (m1 - m0)))
		parts.append_array(_gain_words(a, b))
		parts.append(tr("army +%d%% damage and life in battle") % int(round(float(Game.B.prestige.army_per_level) * 100)))
		txt = tr("Next level: %s.") % ", ".join(parts)
		if Game.points < Game.level_cost(d):
			txt += " " + tr("Get more Glory with Prestige in the Army tab.")
	var l := _label(txt, 19)
	l.modulate = DIM
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## What you have to spend on this card: Glory (and Hero Sigils on hero cards).
func _wallet(sigils: bool) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 12)
	var g := _label(Game.fmt(Game.points), 24)
	h.add_child(_chip("glory", g))
	if sigils:
		h.add_child(_chip("sigil", _label(str(Game.sigils), 24)))
	return h


## Button that reads "<what>  [icon] <cost>": what you do, then what you pay and how much.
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


func _section(text: String) -> Label:
	var l := _label(text, 18)
	l.modulate = DIM
	return l


## The five star rows of a hero: [title, text], numbers from balance.stars.powers.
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
	if d.has("splash") or d.has("spikes"):
		items.append(["area", Game.num(float(d.get("splash", d.range)))])  # how wide the hit is, in S like the range
	if d.has("chain"):
		items.append(["chain", "+%d" % int(d.chain)])
	return items


## What one more level adds besides damage and life, in words: a = this level, b = the next
## (BattleSim.leveled). Small gains keep their decimal (+0.5% faster attacks).
func _gain_words(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	var g: Dictionary = Game.B.get("level_gains", {}).get(str(a.get("id", "")), {})
	for stat in g:
		match str(stat):
			"atk_speed":
				var d := float(a.cd) / float(b.cd) - 1.0
				if d > 1e-6:
					out.append(tr("+%s attack speed") % Game.pct(d))
			"spikes":
				if int(b.spikes) > int(a.spikes):
					out.append(tr("+%d spikes") % (int(b.spikes) - int(a.spikes)))
			"chain":
				if int(b.chain) > int(a.chain):
					out.append(tr("+%d orcs per chain") % (int(b.chain) - int(a.chain)))
			"range":
				if float(b.range) > float(a.range) + 1e-6:
					out.append(tr("+%s range") % Game.num(float(b.range) - float(a.range)))
			"splash":
				if float(b.splash) > float(a.splash) + 1e-6:
					out.append(tr("+%s area") % Game.num(float(b.splash) - float(a.splash)))
			"haste", "slow", "heal", "shield":
				var d := float(b[stat]) - float(a[stat])
				if d > 1e-6:
					var word := {"haste": tr("+%s faster attacks"), "slow": tr("+%s slow"), "heal": tr("+%s heal"), "shield": tr("+%s less damage taken")}
					out.append(str(word[stat]) % Game.pct(d))
	return out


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

func _build_shop() -> void:
	_packs = null
	Analytics.event("shop_view", {"map": Game.map, "diamonds": Game.diamonds})
	list.add_child(_label(tr("Shop"), 34))
	var note := _label(tr("Test build: purchases are free."), 20)
	note.modulate = DIM
	list.add_child(note)
	if Game.offers.active():
		list.add_child(offers_ui.shop_row())
	list.add_child(pass_ui.shop_row())
	var boost := _row(tr("Boost: gold x2"), tr("Watch an ad: all gold x2 for 1 hour"), _icon("boost", 72))
	var bb := _button(tr("Watch ad"), 26)
	_paint(bb, BTN_AD)
	_side_icon(bb, "watchad")
	bb.pressed.connect(_watch_boost_ad)
	_add_btn(boost, bb)
	list.add_child(boost)
	for item in Game.B.shop:
		if item.get("hero_pass", false) or (item.get("once", false) and Game.bought_once.has(item.id)):
			continue
		var sub := ""
		if item.has("boost_hours"):
			sub = tr("Boost x2 for %d hours") % int(item.boost_hours)
		var row: PanelContainer
		if item.has("gold_minutes"):
			row = _row(tr(item.name), func(): return tr("● %s (about %d minutes of income)") % [Game.fmt(Game.gold_chest_amount(item)), int(item.gold_minutes)], _icon("goldchest", 72))
			_add_btn(row, _gem_button(func(): return int(item.cost_diamonds), func():
				if Game.shop_buy(item):
					_toast(tr("Gold added"))))
		else:
			if item.get("no_ads", false):
				sub = tr("No banner. Ad rewards come at once.")
			if item.get("once", false):
				sub += ("\n" if sub != "" else "") + tr("One time offer")
			if item.has("name_tickets"):
				sub = tr("Pick a new chat name. You have %d.") % Game.name_tickets
			row = _row(tr(item.name), sub, _icon(_shop_icon(item), 72))
			var info: VBoxContainer = row.get_child(0).get_child(1)
			info.get_child(1).visible = sub != ""
			if item.has("diamonds"):
				var gems := VBoxContainer.new()
				_fill_stats(gems, [["diamond", str(int(item.diamonds))]], 24, 1)
				info.add_child(gems)
				info.move_child(gems, 1)
			var b := _button(Game.local_price(float(item.usd)), 28)
			_paint(b, BTN_MONEY)
			b.pressed.connect(func():
				if Game.shop_buy(item):
					_toast(tr("Name change ticket added") if item.has("name_tickets") else tr("Thank you! Diamonds added"))
					_refresh())
			_add_btn(row, b)
		list.add_child(row)
		if item.has("diamonds") and not item.get("once", false) and not is_instance_valid(_packs):
			_packs = row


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


func _on_hold_start(b: Button, action: Callable) -> void:
	_hold_btn = b
	_hold_action = action
	_hold_t = -HOLD_DELAY
	_hold_gap = HOLD_GAP_START


func _on_hold_end() -> void:
	_hold_btn = null


func _process_hold(delta: float) -> void:
	if _hold_btn == null:
		return
	if not is_instance_valid(_hold_btn) or not _hold_btn.is_pressed() or _hold_btn.disabled:
		_on_hold_end()
		return
	_hold_tick(delta)


## Repeat the held buy, faster each time down to HOLD_GAP_MIN.
func _hold_tick(delta: float) -> void:
	_hold_t += delta
	while _hold_t >= _hold_gap:
		_hold_t -= _hold_gap
		_hold_gap = max(HOLD_GAP_MIN, _hold_gap * HOLD_SPEEDUP)
		if not _hold_action.call():
			_on_hold_end()
			return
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
		var top := battle.sim.end_reason == "top"
		Game.map_cleared()
		var msg := tr("A troop reached the top! Map cleared!") if top else tr("Map cleared!")
		if Game.diamonds > gems:
			msg += "  ◆ +%d" % (Game.diamonds - gems)
		_toast(msg)
		await get_tree().create_timer(1.2).timeout
		battle.start()
		_refresh()
	else:
		_popup(tr("The orcs broke through"), tr("Watch an ad to revive with a full base, or retry the map."), [
			[tr("Revive (ad)"), func():
				Ads.show_rewarded("revive", func(ok):
					if ok:
						battle.sim.base_hp = float(Game.B.base_hp)
						battle.sim.state = "running"), BTN_AD],
			[tr("Retry"), func(): battle.start()],
		], func(): pass)  # the battle has stopped: it needs one of the two answers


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
			var v := _popup_head(tr(item.name))
			var icon := _icon("noads", 140)
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(icon)
			var b := _label(tr("No banner. Ad rewards come at once."), 26)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(b)
			var gems := VBoxContainer.new()
			_fill_stats(gems, [["diamond", "+%d" % int(item.diamonds)]], 28, 1, true)
			v.add_child(gems)
			var later := _button(tr("Not now"), 26)
			later.pressed.connect(func():
				_close_popup()
				_update_dynamic())
			var buy := _button(Game.local_price(float(item.usd)), 28)
			_paint(buy, BTN_MONEY)
			buy.pressed.connect(func():
				_close_popup()
				if Game.shop_buy(item):
					_toast(tr("Thank you! Diamonds added"))
					_refresh())
			_pair(v, later, buy)
			return


## First launch: ask before any analytics or crash report leaves the phone.
func _consent_popup() -> void:
	var v := _popup_box(tr("Help improve the game?"), func(): pass)  # needs a yes or a no
	var b := _label(tr("May we send anonymous gameplay statistics and crash reports (Google Firebase)? They help us fix bugs and balance the game. No name, email or location. You can change this any time in Settings."), 24)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var link := _button(tr("Privacy policy"), 22)
	_paint(link, BTN_OFF)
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
	var v := _popup_box(tr("Welcome back"), func():  # a tap outside collects too, so no gold is lost
		_close_popup()
		Game.collect_offline(mult)
		_offer_card.call_deferred())
	var big: Label = _outlined(_label("+ ● %s" % Game.fmt(gained * mult), 64))
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(big)
	var note := _label(tr("Double gold: you removed the ads") if free_x2 else tr("Gold your army earned while you were away"), 24)
	note.modulate = DIM
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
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
	var twice := _button(tr("Collect x2"), 26)
	_paint(twice, BTN_AD)
	_side_icon(twice, "watchad")
	twice.pressed.connect(func():
		_close_popup()
		Ads.show_rewarded("offline_x2", func(ok):
			Game.collect_offline(2.0 if ok else 1.0)
			_offer_card.call_deferred()))
	_pair(v, keep, twice)


## After Welcome back: ONE real-money offer on its own card, a different one each return
## (balance offline_offers; owned once-items and a bought Hero Pass are skipped).
func _offer_card() -> void:
	# off until Wesley approves the pictures of the offer cards (2026-12-23)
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
	var v := _popup_box(tr(str(item.name)))
	var ic := _icon("heropass" if item.get("hero_pass", false) else ("noads" if item.get("no_ads", false) else _shop_icon(item)), 140)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	# what you get, as icon + number (Wesley approved the pictures, 2026-12-23)
	var gets: Array = []
	var note := ""
	if item.get("hero_pass", false):
		var tot := {}
		for r in Game.B.hero_pass.paid:
			for k in r:
				tot[k] = float(tot.get(k, 0.0)) + float(r[k])
		for k in ["diamonds", "glory", "sigils"]:
			if tot.has(k):
				gets.append([{"diamonds": "diamond", "glory": "glory", "sigils": "sigil"}[k], "+" + Game.grouped(int(tot[k]))])
		if tot.has("gold_minutes"):
			gets.append(["goldchest", tr("%d h of gold") % int(round(float(tot.gold_minutes) / 60.0))])
		if tot.has("boost_hours"):
			gets.append(["boost", tr("x2 for %d h") % int(tot.boost_hours)])
		note = tr("Extra reward every %d maps, %d steps a season.") % [int(Game.B.hero_pass.step_maps), Game.B.hero_pass.paid.size()]
	else:
		if int(item.get("diamonds", 0)) > 0:
			gets.append(["diamond", "+" + Game.grouped(int(item.diamonds))])
		if item.has("boost_hours"):
			gets.append(["boost", tr("x2 for %d h") % int(item.boost_hours)])
			note = tr("Double gold for %d hours.") % int(item.boost_hours)
		if item.get("no_ads", false):
			note = tr("No banner. Ad rewards come at once, without watching the ad.")
	if not gets.is_empty():
		var gems := VBoxContainer.new()
		_fill_stats(gems, gets, 30, mini(gets.size(), 3), true)
		v.add_child(gems)
	if note != "":
		var nb := _label(note, 24)
		nb.modulate = DIM
		nb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nb)
	if item.get("once", false):
		var one := _label(tr("One-time purchase"), 21)
		one.add_theme_color_override("font_color", GREEN)
		one.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(one)
	var later := _button(tr("Later"), 26)
	_paint(later, BTN_OFF)
	later.pressed.connect(_close_popup)
	var buy := _button(Game.local_price(float(item.usd)), 28)
	_paint(buy, BTN_MONEY)
	buy.pressed.connect(func():
		_close_popup()
		if Game.shop_buy(item):
			_toast(tr("Bought"))
			_refresh())
	_pair(v, later, buy)
	Analytics.event("offline_offer_show", {"item": str(item.id)})


## Daily rewards: 7-day streak. One day asks for 3 rewarded ads.
func _daily_popup() -> void:
	var v := _popup_box(tr("Daily rewards"))
	var note := _label(tr("Come back every day. Missing a day starts over at day 1."), 20)
	note.modulate = DIM
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var idx := Game.daily_index()
	var can_claim := Game.daily_ready()
	for i in Game.B.daily.size():
		var r: Dictionary = Game.B.daily[i]
		var claimed: bool = i < idx
		var today: bool = i == idx and can_claim
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(136, 130)
		cell.add_theme_stylebox_override("panel", _box(CARD, 10, GOLD if today else Color(0, 0, 0, 0)))
		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(cv)
		var d := _label(tr("Day %d") % (i + 1), 20)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(d)
		var t := _label("✓" if claimed else _daily_text(r), 20)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(t)
		if claimed:
			cell.modulate = Color(1, 1, 1, 0.45)
		grid.add_child(cell)
	if can_claim:
		var need := Game.daily_ads_needed()
		if Game.daily_ads < need:
			var ad := _button(tr("Watch ad (%d/%d)") % [Game.daily_ads, need], 28)
			_paint(ad, BTN_AD)
			_side_icon(ad, "watchad")
			var watch := func():
				Ads.show_rewarded("daily", func(ok):
					if ok:
						Game.daily_ad_watched()
					_daily_popup())
			ad.pressed.connect(watch)
			_pair(v, _close_button(), ad)
		else:
			var claim := _button(tr("Claim"), 26)
			_paint(claim, BTN_MONEY)
			var do_claim := func():
				var day := Game.daily_index() + 1
				var txt := _daily_text(Game.B.daily[day - 1])
				if Game.claim_daily():
					_toast(tr("Day %d reward: %s") % [day, txt.replace("\n", "  ")])
					_daily_popup()
			claim.pressed.connect(do_claim)
			_pair(v, _close_button(), claim)
	else:
		var back := _label(tr("Come back tomorrow for day %d.") % (idx + 1), 22)
		back.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(back)
		v.add_child(_close_button())


const MISSION_TEXT := {
	"ads": "Watch %d ads",
	"clear_maps": "Clear %d maps",
	"kill_orcs": "Defeat %d orcs",
	"buy_levels": "Buy %d troop levels",
	"buy_rank": "Buy a troop rank",
	"boost": "Start a Boost",
	"daily": "Claim the daily reward",
	"new_campaign": "Do a Prestige",
	"event_points": "Defeat %d orcs in events",
}
## Weekly missions can ask for several of these.
const MISSION_TEXT_MANY := {
	"buy_rank": "Buy %d troop ranks",
	"boost": "Start %d Boosts",
	"daily": "Claim the daily reward %d times",
}


func _mission_text(ms: Dictionary) -> String:
	var key: String = MISSION_TEXT.get(ms.id, ms.id)
	if int(ms.goal) > 1 and MISSION_TEXT_MANY.has(ms.id):
		key = MISSION_TEXT_MANY[ms.id]
	var txt: String = tr(key)
	return txt % int(ms.goal) if txt.contains("%d") else txt


## Daily missions: 5 a day (the ad one is always there), ◆5 each, bonus for all.
func _missions_popup(show_weekly := false) -> void:
	var v := _popup_box(tr("Weekly missions") if show_weekly else tr("Daily missions"))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	for spec in [[tr("Daily"), false, Game.missions_ready()], [tr("Weekly"), true, Game.weekly_ready()]]:
		var tb := _button(spec[0] + (" •" if spec[2] else ""), 24)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_paint(tb, BTN_ON if spec[1] == show_weekly else BTN_OFF)
		var wk: bool = spec[1]
		tb.pressed.connect(func(): _missions_popup(wk))
		tabs.add_child(tb)
	v.add_child(tabs)
	var note := _label(tr("New missions every Monday. %d days left.") % Game.week_days_left() if show_weekly else tr("New missions every day."), 20)
	note.modulate = DIM
	v.add_child(note)
	var list_m := Game.weekly_missions() if show_weekly else Game.daily_missions()
	var cfg: Dictionary = Game.B.weekly if show_weekly else Game.B.missions
	for i in list_m.size():
		var ms: Dictionary = list_m[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _box(CARD, 10))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var l := _label(_mission_text(ms) + "\n" + "%d / %d" % [int(ms.done), int(ms.goal)], 22)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		v.add_child(row)
		if ms.claimed:
			h.add_child(_done_mark())
			continue
		var b := _button(str(int(cfg.reward)), 28)
		b.custom_minimum_size = Vector2(130, 70)
		_paint(b, BTN_GEM)
		_side_icon(b, "diamond")
		b.disabled = int(ms.done) < int(ms.goal)
		var idx: int = i
		b.pressed.connect(func():
			if (Game.claim_weekly(idx) if show_weekly else Game.claim_mission(idx)):
				_toast("◆ +%d" % int(cfg.reward))
				_missions_popup(show_weekly))
		h.add_child(b)
	var got := Game.weekly_bonus if show_weekly else Game.missions_bonus
	if got:
		var line := HBoxContainer.new()
		var all := _label(tr("All missions"), 24)
		all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(_gap(4))
		line.add_child(all)
		line.add_child(_done_mark())
		line.add_child(_gap(8))
		v.add_child(line)
		v.add_child(_close_button())
		return
	var all_done := Game.weekly_all_claimed() if show_weekly else Game.missions_all_claimed()
	var bonus := _button(tr("All missions") + "  %d" % int(cfg.bonus), 28)
	_paint(bonus, BTN_GEM)
	_side_icon(bonus, "diamond")
	bonus.disabled = not all_done
	bonus.pressed.connect(func():
		if (Game.claim_weekly_bonus() if show_weekly else Game.claim_missions_bonus()):
			_toast("◆ +%d" % int(cfg.bonus))
			_missions_popup(show_weekly))
	_pair(v, _close_button(), bonus)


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
func open_events() -> void:
	if event_ui != null and is_instance_valid(event_ui):
		return
	if not Events.playing() and Events.results.is_empty():
		var ei := Events.info()
		if not ei.is_empty():
			_toast(tr("%s starts in %s") % [Events.type_name(ei.type), _days_clock(maxf(0.0, float(ei.start) - Events.now()))])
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
	var left := Game.boost_left()
	var body := tr("Watch an ad to double all gold for 1 hour.")
	if left > 0:
		body = tr("Boost active: gold x2 for %s more.") % _clock(left)
	var btns: Array = []
	if left + 3600.0 <= float(Game.B.boost.max_seconds):
		btns.append([tr("Watch ad: +1 hour") if left > 0 else tr("Watch ad"), _watch_boost_ad, BTN_AD])
	btns.append([tr("Close"), func(): pass])
	_popup(tr("Boost"), body, btns)


func _watch_boost_ad() -> void:
	if Game.boost_left() + 3600.0 > float(Game.B.boost.max_seconds):
		_toast(tr("Boost is already at the maximum"))
		return
	Ads.show_rewarded("boost", func(ok):
		if ok:
			Game.add_boost(float(Game.B.boost.seconds))
			_toast(tr("Gold x2 for 1 hour!")))


func _troop_choice_popup() -> void:
	if Game.troop_offer.is_empty():
		return
	var opts: Array = []
	for id in Game.troop_offer:
		var t := Game.troop_def(id)
		var stats := [["damage", Game.fmt(float(t.atk))], ["life", Game.fmt(float(t.hp))], ["rate", "%.2f" % float(t.rate)]]
		opts.append([t, false, false, stats, func():
			Game.pick_troop(id)
			Game.setup_sim(battle.sim)
			_toast(tr("%s joined your army!") % tr(t.name))
			_refresh()])
	var title := tr("Choose a new troop")
	if Game.troop_slots > 1:
		title += "  %d / %d" % [Game.owned_troops.size() + 1, Game.troop_slots]
	_choice_cards(title, tr("Pick one. It joins your army right away."), opts)


## Pick 1 of 3: the options side by side, each a card with its picture, role and stats.
## opts: [[def, is_tower, is_hero, stats for _fill_stats, on_pick], ...]
func _choice_cards(title: String, body: String, opts: Array) -> void:
	var v := _popup_box(title)
	v.get_parent().custom_minimum_size = Vector2(690, 0)
	var b := _label(body, 24)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.modulate = DIM
	v.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for o in opts:
		var d: Dictionary = o[0]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _box(CARD, 12))
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		var icon := UnitIcon.make(d, 140, bool(o[1]), bool(o[2]))
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(icon)
		var n := _label(tr(d.name), 24)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size = Vector2(170, 0)
		cv.add_child(n)
		var st := VBoxContainer.new()
		_fill_stats(st, o[3], 22, 1, true)
		st.custom_minimum_size = Vector2(170, 0)
		st.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(st)
		var pick := _button(tr("Choose"), 26)
		_paint(pick, BTN_ON)
		pick.custom_minimum_size = Vector2(0, 72)
		var cb: Callable = o[4]
		pick.pressed.connect(func():
			_close_popup()
			cb.call())
		cv.add_child(pick)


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
		# development only: wipe the save, events, chat name and settings, like a fresh install
		var wipe := _button(tr("Reset all data (development)"), 22)
		_paint(wipe, BTN_RED)
		wipe.pressed.connect(func():
			_popup(tr("Reset all data?"), tr("Everything on this phone is erased: progress, diamonds, test purchases, event progress, chat name and settings. The game closes; open it again to start fresh."), [
				[tr("Cancel"), func(): pass], [tr("Erase"), func(): Game.wipe_all_data(), BTN_RED]]))
		v.add_child(wipe)
		# development only: restart the current map on any layout (Auto = the normal one)
		v.add_child(_label("Test map (development)", 22))
		var mg := GridContainer.new()
		mg.columns = 6
		mg.add_theme_constant_override("h_separation", 6)
		mg.add_theme_constant_override("v_separation", 6)
		v.add_child(mg)
		for i in Game.B.layouts.size() + 1:
			var mb := _button(str(i) if i > 0 else "Auto", 20)
			mb.custom_minimum_size = Vector2(0, 56)
			mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mb.pressed.connect(func():
				battle.sim.force_layout = i - 1
				_close_popup()
				battle.start())
			mg.add_child(mb)

		# development only: any look on the current map (Auto = the look of the level)
		v.add_child(_label("Test look (development)", 22))
		var lg := GridContainer.new()
		lg.columns = 4
		lg.add_theme_constant_override("h_separation", 6)
		lg.add_theme_constant_override("v_separation", 6)
		v.add_child(lg)
		for lk in ["Auto"] + Looks.ORDER:
			var kb := _button(str(lk).capitalize(), 20)
			kb.custom_minimum_size = Vector2(0, 56)
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.pressed.connect(func():
				battle.force_look = "" if lk == "Auto" else lk
				_close_popup())
			lg.add_child(kb)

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
	var v := _popup_head(tr("Icon glossary"), _menu_popup)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = SCROLL_DEADZONE
	sc.custom_minimum_size = Vector2(0, maxf(400.0, size.y - _safe_top() - 340.0))
	v.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 12)
	sc.add_child(rows)
	for g in Glossary.new().groups():
		var head := _label(g[0], 34)
		head.add_theme_color_override("font_color", GOLD)
		rows.add_child(head)
		for it in g[1]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 18)
			rows.add_child(h)
			h.add_child(_icon(it[0], 60))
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
func _hint_on(c: Control, id: String) -> void:
	c.set_meta("hint", id)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var from := [Vector2.INF]
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				from[0] = e.global_position
			elif from[0].distance_to(e.global_position) < SCROLL_DEADZONE:
				_show_hint(c, id))


func _show_hint(at: Control, id: String) -> void:
	if hint_box != null and is_instance_valid(hint_box):
		hint_box.queue_free()
	if _names.is_empty():
		_names = Glossary.new().by_id()
	if not _names.has(id):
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
		var l := _label(_names[id][i], [28, 22][i])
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


## Upgrading a troop completes tips 0 and 1; buying a troop slot completes tip 2.
func _advance_tip(done_step: int) -> void:
	var next := 2 if done_step == 1 else 3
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


const SIGNS := {"◆": "diamond", "★": "glory", "●": "gold", "✦": "sigil", "⚑": "crest"}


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


## A reward already taken: only the check mark at the right end of the row, no button.
func _done_mark() -> TextureRect:
	var t := _icon("check", 48)
	t.custom_minimum_size.y = 70  # as high as the button it replaces, so the list doesn't jump
	return t


func _gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, 0)
	return c


## Icon at a fixed place on a control.
func _place_icon(on: Control, id: String, r: Rect2) -> TextureRect:
	var t := _icon(id, 0)
	on.add_child(t)
	t.position = r.position
	t.size = r.size
	return t


## Icon left of a button's text (what it costs or does).
func _side_icon(b: Button, id: String, px := 46) -> void:
	b.icon = Art.icon(id)
	b.add_theme_constant_override("icon_max_width", px)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Tab at the bottom: only its icon.
func _tab_button(id: String, px := 72) -> Button:
	var b := _button("", 20)
	b.custom_minimum_size = Vector2(0, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_icon(b, id, px)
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
	var s := _box(Color(0.05, 0.06, 0.07, 0.8), 10)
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
	h.add_child(l)
	return p


## Square HUD button on the right side of the battle.
func _square(id: String, y: float) -> Button:
	var b := _button("", 20)
	b.custom_minimum_size = Vector2(72, 72)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.position = Vector2(-88, y)
	b.size = Vector2(72, 72)
	_paint(b, BTN_OFF)
	battle.add_child(b)
	_place_icon(b, id, Rect2(9, 7, 54, 54))
	return b


## Red dot on the corner of a button: something is waiting.
func _dot(on: Control) -> Panel:
	var d := Panel.new()
	d.add_theme_stylebox_override("panel", _box(Color("e2503f"), 11))
	d.position = Vector2(on.custom_minimum_size.x - 18, -6)
	d.size = Vector2(22, 22)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(d)
	return d
