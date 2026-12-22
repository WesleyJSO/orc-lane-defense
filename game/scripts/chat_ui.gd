class_name ChatUI
extends Control
## The open chat, full screen over the game, see-through where the battle is (built in code like main.gd, using its widgets):
## header (back, room, settings), message list, post box with slow mode, and the sheets:
## player menu (mute, block, report), room picker, chat settings, chat name card, name ticket.

const NAME_COLORS := ["#8fb8e8", "#9fd19a", "#e0a96d", "#c9a3e8", "#e88f8f", "#8fd9d0", "#d9d08f"]  # i18n-ignore
const HOLD_TIME := 0.45
const ME_BG := Color(0.29, 0.25, 0.19, 0.92)
const MSG_BG := Color(0.07, 0.08, 0.095, 0.82)
const SHADE := 0.45            # darkness over the battle: enough to read, the fight still shows

var m: Control                 # main.gd
var list: VBoxContainer
var scroll: ScrollContainer
var root_box: VBoxContainer
var room_lbl: Label
var room_btn: Button
var notice: Label
var input: LineEdit
var send_btn: Button
var count_lbl: Label
var sheet: Control = null
var _hold_msg: Dictionary = {}
var _hold_pos := Vector2.ZERO
var _hold_id := 0
var _sending := false


func _init(main: Control) -> void:
	m = main


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(m.BG, SHADE)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var low := ColorRect.new()  # the army list behind the chat would only disturb: almost hidden
	low.color = Color(m.BG, 0.9)
	low.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	low.offset_top = m.battle.size.y
	add_child(low)
	root_box = VBoxContainer.new()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_box.add_theme_constant_override("separation", 0)
	add_child(root_box)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, m._safe_top())
	root_box.add_child(top)

	# header: back, title + room, room button, settings
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", m._box(Color(m.PANEL, 0.9), 0))
	root_box.add_child(head)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	head.add_child(hb)
	var back: Button = m._button("", 36)
	m._side_icon(back, "back", 44)
	back.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.custom_minimum_size = Vector2(84, 80)
	m._paint(back, m.BTN_OFF)
	back.pressed.connect(close)
	hb.add_child(back)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	hb.add_child(tv)
	tv.add_child(m._label(tr("Chat"), 34))
	room_lbl = m._label("", 20)
	room_lbl.modulate = m.DIM
	tv.add_child(room_lbl)
	room_btn = m._button("", 22)
	room_btn.custom_minimum_size = Vector2(200, 72)
	m._paint(room_btn, m.BTN_OFF)
	m._side_icon(room_btn, "language")
	room_btn.pressed.connect(_room_sheet)
	hb.add_child(room_btn)
	var gear_btn: Button = m._button("", 20)
	gear_btn.custom_minimum_size = Vector2(80, 80)
	m._paint(gear_btn, m.BTN_OFF)
	m._place_icon(gear_btn, "settings", Rect2(16, 14, 48, 48))
	gear_btn.pressed.connect(settings_sheet)
	hb.add_child(gear_btn)

	notice = m._outlined(m._label("", 20))
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size = Vector2(0, 44)
	root_box.add_child(notice)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = m.SCROLL_DEADZONE
	root_box.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14)
	scroll.add_child(pad)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	pad.add_child(list)

	# post box
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", m._box(m.PANEL, 0))
	root_box.add_child(foot)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	foot.add_child(fv)
	if Chat.can_post():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		fv.add_child(row)
		input = LineEdit.new()
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input.custom_minimum_size = Vector2(0, 80)
		input.max_length = int(Chat.cfg().max_len)
		input.placeholder_text = tr("Write a message")
		input.add_theme_font_size_override("font_size", 26)
		input.add_theme_stylebox_override("normal", m._box(m.BG, 10, Color("4a515a")))
		input.add_theme_stylebox_override("focus", m._box(m.BG, 10, m.GOLD))
		input.text_changed.connect(func(_t): _update_count())
		input.text_submitted.connect(func(_t): _send())
		row.add_child(input)
		send_btn = m._button(tr("Send"), 26)
		send_btn.custom_minimum_size = Vector2(130, 80)
		m._paint(send_btn, m.BTN_ON)
		m._side_icon(send_btn, "send")
		send_btn.pressed.connect(_send)
		row.add_child(send_btn)
		var info := HBoxContainer.new()
		fv.add_child(info)
		var slow: Label = m._label(tr("Slow mode: 1 message every %d s") % int(Chat.cfg().cooldown_s), 18)
		slow.modulate = m.DIM
		slow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(slow)
		count_lbl = m._label("", 18)
		count_lbl.modulate = m.DIM
		info.add_child(count_lbl)
		_update_count()
	else:
		var lock: Label = m._label(tr("Reach Level %d to post. You can read the chat now.") % int(Chat.cfg().min_level_post), 22)
		lock.modulate = m.DIM
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock.custom_minimum_size = Vector2(0, 80)
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fv.add_child(lock)

	Chat.messages_changed.connect(_rebuild)
	Chat.profile_changed.connect(_on_profile)
	Chat.set_open(true)
	_rebuild()
	if not Chat.intro_seen and Chat.my_name != "":
		name_card()


func _exit_tree() -> void:
	Chat.set_open(false)


func close() -> void:
	if sheet:
		_close_sheet()
		return
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		close()


func _process(_delta: float) -> void:
	var kb := DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
	var win := DisplayServer.window_get_size()
	var px := 0.0
	if kb > 0 and win.y > 0:
		px = kb * get_viewport_rect().size.y / float(win.y)
	_lift(px)
	if send_btn:
		var cd := Chat.cooldown_left()
		send_btn.disabled = cd > 0.0 or _sending
		send_btn.text = "%d s" % ceili(cd) if cd > 0.0 else tr("Send")


## Keeps the post box and an open sheet (the name card) above the phone keyboard, px high.
func _lift(px: float) -> void:
	root_box.offset_bottom = -px
	if sheet:
		sheet.offset_bottom = -px


func _on_profile() -> void:
	_rebuild()
	if not Chat.intro_seen and Chat.my_name != "" and sheet == null:
		name_card()


func _update_count() -> void:
	if count_lbl:
		count_lbl.text = "%d / %d" % [input.text.length(), int(Chat.cfg().max_len)]


func _send() -> void:
	if _sending or input.text.strip_edges() == "":
		return
	_sending = true
	var err: String = await Chat.post(input.text)
	_sending = false
	if err == "":
		input.text = ""
		_update_count()
		_scroll_end.call_deferred()
	else:
		m._toast(error_text(err))


## English error from Chat -> text on screen.
func error_text(err: String) -> String:
	if err == "Reach Level %d to post":
		return TranslationServer.translate("Reach Level %d to post") % int(Game.B.chat.min_level_post)
	if err == "Slow mode: 1 message every %d s":
		return TranslationServer.translate("Slow mode: 1 message every %d s") % int(Game.B.chat.cooldown_s)
	return TranslationServer.translate(err)


# ---------- messages ----------

func _rebuild() -> void:
	if not is_instance_valid(list):
		return
	var bar := scroll.get_v_scroll_bar()
	var at_end := scroll.scroll_vertical >= bar.max_value - scroll.size.y - 80
	room_lbl.text = tr("%s room") % Chat.room_name(Chat.room_lang())
	room_btn.text = Chat.room_name(Chat.room_lang())
	if not Chat.online:
		notice.text = tr("Chat is offline")
	elif not Chat.connected:
		notice.text = tr("Connecting...")
	else:
		notice.text = tr("Be kind. Hold a message to mute, block or report a player.")
	for c in list.get_children():
		c.queue_free()
	var shown := Chat.visible_msgs()
	if shown.is_empty():
		var e: Label = m._label(tr("No messages yet. Say hello!"), 22)
		e.modulate = m.DIM
		list.add_child(e)
	for msg in shown:
		list.add_child(_msg_row(msg))
	if at_end:
		_scroll_end.call_deferred()


func _scroll_end() -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


static func esc(s: String) -> String:
	return s.replace("[", "[lb]")


static func name_color(u: String) -> String:
	return NAME_COLORS[abs(u.hash()) % NAME_COLORS.size()]


static func clock(ts_ms: float) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(int(ts_ms / 1000.0) + bias * 60)
	return "%02d:%02d" % [d.hour, d.minute]


func _msg_row(msg: Dictionary) -> Control:
	if msg.get("hidden", false):
		var h: Label = m._label(tr("A message was hidden after reports."), 18)
		h.modulate = Color(0.6, 0.62, 0.65)
		return h
	var mine: bool = str(msg.u) == Chat.uid
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.add_theme_font_size_override("normal_font_size", 26)
	rt.add_theme_font_size_override("bold_font_size", 24)
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var who: String = tr("You") if mine else esc(str(msg.n))
	var col: String = "#cfe0f5" if mine else name_color(str(msg.u))
	var meta := "%s  %s" % [tr("Lv %d") % int(msg.l), clock(float(msg.ts))] if not mine else clock(float(msg.ts))
	rt.text = "[b][color=%s]%s[/color][/b]  [color=#9ea3aa][font_size=18]%s[/font_size][/color]\n%s" % [col, who, meta, esc(Chat.mask(str(msg.t)))]
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	if mine:
		var sb: StyleBoxFlat = m._box(ME_BG, 14)
		p.add_theme_stylebox_override("panel", sb)
		p.size_flags_horizontal = Control.SIZE_SHRINK_END
	else:
		p.add_theme_stylebox_override("panel", m._box(MSG_BG, 14))
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		p.gui_input.connect(_on_msg_input.bind(msg))
	var chars := maxi(str(msg.t).length(), who.length() + meta.length())
	rt.custom_minimum_size = Vector2(clampi(40 + 15 * chars, 216, 600), 0)
	p.add_child(rt)
	return p


## Hold a message (not your own) to open the player menu.
func _on_msg_input(ev: InputEvent, msg: Dictionary) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_hold_id += 1
			_hold_msg = msg
			_hold_pos = ev.global_position
			var id := _hold_id
			await get_tree().create_timer(HOLD_TIME).timeout
			if id == _hold_id and not _hold_msg.is_empty():
				_hold_msg = {}
				player_sheet(msg)
		else:
			_hold_msg = {}
	elif ev is InputEventMouseMotion and not _hold_msg.is_empty():
		if ev.global_position.distance_to(_hold_pos) > 24.0:
			_hold_msg = {}


# ---------- sheets ----------

func _sheet(title: String) -> VBoxContainer:
	_close_sheet()
	sheet = Control.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sheet)
	var dim := Button.new()
	dim.flat = true
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_theme_stylebox_override("normal", m._box(Color(0, 0, 0, 0.55), 0))
	dim.add_theme_stylebox_override("hover", m._box(Color(0, 0, 0, 0.55), 0))
	dim.add_theme_stylebox_override("pressed", m._box(Color(0, 0, 0, 0.55), 0))
	dim.pressed.connect(_close_sheet)
	sheet.add_child(dim)
	var box := PanelContainer.new()
	var sb: StyleBoxFlat = m._box(m.PANEL, 14, Color("4a515a"))
	sb.set_content_margin_all(24)
	box.add_theme_stylebox_override("panel", sb)
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sheet.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	box.add_child(v)
	if title != "":
		v.add_child(m._label(title, 32))
	return v


func _close_sheet() -> void:
	if sheet:
		sheet.queue_free()
		sheet = null


func _dim(text: String, fs := 20) -> Label:
	var l: Label = m._label(text, fs)
	l.modulate = m.DIM
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _card_button(text: String, fs := 24) -> Button:
	var b: Button = m._button(text, fs)
	m._paint(b, m.BTN_OFF)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func player_sheet(msg: Dictionary) -> void:
	var v := _sheet("")
	var nm: Label = m._label(str(msg.n), 32)
	nm.add_theme_color_override("font_color", Color(name_color(str(msg.u))))
	v.add_child(nm)
	v.add_child(_dim(tr("Level %d") % int(msg.l) + " · " + tr("%s room") % Chat.room_name(Chat.room_lang())))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var mute := _card_button(tr("Mute") + "\n" + tr("hide %d h") % int(Chat.cfg().mute_hours), 22)
	mute.custom_minimum_size = Vector2(0, 110)
	mute.pressed.connect(func():
		Chat.mute(str(msg.u), str(msg.n))
		_close_sheet()
		m._toast(tr("Muted for %d h") % int(Chat.cfg().mute_hours)))
	row.add_child(mute)
	var blk := _card_button(tr("Block") + "\n" + tr("hide forever"), 22)
	blk.custom_minimum_size = Vector2(0, 110)
	blk.pressed.connect(func():
		Chat.block(str(msg.u), str(msg.n))
		_close_sheet()
		m._toast(tr("Blocked")))
	row.add_child(blk)
	var rep := _card_button(tr("Report") + "\n" + tr("to moderators"), 22)
	rep.custom_minimum_size = Vector2(0, 110)
	m._paint(rep, m.BTN_RED)
	rep.pressed.connect(func(): report_sheet(msg))
	row.add_child(rep)
	var cancel := _card_button(tr("Cancel"))
	cancel.pressed.connect(_close_sheet)
	v.add_child(cancel)



func report_sheet(msg: Dictionary) -> void:
	var v := _sheet(tr("Why are you reporting this message?"))
	v.add_child(_dim("%s: %s" % [str(msg.n), Chat.mask(str(msg.t))], 22))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	var picked := [""]
	var send: Button = m._button(tr("Send report"), 26)
	send.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m._paint(send, m.BTN_RED)
	send.disabled = true
	var btns: Array = []
	for r in Chat.REASONS:
		var b := _card_button(_reason_label(r), 22)
		b.custom_minimum_size = Vector2(320, 70)
		b.pressed.connect(func():
			picked[0] = r
			for o in btns:
				m._paint(o, m.BTN_OFF)
			m._paint(b, m.BTN_ON)
			send.disabled = false)
		btns.append(b)
		grid.add_child(b)
	v.add_child(_dim(tr("Reporting also blocks this player for you. Reports are anonymous."), 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var cancel := _card_button(tr("Cancel"))
	cancel.pressed.connect(_close_sheet)
	row.add_child(cancel)
	send.pressed.connect(func():
		Chat.report(msg, picked[0])
		_close_sheet()
		m._toast(tr("Thanks. The report was sent.")))
	row.add_child(send)


func _reason_label(r: String) -> String:
	match r:
		"spam": return tr("Spam")
		"bad_words": return tr("Bad words")
		"harassment": return tr("Harassment")
		"bad_name": return tr("Bad name")
		"scam": return tr("Selling or scams")
	return tr("Other")


func _room_sheet() -> void:
	var v := _sheet(tr("Chat room"))
	v.add_child(_dim(tr("One room per language.")))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for l in Chat.ROOM_LANGS:
		var b := _card_button(Chat.room_name(l), 24)
		b.custom_minimum_size = Vector2(320, 76)
		if l == Chat.room_lang():
			m._paint(b, m.BTN_ON)
		b.pressed.connect(func():
			Chat.set_room(l)
			_close_sheet())
		grid.add_child(b)
	var auto := _card_button(tr("Follow the game language"), 22)
	auto.pressed.connect(func():
		Chat.set_room("")
		_close_sheet())
	v.add_child(auto)


func settings_sheet() -> void:
	var v := _sheet(tr("Chat settings"))
	var show := CheckButton.new()
	show.text = tr("Show chat (off hides the bar in battle)")
	show.add_theme_font_size_override("font_size", 24)
	show.button_pressed = Chat.show_chat
	show.toggled.connect(func(on): Chat.set_show(on))
	v.add_child(show)
	var rb := _card_button(tr("Chat room") + ": " + Chat.room_name(Chat.room_lang()), 22)
	rb.pressed.connect(_room_sheet)
	v.add_child(rb)
	var nb := _card_button(tr("Chat name") + ": " + (Chat.my_name if Chat.my_name != "" else "..."), 22)
	nb.pressed.connect(name_card)
	v.add_child(nb)
	v.add_child(_dim(tr("Bad-word filter: always on for messages and names")))
	v.add_child(m._label(tr("Blocked players (%d)") % Chat.blocked.size(), 24))
	for u in Chat.blocked:
		v.add_child(_unrow(str(Chat.blocked[u]), "", tr("Unblock"), func():
			Chat.unblock(u)
			settings_sheet()))
	var mu := Chat.muted_list()
	v.add_child(m._label(tr("Muted (%d)") % mu.size(), 24))
	for e in mu:
		var left := int(ceil((float(e[2]) - Game.now()) / 3600.0))
		v.add_child(_unrow(str(e[1]), tr("%d h left") % left, tr("Unmute"), func():
			Chat.unmute(str(e[0]))
			settings_sheet()))
	var close_b := _card_button(tr("Close"))
	close_b.pressed.connect(_close_sheet)
	v.add_child(close_b)


func _unrow(n: String, sub: String, btn_text: String, cb: Callable) -> Control:
	var row := HBoxContainer.new()
	var l: Label = m._label(n + ("  · " + sub if sub != "" else ""), 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b: Button = m._button(btn_text, 20)
	b.custom_minimum_size = Vector2(150, 60)
	m._paint(b, m.BTN_OFF)
	b.pressed.connect(cb)
	row.add_child(b)
	return row


## Your chat name: shown the first time the chat opens, and from Settings.
func name_card() -> void:
	Chat.mark_intro_seen()
	var v := _sheet(tr("Your chat name"))
	if not Chat.free_change_used:
		v.add_child(_dim(tr("We picked a random name for you. You can change it once for free."), 22))
	else:
		v.add_child(_dim(tr("You used your free change. Each new change needs a Name change ticket. You have %d.") % Game.name_tickets, 22))
	v.add_child(_dim(tr("Current name"), 18))
	var cur: Label = m._label(Chat.my_name if Chat.my_name != "" else "...", 32)
	cur.add_theme_color_override("font_color", Color(0.62, 0.82, 0.6))
	v.add_child(cur)
	v.add_child(_dim(tr("New name"), 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var ed := LineEdit.new()
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.custom_minimum_size = Vector2(0, 76)
	ed.max_length = 16
	ed.add_theme_font_size_override("font_size", 28)
	ed.add_theme_stylebox_override("normal", m._box(m.BG, 10, Color("4a515a")))
	row.add_child(ed)
	var dice := _card_button(tr("Random"), 20)
	dice.size_flags_horizontal = Control.SIZE_FILL
	dice.custom_minimum_size = Vector2(150, 76)
	dice.pressed.connect(func():
		ed.text = Chat.random_name()
		ed.text_changed.emit(ed.text))
	row.add_child(dice)
	var status := _dim("", 20)
	v.add_child(status)
	v.add_child(_dim(tr("3 to 16 letters, numbers or _ · no bad words · every name is unique"), 18))
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	v.add_child(brow)
	var keep := _card_button(tr("Keep this name") if not Chat.free_change_used else tr("Close"))
	keep.pressed.connect(_close_sheet)
	brow.add_child(keep)
	var paid := Chat.free_change_used
	var go: Button = m._button(tr("Change (free)") if not paid else tr("Change (1 ticket)"), 24)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.disabled = true
	brow.add_child(go)
	ed.text_changed.connect(func(t):
		var err := Chat.name_error(t)
		status.text = "" if t == "" else (tr(err) if err != "" else tr("Looks good"))
		status.modulate = Color(0.95, 0.63, 0.56) if err != "" else Color(0.62, 0.82, 0.6)
		go.disabled = err != "" or t == "")
	go.pressed.connect(func():
		if paid and Game.name_tickets <= 0:
			ticket_sheet()
			return
		go.disabled = true
		var err: String = await Chat.change_name(ed.text)
		if err == "":
			_close_sheet()
			m._toast(tr("Your chat name is now %s") % Chat.my_name)
		elif err == "need_ticket":
			ticket_sheet()
		elif is_instance_valid(status):
			status.text = tr(err)
			status.modulate = Color(0.95, 0.63, 0.56)
			go.disabled = false)


func _ticket_item() -> Dictionary:
	for it in Game.B.shop:
		if it.id == "name_ticket":
			return it
	return {}


## Buy a Name change ticket (real money; free in test builds, like the other Shop items).
func ticket_sheet() -> void:
	var it := _ticket_item()
	var v := _sheet(tr("Change your name again?"))
	v.add_child(_dim(tr("You already used your free change. A Name change ticket lets you pick a new name."), 22))
	v.add_child(_dim(tr("Test build: purchases are free."), 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var no := _card_button(tr("Not now"))
	no.pressed.connect(_close_sheet)
	row.add_child(no)
	var buy: Button = m._button(tr("Buy") + " " + Game.local_price(float(it.get("usd", 4.99))), 24)
	buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m._paint(buy, m.BTN_MONEY)
	buy.pressed.connect(func():
		if Game.shop_buy(it):
			m._toast(tr("Name change ticket added"))
			name_card())
	row.add_child(buy)
