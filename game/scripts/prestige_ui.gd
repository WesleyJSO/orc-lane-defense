class_name PrestigeUI
extends RefCounted
## The Prestige pop-up of the main game and of the events (model "Before and after" picked by Wesley,
## 2026-12-24): what you get in the head, each number that starts over with its value now and after,
## and what you keep. The rules stay in game.gd and events.gd.

const LOST := Color("ff9a85")

var m: Control                 # main.gd


func _init(main: Control) -> void:
	m = main


## Glory upgrades: [picture, look of the rays, name, icons of what it raises].
func _ups() -> Dictionary:
	return {
		"atk": ["up_atk", "red", m.tr("Sharp weapons"), ["damage"]],
		"hp": ["up_hp", "gold", m.tr("Strong armor"), ["life"]],
		"gold": ["up_chest", "supreme", m.tr("War chest"), ["gold"]],
		"heroes": ["up_heroes", "lux", m.tr("Hero training"), ["damage", "life"]],
		"walls": ["up_walls", "bronze", m.tr("Strong towers"), ["damage"]],
		"rate": ["up_rate", "green", m.tr("Reinforcements"), ["rate"]],
		"start": ["up_start", "steel", m.tr("Head start"), ["levelup"]],
		"away": ["timer", "teal", m.tr("Offline time"), ["timer"]],
		"speed": ["up_speed", "glory", m.tr("Game speed"), ["haste"]],
	}


## Prestige tab of the main game, like the one of the events: the banner, then the Glory upgrades as cards.
func build_tab(list: VBoxContainer, dyn: Array) -> void:
	dyn.append(UpCard.banner(m, list, {"icon": "prestige", "pay": "glory", "gain": Game.reset_gain, "go": open_main,
		"text": func(): return m.tr("Start over from map 1 and get Glory.") if Game.reset_gain() > 0 else m.tr("Opens on map %d.") % int(Game.B.prestige.min_map)}))
	var head: Label = m._label(m.tr("Glory upgrades (kept forever)"), 22)
	head.add_theme_color_override("font_color", m.GOLD)
	list.add_child(head)
	var g: GridContainer = m.look.grid(list, 3)
	var ups := _ups()
	for u in Game.B.prestige.upgrades:
		var id: String = u.id
		var x: Array = ups[id]
		dyn.append(UpCard.make(m, g, {"id": id, "place": "main_" + id, "icon": x[0], "look": x[1], "name": x[2], "pay": "glory",
			"stats": _up_stats.bind(id, x[3]), "level": Game.glory_up_level.bind(id), "top": int(u.get("max", 0)),
			"cost": Game.glory_up_cost.bind(id), "money": func(): return Game.points, "buy": func():
				if Game.buy_glory_up(id):
					Game.setup_sim(m.battle.sim)
					m._update_dynamic()}))


## [[stat icon, "now  (next step)"]] of a Glory upgrade.
func _up_stats(id: String, icons: Array) -> Array:
	var step := float(Game.glory_up_next(id))
	var now := Game.glory_up_value(id)
	var text := "+%d%%  (+%d%%)" % [int(round(now * 100.0)), int(round(step * 100.0))]
	if id == "start":
		text = "+%d  (+%d)" % [int(now), int(step)]
	elif id == "away":
		text = m.tr("%d h") % int(Game.away_cap_h()) + "  (+%d)" % int(step)
	return icons.map(func(i): return [i, text])


func open_main() -> void:
	var top := 0
	for id in Game.owned_troops:
		top = maxi(top, Game.troop_level(id))
	var gain := Game.reset_gain()
	_open("glory", "prestige", "glory", gain, m.tr("Glory for upgrades, heroes and towers"), [
		["map", m.tr("Map"), str(Game.map), "1"],
		["gold", m.tr("Gold"), Game.fmt(Game.gold), "20"],
		["troops", m.tr("Troops"), _lv(top), _lv(int(Game.glory_up_value("start")))],
	], [["diamond", m.tr("Diamonds")], ["rank", m.tr("Slots and ranks"), "keep_ranks"], ["heroes", m.tr("Heroes and towers"), "keep_squad"], ["up_atk", m.tr("Glory upgrades"), "keep_glory"]],
	m.tr("You choose your troops again, 1 of 3 for each slot."), func():
		if Game.do_reset():
			m.battle.start()
			m._refresh()
			m._toast("★ +%d" % gain))


## done: called after the event started over.
func open_event(done: Callable) -> void:
	var top := 0
	for id in Events.st.pads + Events.st.heroes:
		top = maxi(top, Events.level(id))
	var cc := Events.castle_cfg()
	var rows := [
		["level", m.tr("Level"), str(int(Events.st.level)), "1"],
		["gold", m.tr("Event gold"), Game.fmt(float(Events.st.gold)), Game.fmt(float(Events.cfg().castle.start_gold))],
		["towers", m.tr("Towers and heroes"), _lv(top), _lv(Events.head_start())],
	]
	if cc.has("hunt"):
		rows.append(["hunt_break", m.tr("Hunt upgrades"), _lv_up(_most(["break", "dodge", "time"], Events.hunt_up_level)), _lv_up(0)])
	elif not Events.fire_ups().is_empty():
		rows.append(["campfire", m.tr("Bonfire upgrades"), _lv_up(_most(Events.fire_ups().map(func(u): return str(u.id)), Events.level)), _lv_up(0)])
	var note: String = m.tr("Your best level stays for the ranking.")
	var left := float(Events.st.gold)
	if left >= maxf(1000.0, Events.away_card_min() * Events.gold_mult()):   # 5 minutes of income: worth spending first
		note += "\n" + m.tr("You still have %s unspent. It is lost.") % ("● " + Game.fmt(left))
	_open("crest", "prestige_ev", "coin", Events.rebuild_gain(), I18n.coin_tr("Crests for the event's upgrades"), rows,
		[["prizes", m.tr("Best level"), "keep_level"], ["diamond", m.tr("Diamonds")], ["up_walls", I18n.coin_tr("Crest upgrades"), "keep_event"], ["coin", I18n.coin_tr("Crests")]],
		note, func():
			if Events.rebuild():
				done.call(), roundi(Events.offer_x("crest_x")))


## Once, when Prestige first opens.
func intro(text: String) -> void:
	var v: VBoxContainer = m.look.popup(m.tr("Prestige is open"), "glory", "prestige")
	m.look.note(v, text)
	var b: Button = m._button(m.tr("Got it"), 28)
	b.custom_minimum_size = Vector2(0, 84)
	m._paint(b, m.BTN_GLORY)
	b.pressed.connect(m._close_popup)
	v.add_child(b)


func _lv(level: int) -> String:
	return m.tr("Lv %d") % (level + 1)   # levels count from 0 inside, from 1 on the screen


## The Hunt's and the bonfire's upgrades show the level they have: 0 = nothing bought yet.
func _lv_up(level: int) -> String:
	return m.tr("Lv %d") % level


func _most(ids: Array, level_of: Callable) -> int:
	var top := 0
	for id in ids:
		top = maxi(top, int(level_of.call(id)))
	return top


## mult: what a bought offer multiplied the gain by. rows: [icon, name, now, after]; keep: [icon, name, its label (left out: the icon's)].
func _open(look: String, art: String, icon: String, gain: int, caption: String, rows: Array, keep: Array, note: String, go: Callable, mult := 1) -> void:
	var sum := HBoxContainer.new()
	sum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sum.add_theme_constant_override("separation", 10)
	var n: Label = m._label("+" + Game.grouped(gain), 64)
	n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	n.add_theme_constant_override("shadow_offset_x", 0)
	n.add_theme_constant_override("shadow_offset_y", 4)
	sum.add_child(n)
	sum.add_child(m._icon(icon, 62))
	if mult > 1:   # the gain is already multiplied by the offer of the event shop
		sum.add_child(Glow.x_label(m, mult, 66))
	var cap: Label = m._label(caption, 22)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var v: VBoxContainer = m.look.popup(m.tr("Prestige"), look, art, {"under": [sum, cap], "h": 230.0})
	sum.get_parent().add_theme_constant_override("separation", 0)

	var box := PanelContainer.new()
	var face: StyleBoxFlat = m._box(m.CARD, 12)
	face.set_content_margin_all(2)
	box.add_theme_stylebox_override("panel", face)
	v.add_child(box)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	box.add_child(list)
	for r in rows:
		if r != rows[0]:
			var line := ColorRect.new()
			line.color = m.INK
			line.custom_minimum_size.y = 2
			list.add_child(line)
		list.add_child(_row(r))

	var kept: Label = m._label(m.tr("You keep"), 26)
	kept.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kept.add_theme_color_override("font_color", m.GREEN)
	v.add_child(kept)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	v.add_child(tiles)
	for k in keep:
		tiles.add_child(_tile(k))
	m.look.note(v, note)

	var no: Button = m._button(m.tr("Cancel"), 28)
	no.pressed.connect(m._close_popup)
	var yes: Button = m._button("+" + Game.grouped(gain), 32)  # icon then amount, like everywhere (Wesley, 2026-12-23)
	m._paint(yes, m.BTN_GLORY)
	m._side_icon(yes, icon)
	yes.pressed.connect(func():
		m._close_popup()
		go.call())
	m._pair(v, no, yes)
	yes.size_flags_stretch_ratio = 1.2


func _row(r: Array) -> Control:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 10)
	pad.custom_minimum_size.y = 74
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pad.add_child(h)
	h.add_child(m._icon(r[0], 50))
	var title: Label = m._label(r[1], 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(title)
	var was: Label = m.look.number(r[2], 30)
	was.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(was)
	var arrow := Arrow.new()
	arrow.custom_minimum_size = Vector2(34, 28)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	var after: Label = m.look.number(r[3], 30)
	after.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	after.custom_minimum_size.x = 92
	after.add_theme_color_override("font_color", LOST)
	h.add_child(after)
	return pad


func _tile(k: Array) -> Control:
	var p := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(m.CARD, 12)
	sb.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(1, 124)
	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 4)
	p.add_child(tv)
	var i: TextureRect = m._icon(k[0], 54)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tv.add_child(i)
	var l: Label = m._label(k[1], 21)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(l)
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(over)
	over.draw.connect(func():
		over.draw_texture_rect(Art.icon("check"), Rect2(over.size.x - 26, -10, 36, 36), false))
	over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m._hint_on(p, k[2] if k.size() > 2 else k[0])
	return p


class Arrow extends Control:
	func _draw() -> void:
		var a := PackedVector2Array([Vector2(2, 10), Vector2(17, 10), Vector2(17, 3), Vector2(32, 14), Vector2(17, 25), Vector2(17, 18), Vector2(2, 18)])
		draw_colored_polygon(a, Color("f5923a"))
		a.append(a[0])
		draw_polyline(a, Color("0d0f12"), 3.0, true)
