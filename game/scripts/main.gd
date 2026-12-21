extends Control
## Main screen, built in code: battle lane on top, HUD over it, tabbed panel below
## (Army | Heroes | Towers | Shop). Quick-purchase icons (Boost) sit on the left of the lane,
## the menu (sound, language, Google Play Games) on the top right.

const BG := Color(0.086, 0.098, 0.11)
const PANEL := Color(0.14, 0.15, 0.17)
const CARD := Color(0.2, 0.21, 0.23)
const BTN := Color(0.3, 0.5, 0.75)
const BTN_GEM := Color(0.45, 0.32, 0.7)
const BTN_OFF := Color(0.3, 0.31, 0.33)
const GOLD := Color(0.95, 0.78, 0.3)
const GEM := Color(0.72, 0.6, 1.0)
const DIM := Color(0.7, 0.72, 0.75)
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
var gold_lbl: Label
var gem_lbl: Label
var map_lbl: Label
var kill_bar: ProgressBar
var kill_lbl: Label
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
var chat_ui: ChatUI = null
var event_ui: EventUI = null
var ev_result_popup: Control = null
var _shown_results: Dictionary = {}


func _ready() -> void:
	theme = Theme.new()
	theme.default_font = I18n.ui_font()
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
	hp_bar = _bar(Color(0.75, 0.2, 0.17), Color(0.25, 0.1, 0.1))
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_wrap.add_child(hp_bar)
	hp_lbl = _label("", 22)
	hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_wrap.add_child(hp_lbl)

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
	tabs.custom_minimum_size = Vector2(0, 96)
	tabs.add_theme_constant_override("separation", 4)
	pv.add_child(tabs)
	for t in [["army", tr("Army")], ["heroes", tr("Heroes")], ["towers", tr("Towers")], ["shop", tr("Shop")]]:
		var b := _button(t[1], 26)
		b.custom_minimum_size = Vector2(0, 88)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_tab.bind(t[0]))
		tabs.add_child(b)
		tab_btns[t[0]] = b

	# fixed banner ad at the bottom (test build: grey placeholder; AdMob banner at launch)
	banner = ColorRect.new()
	banner.color = Color(0.12, 0.12, 0.13)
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
	gold_lbl = _label("", 40)
	gold_lbl.position = Vector2(20, 12)
	gold_lbl.add_theme_color_override("font_color", GOLD)
	battle.add_child(gold_lbl)
	gem_lbl = _label("", 28)
	gem_lbl.position = Vector2(20, 62)
	gem_lbl.add_theme_color_override("font_color", GEM)
	battle.add_child(gem_lbl)
	map_lbl = _label("", 26)
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	map_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_lbl.position = Vector2(-300, 12)
	map_lbl.size = Vector2(280, 70)
	battle.add_child(map_lbl)

	# orcs to defeat on this map, troops alive below
	var kw := Control.new()
	kw.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	kw.position = Vector2(-300, 86)  # below "Level / Map", right side
	kw.size = Vector2(280, 30)
	kw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(kw)
	kill_bar = _bar(Color(0.55, 0.62, 0.4), Color(0, 0, 0, 0.5))
	kill_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	kill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kw.add_child(kill_bar)
	kill_lbl = _label("", 20)
	kill_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	kill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kw.add_child(kill_lbl)

	# settings: gear icon below level and map (top right)
	var menu := _button("", 20)
	menu.custom_minimum_size = Vector2(72, 72)
	menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu.position = Vector2(-88, 126)
	menu.size = Vector2(72, 72)
	menu.add_theme_stylebox_override("normal", _box(Color(0.2, 0.21, 0.23, 0.85), 36))
	var gear := Gear.new()
	gear.position = Vector2(12, 12)
	gear.size = Vector2(48, 48)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(gear)
	menu.pressed.connect(_menu_popup)
	battle.add_child(menu)

	# daily rewards: gift icon below the gear, red dot when a reward is waiting
	var daily := _button("", 20)
	daily.custom_minimum_size = Vector2(72, 72)
	daily.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	daily.position = Vector2(-88, 208)
	daily.size = Vector2(72, 72)
	daily.add_theme_stylebox_override("normal", _box(Color(0.2, 0.21, 0.23, 0.85), 36))
	var gift := Gift.new()
	gift.position = Vector2(14, 12)
	gift.size = Vector2(44, 46)
	gift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily.add_child(gift)
	daily_dot = Panel.new()
	daily_dot.add_theme_stylebox_override("panel", _box(Color(0.9, 0.2, 0.15), 9))
	daily_dot.position = Vector2(52, 2)
	daily_dot.size = Vector2(18, 18)
	daily_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily.add_child(daily_dot)
	daily.pressed.connect(_daily_popup)
	battle.add_child(daily)

	# daily missions: checklist icon below the gift
	var mis := _button("", 20)
	mis.custom_minimum_size = Vector2(72, 72)
	mis.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mis.position = Vector2(-88, 290)
	mis.size = Vector2(72, 72)
	mis.add_theme_stylebox_override("normal", _box(Color(0.2, 0.21, 0.23, 0.85), 36))
	var chk := Checklist.new()
	chk.position = Vector2(16, 12)
	chk.size = Vector2(40, 48)
	chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mis.add_child(chk)
	missions_dot = Panel.new()
	missions_dot.add_theme_stylebox_override("panel", _box(Color(0.9, 0.2, 0.15), 9))
	missions_dot.position = Vector2(52, 2)
	missions_dot.size = Vector2(18, 18)
	missions_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	missions_dot.visible = false
	mis.add_child(missions_dot)
	mis.pressed.connect(_missions_popup)
	battle.add_child(mis)

	# quick purchases (left side of the lane)
	# round gold button with a lightning bolt; shows the time left while a boost runs
	boost_btn = Button.new()
	boost_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	boost_btn.custom_minimum_size = Vector2(104, 104)
	boost_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	boost_btn.position = Vector2(10, -70)
	boost_btn.size = Vector2(104, 104)
	var gold_c := Color(0.85, 0.62, 0.12)
	for st in ["normal", "hover", "focus"]:
		boost_btn.add_theme_stylebox_override(st, _box(gold_c, 52, Color(1, 0.9, 0.5)))
	boost_btn.add_theme_stylebox_override("pressed", _box(gold_c.darkened(0.25), 52, Color(1, 0.9, 0.5)))
	boost_btn.pressed.connect(_boost_popup)
	battle.add_child(boost_btn)
	var bolt := Bolt.new()
	bolt.position = Vector2(30, 8)
	bolt.size = Vector2(44, 54)
	bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boost_btn.add_child(bolt)
	boost_lbl = _label(tr("Boost"), 20)
	boost_lbl.position = Vector2(0, 62)
	boost_lbl.size = Vector2(104, 30)
	boost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boost_btn.add_child(boost_lbl)

	# 3-day castle events (Tue-Thu, Fri-Sun): green castle button below Boost with the time left
	# and the room rank; it switches the whole screen to the castle
	event_btn = Button.new()
	event_btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	event_btn.custom_minimum_size = Vector2(104, 104)
	event_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	event_btn.position = Vector2(10, 50)
	event_btn.size = Vector2(104, 104)
	var ev_c := Color(0.24, 0.35, 0.25)
	for st in ["normal", "hover", "focus"]:
		event_btn.add_theme_stylebox_override(st, _box(ev_c, 18, Color(0.5, 0.85, 0.56)))
	event_btn.add_theme_stylebox_override("pressed", _box(ev_c.darkened(0.25), 18, Color(0.5, 0.85, 0.56)))
	event_btn.pressed.connect(open_events)
	battle.add_child(event_btn)
	event_lbl = _label("", 18)
	event_lbl.position = Vector2(0, 4)
	event_lbl.size = Vector2(104, 96)
	event_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	event_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_btn.add_child(event_lbl)
	event_dot = Panel.new()
	event_dot.add_theme_stylebox_override("panel", _box(Color(0.9, 0.2, 0.15), 9, Color(1, 1, 1)))
	event_dot.position = Vector2(80, 4)
	event_dot.size = Vector2(20, 20)
	event_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_btn.add_child(event_dot)
	event_btn.visible = false

	for c in [gold_lbl, gem_lbl, map_lbl, kw, menu, daily, mis]:
		c.set_meta("base_y", c.position.y)
		_top_hud.append(c)
	_apply_safe_area.call_deferred()
	get_viewport().size_changed.connect(_apply_safe_area)

	tip_lbl = _label("", 24)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tip_lbl.visible = false
	tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(tip_lbl)
	_build_chat_bar()


func _process(delta: float) -> void:
	var s := battle.sim
	gold_lbl.text = "$ " + Game.fmt(Game.gold)
	gem_lbl.text = "◆ %d" % Game.diamonds
	map_lbl.text = tr("Level %d") % Game.level() + "\n" + tr("Map %d") % Game.map
	kill_bar.max_value = s.kill_target
	kill_bar.value = s.kills
	kill_lbl.text = tr("Orcs %d / %d") % [s.kills, s.kill_target]
	hp_bar.max_value = float(Game.B.base_hp)
	hp_bar.value = s.base_hp
	hp_lbl.text = tr("Base %d / %d") % [s.base_hp, int(Game.B.base_hp)]
	var left := Game.boost_left()
	boost_lbl.text = _clock(left) if left > 0 else tr("Boost")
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
		var ei := Events.info()
		event_btn.visible = not ei.is_empty()
		if event_btn.visible:
			var live := Events.playing()
			var ev_left: float = (float(Events.st.play_end) if live else (float(ei.start) if ei.phase == "rest" else float(ei.end))) - Events.now()
			event_lbl.text = (tr("Castle") if live else tr("Next")) + "\n" + _days_clock(maxf(0.0, ev_left)) + ("\n#%d" % Events.my_rank if live and Events.my_rank > 0 else "")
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
		chat_bar.add_theme_stylebox_override(st, _box(Color(0.08, 0.09, 0.1, 0.82), 18, Color(0.23, 0.24, 0.26)))
	chat_bar.pressed.connect(open_chat)
	battle.add_child(chat_bar)
	var bubble := Bubble.new()
	bubble.position = Vector2(16, 26)
	bubble.size = Vector2(40, 40)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_bar.add_child(bubble)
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
	dot.add_theme_stylebox_override("panel", _box(Color(0.85, 0.29, 0.23), 20))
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


func make_gear() -> Control:
	return Gear.new()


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


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_boost_offer_until = _now() + float(Game.B.boost.offer_seconds)


## Lightning bolt for the Boost button.
class Bolt extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.6, 0), Vector2(w * 0.1, h * 0.58), Vector2(w * 0.45, h * 0.58),
			Vector2(w * 0.3, h), Vector2(w * 0.9, h * 0.38), Vector2(w * 0.55, h * 0.38)]), Color(1, 0.97, 0.75))


## Chat icon (speech bubble).
class Bubble extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var col := Color(0.7, 0.72, 0.75)
		draw_rect(Rect2(w * 0.05, h * 0.1, w * 0.9, h * 0.6), col, false, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.22, h * 0.68), Vector2(w * 0.22, h * 0.95), Vector2(w * 0.5, h * 0.68)]), col)


## Settings icon.
class Gear extends Control:
	func _draw() -> void:
		var c := size / 2
		var r: float = min(size.x, size.y) * 0.32
		var col := Color(0.9, 0.92, 0.93)
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0)
			draw_line(c + d * r * 0.8, c + d * r * 1.45, col, r * 0.5)
		draw_circle(c, r, col)
		draw_circle(c, r * 0.45, Color(0.2, 0.21, 0.23))


class Checklist extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.92, 0.88, 0.75))
		for i in 3:
			var y: float = h * (0.22 + 0.28 * i)
			var c := Vector2(w * 0.2, y)
			draw_line(c + Vector2(-4, 0), c + Vector2(-1, 4), Color(0.25, 0.6, 0.25), 3)
			draw_line(c + Vector2(-1, 4), c + Vector2(5, -5), Color(0.25, 0.6, 0.25), 3)
			draw_line(Vector2(w * 0.38, y), Vector2(w * 0.85, y), Color(0.4, 0.38, 0.33), 3)


class Gift extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var red := Color(0.85, 0.25, 0.2)
		var gold := Color(0.95, 0.8, 0.3)
		draw_rect(Rect2(w * 0.1, h * 0.42, w * 0.8, h * 0.56), red)
		draw_rect(Rect2(0, h * 0.26, w, h * 0.2), red.lightened(0.15))
		draw_rect(Rect2(w * 0.43, h * 0.26, w * 0.14, h * 0.72), gold)
		draw_circle(Vector2(w * 0.34, h * 0.16), w * 0.14, gold)
		draw_circle(Vector2(w * 0.66, h * 0.16), w * 0.14, gold)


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
		tab_btns[k].add_theme_stylebox_override("normal", _box(BTN if k == tab else CARD, 8))
	for c in list.get_children():
		c.queue_free()
	_dyn.clear()
	match tab:
		"army":
			# header: army rate on the left, troops alive on the right
			var hh := HBoxContainer.new()
			var head := _label("", 34)
			head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hh.add_child(head)
			var alive := _label("", 30)
			alive.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			hh.add_child(alive)
			_dyn.append(func():
				head.text = tr("Army  %.1f units/s") % _army_rate()
				alive.text = tr("Troops %d") % battle.sim.troops_alive())
			list.add_child(hh)
			list.add_child(_reset_row())
			for id in Game.owned_troops:
				list.add_child(_troop_row(Game.troop_def(id)))
			if Game.empty_slots() > 0:
				list.add_child(_empty_slot_row())  # one card at a time; the next appears after a pick
			if Game.troop_slot_cost() >= 0 and Game.empty_slots() == 0:
				list.add_child(_troop_slot_row())
		"heroes":
			_build_squad(Game.B.heroes, tr("Heroes"))
		"towers":
			_build_squad(Game.B.towers, tr("Towers"))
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
	h.add_child(v)
	var t := _label(title, 28)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var s := _label("", 20)
	s.modulate = DIM
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(s)
	if sub is Callable:
		_dyn.append(func(): s.text = sub.call())
	else:
		s.text = str(sub)
	return card


func _add_btn(row: PanelContainer, b: Control) -> void:
	row.get_child(0).add_child(b)


func _role(d: Dictionary) -> String:
	return tr({"m": "melee", "r": "ranged", "s": "support"}[d.role])


## Army row: tap it to open the troop card (details and upgrades).
func _troop_row(t: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 130)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(CARD, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	# only the troop icon opens the troop card (ranks and stats)
	var ib := Button.new()
	ib.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ib.custom_minimum_size = Vector2(108, 120)
	ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ib.add_theme_stylebox_override("normal", _box(CARD.lightened(0.06), 10))
	ib.add_theme_stylebox_override("hover", _box(CARD.lightened(0.12), 10))
	ib.add_theme_stylebox_override("pressed", _box(CARD.darkened(0.1), 10))
	h.add_child(ib)
	var ic := VBoxContainer.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.alignment = BoxContainer.ALIGNMENT_CENTER
	ic.add_theme_constant_override("separation", 0)
	ib.add_child(ic)
	var icon := UnitIcon.make(t, 84)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.add_child(icon)
	var lv := _label("", 20)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic.add_child(lv)
	ib.pressed.connect(_troop_popup.bind(t))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(tr(t.name), 28))
	var sub := _label("", 22)
	sub.modulate = DIM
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
		lv.text = tr("Lv.%d") % Game.troop_level(t.id)
		sub.text = tr("%.2f units/s   Dmg %s") % [battle.sim.troop_rate(t.id), Game.fmt(_troop_dmg(t))])
	return card


func _troop_dmg(t: Dictionary) -> float:
	var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id))
	return float(t.atk) * battle.sim.troop_mult(t.id) * (1.0 + g.atk) * (1.0 + battle.sim.army_bonus)


func _troop_hp(t: Dictionary) -> float:
	var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id))
	return float(t.hp) * battle.sim.troop_mult(t.id) * (1.0 + g.hp) * (1.0 + battle.sim.army_bonus)


const RANK_STAT := {"atk": "damage", "hp": "life", "speed": "move speed", "atk_speed": "attack speed", "area": "damage area"}


## Troop card: stats, gold level up (hold to buy fast) and diamond rank.
func _troop_popup(t: Dictionary) -> void:
	var v := _popup_box(tr(t.name))
	var icon := UnitIcon.make(t, 180)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var info := _label("", 24)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	_pop_dyn.append(func():
		var g := BattleSim.gem_bonus(Game.B, Game.troop_rank(t.id))
		var area: float = max(float(t.get("splash", 0.0)), float(g.area))
		var lines: Array = [
			tr("Lv.%d") % Game.troop_level(t.id) + "   " + _role(t) + "   " + tr("Rank %d / %d") % [Game.troop_rank(t.id), int(Game.B.gem_upgrade.max)],
			tr("%.2f units/s") % battle.sim.troop_rate(t.id),
			tr("Dmg %s") % Game.fmt(_troop_dmg(t)),
			tr("HP %s") % Game.fmt(_troop_hp(t)),
			tr("Attack speed %.2f per s") % ((1.0 + float(g.atk_speed)) / float(t.cd)),
			tr("Move speed %.1f S/s") % (float(t.speed) * (1.0 + float(g.speed))),
			tr("Range %s S") % str(t.range),
			tr("Damage area %.2f S") % area if area > 0.0 else tr("Damage area: single target"),
		]
		info.text = "\n".join(lines))
	var rank_l := _label("", 22)
	rank_l.modulate = DIM
	rank_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(rank_l)
	_pop_dyn.append(func(): rank_l.text = _rank_text(t.id))
	var buy_rank := func():
		if Game.buy_rank(t.id):
			Game.setup_sim(battle.sim)
			_update_dynamic()
	var rank := _gem_button(func(): return Game.rank_cost(t.id), buy_rank, tr("Rank"), _pop_dyn)
	rank.size_flags_horizontal = Control.SIZE_FILL
	v.add_child(rank)
	var close := _button(tr("Close"), 26)
	close.size_flags_horizontal = Control.SIZE_FILL
	close.pressed.connect(func():
		_close_popup()
		_update_dynamic())
	v.add_child(close)
	_update_dynamic()


func _rank_text(id: String) -> String:
	var r := Game.troop_rank(id)
	var txt := tr("Rank %d / %d") % [r, int(Game.B.gem_upgrade.max)]
	if Game.rank_cost(id) >= 0:
		var e := Game.next_rank_stat(id)
		var step: String = ("+%.2f S" % float(e[1])) if e[0] == "area" else ("+%d%%" % int(round(float(e[1]) * 100)))
		txt += "   " + tr("next: %s %s") % [step, tr(RANK_STAT[e[0]])]
	return txt


## Reset (prestige): start again from map 1 with troop levels at 0, for points that level heroes and towers.
func _reset_row() -> Control:
	var row := _row(tr("New Campaign"), func():
		var g := Game.reset_gain()
		if g <= 0:
			return tr("From map %d: start a new campaign at map 1 for glory (★) that levels up heroes and towers.") % int(Game.B.prestige.min_map)
		return tr("Start over at map 1 (troop levels to 0) for %d glory. You have %d.") % [g, Game.points])
	var b := _button(tr("New Campaign"), 24)
	b.add_theme_stylebox_override("normal", _box(Color(0.6, 0.3, 0.2), 8))
	b.pressed.connect(_reset_popup)
	_dyn.append(func(): b.disabled = Game.reset_gain() <= 0)
	_add_btn(row, b)
	return row


func _reset_popup() -> void:
	var g := Game.reset_gain()
	_popup(tr("New Campaign"), tr("Go back to map 1 with gold at 0. You choose your troops again, 1 of 3 for each slot, at level 0. You keep diamonds, slots, ranks, heroes and towers, and get %d glory (★) to level up heroes and towers.") % g, [
		[tr("Start for %d glory") % g, func():
			if Game.do_reset():
				battle.start()
				_refresh()
				_toast(tr("+%d glory") % g)],
		[tr("Cancel"), func(): pass],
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
	var add := func():
		if Game.buy_troop_slot():
			_advance_tip(3)
			_troop_choice_popup()
	_add_btn(row, _gem_button(func(): return Game.troop_slot_cost(), add, tr("Add")))
	return row


## Heroes / towers: 3x3 grid (rows = tiers). Tap a card for details, buying and levelling
## (diamonds). Up to 3 join the battle; a new choice starts on the next map.
func _build_squad(defs: Array, title: String) -> void:
	var head := _label("", 30)
	_dyn.append(func():
		var n := 0
		for d in defs:
			if Game.is_selected(d):
				n += 1
		head.text = title + "  " + tr("%d / %d in battle") % [n, Game.MAX_SQUAD] + "   ★ %d" % Game.points)
	list.add_child(head)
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
	b.custom_minimum_size = Vector2(0, 230)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_stylebox_override("hover", _box(CARD.lightened(0.08), 10))
	b.add_theme_stylebox_override("pressed", _box(CARD.darkened(0.1), 10))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var icon := UnitIcon.make(d, 120, tower, not tower)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var name_l := _label(tr(d.name), 20)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_l)
	var st := _label("", 18)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	_dyn.append(func():
		icon.locked = not Game.owns(d)
		icon.queue_redraw()
		if not Game.owns(d):
			st.text = "◆ %d" % int(d.diamonds)
			st.modulate = GEM
		elif Game.is_selected(d):
			st.text = tr("Lv.%d") % Game.squad_level(d) + "  " + tr("In battle")
			st.modulate = Color(0.5, 0.9, 0.5)
		else:
			st.text = tr("Lv.%d") % Game.squad_level(d)
			st.modulate = DIM
		b.add_theme_stylebox_override("normal", _box(CARD, 10, Color(0.5, 0.9, 0.5) if Game.is_selected(d) else Color(0, 0, 0, 0))))
	b.pressed.connect(_squad_popup.bind(d))
	return b


func _squad_stats(d: Dictionary) -> String:
	var tower := not Game.is_hero(d)
	var lv := Game.squad_level(d)
	var mult := BattleSim.squad_mult(Game.B, lv)
	var lines: Array = [tr("Tier %d %s") % [int(d.tier), _role(d)] + "   " + tr("Lv.%d") % lv]
	if not tower:
		lines.append(tr("HP %s") % Game.fmt(float(d.hp) * mult))
	if float(d.atk) > 0:
		var share := int(float(d.share) * 100.0 * (1.0 + float(Game.B.prestige.share_per_level) * lv))
		lines.append(tr("Dmg %s + %d%% of army attack") % [Game.fmt(float(d.atk) * mult), share])
	lines.append(tr("Range %s S") % str(d.range))
	lines.append(tr("Each level in battle: army +%d%% damage and life") % int(round(float(Game.B.prestige.army_per_level) * 100)))
	return "\n".join(lines) + _power(d)


func _squad_popup(d: Dictionary) -> void:
	var tower := not Game.is_hero(d)
	var v := _popup_box(tr(d.name))
	var icon := UnitIcon.make(d, 180, tower, not tower)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	var info := _label(_squad_stats(d), 24)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	if not Game.owns(d):
		var buy := _button(tr("Buy") + "  ◆ %d" % int(d.diamonds), 26)
		buy.add_theme_stylebox_override("normal", _box(BTN_GEM, 8))
		buy.disabled = Game.diamonds < int(d.diamonds)
		buy.pressed.connect(func():
			if Game.buy_squad(d):
				_refresh()
				_squad_popup(d))
		v.add_child(buy)
	else:
		var up := _button(tr("Level up") + "  ★ %d" % Game.level_cost(d), 26)
		up.add_theme_stylebox_override("normal", _box(Color(0.6, 0.3, 0.2), 8))
		up.disabled = Game.points < Game.level_cost(d)
		var hint := _label(tr("Glory (★) comes from New Campaign in the Army tab. You have %d.") % Game.points, 20)
		hint.modulate = DIM
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(hint)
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
	var close := _button(tr("Close"), 26)
	close.pressed.connect(func():
		_close_popup()
		_update_dynamic())
	v.add_child(close)


## Short text for a hero's or tower's special power.
func _power(d: Dictionary) -> String:
	var parts: Array = []
	if d.has("heal"):
		parts.append(tr("heals %d%%") % int(d.heal * 100))
	if d.has("haste"):
		parts.append(tr("+%d%% troop attack speed") % int(d.haste * 100))
	if d.has("shield"):
		parts.append(tr("-%d%% damage to troops") % int(d.shield * 100))
	if d.has("slow"):
		parts.append(tr("slows orcs %d%%") % int(d.slow * 100))
	if d.has("splash"):
		parts.append(tr("area damage"))
	if d.has("chain"):
		parts.append(tr("hits %d extra orcs") % int(d.chain))
	return "" if parts.is_empty() else "\n" + ", ".join(parts)


# ---------- shop ----------

func _build_shop() -> void:
	Analytics.event("shop_view", {"map": Game.map, "diamonds": Game.diamonds})
	list.add_child(_label(tr("Shop"), 34))
	var note := _label(tr("Test build: purchases are free."), 20)
	note.modulate = DIM
	list.add_child(note)
	var boost := _row(tr("Boost: gold x2"), tr("Watch an ad: all gold x2 for 1 hour"))
	var bb := _button(tr("Watch ad"), 24)
	bb.pressed.connect(_watch_boost_ad)
	_add_btn(boost, bb)
	list.add_child(boost)
	for item in Game.B.shop:
		if item.get("once", false) and Game.bought_once.has(item.id):
			continue
		var sub := ""
		if item.has("diamonds"):
			sub = "◆ %d" % int(item.diamonds)
		if item.has("boost_hours"):
			sub += "  +  " + tr("Boost x2 for %d hours") % int(item.boost_hours)
		var row: PanelContainer
		if item.has("gold_minutes"):
			row = _row(tr(item.name), func(): return tr("$ %s (about %d minutes of income)") % [Game.fmt(Game.gold_chest_amount(item)), int(item.gold_minutes)])
			_add_btn(row, _gem_button(func(): return int(item.cost_diamonds), func():
				if Game.shop_buy(item):
					_toast(tr("Gold added"))))
		else:
			if item.get("no_ads", false):
				sub = tr("No banner. Ad rewards come at once.") + "\n" + tr("Bonus") + " " + sub
			if item.get("once", false):
				sub += "\n" + tr("One time offer")
			if item.has("name_tickets"):
				sub = tr("Pick a new chat name. You have %d.") % Game.name_tickets
			row = _row(tr(item.name), sub)
			var b := _button(Game.local_price(float(item.usd)), 26)
			b.pressed.connect(func():
				if Game.shop_buy(item):
					_toast(tr("Name change ticket added") if item.has("name_tickets") else tr("Thank you! Diamonds added"))
					_refresh())
			_add_btn(row, b)
		list.add_child(row)


# ---------- buy buttons ----------

## Gold buy button: disabled without enough gold; hold it to buy faster and faster.
## action returns true when something was bought.
func _gold_button(cost: Callable, action: Callable, into: Variant = null) -> Button:
	var b := _button("", 26)
	b.pressed.connect(func(): action.call())
	b.button_down.connect(_on_hold_start.bind(b, action))
	b.button_up.connect(_on_hold_end)
	(_dyn if into == null else into).append(func():
		var c: float = cost.call()
		b.text = "$ " + Game.fmt(c)
		b.disabled = Game.gold < c)
	return b


## Diamond button for unlocks: disabled without enough diamonds.
func _gem_button(cost: Callable, action: Callable, prefix := "", into: Variant = null) -> Button:
	var b := _button("", 26)
	b.add_theme_stylebox_override("normal", _box(BTN_GEM, 8))
	b.add_theme_stylebox_override("hover", _box(BTN_GEM.lightened(0.1), 8))
	b.pressed.connect(func(): action.call())
	(_dyn if into == null else into).append(func():
		var c: int = cost.call()
		var pre := (prefix + "  ") if prefix != "" else ""
		b.text = pre + (tr("Max") if c < 0 else "◆ %d" % c)
		b.disabled = c < 0 or Game.diamonds < c)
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
			msg += "  +◆ %d" % (Game.diamonds - gems)
		_toast(msg)
		await get_tree().create_timer(1.2).timeout
		battle.start()
		_refresh()
	else:
		_popup(tr("The orcs broke through"), tr("Watch an ad to revive with a full base, or retry the map."), [
			[tr("Revive (ad)"), func():
				Ads.show_rewarded("revive", func(ok):
					if ok:
						battle.sim.base_hp = int(Game.B.base_hp)
						battle.sim.state = "running")],
			[tr("Retry"), func(): battle.start()],
		])


## Offline gold is worked out after the clock check (a moment after start or return on phones).
func _on_offline_ready() -> void:
	if popup == null and Game.consent >= 0 and Game.pending_offline > 1.0:
		_offline_popup()


## First launch: ask before any analytics or crash report leaves the phone.
func _consent_popup() -> void:
	var v := _popup_box(tr("Help improve the game?"))
	var b := _label(tr("May we send anonymous gameplay statistics and crash reports (Google Firebase)? They help us fix bugs and balance the game. No name, email or location. You can change this any time in Settings."), 24)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var link := _button(tr("Privacy policy"), 22)
	link.add_theme_stylebox_override("normal", _box(CARD, 8))
	link.pressed.connect(func(): OS.shell_open(Analytics.PRIVACY_URL))
	v.add_child(link)
	for spec in [[tr("Yes, send"), true], [tr("No, thanks"), false]]:
		var btn := _button(spec[0], 26)
		var yes: bool = spec[1]
		if yes:
			btn.add_theme_stylebox_override("normal", _box(Color(0.1, 0.45, 0.3), 8))
		btn.pressed.connect(func():
			Analytics.set_consent(yes)
			_close_popup()
			if Game.pending_offline > 1.0:
				_offline_popup()
			elif Game.daily_ready():
				_daily_popup())
		v.add_child(btn)


func _offline_popup() -> void:
	_popup(tr("Welcome back"), tr("Your army earned $ %s while you were away.") % Game.fmt(Game.pending_offline), [
		[tr("Collect"), func(): Game.collect_offline(1.0)],
		[tr("Collect x2 (ad)"), func(): Ads.show_rewarded("offline_x2", func(ok): Game.collect_offline(2.0 if ok else 1.0))],
	])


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
		if r.has("diamonds") and not claimed:
			t.add_theme_color_override("font_color", GEM)
		cv.add_child(t)
		if claimed:
			cell.modulate = Color(1, 1, 1, 0.45)
		grid.add_child(cell)
	if can_claim:
		var need := Game.daily_ads_needed()
		if Game.daily_ads < need:
			var ad := _button(tr("Watch ad (%d/%d)") % [Game.daily_ads, need], 26)
			ad.size_flags_horizontal = Control.SIZE_FILL
			var watch := func():
				Ads.show_rewarded("daily", func(ok):
					if ok:
						Game.daily_ad_watched()
					_daily_popup())
			ad.pressed.connect(watch)
			v.add_child(ad)
		else:
			var claim := _button(tr("Claim"), 26)
			claim.size_flags_horizontal = Control.SIZE_FILL
			claim.add_theme_stylebox_override("normal", _box(Color(0.3, 0.55, 0.25), 8))
			var do_claim := func():
				var day := Game.daily_index() + 1
				var txt := _daily_text(Game.B.daily[day - 1])
				if Game.claim_daily():
					_toast(tr("Day %d reward: %s") % [day, txt.replace("\n", "  ")])
					_daily_popup()
			claim.pressed.connect(do_claim)
			v.add_child(claim)
	else:
		var back := _label(tr("Come back tomorrow for day %d.") % (idx + 1), 22)
		back.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(back)
	var close := _button(tr("Close"), 26)
	close.size_flags_horizontal = Control.SIZE_FILL
	close.pressed.connect(func():
		_close_popup()
		_update_dynamic())
	v.add_child(close)


const MISSION_TEXT := {
	"ads": "Watch %d ads",
	"clear_maps": "Clear %d maps",
	"kill_orcs": "Defeat %d orcs",
	"buy_levels": "Buy %d troop levels",
	"buy_rank": "Buy a troop rank",
	"boost": "Start a Boost",
	"daily": "Claim the daily reward",
	"new_campaign": "Start a New Campaign",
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
		tb.add_theme_stylebox_override("normal", _box(BTN if spec[1] == show_weekly else CARD, 8))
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
		var b := _button("✓" if ms.claimed else "◆ %d" % int(cfg.reward), 24)
		b.custom_minimum_size = Vector2(130, 64)
		b.add_theme_stylebox_override("normal", _box(BTN_GEM, 8))
		b.disabled = ms.claimed or int(ms.done) < int(ms.goal)
		var idx: int = i
		b.pressed.connect(func():
			if (Game.claim_weekly(idx) if show_weekly else Game.claim_mission(idx)):
				_toast("+◆ %d" % int(cfg.reward))
				_missions_popup(show_weekly))
		h.add_child(b)
		v.add_child(row)
	var got := Game.weekly_bonus if show_weekly else Game.missions_bonus
	var all_done := Game.weekly_all_claimed() if show_weekly else Game.missions_all_claimed()
	var bonus := _button(tr("All missions") + "  ◆ %d" % int(cfg.bonus), 26)
	bonus.size_flags_horizontal = Control.SIZE_FILL
	bonus.add_theme_stylebox_override("normal", _box(Color(0.3, 0.55, 0.25), 8))
	bonus.disabled = got or not all_done
	if got:
		bonus.text = tr("All missions") + "  ✓"
	bonus.pressed.connect(func():
		if (Game.claim_weekly_bonus() if show_weekly else Game.claim_missions_bonus()):
			_toast("+◆ %d" % int(cfg.bonus))
			_missions_popup(show_weekly))
	v.add_child(bonus)
	var close := _button(tr("Close"), 26)
	close.size_flags_horizontal = Control.SIZE_FILL
	close.pressed.connect(func():
		_close_popup()
		_update_dynamic())
	v.add_child(close)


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
	var opened := Game.now()
	event_ui = EventUI.new(self)
	event_ui.tree_exited.connect(func():
		event_ui = null
		battle.paused = false
		var g := Game.compute_offline(Game.now() - opened)
		if g >= 1.0:
			Game.gold += g
			_toast(tr("+$ %s from the main lane") % Game.fmt(g)))
	add_child(event_ui)
	event_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _daily_text(r: Dictionary) -> String:
	var parts: Array = []
	if r.has("ads") and not Game.no_ads():
		parts.append(tr("Watch %d ads") % int(r.ads))
	if r.has("gold_minutes"):
		parts.append("$ " + Game.fmt(Game.gold_chest_amount(r)))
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
		btns.append([tr("Watch ad: +1 hour") if left > 0 else tr("Watch ad"), _watch_boost_ad])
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
		var stats := tr("Dmg %s") % Game.fmt(float(t.atk)) + "\n" + tr("HP %s") % Game.fmt(float(t.hp)) + "\n" + tr("%.2f units/s") % float(t.rate)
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
## opts: [[def, is_tower, is_hero, stats text, on_pick], ...]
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
		var r := _label(_role(d), 20)
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.modulate = DIM
		cv.add_child(r)
		var st := _label(str(o[3]), 20)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.custom_minimum_size = Vector2(170, 0)
		st.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(st)
		var pick := _button(tr("Choose"), 24)
		pick.custom_minimum_size = Vector2(0, 72)
		var cb: Callable = o[4]
		pick.pressed.connect(func():
			_close_popup()
			cb.call())
		cv.add_child(pick)


# ---------- menu ----------

func _menu_popup() -> void:
	var v := _popup_box(tr("Settings"))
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
			b.add_theme_stylebox_override("normal", _box(BTN, 8, Color(1, 1, 1)))
		else:
			b.add_theme_stylebox_override("normal", _box(CARD, 8))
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
	chat_set.add_theme_stylebox_override("normal", _box(CARD, 8))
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
	pol.add_theme_stylebox_override("normal", _box(CARD, 8))
	pol.pressed.connect(func(): OS.shell_open(Analytics.PRIVACY_URL))
	v.add_child(pol)

	v.add_child(_label(tr("Account"), 26))
	var status := _label(tr("Signed in with Google Play Games") if PlayGames.signed_in else tr("Not signed in. Sign in to keep your progress on a new phone."), 20)
	status.modulate = DIM
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	var g := _button(tr("Sign in with Google Play Games"), 24)
	g.add_theme_stylebox_override("normal", _box(Color(0.1, 0.45, 0.3), 8))
	g.pressed.connect(func():
		if not PlayGames.sign_in():
			status.text = tr("Google Play Games sign-in arrives when the game is set up on Google Play. Purchases use your phone's Google account and do not need it."))
	v.add_child(g)
	var close := _button(tr("Close"), 26)
	close.pressed.connect(_close_popup)
	v.add_child(close)


# ---------- popups, tips ----------

func _popup_box(title: String) -> VBoxContainer:
	_close_popup()
	popup = Control.new()
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(popup)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(PANEL, 16, Color(0.4, 0.42, 0.45)))
	box.custom_minimum_size = Vector2(600, 0)
	center.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	box.add_child(v)
	v.add_child(_label(title, 38))
	return v


func _close_popup() -> void:
	_pop_dyn.clear()
	if popup:
		popup.queue_free()
		popup = null


func _popup(title: String, body: String, buttons: Array) -> void:
	var v := _popup_box(title)
	var b := _label(body, 26)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	for spec in buttons:
		var btn := _button(spec[0], 26)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cb: Callable = spec[1]
		btn.pressed.connect(func():
			_close_popup()
			cb.call())
		v.add_child(btn)


func _toast(text: String) -> void:
	var l := _label(text, 28)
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
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_let_touches_scroll(c)


func _label(text: String, fs: int) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _bar(fill: Color, back: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.add_theme_stylebox_override("fill", _box(fill, 6))
	p.add_theme_stylebox_override("background", _box(back, 6))
	return p


func _button(text: String, fs: int) -> Button:
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = text
	b.custom_minimum_size = Vector2(170, 76)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _box(BTN, 8))
	b.add_theme_stylebox_override("hover", _box(BTN.lightened(0.1), 8))
	b.add_theme_stylebox_override("pressed", _box(BTN.darkened(0.2), 8))
	b.add_theme_stylebox_override("disabled", _box(BTN_OFF, 8))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.62))
	return b


func _box(c: Color, radius: int, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	if border.a > 0:
		s.set_border_width_all(2)
		s.border_color = border
	return s
