class_name Weather
extends RefCounted
## Makes the squares that shaders/places/weather.gdshader moves: one for every drop, flake, puff of fog ... They are
## drawn once per map; from then on only the graphics chip works.

enum {RAIN, SPLASH, SNOW, ASH, LEAF, FOG, SAND, STREAK, EMBER, FIREFLY, BUBBLE, SMOKE, STEAM}
const FIELD := 1500.0      # S² of the map the numbers below are for
const SPLASHES := 75.0


## What touches the ground, drawn under the trees and the units (Wesley, 2026-12-28): rings of the drops, and bubbles
## in the water of the swamp.
static func draw_ground(l: Control, look: String, scene: Dictionary, area: Rect2) -> void:
	if look == "":
		return
	var q := Squares.new()
	q.rng.seed = hash(look)
	if Looks.sky(look) == "rain":
		q.many(SPLASH, int(SPLASHES * clampf(area.get_area() / FIELD, 0.5, 2.0)))
	if Looks.place(look) == "pantano":
		for i in 14:
			var c: Array = scene.clear[i % scene.clear.size()]   # bubbles come up in the water near the clearings
			q.one(BUBBLE, Vector2(c[0], c[1]) + Vector2.from_angle(q.rng.randf() * TAU) * q.rng.randf_range(2.6, 3.6))
	q.draw(l)


static func draw(l: Control, look: String, scene: Dictionary, area: Rect2) -> void:
	if look == "":
		return
	var place := Looks.place(look)
	var sky := Looks.sky(look)
	var night := Looks.night(look)
	var mat: ShaderMaterial = l.material
	mat.set_shader_parameter("night", 1.0 if night else 0.0)
	mat.set_shader_parameter("fog_tone", Color("96a5be") if night else (Color("cedcc8") if place == "pantano" and sky != "fog" else (Color("ceccda") if place == "cemiterio" else Color("e8eeee"))))
	var q := Squares.new()
	q.rng.seed = hash(look)
	var k := clampf(area.get_area() / FIELD, 0.5, 2.0)
	match sky:
		"rain":
			q.many(RAIN, int(270 * k))
			for p in scene.get("steam", []):
				q.one(STEAM, Vector2(p[0], p[1]))
		"snow":
			q.many(SNOW, int(170 * k))
		"ash":
			q.many(ASH, int(150 * k))
		"leaves":
			q.many(LEAF, int(90 * k), 1.0)
		"fog":
			q.many(FOG, int(20 * k), 0.34 if night else 0.45)
		"sand":
			q.many(SAND, int(15 * k))
			q.many(STREAK, int(150 * k))
	if place == "lava" or place == "hunt":
		q.many(EMBER, int(60 * k))
	if place == "floresta" and sky in ["clear", "rain"]:
		q.many(LEAF, 16, 0.0)
	if place == "pantano":
		if sky != "fog":
			q.many(FOG, 7, 0.25)
	if place == "deserto" and sky == "clear":
		q.many(STREAK, 16)
	if night and sky == "clear" and place in ["campos", "floresta", "pantano", "horde"]:
		q.many(FIREFLY, 34, 0.0)
	if night and place == "cemiterio":
		q.many(FIREFLY, 22, 1.0)
	for v in scene.get("smoke", []):
		for j in 6:
			q.one(SMOKE, Vector2(v[0], v[1]), Color(j / 6.0, minf(1.0, float(v[2]) / 8.0), q.rng.randf(), 1.0 if sky == "rain" else 0.0))
	q.draw(l)


class Squares:
	var rng := RandomNumberGenerator.new()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func many(kind: int, n: int, last := -1.0) -> void:
		for i in n:
			one(kind, Vector2(rng.randf(), rng.randf()), Color(rng.randf(), rng.randf(), rng.randf(), rng.randf() if last < 0.0 else last))

	func one(kind: int, at: Vector2, chance := Color(-1, 0, 0)) -> void:
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()) if chance.r < 0.0 else chance
		var n := pts.size()
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			pts.append(at)
			uvs.append(q + Vector2(4.0 * kind, 0.0))
			cols.append(c)
		idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])

	func draw(l: Control) -> void:
		if not pts.is_empty():
			RenderingServer.canvas_item_add_triangle_array(l.get_canvas_item(), idx, pts, cols, uvs)
