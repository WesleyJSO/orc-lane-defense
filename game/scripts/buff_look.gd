class_name BuffLook
extends RefCounted
## Which numbers of a troop or hero are buffed right now, for its row and its card: the number takes
## the colour of the circle under the unit (Wesley, 2026-12-25). It is read from the unit in the
## battle, so it is always what the battle uses.

const HASTE := Color("ffd34d")
const DAMAGE := Color("ff7d52")
const GUARD := Color("7fc8ff")


## By stat icon (attackspeed, damage, life): {"x": what it is multiplied by, "more": the added share,
## "guard": the share of damage it does not take, "col"}. With several of a kind in battle: the one
## with the most buffs. Empty when nothing is buffed.
static func of(sim: BattleSim, id: String) -> Dictionary:
	var best := {}
	var most := 0.0
	if sim == null:
		return best
	for u in sim.units:
		if u.team < 0 or u.hp <= 0.0 or str(u.def.id) != id:
			continue
		var haste := float(u.haste)
		var dmg := float(u.get("dmgb", 0.0))
		var guard := float(u.shield)
		var extra := float(u.hp) / maxf(1.0, float(u.maxhp)) - 1.0   # the Oracle's extra life
		if extra < 0.001:
			extra = 0.0
		var sum := haste + dmg + guard + extra
		if sum <= most:
			continue
		most = sum
		best = {}
		if haste > 0.0:
			best["attackspeed"] = {"x": 1.0 + haste, "more": haste, "guard": 0.0, "col": HASTE}
		if dmg > 0.0:
			best["damage"] = {"x": 1.0 + dmg, "more": dmg, "guard": 0.0, "col": DAMAGE}
		if guard + extra > 0.0:
			best["life"] = {"x": 1.0 + extra, "more": extra, "guard": guard, "col": GUARD}
	return best


## The unit's numbers (main._values) with the buffs in them.
static func applied(v: Dictionary, buffs: Dictionary) -> Dictionary:
	var out := v.duplicate()
	for id in buffs:
		if out.has(id):
			out[id] = float(out[id]) * float(buffs[id].x)
	return out
