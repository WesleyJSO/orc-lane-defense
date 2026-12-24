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
		var claim: Callable = Game.claim_weekly.bind(i) if weekly else Game.claim_mission.bind(i)
		rows.add_child(_row(str(ICON.get(ms.id, "missions")), text(ms), int(ms.done), int(ms.goal), int(cfg.reward), bool(ms.claimed), "", claim, weekly))
	var claim_all: Callable = Game.claim_weekly_bonus if weekly else Game.claim_missions_bonus
	rows.add_child(_row("chest", m.tr("All missions"), taken, list.size(), int(cfg.bonus), Game.weekly_bonus if weekly else Game.missions_bonus, "lux", claim_all, weekly))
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


func _row(icon: String, name: String, done: int, goal: int, reward: int, taken: bool, look: String, claim: Callable, weekly: bool) -> Control:
	return m.look.task_row(icon, name, done, goal, ["diamond", "+%d" % reward], taken, look, func():
		if claim.call():
			m._toast("◆ +%d" % reward)
			open(weekly))
