extends Node
## Autoload "Chat": the global chat. One room per language ("en-1", "pt-1", ...); more servers later
## are just more room ids ("en-2"), so the app needs no change for that.
## Backend: Firebase Realtime Database over REST, with a Firebase anonymous account per install
## (no plugin). The server rules (tools/database.rules.json, deployed with tools/chat_admin.py)
## enforce the slow mode, unique names, bans and message size; the bad-word filter, mute, block and
## the level needed to post run here. Messages are fetched by polling: every few seconds while the
## chat is open, slower while only the bar shows, never when the player hides the chat.
## Headless runs (tests, CI) never touch the network.

signal messages_changed
signal profile_changed

const DB_URL := "https://orc-lane-defense-default-rtdb.firebaseio.com"
const STATE_PATH := "user://chat.json"
const FILTER_PATH := "res://data/chat_filter.json"
const PUSH_CHARS := "-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz"
const ROOM_LANGS := ["en", "pt", "es", "ja", "ko", "zh"]  # i18n-ignore
const NAME_A := ["Grey", "Iron", "Stone", "Swift", "Brave", "Dark", "Wild", "Storm", "Frost", "Ember", "Silent", "Bold", "Steel", "Ash", "Lone", "Quick", "Grim", "Red"]  # i18n-ignore
const NAME_B := ["Wolf", "Orc", "Bear", "Hawk", "Fox", "Blade", "Bow", "Axe", "Spear", "Fang", "Claw", "Raven", "Tusk", "Lion", "Crow", "Boar", "Guard"]  # i18n-ignore
const LEET := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i"}
const REASONS := ["spam", "bad_words", "harassment", "bad_name", "scam", "other"]  # i18n-ignore

var online := false         # false in headless runs: no network at all
var connected := false      # signed in and the last request worked
var msgs: Array = []        # [{id, u, n, l, t, ts, r (reports), x (hidden by a moderator)}], oldest first
var is_open := false
var unread := 0
var mentions := 0        # new messages with @my_name while the chat is closed
var words: Array = []       # bad words (Latin scripts), matched per word after undoing l33t spelling
var cjk_words: Array = []   # bad words in scripts without spaces, matched anywhere

# saved in STATE_PATH
var uid := ""
var refresh_token := ""
var token := ""
var token_exp := 0.0
var my_name := ""
var free_change_used := false
var intro_seen := false     # the "your chat name" card was shown
var show_chat := true
var minimized := false      # battle shows only the chat bubble, not the bar (remembered)
var room_choice := ""       # "" = follow the game language
var blocked: Dictionary = {}   # uid -> name
var muted: Dictionary = {}     # uid -> [name, until (unix seconds)]

var last_post_ms := -1000000
var last_text := ""
var _poll_t := 0.0
var _busy := false
var _room_loaded := ""
var _need_full := true


func _ready() -> void:
	_load_filter()
	_load_state()
	online = DisplayServer.get_name() != "headless"


func cfg() -> Dictionary:
	return Game.B.chat


func _process(delta: float) -> void:
	if not online or not show_chat:
		return
	_poll_t -= delta
	if _poll_t <= 0.0 and not _busy:
		_poll_t = float(cfg().poll_open_s if is_open else cfg().poll_bar_s)
		_poll()


func set_open(o: bool) -> void:
	is_open = o
	if o:
		unread = 0
		mentions = 0
		_need_full = true
		_poll_t = 0.0
		Analytics.event("chat_open", {"room": room()})
	messages_changed.emit()


func set_minimized(on: bool) -> void:
	minimized = on
	_save_state()
	messages_changed.emit()


## "@name" anywhere in the text, any letter case.
func mentions_me(text: String) -> bool:
	return my_name != "" and text.to_lower().contains("@" + my_name.to_lower())


func set_show(on: bool) -> void:
	show_chat = on
	_save_state()
	messages_changed.emit()


# ---------- rooms ----------

func room_lang() -> String:
	var l: String = room_choice if room_choice != "" else str(I18n.lang)
	l = l.get_slice("_", 0)
	return l if l in ROOM_LANGS else "en"


func room() -> String:
	return room_lang() + "-1"


func set_room(lang: String) -> void:
	room_choice = lang
	_save_state()
	msgs = []
	_need_full = true
	_poll_t = 0.0
	messages_changed.emit()


## Language name for a room, in its own language.
func room_name(lang: String) -> String:
	return str(I18n.NAMES.get("zh_TW" if lang == "zh" else lang, lang))  # i18n-ignore


# ---------- posting rules ----------

func best_level() -> int:
	return int((Game.best_map - 1) / 10) + 1


func can_post() -> bool:
	return best_level() >= int(cfg().min_level_post)


func cooldown_left() -> float:
	return maxf(0.0, float(cfg().cooldown_s) - (Time.get_ticks_msec() - last_post_ms) / 1000.0)


func is_hidden_by_me(u: String) -> bool:
	if blocked.has(u):
		return true
	if muted.has(u) and float(muted[u][1]) > Game.now():
		return true
	return false


## Messages to show, oldest first. Messages hidden after reports come back as {"hidden": true}.
func visible_msgs() -> Array:
	var out: Array = []
	for m in msgs:
		if is_hidden_by_me(str(m.u)):
			continue
		if m.get("x", false) or int(m.get("r", 0)) >= int(cfg().hide_reports):
			out.append({"hidden": true, "id": m.id})
		else:
			out.append(m)
	return out


# ---------- filter and names ----------

func _load_filter() -> void:
	var f := FileAccess.open(FILTER_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		words = d.get("words", [])
		cjk_words = d.get("cjk", [])


static func normalize(s: String) -> String:
	var o := ""
	for c in s.to_lower():
		o += str(LEET.get(c, c))
	return o


## "shiiit" -> "shit"
static func collapse(s: String) -> String:
	var o := ""
	for c in s:
		if o == "" or o[o.length() - 1] != c:
			o += c
	return o


static func _word_char(c: String) -> bool:
	return c.to_lower() != c.to_upper() or c in "0123456789@$!"


func bad_word(token_text: String) -> bool:
	var n := normalize(token_text)
	var nc := collapse(n)
	for w in words:
		if n == w or nc == w or (str(w).length() >= 5 and (n.contains(w) or nc.contains(w))):
			return true
	return false


## Bad words become ***.
func mask(text: String) -> String:
	var out := ""
	var tok := ""
	for c in text:
		if _word_char(c):
			tok += c
			continue
		if tok != "":
			out += "***" if bad_word(tok) else tok
			tok = ""
		out += c
	if tok != "":
		out += "***" if bad_word(tok) else tok
	for w in cjk_words:
		out = out.replace(str(w), "***")
	return out


## "" when the name is fine, else the reason (English text, shown with tr()).
func name_error(n: String) -> String:
	var re := RegEx.create_from_string("^[A-Za-z0-9_]{3,16}$")
	if re.search(n) == null:
		return "3 to 16 letters, numbers or _"
	var full := ""
	for part in n.split("_", false):
		var p := normalize(part)
		for c in p:
			if c.to_lower() != c.to_upper():
				full += c
		if bad_word(part):
			return "That name is not allowed"
	for w in words:
		if str(w).length() >= 4 and (full.contains(w) or collapse(full).contains(w)):
			return "That name is not allowed"
	return ""


static func random_name() -> String:
	return "%s%s_%d" % [NAME_A.pick_random(), NAME_B.pick_random(), randi_range(1000, 9999)]


## Firebase-style push id: 8 time characters + 12 random, so ids sort by time.
static func push_id(ms: int) -> String:
	var t := ""
	for i in 8:
		t = PUSH_CHARS[ms % 64] + t
		ms = floori(ms / 64.0)
	for i in 12:
		t += PUSH_CHARS[randi() % 64]
	return t


# ---------- actions ----------

## Sends a message. Returns "" when sent, else the reason (English text).
func post(text: String) -> String:
	text = text.strip_edges().replace("\n", " ")
	if text == "":
		return ""
	if not can_post():
		return "Reach Level %d to post"
	if text.length() > int(cfg().max_len):
		text = text.substr(0, int(cfg().max_len))
	if cooldown_left() > 0.0:
		return "Slow mode: 1 message every %d s"
	if text == last_text:
		return "You just sent that"
	if not connected or my_name == "":
		return "Connecting..."
	var clean := mask(text)
	var id := push_id(int(Game.now() * 1000.0))
	var r := room()
	var msg := {"u": uid, "n": my_name, "l": best_level(), "t": clean, "ts": {".sv": "timestamp"}}
	var body := {"rooms/%s/msgs/%s" % [r, id]: msg, "rate/" + uid: {".sv": "timestamp"}}
	var res: Array = await _req(HTTPClient.METHOD_PATCH, DB_URL + "/.json?auth=" + token, JSON.stringify(body))
	if res[0] != 200:
		return "You can't post right now" if res[0] == 401 else "Could not connect. Try again."
	last_post_ms = Time.get_ticks_msec()
	last_text = text
	msg["ts"] = int(Game.now() * 1000.0)
	msg["id"] = id
	msg["r"] = 0
	_add_msgs([msg])
	Analytics.event("chat_post", {"room": r})
	messages_changed.emit()
	return ""


## Changes the chat name: the first change is free, later ones use a Name change ticket.
## Returns "" when done, "need_ticket", or the reason (English text).
func change_name(n: String) -> String:
	n = n.strip_edges()
	var err := name_error(n)
	if err != "":
		return err
	if n.to_lower() == my_name.to_lower():
		return "That is already your name"
	if free_change_used and Game.name_tickets <= 0:
		return "need_ticket"
	if not connected:
		return "Could not connect. Try again."
	var code: int = await _claim(n, my_name)
	if code == 401:
		return "That name is taken"
	if code != 200:
		return "Could not connect. Try again."
	my_name = n
	if free_change_used:
		Game.name_tickets -= 1
		Game.save_game()
	free_change_used = true
	_save_state()
	Analytics.event("chat_name_change", {"ticket": Game.name_tickets})
	profile_changed.emit()
	messages_changed.emit()
	return ""


func report(m: Dictionary, reason: String) -> void:
	block(str(m.u), str(m.n))
	m["r"] = int(m.get("r", 0)) + 1
	Analytics.event("chat_report", {"reason": reason})
	if connected:
		await _req(HTTPClient.METHOD_PUT, DB_URL + "/rooms/%s/msgs/%s/r/%s.json?auth=%s" % [room(), m.id, uid, token], JSON.stringify(reason))


func mute(u: String, n: String) -> void:
	muted[u] = [n, Game.now() + float(cfg().mute_hours) * 3600.0]
	_save_state()
	messages_changed.emit()


func unmute(u: String) -> void:
	muted.erase(u)
	_save_state()
	messages_changed.emit()


func block(u: String, n: String) -> void:
	blocked[u] = n
	_save_state()
	messages_changed.emit()


func unblock(u: String) -> void:
	blocked.erase(u)
	_save_state()
	messages_changed.emit()


## Muted players whose time is not over: [[uid, name, until]].
func muted_list() -> Array:
	var out: Array = []
	for u in muted:
		if float(muted[u][1]) > Game.now():
			out.append([u, muted[u][0], float(muted[u][1])])
	return out


## Adds messages (any order), skipping ones already here; keeps the last `history`.
func _add_msgs(list: Array) -> int:
	var have := {}
	for m in msgs:
		have[m.id] = true
	var added := 0
	for m in list:
		if not have.has(m.id):
			msgs.append(m)
			have[m.id] = true
			added += 1
	msgs.sort_custom(func(a, b): return str(a.id) < str(b.id))
	var h := int(cfg().history)
	if msgs.size() > h:
		msgs = msgs.slice(msgs.size() - h)
	return added


# ---------- network ----------

func _poll() -> void:
	_busy = true
	var ok := await _ensure_auth()
	if ok and my_name == "":
		await _ensure_name()
	if ok:
		await _fetch()
	if connected != ok:
		connected = ok
		messages_changed.emit()
	_busy = false


func _fetch() -> void:
	var r := room()
	if r != _room_loaded:
		msgs = []
		_need_full = true
	var url := DB_URL + "/rooms/%s/msgs.json?auth=%s&orderBy=%s&limitToLast=%d" % [r, token, "\"$key\"".uri_encode(), int(cfg().history)]
	var full := _need_full or msgs.is_empty()
	if not full:
		url += "&startAt=" + ("\"%s\"" % msgs[-1].id).uri_encode()
	var res: Array = await _req(HTTPClient.METHOD_GET, url, "")
	if res[0] != 200 or r != room():
		return
	var list: Array = []
	if typeof(res[1]) == TYPE_DICTIONARY:
		for id in res[1]:
			var m = res[1][id]
			if typeof(m) != TYPE_DICTIONARY:
				continue
			var rep = m.get("r", {})
			list.append({"id": str(id), "u": str(m.get("u", "")), "n": str(m.get("n", "?")), "l": int(m.get("l", 1)),
				"t": str(m.get("t", "")), "ts": float(m.get("ts", 0)), "r": rep.size() if typeof(rep) == TYPE_DICTIONARY else 0,
				"x": bool(m.get("x", false))})
	_room_loaded = r
	if full:
		msgs = []
		_need_full = false
	var known := {}
	for m in msgs:
		known[m.id] = true
	var added := _add_msgs(list)
	if not full and not is_open:
		for m in list:
			if known.has(m.id) or str(m.u) == uid or is_hidden_by_me(str(m.u)):
				continue
			unread += 1
			if mentions_me(str(m.t)):
				mentions += 1
		unread = mini(unread, 99)
		mentions = mini(mentions, 99)
	if added > 0 or full:
		messages_changed.emit()


func _ensure_auth() -> bool:
	var now := Time.get_unix_time_from_system()
	if token != "" and token_exp > now + 300.0:
		return true
	var key: String = RemoteConfig.API_KEY
	if refresh_token != "":
		var r: Array = await _req(HTTPClient.METHOD_POST, "https://securetoken.googleapis.com/v1/token?key=" + key,
			"grant_type=refresh_token&refresh_token=" + refresh_token.uri_encode(), true)
		if r[0] == 200 and typeof(r[1]) == TYPE_DICTIONARY:
			token = str(r[1].id_token)
			refresh_token = str(r[1].refresh_token)
			uid = str(r[1].user_id)
			token_exp = now + float(r[1].expires_in)
			_save_state()
			return true
		if r[0] != 400:
			return false   # offline: keep the account and try again later
	var s: Array = await _req(HTTPClient.METHOD_POST, "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + key,
		JSON.stringify({"returnSecureToken": true}))
	if s[0] != 200 or typeof(s[1]) != TYPE_DICTIONARY:
		return false
	token = str(s[1].idToken)
	refresh_token = str(s[1].refreshToken)
	uid = str(s[1].localId)
	token_exp = now + float(s[1].expiresIn)
	my_name = ""
	_save_state()
	return true


## A new account gets a free random name.
func _ensure_name() -> void:
	for i in 6:
		var n := random_name()
		if name_error(n) != "":
			continue
		var code: int = await _claim(n, "")
		if code == 200:
			my_name = n
			_save_state()
			profile_changed.emit()
			return
		if code != 401:
			return


## Takes a name (and frees the old one) in one write; the server refuses names in use (401).
func _claim(n: String, old: String) -> int:
	var body := {"names/" + n.to_lower(): uid, "users/%s/name" % uid: n}
	if old != "":
		body["names/" + old.to_lower()] = null
	var r: Array = await _req(HTTPClient.METHOD_PATCH, DB_URL + "/.json?auth=" + token, JSON.stringify(body))
	return int(r[0])


## [http code (0 = no connection), parsed JSON]
func _req(method: int, url: String, body: String, form := false) -> Array:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var headers := PackedStringArray(["X-Android-Package: com.wesleyjso.orclane",
		"Content-Type: " + ("application/x-www-form-urlencoded" if form else "application/json")])
	if req.request(url, headers, method, body) != OK:
		req.queue_free()
		return [0, null]
	var res: Array = await req.request_completed
	req.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return [0, null]
	var d = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if int(res[1]) != 200:
		push_warning("[chat] %s -> %d %s" % [url.get_slice("?", 0).get_slice("/", 2), int(res[1]), str(d).left(200)])
	return [int(res[1]), d]


# ---------- save ----------

func _load_state() -> void:
	var f := FileAccess.open(STATE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	uid = str(d.get("uid", ""))
	refresh_token = str(d.get("refresh", ""))
	my_name = str(d.get("name", ""))
	free_change_used = bool(d.get("free_change_used", false))
	intro_seen = bool(d.get("intro_seen", false))
	show_chat = bool(d.get("show", true))
	minimized = bool(d.get("minimized", false))
	room_choice = str(d.get("room", ""))
	blocked = d.get("blocked", {})
	muted = d.get("muted", {})


func _save_state() -> void:
	if Game.wiped:
		return
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"uid": uid, "refresh": refresh_token, "name": my_name,
			"free_change_used": free_change_used, "intro_seen": intro_seen, "show": show_chat, "minimized": minimized,
			"room": room_choice, "blocked": blocked, "muted": muted}))


func mark_intro_seen() -> void:
	intro_seen = true
	_save_state()


## Tests: forget everything saved.
func reset_for_tests() -> void:
	uid = ""
	refresh_token = ""
	token = ""
	my_name = ""
	free_change_used = false
	intro_seen = false
	show_chat = true
	minimized = false
	mentions = 0
	room_choice = ""
	blocked = {}
	muted = {}
	msgs = []
	unread = 0
	last_post_ms = -1000000
	last_text = ""
