class_name BoostUI
extends RefCounted
## Gold x2 for watching ads (model "Cards per hour" approved by Wesley, 2026-12-24): a card per hour
## up to the limit. Running = green, the one the next ad gives = gold. Rules stay in game.gd.

const HOUR := 3600.0

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


func open() -> void:
	var left := Game.boost_left()
	var limit := float(Game.B.boost.max_seconds)
	var hours := int(limit / HOUR)
	var full := mini(ceili(left / HOUR), hours)
	var more := left + HOUR <= limit   # another ad still fits
	var under: Array = [m.look.timer(Game.boost_left, "boost_left")] if left > 0.0 else []
	var v: VBoxContainer = m.look.popup(m.tr("Double gold"), "gold", "welcome", {"x": "x2", "under": under})

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for i in hours:
		var c := Hour.new()
		c.font = m.label_font
		c.taken = i < full
		c.today = i == full and more
		c.title = m.tr("Active") if c.taken else m.tr("%d h") % (i + 1)
		c.gives = "+" + m.tr("%d h") % 1
		c.custom_minimum_size = Vector2(1, DailyUI.CELL.y)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m._hint_on(c, "boost", [m.tr("Hour %d of %d") % [i + 1, hours],
			m.tr("This hour of gold x2 is running.") if c.taken else m.tr("Each ad adds 1 hour, up to %d hours.") % hours])
		row.add_child(c)

	var extra: String = m.tr("Every %d maps won give %d diamonds.") % [int(Game.B.diamonds.wins_every), int(Game.B.diamonds.wins_pay)]
	if int(Game.B.diamonds.win_boost) > 1:
		extra += " " + m.tr("While gold x2 runs, each win counts as %d.") % int(Game.B.diamonds.win_boost)
	if not more:
		m.look.note(v, extra)
		m.look.note(v, m.tr("Boost is already at the maximum"))
		var shut: Button = m._close_button()
		shut.custom_minimum_size = Vector2(0, 84)
		v.add_child(shut)
	else:
		m.look.note(v, extra)
		m.look.note(v, m.tr("Each ad adds 1 hour, up to %d hours.") % hours if left > 0.0 else m.tr("Watch an ad to double all gold for 1 hour."))
		var ad: Button = m._button(m.tr("Watch ad: +1 hour") if left > 0.0 else m.tr("Watch ad"), 28)
		m._paint(ad, m.BTN_AD)
		m._side_icon(ad, "watchad")
		ad.pressed.connect(func(): m._watch_boost_ad(open))
		m._pair(v, m._close_button(), ad)
		ad.size_flags_stretch_ratio = 1.45

	# an hour ran out, or there is room for another ad: draw it again
	m._pop_dyn.append(func():
		var now_left := Game.boost_left()
		if mini(ceili(now_left / HOUR), hours) != full or (now_left + HOUR <= limit) != more:
			open.call_deferred())


## One hour of gold x2, drawn like a day of the daily rewards.
class Hour extends DailyUI.Day:
	var gives := ""

	func _draw() -> void:
		var all := Rect2(Vector2.ZERO, size)
		if today:
			_box(all.grow(3), INK, R + 3, 0.0, INK, Color(1.0, 0.79, 0.29, 0.5), 14)
		_box(all, Color("2f4a38") if taken else Color("2b3037"), R)
		if today:
			var mid := Vector2(size.x / 2.0, STRIP + (size.y - STRIP) * 0.45)
			ShopLook.draw_rays(self, ShopLook.round_shape(all.grow(-1), R), mid, mid.distance_to(size), "supreme", 0.18)
		var strip := StyleBoxFlat.new()
		strip.bg_color = TODAY if today else Color(INK, 0.56)
		strip.corner_radius_top_left = int(R)
		strip.corner_radius_top_right = int(R)
		draw_style_box(strip, Rect2(0, 0, size.x, STRIP))
		_box(all, Color.TRANSPARENT, R, BORDER, TODAY if today else INK)
		_text(title, size.x / 2.0, 27, 22, Color("14110a") if today else Color("c9cdd4"))
		var x := size.x / 2.0
		if taken:
			_pile("boost", 1, Vector2(x, 80), 64.0, 1.0)
			draw_texture_rect(Art.icon("check"), Rect2(x - 23, 117, 46, 46), false)
			return
		var fade := 1.0 if today else 0.45
		_pile("boost", 1, Vector2(x, 86), 74.0, fade)
		if today:
			var w := font_w(gives, 27)
			draw_texture_rect(Art.icon("watchad"), Rect2(x - w / 2.0 - 19, size.y - 42, 32, 32), false)
			_text(gives, x + 18, size.y - 17, 27, LIGHT, 1.0)
		else:
			_text(gives, x, size.y - 17, 27, Color(LIGHT, 0.6), 0.6)
