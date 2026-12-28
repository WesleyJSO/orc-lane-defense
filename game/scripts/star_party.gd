class_name StarParty
extends Control
## A hero or tower earns a star (model "Full screen" picked by Wesley, 2026-12-27): the Hero Sigils fly into the
## star, the hero comes to the front, lights up and shows the new look, the star lands in its place and
## the gains count up. It waits for a tap; a tap also skips it. The star is already bought and saved.
## Also for a troop at every tenth diamond level and for a new troop, hero or tower (Wesley, 2026-12-28).

const W := 720.0               # drawn for this screen and scaled to fit
const H := 1560.0
const SHOW := 1.0              # s: the screen goes dark
const REVEAL := 1.75           # the new look
const STAR := 2.3              # the star lands
const ROWS := 2.75
const ROW_GAP := 0.32
const READY := 4.0             # "Tap to continue"
const LEAVE_S := 0.35
const MID := Vector2(360, 600)
const STARS_Y := 880.0

var m: Control                 # main.gd
var t := 0.0
var hold := false              # screenshots: the time stands still
var def: Dictionary
var stars := 1                 # with the new one
var mark := "star"             # the five in a row: "star", "diamond" (a troop's tens) or "" (none)
var icon := "sigil"            # what flies from the button
var _looks := [0, 1]           # before and after
var _start := 0.0
var from := Vector2.ZERO       # the button that was pressed
var slot := Vector2.ZERO       # the star's place in the hero's card
var behind := Callable()       # called once the screen is dark: the card is drawn again under it
var done := Callable()
var _left := -1.0              # when it began to leave
var _swapped := false
var _stage: Control            # W x H, scaled
var _pic: Pic
var _title: Control
var _sub: Label
var _tap: Label
var _rows: Array = []          # [panel, number label, from, to, suffix]


## The hero, lighting up until all white.
class Pic extends Control:
	var id := ""
	var look := 0
	var tint := Color.WHITE

	func _draw() -> void:
		Art.draw_fitted(self, id, Rect2(Vector2.ZERO, size), tint, look)


## A troop at diamond level 10, 20, 30, 40 or 50.
static func for_rank(main: Control, d: Dictionary, rank: int) -> StarParty:
	var was := BattleSim.gem_bonus(Game.B, rank - 10, d)
	var now := BattleSim.gem_bonus(Game.B, rank, d)
	var list: Array = []
	for k in [["damage", "Damage", "atk"], ["life", "Life", "hp"], ["attackspeed", "Attack speed", "atk_speed"]]:
		list.append([k[0], main.tr(k[1]), roundi(was[k[2]] * 100.0), roundi(now[k[2]] * 100.0), "%", "+"])
	return StarParty.new(main, d, rank / 10, {"mark": "diamond", "icon": "diamond", "looks": [rank / 10 - 1, rank / 10], "sub": main.tr("Diamond level %d!") % rank, "rows": list})


## A troop that has just joined the army: it comes out of the dark.
static func for_new_troop(main: Control, d: Dictionary) -> StarParty:
	return StarParty.new(main, d, 1, {"mark": "", "icon": "", "looks": [Art.stage_of(d.id), Art.stage_of(d.id)], "sub": main.tr("%s joined your army!") % main.tr(str(d.name)), "title": main.tr("New troop"), "start": 0.85,
		"rows": [["damage", main.tr("Damage"), main._amount(float(d.atk))], ["life", main.tr("Life"), main._amount(float(d.hp))], ["rate", main.tr("Troops per second"), "%.2f/s" % float(d.rate)]]})


## A hero or tower just unlocked, with its three main numbers (the army bonus is still 0 at level 1).
static func for_new_unit(main: Control, d: Dictionary) -> StarParty:
	var hero := Game.is_hero(d)
	var now: Array = main._squad_at(d, Game.squad_level(d))
	var list: Array = main._unit_items(now[0], now[1]).filter(func(x): return str(x[1]) != "+0%").slice(0, 3)\
		.map(func(x): return [x[0], main.stat_name(x[0], d), str(x[1])])
	var name: String = main.tr(str(d.name))
	return StarParty.new(main, d, 1, {"mark": "", "icon": "", "looks": [Art.stage_of(d.id), Art.stage_of(d.id)], "title": main.tr("New hero") if hero else main.tr("New tower"),
		"sub": (main.tr("%s joined your army!") if hero else main.tr("%s is yours!")) % name, "start": 0.85, "rows": list})


## o: what is not a star: mark, icon, looks, title, sub, start and rows [icon, text, value] or
## [icon, text, from, to, unit, sign].
func _init(main: Control, d: Dictionary, n: int, o := {}) -> void:
	m = main
	def = d
	stars = n
	mark = o.get("mark", mark)
	icon = o.get("icon", icon)
	_looks = o.get("looks", [n - 1, n])
	_start = o.get("start", 0.0)
	t = _start
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size = Vector2(W, H)
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	_pic = Pic.new()
	_pic.id = str(d.id)
	_pic.look = _looks[0]
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pic.size = Vector2(330, 330)
	_pic.pivot_offset = _pic.size / 2.0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/whiten.gdshader")
	_pic.material = mat
	_stage.add_child(_pic)
	var top := Control.new()   # over the hero: ring, sparks and the flash
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.size = _stage.size
	top.draw.connect(func(): _draw_top(top))
	_stage.add_child(top)
	_title = _titles(o.get("title", m.tr(str(d.name))), o.get("sub", m.tr("Star %d earned!") % n))
	if o.has("rows"):
		for r in o.rows:
			if r.size() > 3:
				_row(r[0], r[1], r[2], r[3], r[4], r[5])
			else:
				_row(r[0], r[1], 0, 0, "", "", r[2])
	else:
		_build_rows()
	_tap = _line(m.tr("Tap to continue"), 27, 1322.0)
	_tap.add_theme_color_override("font_color", Color("c4c9d0"))
	set_meta("top", top)


func _ready() -> void:
	_apply()


func _titles(name: String, under: String) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(0, 180)
	c.size = Vector2(W, 160)
	c.pivot_offset = c.size / 2.0
	_stage.add_child(c)
	var n: Label = m._label(name, 92)
	n.add_theme_font_size_override("font_size", Sparkle.fit(m.title_font, name, 92, W - 60.0))
	n.add_theme_color_override("font_color", Color("ffe59a"))
	n.add_theme_color_override("font_outline_color", Color("0d0f12"))
	n.add_theme_constant_override("outline_size", 24)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.size = Vector2(W, 100)
	c.add_child(n)
	_sub = m._outlined(m._label(under, 36))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.position = Vector2(0, 104)
	_sub.size = Vector2(W, 46)
	c.add_child(_sub)
	return c


func _line(text: String, fs: int, y: float) -> Label:
	var l: Label = m._label(text, fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(0, y)
	l.size = Vector2(W, 40)
	_stage.add_child(l)
	return l


## What the star gives: highest level, owned bonus, and its passive or ability.
func _build_rows() -> void:
	var hero := Game.is_hero(def)
	var cap := func(n: int) -> int: return HeroPowers.level_cap(Game.B, hero, n) + 1   # shown from 1
	var own := func(n: int) -> int: return int(round((HeroPowers.owned_bonus(Game.B, n) if hero else HeroPowers.tower_owned(Game.B, n)) * 100.0))
	_row("levelup", m.tr("Highest level"), cap.call(stars - 1), cap.call(stars), "")
	_row("armybonus" if hero else "damage", m.tr("Owned bonus") if hero else m.tr("Damage of all towers"), own.call(stars - 1), own.call(stars), "%")
	var all: Array = m._star_rows(def)
	if all.size() >= stars:
		var x: Array = all[stars - 1]
		var head: String = m.tr("New passive") if stars in [2, 4] else str(x[0])
		_row(_power_icon(), "%s: %s" % [head, x[1]], 0, 0, "")


## The picture of the third row: what a passive raises, or a star for the ability.
func _power_icon() -> String:
	var pw: Dictionary = HeroPowers.spec(Game.B, def.id)
	var kind := str(pw.get("p%d" % stars, {}).get("k", ""))
	return {"hp": "life", "army_hp": "life", "atk": "damage", "atk_speed": "attackspeed", "range": "range", "aura": "area", "heal": "heal", "chain": "chain", "cdr": "timer", "shield": "guard", "spikes": "chain", "splash": "area"}.get(kind, "heroes" if Game.is_hero(def) else "towers")


## From a to b, counting; or with `value`, a number that stands still.
func _row(pic: String, text: String, a: int, b: int, unit: String, sign := "", value := "") -> void:
	var p := PanelContainer.new()
	var s := Glow.box(14, 10.0, 12)
	s.content_margin_left = 18
	s.content_margin_right = 20
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(70, (1000.0 if mark != "" else 920.0) + _rows.size() * 92.0)
	p.size = Vector2(W - 140.0, 80)
	p.pivot_offset = p.size / 2.0
	_stage.add_child(p)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	h.add_child(m._icon(pic, 48))
	var l: Label = m._label(text, 30 if b > 0 or value != "" else 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -4)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y = 60
	h.add_child(l)
	var n: Label = null
	if b > 0:
		var was: Label = m.look.number("%s%d%s  >" % [sign, a, unit], 28)
		was.add_theme_color_override("font_color", Color("c4c9d0"))
		h.add_child(was)
	if b > 0 or value != "":
		n = m._label(value, 44)
		n.add_theme_color_override("font_color", Glow.X_FACE)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(n)
	var light := Glow.light(p, 14.0, 0.0)
	_rows.append([p, n if value == "" else null, a, b, unit, light, sign])


func _gui_input(e: InputEvent) -> void:
	# the second tap of a hasty finger must not skip it
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and t > _start + 0.6:
		leave()


func leave() -> void:
	if _left < 0.0:
		_swap()
		_left = t


func _swap() -> void:
	if not _swapped:
		_swapped = true
		if behind.is_valid():
			behind.call()


func _process(delta: float) -> void:
	if hold:
		return
	t += delta
	if _left >= 0.0 and t >= _left + LEAVE_S:
		if done.is_valid():
			done.call()
		queue_free()
		return
	_apply()


## For screenshots: how it looks at one moment.
func stop_at(when: float) -> void:
	hold = true
	t = when
	_apply()


func _shown() -> float:
	return Sparkle.seg(t, SHOW, 0.35) * (1.0 - (Sparkle.seg(t, _left, LEAVE_S) if _left >= 0.0 else 0.0))


func _apply() -> void:
	if t >= SHOW + 0.35:
		_swap()
	var k := minf(size.x / W, size.y / H)
	_stage.scale = Vector2(k, k)
	_stage.position = (size - Vector2(W, H) * k) / 2.0
	var show := _shown()
	_stage.modulate.a = show
	_stage.visible = show > 0.0
	var new := t >= REVEAL
	_pic.look = _looks[1 if new else 0]
	_pic.tint = Color(0.1, 0.1, 0.12) if mark == "" and not new else Color.WHITE
	var go := Sparkle.out(Sparkle.seg(t, SHOW, 0.35))
	var shake := sin(t * 70.0) * 7.0 * Sparkle.seg(t, 1.1, 0.6) if t > 1.1 and not new else 0.0
	var big := lerpf(0.32, 1.0, go) * (1.0 + 0.22 * (1.0 - Sparkle.back(Sparkle.seg(t, REVEAL, 0.45))) if new else 1.0)
	_pic.scale = Vector2(big, big)
	_pic.position = Vector2(145, 480).lerp(MID, go) + Vector2(shake, 0) - _pic.size / 2.0
	(_pic.material as ShaderMaterial).set_shader_parameter("k", 1.0 - Sparkle.seg(t, REVEAL, 0.45) if new else Sparkle.seg(t, 1.15, 0.55))
	_pic.queue_redraw()
	_title.modulate.a = Sparkle.seg(t, 2.1, 0.2)
	var ts := 0.6 + 0.4 * Sparkle.back(Sparkle.seg(t, 2.1, 0.35))
	_title.scale = Vector2(ts, ts)
	for i in _rows.size():
		var r: Array = _rows[i]
		var t0 := ROWS + i * ROW_GAP
		var s := Sparkle.back(Sparkle.seg(t, t0, 0.35))
		r[0].visible = s > 0.0
		r[0].scale = Vector2(s, s)
		(r[5].material as ShaderMaterial).set_shader_parameter("phase", Sparkle.seg(t, t0 + 0.1, 0.6))
		if r[1] != null:
			r[1].text = "%s%d%s" % [r[6], int(round(lerpf(r[2], r[3], Sparkle.seg(t, t0 + 0.15, 0.45)))), r[4]]
	_tap.modulate.a = Sparkle.seg(t, READY, 0.3)
	_stage.queue_redraw()
	(get_meta("top") as Control).queue_redraw()
	queue_redraw()


## Over the hero's card: the Hero Sigils on their way, then the dark.
func _draw() -> void:
	if icon != "":
		Sparkle.draw_fly(self, t - 0.35, icon, 10, 58.0, from, slot, 0.5, 0.03, 120.0)
		Sparkle.draw_ring(self, Sparkle.seg(t, 0.85, 0.55), slot, 90.0)
	var a := _shown()
	if a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.045, 0.055, 0.97 * a))


func _draw_stage() -> void:
	var new := t >= REVEAL
	Sparkle.draw_halo(_stage, MID, 470.0 + 20.0 * sin(t * 2.0) if new else 260.0, deg_to_rad(t * 16.0), 1.0 if new else 0.35)


func _draw_top(on: Control) -> void:
	var rev := Sparkle.seg(t, REVEAL, 0.35)
	if t >= REVEAL:
		Sparkle.draw_twinkle(on, t, [[120, 440, 46], [610, 480, 52], [150, 740, 34], [585, 760, 40], [250, 330, 30], [500, 350, 34]])
	Sparkle.draw_ring(on, Sparkle.seg(t, REVEAL, 0.55), MID, 420.0)
	Sparkle.draw_ring(on, Sparkle.seg(t, REVEAL + 0.12, 0.55), MID, 330.0)
	Sparkle.draw_burst(on, Sparkle.seg(t, REVEAL, 1.2), MID, 34, 430.0)
	var a := Sparkle.seg(t, 1.9, 0.2)
	for i in HeroPowers.MAX_STARS if mark != "" else 0:
		var p := Vector2(184.0 + i * 88.0, STARS_Y)
		_draw_mark(on, p, i < stars - 1, a)
		if i == stars - 1:
			var k := Sparkle.seg(t, STAR, 0.28)
			if k > 0.0:
				on.draw_set_transform(p, deg_to_rad(lerpf(-50.0, 0.0, k)), Vector2.ONE * lerpf(3.6, 1.0, k * k))
				_draw_mark(on, Vector2.ZERO, true, k)
				on.draw_set_transform(Vector2.ZERO)
			Sparkle.draw_ring(on, Sparkle.seg(t, STAR + 0.28, 0.55), p, 150.0)
			Sparkle.draw_burst(on, Sparkle.seg(t, STAR + 0.28, 0.8), p, 16, 190.0, Sparkle.GOLDS, 30)
	if t >= REVEAL and rev < 1.0:   # soft, not a white screen
		on.draw_rect(Rect2(-2000, -2000, 5000, 6000), Color(Sparkle.CREAM, 0.55 * (1.0 - rev)))


func _draw_mark(on: Control, p: Vector2, lit: bool, a: float) -> void:
	if mark == "star":
		HeroStar.draw_star(on, p, 82.0, lit, a)
	elif a > 0.0:
		on.draw_texture_rect(Art.icon(mark), Rect2(p - Vector2(38, 38), Vector2(76, 76)), false, Color(1, 1, 1, a) if lit else Color(0.16, 0.18, 0.21, a))
