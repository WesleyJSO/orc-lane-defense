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
	"Spend gold in the Army tab. Upgrades raise damage and how many units spawn per second. Hold the button to buy fast.",
	"Diamonds unlock new troops, heroes and towers. You earn them by clearing new maps.",
]

var battle: BattleView
var gold_lbl: Label
var gem_lbl: Label
var map_lbl: Label
var kill_bar: ProgressBar
var kill_lbl: Label
var boost_btn: Button
var boost_lbl: Label
var hp_bar: ProgressBar
var hp_lbl: Label
var scroll: ScrollContainer
var list: VBoxContainer
var tab := "army"
var tab_btns: Dictionary = {}
var popup: Control
var tip_lbl: Label
var _dyn: Array = []            # Callables that refresh texts and buttons in the list
var _refresh_t := 0.0
var _hold_btn: Button = null
var _hold_action: Callable
var _hold_t := 0.0
var _hold_gap := HOLD_GAP_START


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
	battle.tower_tapped.connect(_on_lane_tap)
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

	Game.changed.connect(_update_dynamic)
	_refresh()
	if Game.pending_offline > 1.0:
		_offline_popup()
	elif not Game.troop_offer.is_empty():
		_troop_choice_popup()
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
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	map_lbl.position = Vector2(-130, 12)
	map_lbl.size = Vector2(260, 70)
	battle.add_child(map_lbl)

	# orcs to defeat on this map
	var kw := Control.new()
	kw.set_anchors_preset(Control.PRESET_CENTER_TOP)
	kw.position = Vector2(-170, 100)
	kw.size = Vector2(340, 30)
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

	# menu (top right): three bars
	var menu := _button("", 20)
	menu.custom_minimum_size = Vector2(76, 76)
	menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu.position = Vector2(-92, 12)
	menu.size = Vector2(76, 76)
	menu.add_theme_stylebox_override("normal", _box(Color(0.2, 0.21, 0.23, 0.85), 12))
	for i in 3:
		var bar := ColorRect.new()
		bar.color = Color(0.9, 0.92, 0.93)
		bar.position = Vector2(18, 22 + i * 14)
		bar.size = Vector2(40, 5)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.add_child(bar)
	menu.pressed.connect(_menu_popup)
	battle.add_child(menu)

	# quick purchases (left side of the lane)
	boost_btn = _button(tr("Boost"), 22)
	boost_btn.custom_minimum_size = Vector2(96, 96)
	boost_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	boost_btn.position = Vector2(10, -60)
	boost_btn.size = Vector2(96, 96)
	boost_btn.add_theme_stylebox_override("normal", _box(Color(0.55, 0.42, 0.12, 0.9), 48))
	boost_btn.pressed.connect(_boost_popup)
	battle.add_child(boost_btn)
	boost_lbl = _label("", 20)
	boost_lbl.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	boost_lbl.position = Vector2(4, 40)
	boost_lbl.size = Vector2(108, 30)
	boost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle.add_child(boost_lbl)

	tip_lbl = _label("", 24)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tip_lbl.visible = false
	tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(tip_lbl)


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
	boost_lbl.text = ("x2 " + _clock(left)) if left > 0 else ""
	_process_hold(delta)
	_refresh_t += delta
	if _refresh_t > 0.25:
		_refresh_t = 0.0
		_update_dynamic()


static func _clock(sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


# ---------- tabs ----------

func _on_tab(t: String) -> void:
	tab = t
	battle.placing = {}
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
			var head := _label("", 34)
			_dyn.append(func(): head.text = tr("Army  %.1f units/s") % _army_rate())
			list.add_child(head)
			for id in Game.owned_troops:
				list.add_child(_troop_row(Game.troop_def(id)))
			if Game.troop_slot_cost() >= 0 or not Game.troop_offer.is_empty():
				list.add_child(_troop_slot_row())
		"heroes":
			list.add_child(_label(tr("Heroes  (attack grows with your army)"), 30))
			for h in Game.B.heroes:
				list.add_child(_hero_row(h))
		"towers":
			var head := _label("", 30)
			_dyn.append(func(): head.text = tr("Towers  %d / %d placed") % [Game.placed_towers.size(), Game.tower_slots()])
			list.add_child(head)
			if Game.tower_slot_cost() >= 0:
				var row := _row(tr("Tower slot"), tr("One more tower on the map"))
				_add_btn(row, _gem_button(func(): return Game.tower_slot_cost(), func():
					if Game.buy_tower_slot():
						_refresh()))
				list.add_child(row)
			for t in Game.B.towers:
				list.add_child(_tower_row(t))
			for i in Game.placed_towers.size():
				var p: Dictionary = Game.placed_towers[i]
				var row := _row(tr(Game.tower_def(p.id).name), tr("On the map. Remove frees the slot (no refund)."))
				var b := _button(tr("Remove"), 24)
				b.pressed.connect(func():
					Game.remove_tower(i)
					Game.setup_sim(battle.sim)
					_refresh())
				_add_btn(row, b)
				list.add_child(row)
		"shop":
			_build_shop()
	_let_touches_scroll(list)
	_update_dynamic()


func _army_rate() -> float:
	var total := 0.0
	for id in Game.unlocked_troop_ids():
		total += battle.sim.troop_rate(id)
	return total


func _row(title: String, sub: Variant) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(CARD, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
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


func _troop_row(t: Dictionary) -> Control:
	var row := _row(tr(t.name), func(): return _troop_sub(t))
	_add_btn(row, _gold_button(func(): return Game.troop_cost(t), func():
		if Game.buy_troop_level(t):
			Game.setup_sim(battle.sim)
			_advance_tip(1)
			return true
		return false))
	return row


func _troop_sub(t: Dictionary) -> String:
	var lv := Game.troop_level(t.id)
	var every := int(Game.B.upgrade.milestone_every)
	var next: int = (int(lv / every) + 1) * every
	var a := tr("Lv.%d %s   %.2f units/s   Dmg %s") % [lv, _role(t), battle.sim.troop_rate(t.id), Game.fmt(t.atk * battle.sim.troop_mult(t.id))]
	var b := tr("Lv.%d: all stats +%d%%") % [next, int(Game.B.upgrade.milestone_bonus * 100)]
	return a + "\n" + b


func _troop_slot_row() -> Control:
	if not Game.troop_offer.is_empty():
		var r := _row(tr("New troop"), tr("Choose your new troop"))
		var b := _button(tr("Choose"), 24)
		b.pressed.connect(_troop_choice_popup)
		_add_btn(r, b)
		return r
	var row := _row(tr("New troop slot"), tr("Pick 1 of 3 random troops for your army"))
	_add_btn(row, _gem_button(func(): return Game.troop_slot_cost(), func():
		if Game.buy_troop_slot():
			_advance_tip(3)
			_troop_choice_popup()))
	return row


func _hero_row(h: Dictionary) -> Control:
	var owned: bool = Game.hero_owned.has(h.id)
	var row := _row(tr(h.name), func():
		var lv := int(Game.hero_levels.get(h.id, 0))
		return (tr("Tier %d %s") % [int(h.tier), _role(h)]) + "   " + ((tr("Lv.%d") % lv) if owned else tr("Not recruited")) + _power(h))
	if owned:
		_add_btn(row, _gold_button(func(): return Game.hero_cost(h), func():
			if Game.buy_hero(h):
				Game.setup_sim(battle.sim)
				return true
			return false))
	else:
		_add_btn(row, _gem_button(func(): return int(h.diamonds), func():
			if Game.recruit_hero(h):
				battle.start()
				_refresh()))
	return row


func _tower_row(t: Dictionary) -> Control:
	var unlocked: bool = Game.tower_unlocked.has(t.id)
	var row := _row(tr(t.name), func():
		var lv := int(Game.tower_levels.get(t.id, 0))
		return (tr("Tier %d") % int(t.tier)) + "   " + ((tr("Lv.%d") % lv + "   ") if unlocked else "") + (tr("Range %s S") % str(t.range)) + _power(t))
	if not unlocked:
		_add_btn(row, _gem_button(func(): return int(t.diamonds), func():
			if Game.unlock_tower(t):
				_refresh()))
		return row
	var col := VBoxContainer.new()
	var place := _button("", 22)
	place.custom_minimum_size = Vector2(170, 60)
	place.pressed.connect(func():
		if Game.can_place_tower(t):
			battle.placing = t
			_toast(tr("Tap a highlighted spot on the high ground")))
	_dyn.append(func():
		place.text = tr("Place") + " $" + Game.fmt(Game.tower_place_cost(t))
		place.disabled = not Game.can_place_tower(t))
	col.add_child(place)
	col.add_child(_gold_button(func(): return Game.tower_level_cost(t), func(): return Game.buy_tower_level(t)))
	_add_btn(row, col)
	return row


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
			if item.get("once", false):
				sub += "\n" + tr("One time offer")
			row = _row(tr(item.name), sub)
			var b := _button(str(item.price), 26)
			b.pressed.connect(func():
				if Game.shop_buy(item):
					_toast(tr("Thank you! Diamonds added"))
					_refresh())
			_add_btn(row, b)
		list.add_child(row)


# ---------- buy buttons ----------

## Gold buy button: disabled without enough gold; hold it to buy faster and faster.
## action returns true when something was bought.
func _gold_button(cost: Callable, action: Callable) -> Button:
	var b := _button("", 26)
	b.pressed.connect(func(): action.call())
	b.button_down.connect(_on_hold_start.bind(b, action))
	b.button_up.connect(_on_hold_end)
	_dyn.append(func():
		var c: float = cost.call()
		b.text = "$ " + Game.fmt(c)
		b.disabled = Game.gold < c)
	return b


## Diamond button for unlocks: disabled without enough diamonds.
func _gem_button(cost: Callable, action: Callable) -> Button:
	var b := _button("", 26)
	b.add_theme_stylebox_override("normal", _box(BTN_GEM, 8))
	b.add_theme_stylebox_override("hover", _box(BTN_GEM.lightened(0.1), 8))
	b.pressed.connect(func(): action.call())
	_dyn.append(func():
		var c: int = cost.call()
		b.text = "◆ %d" % c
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


# ---------- lane taps ----------

func _on_lane_tap(x: float, y: float) -> void:
	var t: Dictionary = battle.placing
	if t.is_empty():
		return
	if battle.sim.tower_fits(x, y, float(t.r) * 0.9) and Game.can_place_tower(t):
		Game.place_tower(t, x, y)
		battle.placing = {}
		Game.setup_sim(battle.sim)
		_refresh()
	else:
		_toast(tr("Towers only fit on free high ground"))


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


func _offline_popup() -> void:
	_popup(tr("Welcome back"), tr("Your army earned $ %s while you were away.") % Game.fmt(Game.pending_offline), [
		[tr("Collect"), func(): Game.collect_offline(1.0)],
		[tr("Collect x2 (ad)"), func(): Ads.show_rewarded("offline_x2", func(ok): Game.collect_offline(2.0 if ok else 1.0))],
	])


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
	var btns: Array = []
	for id in Game.troop_offer:
		var t := Game.troop_def(id)
		var label := "%s  (%s, %s %s)" % [tr(t.name), _role(t), tr("Dmg"), Game.fmt(float(t.atk))]
		btns.append([label, func():
			Game.pick_troop(id)
			Game.setup_sim(battle.sim)
			_toast(tr("%s joined your army!") % tr(t.name))
			_refresh()])
	_popup(tr("Choose a new troop"), tr("Pick one. It joins your army right away."), btns)


# ---------- menu ----------

func _menu_popup() -> void:
	var v := _popup_box(tr("Menu"))
	v.add_child(_label(tr("Sound volume"), 26))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = I18n.volume
	slider.custom_minimum_size = Vector2(0, 56)
	slider.value_changed.connect(func(x): I18n.set_volume(x))
	v.add_child(slider)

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
	tip_lbl.position = Vector2(-320, -170)
	tip_lbl.size = Vector2(640, 140)


## Upgrading a troop completes tips 0 and 1; buying a troop slot completes tip 2.
func _advance_tip(done_step: int) -> void:
	var next := 2 if done_step == 1 else 3
	if Game.tutorial_step < next:
		Game.tutorial_step = next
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
