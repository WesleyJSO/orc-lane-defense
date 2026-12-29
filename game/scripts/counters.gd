class_name Counters
extends Control
## The resources at the top of the screen, in the main game and in the events (Wesley, 2026-12-28).
## What is earned flies to its counter from where the player tapped, and is counted when it lands; what is
## spent runs down, with "-N" beside the counter. It watches the amounts themselves, so every reward and
## every price is covered wherever it is given or paid. Gold coming in all the time only shows its number.
## One node for all, drawn only while something moves: buying by holding the finger costs next to nothing.

const LAND := 0.65             # s until the first icon arrives
const COUNT_S := 0.7
const MINUS_S := 0.6           # "-N" stays this long after the last price paid
const MINUS_FADE := 0.35
const GAP := 12.0              # between the number and its "-N"
const TAP_S := 1.5             # a gain this soon after a tap comes from that tap
const SPENT := Color("ffc4b8")     # light, so it reads on any map without a plate (Wesley, 2026-12-28)
const PULSE_S := 1.0           # icon and number beat three times, softer and softer
const LIGHT := {"diamond": Color("ff9aa8"), "sigil": Color("c9b0ff")}
const SPARKS := {"diamond": [Color("ffd0d6"), Color("ff8a9a"), Color.WHITE], "sigil": [Color("e9dcff"), Color("a986f5"), Color.WHITE]}


class Row:
	var id := ""
	var icon := ""
	var flows := false         # gold: comes in all the time, so a gain has no effect of its own
	var key := "#"             # changes when the amount starts over (Prestige, another event)
	var last := 0.0            # amount already on its way to the screen
	var drop := 0.0            # spent, still running down
	var coming: Array = []     # [amount, when it lands]: earned, still flying
	var minus := 0.0
	var born := 0.0            # of the "-N"
	var paid := -9.0           # last price
	var edge := 0.0            # right end of the number, where the "-N" starts
	var tinted := false
	var hit := INF             # when what was earned lands
	var beating: Array = []    # the icon and the number, while they beat

	func shown() -> float:
		var x := last + drop
		for c in coming:
			x -= c[0]
		return maxf(0.0, x)


var m: Control                 # main.gd
var t := 0.0
var quiet := false             # screenshots of other things: the numbers just change
var rows: Array[Row] = []
var _aim := Vector2.INF        # where the next gain comes from, when it is not the last tap
var _aim_wait := 0.0
var _tap := Vector2.ZERO
var _tap_t := -9.0
var _busy := false


func _init(main: Control) -> void:
	m = main
	name = "Counters"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1                # a price is often paid in a pop-up
	for r in [["gold", "gold", true], ["ev_gold", "gold", true], ["diamond", "diamond", false], ["glory", "glory", false], ["sigil", "sigil", false], ["ev_coin", "coin", false]]:
		var x := Row.new()
		x.id = r[0]
		x.icon = r[1]
		x.flows = r[2]
		rows.append(x)


func _amount(id: String) -> float:
	match id:
		"gold":
			return Game.gold
		"diamond":
			return Game.diamonds
		"glory":
			return Game.points
		"sigil":
			return Game.sigils
		"ev_gold":
			return maxf(0.0, float(Events.st.get("gold", 0.0)) - m.thanks.event_gold_lag)
	return float(Events.st.get("keystones", 0))


func _key(id: String) -> String:
	match id:
		"gold":
			return str(Game.resets)
		"ev_gold":
			return "%s/%d" % [Events.st.get("id", ""), int(Events.st.get("rebuilds", 0))]
		"ev_coin":
			return str(Events.st.get("id", ""))
	return ""


## The counter on the screen the player is on, or null.
func _label(id: String) -> Label:
	var ui = m.event_ui
	if ui != null and is_instance_valid(ui) and ui.is_inside_tree():
		match id:
			"diamond":
				return ui.gem_lbl
			"ev_gold":
				return ui.gold_lbl
			"ev_coin":
				return ui.ks_lbl
			"sigil":
				return ui.sigil_lbl
		return null
	match id:
		"gold":
			return m.gold_lbl
		"diamond":
			return m.gem_lbl
		"glory":
			return m.glory_lbl
		"sigil":
			return m.sigil_lbl
	return null


func _row(id: String) -> Row:
	for r in rows:
		if r.id == id:
			return r
	return null


## What the counter shows now.
func text(id: String) -> String:
	var r := _row(id)
	var x := r.shown() if r.key == _key(id) else _amount(id)
	return _text(r, x)


func _text(r: Row, x: float) -> String:
	return Game.fmt(x) if r.flows else Game.grouped(int(x))


## The next gain comes from this place, after `wait` seconds.
func aim(p: Vector2, wait := 0.0) -> void:
	_aim = p
	_aim_wait = wait


func tapped(p: Vector2) -> void:
	_tap = p
	_tap_t = t


## Every counter at its amount, nothing moving.
func still() -> void:
	for r in rows:
		_stop(r)


func _stop(r: Row) -> void:
	r.key = _key(r.id)
	r.last = _amount(r.id)
	r.drop = 0.0
	r.minus = 0.0
	r.coming.clear()
	r.hit = INF
	_beat(r, null)
	_tint(r, _label(r.id), false)


func _tint(r: Row, l: Label, on: bool) -> void:
	if on != r.tinted:
		r.tinted = on
		if l != null:
			l.self_modulate = SPENT if on else Color.WHITE


## The icon and the number of a counter react to what lands in them. No frame around them: in the row
## under the life bar the next counter is too close (Wesley, 2026-12-28).
func pulse(id: String, after := 0.0) -> void:
	_row(id).hit = t + after


func _beat(r: Row, l: Label) -> void:
	if l == null or t < r.hit or t >= r.hit + PULSE_S:
		for c in r.beating:
			if is_instance_valid(c):
				c.material = null
		r.beating = []
		if t >= r.hit + PULSE_S:
			r.hit = INF
		return
	var u := (t - r.hit) / PULSE_S
	if r.beating.is_empty():
		r.beating = [l.get_parent().get_child(0), l]
		for c in r.beating:
			c.material = ShaderMaterial.new()
			c.material.shader = preload("res://shaders/pulse.gdshader")
			c.material.set_shader_parameter("light", LIGHT.get(r.icon, Color("ffe08a")))
	for c in r.beating:
		c.material.set_shader_parameter("mid", c.size / 2.0)
		c.material.set_shader_parameter("k", absf(sin(u * PI * 3.0)) * (1.0 - u) * (1.0 if c != l else 0.5))


## Every frame, before the numbers are written (main._process).
func tick(delta: float) -> void:
	t += delta
	var card = m.thanks.card
	var waits: bool = is_instance_valid(card) and card.is_inside_tree() and not card.is_queued_for_deletion()
	waits = waits or m.celebrating()
	var busy := false
	var gained := false
	for r in rows:
		var l := _label(r.id)
		if quiet or l == null or not l.is_visible_in_tree() or r.key != _key(r.id):
			_stop(r)
			continue
		var d := _amount(r.id) - r.last
		if d < 0.0:
			r.last += d
			r.drop -= d
			if r.minus <= 0.0:
				r.born = t
				r.edge = 0.0
			r.minus -= d
			r.paid = t
		elif d > 0.0:
			if r.flows:
				r.last += d
			elif not waits:   # after a purchase: once its card or the celebration is closed
				r.last += d
				gained = true
				_gain(r, l, d)
		if r.drop > 0.0 and t > r.paid:
			r.drop -= maxf(r.drop * (1.0 - exp(-7.0 * delta)), 4.0 * delta)
			if r.drop < maxf(0.4, r.minus * 0.01):
				r.drop = 0.0
		for c in r.coming.duplicate():
			if t >= c[1]:
				var left: float = c[2] * (1.0 - Sparkle.seg(t, c[1], COUNT_S))
				c[0] = left
				if left <= 0.0:
					r.coming.erase(c)
		if r.minus > 0.0 and t > r.paid + MINUS_S + MINUS_FADE and r.drop <= 0.0:
			r.minus = 0.0
		if r.minus > 0.0:   # goes with the end of the number, without shaking as its digits change
			var end: float = m.thanks._rect(l).end.x
			r.edge = maxf(end, lerpf(r.edge, end, 1.0 - exp(-12.0 * delta)))
		_tint(r, l, r.drop > 0.0)
		if r.hit < INF:
			_beat(r, l)
		if r.id == "ev_gold":   # the event's name stands where its "-N" shows
			m.event_ui.title_lbl.self_modulate.a = 0.0 if r.minus > 0.0 else 1.0
		if r.drop > 0.0 or r.minus > 0.0 or not r.coming.is_empty():
			busy = true
			l.text = _text(r, r.shown())
	if gained:
		_aim = Vector2.INF
		_aim_wait = 0.0
	if busy or _busy:
		queue_redraw()
	_busy = busy


func _gain(r: Row, l: Label, d: float) -> void:
	var from := Vector2(m.size.x / 2.0, m.size.y * 0.4)
	if _aim != Vector2.INF:
		from = _aim
	elif t - _tap_t < TAP_S:
		from = _tap
	var chip: Control = l.get_parent().get_parent()
	var to: Vector2 = m.thanks._coin(chip)
	var n := mini(int(ceil(d)), clampi(int(4.0 + 2.6 * log(maxf(1.0, d))), 1, 22))
	var fx: Sparkle = m.thanks._fx()
	var land: float = _aim_wait + LAND
	fx.fly(land - 0.6, r.icon, n, 46.0 + n, from, to)
	var close: bool = chip.has_meta("small")   # small sparks, the other counters are beside it
	fx.burst(land, to, 5 + n / (4 if close else 2), 50.0 + n if close else 90.0 + 3.0 * n, 0.8, SPARKS.get(r.icon, Sparkle.GOLDS))
	fx.glow(land, to, 46.0 if close else 64.0, LIGHT.get(r.icon, Color("ffe08a")), PULSE_S)
	pulse(r.id, land)
	r.coming.append([d, t + land, d])


func _draw() -> void:
	for r in rows:
		var l := _label(r.id) if r.minus > 0.0 else null
		if l == null or not l.is_visible_in_tree():
			continue
		var gone := Sparkle.seg(t, r.paid + MINUS_S, MINUS_FADE)
		if gone >= 1.0:
			continue
		var words := "-" + _text(r, r.minus)
		var px := 40.0 * (1.0 + 0.3 * (1.0 - Sparkle.seg(t, r.born, 0.18)))
		var w: float = m.title_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		# right beside the number itself: its chip is wider (room for the xN, or a longer number before)
		# (Wesley, 2026-12-29); a little higher than the middle, in line with the digits and clear of the xN
		var mid := Vector2(r.edge + GAP + w * px / 80.0, m.thanks._rect(l).get_center().y - 5.0 - 16.0 * gone)
		if l.get_parent().get_parent().has_meta("small"):   # in the row under the life bar the next money is beside it: over it
			var plate: Rect2 = m.thanks._rect(l.get_parent().get_parent())
			px *= 0.85
			mid = Vector2(clampf(plate.get_center().x, w / 2.0 + 8.0, m.size.x - w / 2.0 - 8.0), plate.position.y - 18.0 - 16.0 * gone)
		Sparkle.draw_word(self, m.title_font, words, mid, px, SPENT, Color("0d0f12"), 1.0 - gone)
