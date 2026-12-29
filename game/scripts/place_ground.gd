class_name PlaceGround
extends TextureRect
## The ground of a map as one picture. shaders/places/<place>.gdshader works out every pixel, which is far too slow
## for every frame: here it runs once per map, a strip per frame so that the game never stops, and then the picture
## is shown like any other. Ground has two of these: the map on the screen and the next one, drawn ahead of time. Lava also gets a small blurred picture of what glows (heat).

const STRIPS := 12
const SHOW := preload("res://shaders/places/show.gdshader")
const SEA := preload("res://shaders/places/sea.gdshader")   # the beach: its water moves
const HEAT_PART := 8       # the picture of the heat is this many times smaller

static var at_once := false   # tests and pictures: the whole ground in one frame

var heat: Texture2D        # what glows, null = nothing on this map
var _vp := SubViewport.new()
var _heat_vp := SubViewport.new()
var _quad := Control.new()
var _heat_quad := Control.new()
var _mat := ShaderMaterial.new()
var _show := ShaderMaterial.new()
var slow := false          # drawn ahead during a battle: a strip only every second frame
var _left := 0             # strips to draw
var _from := 0             # rows of the picture that are drawn, and the ones asked for
var _to := 0
var _px := Vector2i.ZERO
var _key := ""          # what the picture shows


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# the picture keeps in its alpha how much a spot glows: do not show it as see-through
	material = _show
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://shaders/places/heat.gdshader")
	for v in [_vp, _heat_vp]:
		v.disable_3d = true
		v.transparent_bg = true
		v.gui_disable_input = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		add_child(v)
	_quad.material = _mat
	_quad.draw.connect(_draw_strip)
	_vp.add_child(_quad)
	_heat_quad.material = hm
	_heat_quad.draw.connect(func(): _heat_quad.draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, _heat_vp.size), false))
	_heat_vp.add_child(_heat_quad)


## Is the picture complete?
func ready_now() -> bool:
	return _left == 0


## What is missing, all in this frame.
func finish() -> void:
	if _left > 0:
		_step(_left)


## What a picture shows: the same key = the same picture.
static func key_of(place: String, sky: String, layout: Dictionary, area: Vector2, sc: float, origin: Vector2, k: float) -> String:
	return "%s|%s|%s|%s|%.3f|%s|%.3f" % [place, sky, layout.id, area, sc, origin, k]


func shows(key: String) -> bool:
	return key == _key and texture != null


## Draw the ground of a map: layout and scene as in data/layouts.json and data/places. sc and origin in screen
## pixels of the game; k = real pixels per one of them.
func build(place: String, sky: String, layout: Dictionary, scene: Dictionary, area: Vector2, sc: float, origin: Vector2, k: float) -> void:
	var key := key_of(place, sky, layout, area, sc, origin, k)
	if shows(key):   # only a gate or a tower changed: the ground stays as it is
		return
	_key = key
	_px = Vector2i((area * k).ceil())
	_mat.shader = load("res://shaders/places/%s.gdshader" % place)
	_set_road(layout)
	_set_scene(scene)
	_mat.set_shader_parameter("seed", int(scene.seed))
	_mat.set_shader_parameter("sky", maxi(0, ["clear", "rain", "snow", "ash", "leaves"].find(sky)))
	_mat.set_shader_parameter("sc", sc * k)
	_mat.set_shader_parameter("origin", origin * k)
	_show.shader = SEA if place == "praia" else SHOW
	if place == "praia":
		_show.set_shader_parameter("span", Vector2(_px) / (sc * k))
		_show.set_shader_parameter("from", -origin / sc)
		_show.set_shader_parameter("px", 1.3 / (sc * k))
		_show.set_shader_parameter("dim", 0.2 if sky == "rain" else 0.0)
	_vp.size = _px
	_left = STRIPS
	_from = 0
	_to = 0
	heat = null
	texture = _vp.get_texture()
	if place == "lava":
		_heat_vp.size = _px / HEAT_PART
		heat = _heat_vp.get_texture()
	if at_once:
		finish()


func clear() -> void:
	_left = 0
	texture = null
	heat = null


func _process(_delta: float) -> void:
	if _left > 0 and (not slow or Engine.get_process_frames() % 2 == 0):
		_step(1)


func _step(n: int) -> void:
	_left -= n
	_to = _px.y * (STRIPS - _left) / STRIPS
	_quad.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _left == 0 and heat != null:
		_heat_quad.queue_redraw()
		_heat_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_strip() -> void:
	_quad.draw_rect(Rect2(0.0, _from, _px.x, _to - _from), Color.WHITE)
	_from = _to


## The road as pieces with half their width, each only once: two routes often share a part.
func _set_road(l: Dictionary) -> void:
	var segs := PackedVector4Array()
	var half := PackedFloat32Array()
	var discs := PackedVector3Array()
	var add := func(pts: Array, w: float) -> void:
		for i in range(1, pts.size()):
			var from_y: float = -3.0 if i == 1 and float(pts[0][1]) < 2.0 else float(pts[i - 1][1])
			var v := Vector4(pts[i - 1][0], from_y, pts[i][0], pts[i][1])
			var at := segs.find(v)
			if at < 0 or half[at] != w / 2.0:
				segs.append(v)
				half.append(w / 2.0)
	for r in l.routes:
		add.call(r.pts, float(r.w))
	for e in l.extra:
		if e.has("circle"):
			discs.append(Vector3(e.circle[0], e.circle[1], e.circle[2]))
		else:
			add.call(e.pts, float(e.w))
	var g: Array = l.gates[0]
	if float(g[1]) > 10.0 and l.routes.size() > 1 and l.routes[0].pts[0][0] == l.routes[1].pts[0][0]:
		segs.append(Vector4(g[0], -3.0, g[0], 3.2))   # two roads out of one wide gate
		half.append(float(g[1]) / 2.0)
	_mat.set_shader_parameter("seg_n", segs.size())
	_mat.set_shader_parameter("disc_n", discs.size())
	segs.resize(128)
	half.resize(128)
	discs.resize(64)
	_mat.set_shader_parameter("segs", segs)
	_mat.set_shader_parameter("seg_w", half)
	_mat.set_shader_parameter("discs", discs)


func _set_scene(s: Dictionary) -> void:
	var clears := PackedVector2Array()
	for c in s.clear:
		clears.append(Vector2(c[0], c[1]))
	_mat.set_shader_parameter("clear_n", clears.size())
	clears.resize(8)
	_mat.set_shader_parameter("clears", clears)
	for q in [["ponds", "pond_n", 2], ["relief", "relief_n", 10], ["fields", "field_n", 2]]:
		var list := PackedVector4Array()
		for p in s[q[0]]:
			list.append(Vector4(p[0], p[1], p[2], p[3]))
		_mat.set_shader_parameter(q[1], list.size())
		list.resize(q[2])
		_mat.set_shader_parameter(q[0], list)
	if not s.fields.is_empty():
		_mat.set_shader_parameter("field_a", float(s.fields[0][4]))
	var land := PackedVector3Array()
	for p in s.land:
		land.append(Vector3(p[0], p[1], p[2]))
	_mat.set_shader_parameter("land_n", land.size())
	land.resize(8)
	_mat.set_shader_parameter("land", land)
	if s.river != null:
		_mat.set_shader_parameter("river", Vector2(s.river[0], s.river[1]))
