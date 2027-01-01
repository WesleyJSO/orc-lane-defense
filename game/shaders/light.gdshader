shader_type canvas_item;
// A light that crosses a box from left to right (glow.gd). phase < 0: again and again by the clock,
// so what shines all the time costs no script work; else 0..1 = one crossing.
uniform vec2 box = vec2(100.0, 50.0);
uniform float radius = 10.0;
uniform float every = 2.6;
uniform float phase = -1.0;
uniform float strength = 0.5;

void fragment() {
	vec2 p = UV * box;
	float t = phase < 0.0 ? mod(TIME, every) / 0.7 : phase;
	float slant = 0.27;
	float x = (p.x + p.y * slant) / (box.x + box.y * slant);
	float k = 1.0 - smoothstep(0.0, 0.2, abs(x - (t * 1.4 - 0.2)));
	vec2 q = abs(p - box * 0.5) - box * 0.5 + vec2(radius);
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	COLOR = vec4(1.0, 0.965, 0.81, k * strength * (1.0 - smoothstep(-1.5, 0.0, edge)));
}
