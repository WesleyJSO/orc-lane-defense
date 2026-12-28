extends Node
## Pictures of the maps in the real battle, without the buttons, to compare with the drawings of tools/art/places:
##   xvfb-run -a -s "-screen 0 1080x1440x24" godot --path game --audio-driver Dummy --resolution 1080x1440 res://tools/place_shots.tscn -- <folder> campos-day-clear:1 lava-night-ash:4 ...
## The number = which of the ten maps of the place. Add "units" for a battle that has run for a while.

var view: BattleView


func _ready() -> void:
	PlaceGround.at_once = true
	Events.online = false
	Chat.online = false
	Game.reset()
	Game.map = 25
	Game.debug_lines = false
	var args := OS.get_cmdline_user_args()
	var fight := args.has("units")
	Game.owned_troops = ["militia", "archer", "spearman", "knight"] if fight else []
	for t in Game.owned_troops:
		Game.troop_levels[t] = 40
	Game.hero_selected = ["champion", "ranger"] if fight else []
	Game.tower_selected = ["ballista", "fire", "arrow"]
	view = BattleView.new()
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(view)
	for a in args.slice(1):
		if a == "units":
			continue
		var look: String = a.get_slice(":", 0)
		view.force_look = look
		view.sim.force_layout = Looks.ORDER.find(Looks.place(look)) * 10 + int(a.get_slice(":", 1)) - 1
		view.start()
		if fight:
			for i in 500:
				view.sim.step(0.05)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(args[0].path_join(a.replace(":", "-") + ".jpg"), 0.9)
	print("PLACES DONE")
	get_tree().quit()
