class_name MissionsUI
extends RefCounted
## Daily and weekly missions pop-up (model "List with pictures" approved by Wesley, 2026-12-24): the
## shared pop-up head (teal = daily, violet = weekly), a row per mission with its picture and a
## progress bar, and the chest for doing them all. Ready = gold, taken = faded with a check.
## Rules stay in game.gd.

const TEXT := {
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
const TEXT_MANY := {
	"buy_rank": "Buy %d troop ranks",
	"boost": "Start %d Boosts",
	"daily": "Claim the daily reward %d times",
}
const ICON := {
	"ads": "watchad", "clear_maps": "map", "kill_orcs": "orcs", "buy_levels": "levelup", "buy_rank": "rank",
	"boost": "boost", "daily": "daily", "new_campaign": "prestige", "event_points": "activities",
}
const ROW_H := 108.0
const PAY_W := 128.0

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func open(weekly := false) -> void:
	var intro: Label = m._label(m.tr("New missions every Monday. %d days left.") % Game.week_days_left() if weekly else m.tr("New missions every day."), 23)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var v: VBoxContainer = m.look.popup(m.tr("Weekly missions") if weekly else m.tr("Daily missions"),
		"lux" if weekly else "teal", "missions", {"under": [intro]})
	_tabs(v, weekly)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	v.add_child(rows)
	var list: Array = Game.weekly_missions() if weekly else Game.daily_missions()
	var cfg: Dictionary = Game.B.weekly if weekly else Game.B.missions
	var taken := 0
	for i in list.size():
		var ms: Dictionary = list[i]
		if ms.claimed:
			taken += 1
		rows.add_child(_row(str(ICON.get(ms.id, "missions")), text(ms), int(ms.done), int(ms.goal), int(cfg.reward), bool(ms.claimed), "", func():
			return Game.claim_weekly(i) if weekly else Game.claim_mission(i), weekly))
	rows.add_child(_row("chest", m.tr("All missions"), taken, list.size(), int(cfg.bonus),
		Game.weekly_bonus if weekly else Game.missions_bonus, "lux", func():
			return Game.claim_weekly_bonus() if weekly else Game.claim_missions_bonus(), weekly))
	var shut: Button = m._close_button()
	shut.custom_minimum_size = Vector2(0, 84)
	v.add_child(shut)


func text(ms: Dictionary) -> String:
	var key: String = TEXT.get(ms.id, ms.id)
	if int(ms.goal) > 1 and TEXT_MANY.has(ms.id):
		key = TEXT_MANY[ms.id]
	return m.tr(key).replace("%d", Game.grouped(int(ms.goal)))


## Daily | Weekly. A red dot on the other one when something can be claimed there.
func _tabs(v: VBoxContainer, weekly: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	for wk: bool in [false, true]:
		var b: Button = m._button(m.tr("Weekly") if wk else m.tr("Daily"), 26)
		b.custom_minimum_size = Vector2(0, 68)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m._paint(b, m.BTN_ON if wk == weekly else m.BTN_OFF)
		b.pressed.connect(func(): open(wk))
		if wk != weekly and (Game.weekly_ready() if wk else Game.missions_ready()):
			var dot := Panel.new()
			dot.add_theme_stylebox_override("panel", m._box(Color(0.9, 0.2, 0.15), 11))
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(dot)
			dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			dot.offset_left = -15
			dot.offset_right = 7
			dot.offset_top = -7
			dot.offset_bottom = 15
		h.add_child(b)


## look: light rays of a row that is not ready yet ("" = plain).
func _row(icon: String, name: String, done: int, goal: int, reward: int, taken: bool, look: String, claim: Callable, weekly: bool) -> Control:
	var ready := done >= goal and not taken
	var p := ShopLook.RayPanel.new()
	p.look = "supreme" if ready else ("" if taken else look)
	p.add_theme_stylebox_override("panel", _frame(ready, look != "" and not taken))
	p.custom_minimum_size.y = ROW_H
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)

	var box: Panel = m.look.pic_box(Color("7a4a10") if ready else (Color("33235f") if look != "" else m.PANEL))
	box.custom_minimum_size = Vector2(80, 80)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m._place_icon(box, icon, Rect2(10, 10, 60, 60))
	h.add_child(box)

	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	h.add_child(mid)
	var l: Label = m._label(name, 24)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -3)
	if ready or look != "":
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
	mid.add_child(l)
	var bar: ProgressBar = m._bar(Color("6fb562") if done >= goal else m.GOLD, Color("0f1114"))
	bar.custom_minimum_size = Vector2(0, 28)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = goal
	bar.value = done
	mid.add_child(bar)
	var n: Label = m._outlined(m._label("%s / %s" % [Game.grouped(mini(done, goal)), Game.grouped(goal)], 20))
	n.set_anchors_preset(Control.PRESET_FULL_RECT)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(n)

	if taken:
		box.modulate.a = 0.4
		mid.modulate.a = 0.4
		var ok: TextureRect = m._icon("check", 54)
		ok.custom_minimum_size.x = PAY_W
		h.add_child(ok)
		return p
	var b: Button = m._button("+%d" % reward, 27)
	b.custom_minimum_size = Vector2(PAY_W, 62)
	m._paint(b, m.BTN_MONEY)
	m._side_icon(b, "diamond", 36)
	b.disabled = not ready
	b.pressed.connect(func():
		if claim.call():
			m._toast("◆ +%d" % reward)
			open(weekly))
	h.add_child(b)
	return p


func _frame(ready: bool, bonus: bool) -> StyleBoxFlat:
	var s: StyleBoxFlat = m._box(m.CARD, 13, Color("ffd65a") if ready else (Color("a986f5") if bonus else m.INK))
	s.set_content_margin_all(11)
	if ready:
		s.shadow_color = Color(1.0, 0.79, 0.29, 0.4)
		s.shadow_size = 10
	return s
