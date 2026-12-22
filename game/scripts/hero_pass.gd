class_name HeroPass
extends RefCounted
## Hero Pass: the season pass of the main game (Game.hero_pass). A season is one calendar month (UTC).
## Every step_maps cleared maps finish a step, replayed maps count too, up to day_maps a day.
## Each step has a free reward and one for players who bought this season's pass (also for the
## steps finished before buying). What nobody claimed is added when the next season starts.
## Numbers and rewards: balance.json "hero_pass"; free[i] and paid[i] are the rewards of step i + 1.

var season := -1            # year * 12 + month - 1, -1 = not started
var maps := 0               # maps counted this season
var day := -1               # Game.today() that day_maps belongs to
var day_maps := 0
var bought := false
var claimed := {"free": [], "paid": []}   # steps already claimed, per side
var rolled := false         # a season ended with rewards that were added: the screen tells the player


func cfg() -> Dictionary:
	return Game.B.hero_pass


func to_dict() -> Dictionary:
	return {"season": season, "maps": maps, "day": day, "day_maps": day_maps, "bought": bought, "claimed": claimed}


func from_dict(d: Dictionary) -> void:
	season = int(d.get("season", -1))
	maps = int(d.get("maps", 0))
	day = int(d.get("day", -1))
	day_maps = int(d.get("day_maps", 0))
	bought = bool(d.get("bought", false))
	rolled = false
	var c: Dictionary = d.get("claimed", {})
	for side in claimed:
		claimed[side] = []
		for n in c.get(side, []):
			claimed[side].append(int(n))   # JSON turns whole numbers into floats


func _time() -> float:
	return Game.now() + Game.day_shift * 86400.0


func current_season() -> int:
	var d := Time.get_datetime_dict_from_unix_time(int(_time()))
	return int(d.year) * 12 + int(d.month) - 1


func season_left() -> float:
	var n := current_season() + 1
	var end := Time.get_unix_time_from_datetime_dict({"year": n / 12, "month": n % 12 + 1, "day": 1, "hour": 0, "minute": 0, "second": 0})
	return maxf(0.0, float(end) - _time())


## Starts the new season when the month changed. On phones only after the clock check, so a wrong
## phone clock can't end a season somebody paid for.
func roll() -> void:
	var now_s := current_season()
	if season < 0:
		season = now_s
	if now_s <= season or (OS.get_name() == "Android" and not Game.clock_trusted):
		return
	rolled = _grant_all() > 0
	season = now_s
	maps = 0
	day_maps = 0
	bought = false
	claimed = {"free": [], "paid": []}
	Game.save_game()
	Game.changed.emit()


## Server time arrived: bring back dates saved from a phone clock that ran ahead.
func fix_dates() -> void:
	season = mini(season, current_season())
	day = mini(day, Game.today())


func steps() -> int:
	return cfg().free.size()


func steps_done() -> int:
	return mini(steps(), maps / int(cfg().step_maps))


## Maps toward the next step.
func step_progress() -> int:
	return int(cfg().step_maps) if steps_done() >= steps() else maps % int(cfg().step_maps)


func maps_today() -> int:
	return day_maps if Game.today() <= day else 0


func add_map() -> void:
	roll()
	if Game.today() > day:
		day = Game.today()
		day_maps = 0
	if day_maps >= int(cfg().day_maps) or steps_done() >= steps():
		return
	day_maps += 1
	maps += 1
	if maps % int(cfg().step_maps) == 0:
		Analytics.event("hero_pass_step", {"step": steps_done(), "paid": bought})


func reward(side: String, step: int) -> Dictionary:
	return cfg()[side][step - 1]


func is_claimed(side: String, step: int) -> bool:
	return claimed[side].has(step)


func can_claim(side: String, step: int) -> bool:
	return step >= 1 and step <= steps_done() and not is_claimed(side, step) and (side == "free" or bought)


func any_ready() -> bool:
	for n in range(1, steps_done() + 1):
		if can_claim("free", n) or can_claim("paid", n):
			return true
	return false


func claim(side: String, step: int) -> bool:
	if not can_claim(side, step):
		return false
	_grant(side, step)
	Game.save_game()
	Game.changed.emit()
	return true


func claim_all() -> int:
	var n := _grant_all()
	if n > 0:
		Game.save_game()
		Game.changed.emit()
	return n


func _grant_all() -> int:
	var n := 0
	for step in range(1, steps_done() + 1):
		for side in ["free", "paid"]:
			if can_claim(side, step):
				_grant(side, step)
				n += 1
	return n


func _grant(side: String, step: int) -> void:
	claimed[side].append(step)
	var r := reward(side, step)
	Game.diamonds += int(r.get("diamonds", 0))
	Game.sigils += int(r.get("sigils", 0))
	Game.points += int(r.get("glory", 0))
	if r.has("gold_minutes"):
		Game.gold += Game.gold_chest_amount(r)
	if r.has("boost_hours"):
		# paid time: kept in full, also over the limit that ads have
		Game.boost_until = maxf(Game.now(), Game.boost_until) + float(r.boost_hours) * 3600.0
	Analytics.event("hero_pass_claim", {"side": side, "step": step})


## Everything the paid side gives in a season: {"diamonds": 1200, "sigils": 30, "chests": 6, ...}.
func totals() -> Dictionary:
	var t := {"diamonds": 0, "sigils": 0, "glory": 0, "gold_minutes": 0, "boost_hours": 0, "chests": 0}
	for r in cfg().paid:
		for k in r:
			t[k] += int(r[k])
		if r.has("gold_minutes"):
			t.chests += 1
	return t
