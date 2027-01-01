class_name Offers
extends RefCounted
## Paid offer packs (Game.offers): one at a time, `days` days each, in the order of `cycle`
## (hero, tower, Sigils), then again from the start with another hero and another tower.
## Only heroes and towers the player does not own are offered; with none left, that turn is a
## Sigil pack. A bought pack leaves the screen until the next one starts.
## Numbers, prices and the order of heroes and towers: balance.json "offers".

var turn := -1              # number of the 2-day turn the offer belongs to, -1 = none yet
var kind := ""              # "hero", "tower" or "sigils"
var unit := ""              # id of the offered hero or tower ("" in the Sigil pack)
var bought := false
var last := {}              # kind -> id offered last, so the next round shows another one


func cfg() -> Dictionary:
	return Game.B.offers


func to_dict() -> Dictionary:
	return {"turn": turn, "kind": kind, "unit": unit, "bought": bought, "last": last}


func from_dict(d: Dictionary) -> void:
	turn = int(d.get("turn", -1))
	kind = str(d.get("kind", ""))
	if kind == "glory":   # the Prestige pack became the Sigil pack in 0.19.40
		kind = "sigils"
	unit = str(d.get("unit", ""))
	bought = bool(d.get("bought", false))
	last = d.get("last", {})


func _time() -> float:
	return Game.now() + Game.day_shift * 86400.0


func _turn_len() -> float:
	return float(cfg().days) * 86400.0


func current_turn() -> int:
	return int(floor(_time() / _turn_len()))


func time_left() -> float:
	return maxf(0.0, (turn + 1) * _turn_len() - _time())


## Picks the offer of a new turn. On phones only after the clock check, so a wrong phone clock
## can't skip through the offers.
func roll() -> void:
	if Game.best_map < int(cfg().min_map) or (OS.get_name() == "Android" and not Game.clock_trusted):
		return
	var t := current_turn()
	if t > turn:
		turn = t
		bought = false
		_pick(str(cfg().cycle[posmod(t, cfg().cycle.size())]))
	elif not bought and unit != "" and Game.owns(def()):
		_pick(kind)   # unlocked with diamonds meanwhile: offer another one


func _pick(k: String) -> void:
	kind = k
	unit = ""
	if k != "sigils":
		var ids: Array = cfg().units[k]
		var from := ids.find(last.get(k, "")) + 1
		for i in ids.size():
			var id := str(ids[(from + i) % ids.size()])
			if not Game.owns(_def(k, id)):
				unit = id
				last[k] = id
				break
		if unit == "":
			kind = "sigils"
	Game.save_game()


## Server time arrived: drop a turn saved from a phone clock that ran ahead.
func fix_dates() -> void:
	if turn > current_turn():
		turn = -1


func _def(k: String, id: String) -> Dictionary:
	return Game.hero_def(id) if k == "hero" else Game.tower_def(id)


## The offered hero or tower, {} in the Sigil pack.
func def() -> Dictionary:
	return {} if unit == "" else _def(kind, unit)


## Is there something to show right now?
func active() -> bool:
	return turn >= 0 and turn == current_turn() and not bought and Game.best_map >= int(cfg().min_map)


## Tells one offer from the next (the screen redraws when it changes).
func key() -> String:
	return "%d %s %s" % [turn, kind, unit] if active() else ""


## What the pack gives and costs: a shop item.
func item() -> Dictionary:
	var p: Dictionary = cfg().packs.sigils if unit == "" else cfg().packs[kind][str(int(def().tier))]
	var it := p.duplicate()
	it.id = "offer_" + (unit if unit != "" else "sigils")
	return it


## Mock store like Game.shop_buy, which books the diamonds and the payment.
func buy() -> bool:
	if not active():
		return false
	var it := item()
	if unit != "":
		Game.grant_squad(def())
	Game.sigils += int(it.get("sigils", 0))
	if it.has("boost_hours"):
		# paid time: kept in full, also over the limit that ads have
		Game.boost_until = maxf(Game.now(), Game.boost_until) + float(it.boost_hours) * 3600.0
	bought = true
	return Game.shop_buy({"id": it.id, "diamonds": int(it.get("diamonds", 0)), "usd": float(it.usd)})
