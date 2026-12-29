extends Node
## What the limit of troops on the field (balance max_troops) costs and gives.
##   godot --headless --path game res://tools/limit.tscn -- speed        ms per battle step and per drawn frame
##   godot --headless --path game res://tools/limit.tscn -- strength <part/parts>   the same army on a late map
## Headless: the drawing is only its script part, without the graphics chip.

const CAPS := [160, 200, 240, 320]
const MAP := 38
var view: BattleView


func _ready() -> void:
	PlaceGround.at_once = true
	Events.online = false
	Chat.online = false
	Game.reset()
	Game.map = MAP
	Game.debug_lines = false
	Game.hero_selected = ["captain", "champion", "ranger"]
	Game.tower_selected = ["ballista", "drum", "arrow"]
	Game.owned_troops = Game.B.troops.map(func(d): return d.id)
	view = BattleView.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(view)
	var args := OS.get_cmdline_user_args()
	if args[0] == "speed":
		for id in ["campos1", "deserto2"]:
			for cap in CAPS:
				await _speed(id, cap)
	else:
		var p := args[1].split("/")
		var all := BattleSim.layouts()
		for lv in [30, 40, 50]:
			for cap in CAPS:
				_strength(all, lv, cap, int(p[0]), int(p[1]))
	print("LIMIT DONE")
	get_tree().quit()


func _begin(id: int, cap: int, lv: int) -> BattleSim:
	Game.B.max_troops = cap
	for t in Game.owned_troops:
		Game.troop_levels[t] = lv
	view.sim.force_layout = id
	view.start()
	view.sim.B.max_troops = cap
	view.paused = true
	return view.sim


func _speed(id: String, cap: int) -> void:
	var li := -1
	var all := BattleSim.layouts()
	for i in all.size():
		if all[i].id == id:
			li = i
	var s := _begin(li, cap, 30)
	s.kill_target = 100000
	var steps: Array = []
	var frames: Array = []
	var troops := 0
	var orcs := 0
	var fight := 0
	var close := 0
	for i in 2100:
		s.base_hp = 100.0
		s.state = "running"
		s.gates_taken.fill(false)
		var t0 := Time.get_ticks_usec()
		s.step(BattleSim.STEP)
		var t1 := Time.get_ticks_usec()
		if i % 60 == 0:
			await get_tree().process_frame
		if i < 1050:
			continue
		steps.append((t1 - t0) / 1000.0)
		if i % 60 == 0:
			var t2 := Time.get_ticks_usec()
			await get_tree().process_frame
			await get_tree().process_frame
			frames.append((Time.get_ticks_usec() - t2) / 2000.0)
			var foes := s.units.filter(func(u): return u.team < 0)
			for u in s.units:
				if u.team > 0 and not u.hero:
					troops += 1
					fight += int(u.tg != null)
					close += int(foes.any(func(o): return absf(o.x - u.x) < 6.0 and absf(o.y - u.y) < 6.0))
			orcs += foes.size()
	steps.sort()
	frames.sort()
	var n := frames.size()
	print("LIMIT %s cap %d | troops %d orcs %d | step ms middle %.2f slow 5%% %.2f | frame ms %.2f | fighting %d near the front %d" % [id, cap, troops / n, orcs / n,
		steps[steps.size() / 2], steps[int(steps.size() * 0.95)], frames[n / 2], fight / n, close / n])


func _strength(all: Array, lv: int, cap: int, from: int, step: int) -> void:
	var won := 0
	var life := 0.0
	var time := 0.0
	var kills := 0.0
	var peak := 0
	var n := 0
	for li in range(from, all.size(), step):
		var s := _begin(li, cap, lv)
		var t := 0.0
		while s.state == "running" and t < 240.0:
			s.step(BattleSim.STEP)
			t += BattleSim.STEP
			peak = maxi(peak, s.troops_alive())
		n += 1
		won += int(s.state == "cleared")
		life += maxf(0.0, s.base_hp)
		kills += float(s.kills) / s.kill_target
		time += t
	print("LIMIT strength lv %d cap %d n %d won %d time %.1f life %.1f kills %.3f peak %d" % [lv, cap, n, won, time / n, life / n, kills / n, peak])
