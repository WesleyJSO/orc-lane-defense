class_name EventSchedule
extends RefCounted
## Pure helpers for the events (no autoloads, so the headless tests can use them).

## The event at unix time t: {id, n, type, start, play_end, end, phase}; phase is "play",
## "results" (the hour after play_end) or "rest" (no event now: the fields describe the next one).
## A slot is {day (0 = Monday), hour (UTC start), hours (of play)}; the old form {day, days} (start at
## start_utc_hour, results in the last hour) still works. Before c.legacy.until the legacy keys apply,
## so an event that started under the old schedule ends as it began.
static func info_at(c: Dictionary, t: float) -> Dictionary:
	if c.has("legacy") and t < float(c.legacy.until):
		c = c.duplicate()
		c.merge(c.legacy, true)
		c.erase("legacy")
	var h0 := float(c.start_utc_hour) * 3600.0
	var day := int(floor((t - h0) / 86400.0))
	var wk := int(floor((day + 3) / 7.0))   # weeks start on Monday (unix day 0 was a Thursday)
	var slots: Array = c.slots
	for k in 2:
		var week_start := (float(wk + k) * 7.0 - 3.0) * 86400.0 + h0
		for i in slots.size():
			var sl: Dictionary = slots[i]
			var s0 := week_start + float(sl.day) * 86400.0 + float(sl.get("hour", 0)) * 3600.0
			var pe := s0 + float(sl.hours) * 3600.0 if sl.has("hours") else s0 + float(sl.days) * 86400.0 - float(c.results_s)
			var e := pe + float(c.results_s)
			if t < e:
				var n := (wk + k) * slots.size() + i
				var types: Array = c.types
				var d := {"id": "%s%d" % [c.id_prefix, n], "n": n, "type": types[posmod(n + int(c.rotation_offset), types.size())],
					"start": s0, "play_end": pe, "end": e}
				d.phase = "rest" if t < s0 else ("play" if t < d.play_end else "results")
				return d
	return {}


## The next alerts: [{type, at, until}], unix times. One that falls in the quiet hours of the
## player's night (utc_offset in seconds) waits for the morning; the event is still on by then.
static func alerts(c: Dictionary, t: float, utc_offset: float) -> Array:
	var a: Dictionary = c.alerts
	var out: Array = []
	var from := t
	while out.size() < int(a.ahead):
		var i := info_at(c, from)
		if i.is_empty():
			break
		from = float(i.end) + 1.0
		var at := _after_quiet(float(i.start), utc_offset, float(a.quiet_from), float(a.quiet_to))
		if at > t and at < float(i.play_end):
			out.append({"type": i.type, "at": at, "until": i.play_end})
	return out


## t, or the end of the quiet hours (local time, past midnight) if t is inside them.
static func _after_quiet(t: float, utc_offset: float, quiet_from: float, quiet_to: float) -> float:
	var hour := fposmod(t + utc_offset, 86400.0) / 3600.0
	if hour >= quiet_from or hour < quiet_to:
		return t + fposmod(quiet_to - hour, 24.0) * 3600.0
	return t


## {uid: {n, s, t}} -> [{u, n, s, me}], best score first, earlier update first on ties.
static func sort_board(d: Dictionary, me: String) -> Array:
	var out: Array = []
	for u in d:
		var e = d[u]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		out.append({"u": str(u), "n": str(e.get("n", "?")), "s": int(e.get("s", 0)), "t": float(e.get("t", 0)), "me": str(u) == me,
			"crown": str(e.get("g", "")).ends_with("+")})
	out.sort_custom(func(a, b): return a.s > b.s or (a.s == b.s and a.t < b.t))
	return out


## The room after one pushed change. kind "put" replaces what is at path, "patch" merges into it;
## path is "/" (the room), "/uid" (a row) or "/uid/s" (one field); null deletes.
static func apply_change(rows: Dictionary, kind: String, path: String, data: Variant) -> Dictionary:
	var at := path.split("/", false)
	if at.is_empty():
		var room: Dictionary = data if typeof(data) == TYPE_DICTIONARY else {}
		if kind == "put":
			return room
		for k in room:   # a patch of the room: its keys are paths too
			rows = apply_change(rows, "put", str(k), room[k])
		return rows
	var out := rows.duplicate()
	var uid := at[0]
	var row: Dictionary = out[uid].duplicate() if typeof(out.get(uid)) == TYPE_DICTIONARY else {}
	if at.size() > 1:
		row[at[1]] = data
	elif kind == "patch" and typeof(data) == TYPE_DICTIONARY:
		row.merge(data, true)
	else:
		row = data if typeof(data) == TYPE_DICTIONARY else {}
	if row.is_empty():
		out.erase(uid)
	else:
		out[uid] = row
	return out
