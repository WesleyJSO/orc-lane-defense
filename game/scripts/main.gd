extends Control
## Main screen, built in code: battle lane on top, HUD over it, tabbed upgrade panel below.

const BG := Color(0.086, 0.098, 0.11)
const PANEL := Color(0.14, 0.15, 0.17)
const CARD := Color(0.2, 0.21, 0.23)
const BTN := Color(0.3, 0.5, 0.75)
const BTN_OFF := Color(0.35, 0.36, 0.38)
const TIPS := [
	"Your army marches up on its own. Each orc you defeat drops gold.",
	"Spend gold in the Army tab. Upgrades raise damage and how many units spawn per second.",
	"Heroes and towers get stronger as your whole army gets stronger. Place towers on the dark high ground.",
]

var battle: BattleView
var gold_lbl: Label
var map_lbl: Label
var wave_lbl: Label
var hp_bar: ProgressBar
var hp_lbl: Label
var list: VBoxContainer
var tab := "army"
var tab_btns: Dictionary = {}
var popup: Control
var tip_lbl: Label
var _refresh_t := 0.0


func _ready() -> void:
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
	hp_bar = ProgressBar.new()
	hp_bar.show_percentage = false
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_bar.add_theme_stylebox_override("fill", _box(Color(0.75, 0.2, 0.17), 6))
	hp_bar.add_theme_stylebox_override("background", _box(Color(0.25, 0.1, 0.1), 6))
	hp_wrap.add_child(hp_bar)
	hp_lbl = _label("", 22)
	hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_wrap.add_child(hp_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var tabs := HBoxContainer.new()
	tabs.custom_minimum_size = Vector2(0, 96)
	tabs.add_theme_constant_override("separation", 4)
	pv.add_child(tabs)
	for t in [["army", "Army"], ["heroes", "Heroes"], ["boost", "Boost x2"], ["towers", "Towers"]]:
		var b := _button(t[1], 26)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_tab.bind(t[0]))
		tabs.add_child(b)
		tab_btns[t[0]] = b

	Game.changed.connect(_refresh)
	_refresh()
	if Game.pending_offline > 1.0:
		_offline_popup()
	if Game.tutorial_step < TIPS.size():
		_show_tip()


# ---------- HUD ----------

func _build_hud() -> void:
	gold_lbl = _label("", 40)
	gold_lbl.position = Vector2(20, 16)
	battle.add_child(gold_lbl)
	map_lbl = _label("", 28)
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	map_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_lbl.position = Vector2(-300, 16)
	map_lbl.size = Vector2(280, 80)
	battle.add_child(map_lbl)
	wave_lbl = _label("", 22)
	wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wave_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	wave_lbl.position = Vector2(-300, 96)
	wave_lbl.size = Vector2(280, 40)
	battle.add_child(wave_lbl)
	tip_lbl = _label("", 24)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tip_lbl.visible = false
	battle.add_child(tip_lbl)


func _process(delta: float) -> void:
	var s := battle.sim
	gold_lbl.text = "$ " + Game.fmt(Game.gold)
	map_lbl.text = "LEVEL %d\nMap %d" % [Game.level(), Game.map]
	wave_lbl.text = "Wave %d / %d" % [max(1, s.wave), int(Game.B.waves_per_map)]
	hp_bar.max_value = float(Game.B.base_hp)
	hp_bar.value = s.base_hp
	hp_lbl.text = "Base %d / %d" % [s.base_hp, int(Game.B.base_hp)]
	_refresh_t += delta
	if _refresh_t > 0.5:
		_refresh_t = 0.0
		_update_buttons()


# ---------- tabs ----------

func _on_tab(t: String) -> void:
	if t == "boost":
		_boost_popup()
		return
	tab = t
	battle.placing = {}
	_refresh()


func _refresh() -> void:
	for k in tab_btns:
		tab_btns[k].add_theme_stylebox_override("normal", _box(BTN if k == tab else CARD, 8))
	for c in list.get_children():
		c.queue_free()
	match tab:
		"army":
			var head := _label("Army  %.1f unit/s" % _army_rate(), 34)
			list.add_child(head)
			for t in Game.B.troops:
				list.add_child(_troop_row(t))
		"heroes":
			list.add_child(_label("Heroes  (attack grows with your army)", 30))
			for h in Game.B.heroes:
				list.add_child(_hero_row(h))
		"towers":
			list.add_child(_label("Towers  %d / %d placed" % [Game.placed_towers.size(), Game.tower_slots()], 30))
			for t in Game.B.towers:
				list.add_child(_tower_row(t))
			for i in Game.placed_towers.size():
				var p: Dictionary = Game.placed_towers[i]
				var row := _row(Game.tower_def(p.id).name + " on the map", "Tap to remove (no refund)")
				var b := _button("Remove", 24)
				b.pressed.connect(func(): Game.remove_tower(i); battle.start())
				row.get_child(0).add_child(b)
				list.add_child(row)
	_update_buttons()


func _army_rate() -> float:
	var total := 0.0
	for id in Game.unlocked_troop_ids():
		total += battle.sim.troop_rate(id)
	return total


func _row(title: String, sub: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(CARD, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(_label(title, 28))
	var s := _label(sub, 20)
	s.modulate = Color(0.7, 0.72, 0.75)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(s)
	return card


func _troop_row(t: Dictionary) -> Control:
	if not Game.troop_unlocked(t):
		return _row("Locked: " + t.name, "Unlocks at map %d" % int(t.unlock_map))
	var lv := Game.troop_level(t.id)
	var stars := "*".repeat(Game.troop_stars(t.id))
	var sub := "Lv.%d %s   %.2f unit/s   Dmg %s" % [lv, stars, battle.sim.troop_rate(t.id), Game.fmt(t.atk * battle.sim.troop_mult(t.id))]
	var row := _row(t.name, sub)
	var b := _button("", 26)
	b.set_meta("cost", func(): return Game.troop_cost(t))
	b.pressed.connect(func():
		if Game.buy_troop_level(t):
			Game.setup_sim(battle.sim)
			_advance_tip(1))
	row.get_child(0).add_child(b)
	return row


func _hero_row(h: Dictionary) -> Control:
	if Game.best_map < int(h.unlock_map):
		return _row("Locked: " + h.name, "Tier %d. Unlocks at map %d" % [int(h.tier), int(h.unlock_map)])
	var owned: bool = Game.hero_owned.has(h.id)
	var lv := int(Game.hero_levels.get(h.id, 0))
	var role: String = {"m": "melee", "r": "ranged", "s": "support"}[h.role]
	var sub := "Tier %d %s   %s%s" % [int(h.tier), role, ("Lv.%d" % lv) if owned else "Not recruited", _power(h)]
	var row := _row(h.name, sub)
	var b := _button("", 26)
	b.set_meta("cost", func(): return Game.hero_cost(h))
	b.pressed.connect(func():
		if Game.buy_hero(h):
			battle.start())
	row.get_child(0).add_child(b)
	return row


func _tower_row(t: Dictionary) -> Control:
	if Game.best_map < int(t.unlock_map):
		return _row("Locked: " + t.name, "Tier %d. Unlocks at map %d" % [int(t.tier), int(t.unlock_map)])
	var lv := int(Game.tower_levels.get(t.id, 0))
	var row := _row(t.name, "Tier %d   Lv.%d   Range %s S%s" % [int(t.tier), lv, str(t.range), _power(t)])
	var place := _button("Place", 24)
	place.pressed.connect(func():
		if Game.can_place_tower(t):
			battle.placing = t
			_toast("Tap a highlighted spot on the high ground"))
	row.get_child(0).add_child(place)
	var b := _button("", 24)
	b.set_meta("cost", func(): return Game.tower_level_cost(t))
	b.pressed.connect(func(): Game.buy_tower_level(t))
	row.get_child(0).add_child(b)
	return row


## Short text for a hero's or tower's special power.
func _power(d: Dictionary) -> String:
	var parts: Array = []
	if d.has("heal"):
		parts.append("heals %d%%" % int(d.heal * 100))
	if d.has("haste"):
		parts.append("+%d%% troop attack speed" % int(d.haste * 100))
	if d.has("shield"):
		parts.append("-%d%% damage to troops" % int(d.shield * 100))
	if d.has("slow"):
		parts.append("slows orcs %d%%" % int(d.slow * 100))
	if d.has("splash"):
		parts.append("area damage")
	if d.has("chain"):
		parts.append("hits %d extra orcs" % int(d.chain))
	return "" if parts.is_empty() else "\n" + ", ".join(parts)


func _update_buttons() -> void:
	for card in list.get_children():
		if card.get_child_count() == 0:
			continue
		for b in card.get_child(0).get_children():
			if b is Button and b.has_meta("cost"):
				var c: float = b.get_meta("cost").call()
				b.text = "$ " + Game.fmt(c)
				b.add_theme_stylebox_override("normal", _box(BTN if Game.gold >= c else BTN_OFF, 8))


# ---------- lane taps ----------

func _on_lane_tap(x: float, y: float) -> void:
	var t: Dictionary = battle.placing
	if t.is_empty():
		return
	if battle.sim.tower_fits(x, y, float(t.r) * 0.9) and Game.can_place_tower(t):
		Game.place_tower(t, x, y)
		battle.placing = {}
		Game.setup_sim(battle.sim)
		_advance_tip(2)
		_refresh()
	else:
		_toast("Towers only fit on free high ground")


# ---------- map flow ----------

func _on_map_ended(cleared: bool) -> void:
	if cleared:
		Game.map_cleared()
		_toast("Map cleared!")
		await get_tree().create_timer(1.2).timeout
		battle.start()
		_refresh()
	else:
		_popup("The orcs broke through", "Watch an ad to revive and keep this wave, or retry the map.", [
			["Revive (ad)", func():
				Ads.show_rewarded("revive", func(ok):
					if ok:
						battle.sim.base_hp = int(Game.B.base_hp)
						battle.sim.state = "running")],
			["Retry", func(): battle.start()],
		])


func _offline_popup() -> void:
	_popup("Welcome back", "Your army earned $ %s while you were away." % Game.fmt(Game.pending_offline), [
		["Collect", func(): Game.collect_offline(1.0)],
		["Collect x2 (ad)", func(): Ads.show_rewarded("offline_x2", func(ok): Game.collect_offline(2.0 if ok else 1.0))],
	])


func _boost_popup() -> void:
	var g: float = max(50.0, Game.gold_rate * 120.0)
	_popup("Boost", "Watch an ad for $ %s (about 2 minutes of income)." % Game.fmt(g), [
		["Watch ad", func(): Ads.show_rewarded("boost_gold", func(ok):
			if ok:
				Game.gold += g
				Game.changed.emit())],
		["Close", func(): pass],
	])


# ---------- popups, tips ----------

func _popup(title: String, body: String, buttons: Array) -> void:
	if popup:
		popup.queue_free()
	popup = CenterContainer.new()
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(popup)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(PANEL, 16, Color(0.4, 0.42, 0.45)))
	box.custom_minimum_size = Vector2(560, 0)
	popup.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	box.add_child(v)
	v.add_child(_label(title, 38))
	var b := _label(body, 26)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	for spec in buttons:
		var btn := _button(spec[0], 28)
		var cb: Callable = spec[1]
		btn.pressed.connect(func():
			popup.queue_free()
			popup = null
			cb.call())
		v.add_child(btn)


func _toast(text: String) -> void:
	var l := _label(text, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.position = Vector2(-300, 160)
	l.size = Vector2(600, 40)
	battle.add_child(l)
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _show_tip() -> void:
	tip_lbl.text = TIPS[Game.tutorial_step]
	tip_lbl.visible = true
	tip_lbl.position = Vector2(-320, -150)
	tip_lbl.size = Vector2(640, 120)


## Upgrading a troop completes tips 0 and 1; placing a tower completes tip 2.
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

func _label(text: String, fs: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _button(text: String, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170, 76)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _box(BTN, 8))
	b.add_theme_stylebox_override("hover", _box(BTN.lightened(0.1), 8))
	b.add_theme_stylebox_override("pressed", _box(BTN.darkened(0.2), 8))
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
