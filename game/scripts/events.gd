extends Node
## 3-day competitive events (balance.events, design: docs/plan/events.md).
## Schedule (UTC): Monday rest, one event Tuesday-Thursday, one Friday-Sunday; the last hour of
## each is the results hour. Types rotate: Outpost Siege, Warlord Hunt, Supply Run.
## Each event gives a fresh event army (slots, levels), Supplies to level it, Regroup for Banners
## and Banner perks; all of it is wiped when the event ends. Players are put in rooms of 50 on the
## Realtime Database (same sign-in as the chat); the room's top 20 win diamonds, Glory and Sigils.

signal changed
signal toast(text: String)

const STATE_PATH := "user://events.json"
const DB_URL := "https://orc-lane-defense-default-rtdb.firebaseio.com"

var online := false
var st: Dictionary = {}       # the current event (see _new_state)
var results: Array = []       # past events: {id, type, score, room, rank (-1 = not known yet), claimed, until}
var history: Array = []       # last events played: {id, rank, secs} (for the competitive group)
var board: Array = []         # the room: [{u, n, s, me}], best first
var my_rank := -1
var sim_battle: BattleSim = null   # the event battle while the event screen is open
var _up_t := 0.0
var _poll_t := 0.0
var _save_t := 0.0
var _tick_t := 0.0
var _busy := false
var _last_up := -1
var _last_toast := 0.0
var _rate_acc := 0.0           # Supplies earned in the last minute of play (offline rate)
var _rate_t := 0.0


func _ready() -> void:
	online = DisplayServer.get_name() != "headless"
	_load()


func cfg() -> Dictionary:
	return Game.B.events


var time_shift := 0.0          # tests: pretend it is later


func now() -> float:
	return Game.now() + time_shift


# ---------- schedule (pure, tested) ----------

func info() -> Dictionary:
	return EventSchedule.info_at(cfg(), now())


func playing() -> bool:
	return not st.is_empty() and now() >= float(st.start) and now() < float(st.play_end)


func type_cfg() -> Dictionary:
	return cfg()[st.type] if not st.is_empty() else {}


func type_name(t: String) -> String:
	match t:
		"siege":
			return tr("Outpost Siege")
		"hunt":
			return tr("Warlord Hunt")
		"run":
			return tr("Supply Run")
	return t


# ---------- state ----------

func _new_state(i: Dictionary) -> Dictionary:
	return {"id": i.id, "type": i.type, "start": i.start, "play_end": i.play_end, "end": i.end,
		"slots": ["militia"], "levels": {}, "offer": [], "supplies": float(cfg().start_supplies), "banners": 0,
		"perks": {}, "score": 0, "best": 0, "total": 0, "regroups": 0, "claimed": [], "pass_on": false,
		"bought": {}, "drums_until": 0.0, "hunt_day": -1, "hunts": 0, "hunt_extra": 0, "boss_level": 1,
		"boss_hp": -1.0, "secs": 0.0, "rate": 0.0, "last": now(), "room": "", "group": "", "relaxed": false,
		"archived": false}


## Called every second or so: starts a new event, archives the one that ended, applies offline Supplies.
func tick() -> void:
	var i := info()
	if i.is_empty():
		return
	if not st.is_empty() and not st.archived and now() >= float(st.play_end):
		_archive()
	if i.phase != "rest" and (st.is_empty() or st.id != i.id):
		st = _new_state(i)
		board = []
		my_rank = -1
		_last_up = -1
		save()
		changed.emit()
	_expire_results()


func _archive() -> void:
	st.archived = true
	if st.room != "" or int(st.score) > 0:
		results.append({"id": st.id, "type": st.type, "score": int(st.score), "room": st.room, "rank": -1 if st.room != "" else 0,
			"claimed": false, "until": float(st.end) + float(cfg().reward_days) * 86400.0, "relaxed": st.relaxed})
		history.append({"id": st.id, "rank": -1, "secs": float(st.secs)})
		while history.size() > 4:
			history.pop_front()
	Analytics.event("event_end", {"event": str(st.type), "score": int(st.score), "secs": int(st.secs)})
	save()
	changed.emit()


func _expire_results() -> void:
	var keep: Array = []
	for r in results:
		if now() < float(r.until):
			keep.append(r)
	if keep.size() != results.size():
		results = keep
		save()


## Supplies earned while away: offline_eff of the last play rate, up to offline_cap_h hours.
func apply_offline() -> float:
	if st.is_empty() or not playing():
		return 0.0
	var away := clampf(now() - float(st.last), 0.0, float(cfg().offline_cap_h) * 3600.0)
	st.last = now()
	var got := float(st.rate) * float(cfg().offline_eff) * away
	if got >= 1.0:
		st.supplies = float(st.supplies) + got
		save()
	return got


# ---------- army ----------

func slot_count() -> int:
	return cfg().slot_costs.size() - 1 + int(perk_level("slot6"))


func slot_cost() -> int:
	var n: int = st.slots.size()
	var costs: Array = cfg().slot_costs
	if n >= slot_count() or n >= costs.size():
		return -1
	return int(costs[n])


## Pay Supplies for a new slot and roll 1 of 3 troops to choose from.
func buy_slot() -> bool:
	var c := slot_cost()
	if c < 0 or float(st.supplies) < c or not st.offer.is_empty():
		return false
	st.supplies = float(st.supplies) - c
	var pool: Array = []
	for t in Game.B.troops:
		if not st.slots.has(t.id):
			pool.append(t.id)
	pool.shuffle()
	st.offer = pool.slice(0, 3)
	save()
	changed.emit()
	return true


func pick_offer(id: String) -> void:
	if not st.offer.has(id):
		return
	st.slots.append(id)
	st.offer = []
	save()
	changed.emit()


func level(id: String) -> int:
	return int(st.levels.get(id, 0))


func level_cost(id: String) -> float:
	return float(Game.troop_def(id).cost) * pow(float(Game.B.upgrade.cost_growth), level(id))


func buy_level(id: String) -> bool:
	var c := level_cost(id)
	if not st.slots.has(id) or float(st.supplies) < c:
		return false
	st.supplies = float(st.supplies) - c
	st.levels[id] = level(id) + 1
	changed.emit()
	return true


func perk_level(id: String) -> int:
	return 0 if st.is_empty() else int(st.perks.get(id, 0))


func perk_def(id: String) -> Dictionary:
	for p in cfg().perks:
		if p.id == id:
			return p
	return {}


func perk_cost(id: String) -> int:
	var p := perk_def(id)
	if perk_level(id) >= int(p.max):
		return -1
	return int(p.cost) * (perk_level(id) + 1)


func buy_perk(id: String) -> bool:
	var c := perk_cost(id)
	if c < 0 or int(st.banners) < c:
		return false
	st.banners = int(st.banners) - c
	st.perks[id] = perk_level(id) + 1
	save()
	changed.emit()
	return true


## Banners a Regroup gives now (0 if the score is below regroup_min for this event type).
func regroup_gain() -> int:
	if st.is_empty() or int(st.score) < int(cfg().regroup_min[st.type]):
		return 0
	var lv := 0
	for id in st.levels:
		lv += int(st.levels[id])
	return int(pow(lv / float(cfg().regroup_div), float(cfg().regroup_pow)))


## Event reset: event troop levels go back to 0 for Banners; slots, perks and the score stay.
func regroup() -> bool:
	var g := regroup_gain()
	if g <= 0:
		return false
	st.banners = int(st.banners) + g
	st.levels = {}
	st.regroups = int(st.regroups) + 1
	Analytics.event("event_regroup", {"event": str(st.type), "banners": g})
	save()
	changed.emit()
	return true


func veteran_bonus() -> float:
	return minf(float(cfg().veteran_cap), float(cfg().veteran_per_level) * Game.level())


func supply_mult() -> float:
	var m := 1.0 + float(perk_def("sup").step) * perk_level("sup")
	if st.get("pass_on", false):
		m += float(cfg().pass_supply_bonus)
	if drums_left() > 0:
		m *= float(cfg().drums_mult)
	return m


func speed_mult() -> float:
	return float(cfg().drums_mult) if drums_left() > 0 else 1.0


func drums_left() -> float:
	return 0.0 if st.is_empty() else maxf(0.0, float(st.drums_until) - now())


## Set up a BattleSim for this event's army.
func make_sim() -> BattleSim:
	var s := BattleSim.new(Game.B)
	s.troop_levels = st.levels
	s.unlocked_troops = st.slots
	s.army_bonus = veteran_bonus() + float(perk_def("dmg").step) * perk_level("dmg")
	return s


func start_battle() -> BattleSim:
	sim_battle = make_sim()
	if st.type == "hunt":
		_hunt_day_sync()
		if hunts_left() <= 0:
			sim_battle = null
			return null
		st.hunts = int(st.hunts) + 1
		sim_battle.boss_hp_left = float(st.boss_hp)
		sim_battle.start_event("hunt", type_cfg(), int(st.boss_level))
	else:
		sim_battle.start_event(st.type, type_cfg())
	sim_battle.gold_mult = supply_mult()
	Analytics.event("event_battle", {"event": str(st.type)})
	save()
	return sim_battle


## The event screen calls this every frame while the battle runs.
func battle_step(delta: float) -> void:
	var s := sim_battle
	if s == null or s.state != "running" or not playing():
		return
	s.gold_mult = supply_mult()
	s.army_bonus = veteran_bonus() + float(perk_def("dmg").step) * perk_level("dmg")
	var d := minf(delta, 0.1) * speed_mult()
	var steps := clampi(int(ceil(d / 0.034)), 1, 6)
	var k0 := s.kills
	var del0 := s.delivered
	var fel0 := s.felled
	for i in steps:
		s.step(d / steps)
	var got := s.take_gold()
	st.supplies = float(st.supplies) + got
	st.secs = float(st.secs) + delta
	st.last = now()
	_rate_acc += got / supply_mult()
	_rate_t += delta
	if _rate_t >= 60.0:
		st.rate = lerpf(float(st.rate), _rate_acc / _rate_t, 0.5)
		_rate_acc = 0.0
		_rate_t = 0.0
	if s.kills > k0:
		Game.mission_add("event_points", s.kills - k0)
	match st.type:
		"siege":
			st.score = maxi(int(st.score), s.score)
		"hunt":
			st.total = int(st.total) + (s.felled - fel0)
			st.boss_level = s.boss_level
			st.score = int(st.total)
		"run":
			st.total = int(st.total) + (s.delivered - del0)
			st.score = maxi(int(st.score), int(st.total) * 100 + int(s.wagon_progress() * 99.0))
	if s.state != "running":
		if st.type == "hunt":
			st.boss_hp = s.boss_hp_left
		save()
		changed.emit()


func _hunt_day_sync() -> void:
	var d := int(floor(now() / 86400.0))
	if int(st.hunt_day) != d:
		st.hunt_day = d
		st.hunts = 0
		st.hunt_extra = 0


func hunts_left() -> int:
	if st.is_empty() or st.type != "hunt":
		return 0
	_hunt_day_sync()
	return int(cfg().hunt.free_per_day) + int(st.hunt_extra) - int(st.hunts)


# ---------- milestones ----------

func milestones() -> Array:
	return cfg().milestones[st.type] if not st.is_empty() else []


func milestone_ready(i: int) -> bool:
	return playing() and not st.claimed.has(i) and int(st.score) >= int(milestones()[i])


func any_ready() -> bool:
	if st.is_empty():
		return results_ready()
	for i in milestones().size():
		if milestone_ready(i):
			return true
	return results_ready()


func claim_milestone(i: int) -> bool:
	if i < 0 or i >= milestones().size() or not milestone_ready(i):
		return false
	st.claimed.append(i)
	_grant(cfg().milestone_rewards[i])
	if st.pass_on:
		_grant(cfg().pass_rewards[i])
	Analytics.event("event_milestone", {"event": str(st.type), "step": i + 1})
	save()
	Game.save_game()
	changed.emit()
	Game.changed.emit()
	return true


func _grant(r: Dictionary) -> void:
	Game.diamonds += int(r.get("diamonds", 0))
	Game.points += int(r.get("glory", 0))
	Game.sigils += int(r.get("sigils", 0))
	if r.has("supply_minutes") and not st.is_empty():
		st.supplies = float(st.supplies) + supply_amount(r)


## Supplies for a crate: minutes of the player's own income (at least 200).
func supply_amount(r: Dictionary) -> float:
	return maxf(200.0, float(st.rate) * 60.0 * float(r.supply_minutes))


# ---------- shop ----------

func shop_items() -> Array:
	var out: Array = []
	for it in cfg().shop:
		if not it.has("type") or (not st.is_empty() and it.type == st.type):
			out.append(it)
	return out


func bought(id: String) -> int:
	return int(st.bought.get(id, 0))


func can_buy(it: Dictionary) -> bool:
	if not playing():
		return false
	if it.has("limit") and bought(it.id) >= int(it.limit):
		return false
	if it.has("day_limit") and int(st.hunt_extra) >= int(it.day_limit):
		return false
	if it.has("cost_diamonds") and Game.diamonds < int(it.cost_diamonds):
		return false
	return true


## Mock store in test builds like Game.shop_buy: real-money items are granted without payment.
func buy(it: Dictionary) -> bool:
	if not can_buy(it):
		return false
	if it.has("cost_diamonds"):
		Game.diamonds -= int(it.cost_diamonds)
	Game.record_spend(float(it.get("usd", 0.0)))
	st.bought[it.id] = bought(it.id) + 1
	if it.get("pass", false):
		st.pass_on = true
		for i in st.claimed:   # milestones already claimed get their pass row now
			_grant(cfg().pass_rewards[int(i)])
	if it.has("supply_minutes"):
		st.supplies = float(st.supplies) + supply_amount(it)
	if it.has("drums_s"):
		st.drums_until = minf(maxf(now(), float(st.drums_until)) + float(it.drums_s), now() + float(cfg().drums_max_s))
	st.banners = int(st.banners) + int(it.get("banners", 0))
	if it.has("hunts"):
		_hunt_day_sync()
		st.hunt_extra = int(st.hunt_extra) + int(it.hunts)
	Analytics.event("event_buy", {"item": str(it.id), "event": str(st.type)})
	save()
	Game.save_game()
	changed.emit()
	Game.changed.emit()
	return true


# ---------- results ----------

func rank_reward(rank: int, score: int) -> Dictionary:
	if rank <= 0 or score <= 0:
		return {}
	for r in cfg().ranks:
		if rank <= int(r.to):
			return r
	return {}


func results_ready() -> bool:
	for r in results:
		if not r.claimed and int(r.rank) >= 0:
			return true
	return false


func claim_result(i: int) -> bool:
	if i < 0 or i >= results.size():
		return false
	var r: Dictionary = results[i]
	if r.claimed or int(r.rank) < 0:
		return false
	r.claimed = true
	if not r.get("relaxed", false):
		_grant(rank_reward(int(r.rank), int(r.score)))
	Analytics.event("event_rank_final", {"event": str(r.type), "rank": int(r.rank), "score": int(r.score)})
	save()
	Game.save_game()
	changed.emit()
	Game.changed.emit()
	return true


func set_relaxed(on: bool) -> void:
	st.relaxed = on
	save()
	changed.emit()


# ---------- rooms (Realtime Database) ----------

## Which share of a room this player fills: high (own rooms), payer, comp (competitive) or casual.
func group() -> String:
	var c := cfg()
	var spent := Game.spent_since(float(c.spend_days))
	if spent >= float(c.high_roller_usd):
		return "high"
	if spent > 0.0:
		return "payer"
	for h in history.slice(-2):
		if (int(h.rank) > 0 and int(h.rank) <= int(c.comp_rank)) or float(h.secs) >= float(c.comp_hours) * 3600.0:
			return "comp"
	return "casual"


func _process(delta: float) -> void:
	_tick_t += delta
	if _tick_t >= 1.0:
		_tick_t = 0.0
		tick()
	_save_t += delta
	if _save_t >= 15.0:
		_save_t = 0.0
		save()
	if not online or _busy:
		return
	_poll_t -= delta
	if _poll_t <= 0.0:
		_poll_t = float(cfg().poll_s) if sim_battle != null else float(cfg().poll_bg_s)
		_sync()


func _sync() -> void:
	_busy = true
	var ok: bool = await Chat._ensure_auth()
	if ok:
		if Chat.my_name == "":
			await Chat._ensure_name()
		await _resolve_results()
		if playing() and not st.relaxed:
			if st.room == "":
				await _join()
			if st.room != "":
				await _upload()
				await _fetch_board()
	_busy = false


## Take the next seat of this player's group; the seat number gives the room.
func _join() -> void:
	var g := group()
	var late := now() - float(st.start) > float(cfg().close_join_s)
	var bucket := ("L" if late else "") + g
	var path := "/ev/%s/seats/%s.json" % [st.id, bucket]
	for _a in 6:
		var r: Array = await _req(HTTPClient.METHOD_GET, DB_URL + path + "?auth=" + Chat.token, "", ["X-Firebase-ETag: true"])
		if r[0] != 200:
			return
		var n := int(r[1]) if r[1] != null else 0
		var w: Array = await _req(HTTPClient.METHOD_PUT, DB_URL + path + "?auth=" + Chat.token, str(n + 1), ["if-match: " + str(r[2])])
		if w[0] == 200:
			var q := int(cfg().quotas[g])
			st.room = ("L" if late else "") + ("h" if g == "high" else "r") + str(n / q)
			st.group = g
			save()
			Analytics.event("event_join", {"event": str(st.type), "group": g, "late": late})
			# a new row must start low (the rules cap how fast a score grows), then the real score follows
			var first: Array = await _req(HTTPClient.METHOD_PUT, _row_path(),
				JSON.stringify({"n": Chat.my_name, "s": 0, "g": g, "t": {".sv": "timestamp"}}))
			_last_up = 0 if first[0] == 200 else -1
			await _upload()
			return
		if w[0] != 412:
			return


func _row_path() -> String:
	return DB_URL + "/ev/%s/rooms/%s/%s.json?auth=%s" % [st.id, st.room, Chat.uid, Chat.token]


func _upload() -> void:
	var s := int(st.score)
	if s == _last_up:
		return
	var body := JSON.stringify({"n": Chat.my_name, "s": s, "g": st.group, "t": {".sv": "timestamp"}})
	var r: Array = await _req(HTTPClient.METHOD_PUT, _row_path(), body)
	if r[0] == 200:
		_last_up = s


func _fetch_board() -> void:
	var r: Array = await _req(HTTPClient.METHOD_GET, DB_URL + "/ev/%s/rooms/%s.json?auth=%s" % [st.id, st.room, Chat.token], "")
	if r[0] != 200 or typeof(r[1]) != TYPE_DICTIONARY:
		return
	var old_rank := my_rank
	var above_before: String = str(board[my_rank - 2].u) if my_rank >= 2 and my_rank - 2 < board.size() else ""
	board = EventSchedule.sort_board(r[1], Chat.uid)
	my_rank = -1
	for i in board.size():
		if board[i].me:
			my_rank = i + 1
	if old_rank > 0 and my_rank > old_rank and now() - _last_toast > float(cfg().rival_toast_s):
		var who: String = str(board[my_rank - 2].n) if my_rank >= 2 else ""
		if who != "" and str(board[my_rank - 2].u) != above_before:
			_last_toast = now()
			toast.emit(tr("%s passed you. You're #%d.") % [who, my_rank])
	changed.emit()


## After an event ends: read the final room and work out each unknown rank.
func _resolve_results() -> void:
	for r in results:
		if int(r.rank) >= 0 or r.room == "":
			continue
		var q: Array = await _req(HTTPClient.METHOD_GET, DB_URL + "/ev/%s/rooms/%s.json?auth=%s" % [r.id, r.room, Chat.token], "")
		if q[0] != 200:
			continue
		var b := EventSchedule.sort_board(q[1] if typeof(q[1]) == TYPE_DICTIONARY else {}, Chat.uid)
		r.rank = 0
		for i in b.size():
			if b[i].me:
				r.rank = i + 1
		for h in history:
			if h.id == r.id:
				h.rank = r.rank
		save()
		changed.emit()


## [http code (0 = no connection), parsed JSON, ETag]
func _req(method: int, url: String, body: String, extra := []) -> Array:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var headers := PackedStringArray(["X-Android-Package: com.wesleyjso.orclane", "Content-Type: application/json"])
	for h in extra:
		headers.append(h)
	if req.request(url, headers, method, body) != OK:
		req.queue_free()
		return [0, null, ""]
	var res: Array = await req.request_completed
	req.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS:
		return [0, null, ""]
	var etag := ""
	for h in res[2]:
		if h.to_lower().begins_with("etag:"):
			etag = h.substr(5).strip_edges()
	var d = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if int(res[1]) != 200:
		push_warning("[events] %s -> %d %s" % [url.get_slice("?", 0).get_slice("/", 3), int(res[1]), str(d).left(200)])
	return [int(res[1]), d, etag]


# ---------- save ----------

func save() -> void:
	var f := FileAccess.open(STATE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"st": st, "results": results, "history": history}))


func _load() -> void:
	var f := FileAccess.open(STATE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	st = d.get("st", {})
	results = d.get("results", [])
	history = d.get("history", [])
	# JSON turns ints into floats: fix the arrays used as ids
	if not st.is_empty():
		st.claimed = st.get("claimed", []).map(func(x): return int(x))


## Tests: forget everything.
func reset_for_tests() -> void:
	st = {}
	results = []
	history = []
	board = []
	my_rank = -1
	sim_battle = null
