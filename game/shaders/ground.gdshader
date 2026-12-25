shader_type canvas_item;
// Ground of a map: high ground, road with a cliff on its upper left side, outline, pools.
// mask = road (1) / high ground (0) per S tile, blurred, so 0.5 is a smooth road edge.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D pattern : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 high : source_color;
uniform vec4 high2 : source_color;
uniform vec4 floor1 : source_color;
uniform vec4 floor2 : source_color;
uniform vec4 cliff : source_color;
uniform vec4 pool : source_color; // a = 0: no pools
uniform float rim = 0.0;
uniform float soft = 0.0; // 1: worn earth with a faint edge, no outline
uniform vec2 grid = vec2(18.0, 36.0);
uniform vec2 origin;
uniform float sc = 20.0;
varying vec2 pos; // S units

const vec3 INK = vec3(0.051, 0.059, 0.071);

void vertex() {
	pos = (VERTEX - origin) / sc;
}

float road(vec2 p) {
	return texture(mask, p / grid).r;
}

void fragment() {
	float d = road(pos);
	vec3 t = texture(pattern, pos / 16.0).rgb;
	float w = max(fwidth(d), 0.02);
	vec3 up = mix(high.rgb, high2.rgb, t.b);
	// road
	float f = road(pos - vec2(0.25, 0.65));
	vec3 fl = mix(mix(floor1.rgb, floor2.rgb, t.r), INK, t.g * 0.24);
	if (pool.a > 0.0) {
		vec2 n = texture(noise, pos / 34.0).rg;
		float e = n.r - 0.6 - 0.1 * smoothstep(0.8, 1.0, d);
		fl = mix(fl, INK, smoothstep(-0.028, -0.02, e));
		fl = mix(fl, pool.rgb, smoothstep(-0.006, 0.002, e));
		fl = mix(fl, mix(pool.rgb, vec3(1.0, 0.97, 0.88), 0.45), smoothstep(0.05, 0.06, e) * 0.8);
	}
	fl = mix(INK, fl, smoothstep(0.5, 0.5 + w * 1.5, f) * 0.6 * (1.0 - soft) + 0.4 + 0.6 * soft);
	vec3 low = mix(cliff.rgb, fl, smoothstep(0.5 - w, 0.5, f));
	// outline outside the edge (snow: white rim, then the outline)
	float edge = smoothstep(0.5 - w * 0.5, 0.5 + w * 0.5, d);
	float ink_in = mix(0.33, 0.23, rim);
	vec3 border = mix(INK, vec3(0.957, 0.973, 0.984), rim * smoothstep(0.28, 0.28 + w, d) * (1.0 - smoothstep(0.46, 0.46 + w, d)));
	border = mix(border, mix(high2.rgb, floor2.rgb, 0.35), soft);
	vec3 col = mix(up, border, smoothstep(ink_in - w * 0.5, ink_in + w * 0.5, d));
	COLOR = vec4(mix(col, low, edge), 1.0);
}
