shader_type canvas_item;
// Everything the weather moves, in one draw and without any work for the processor: rain, snow, sand, fog, embers ...
// scripts/weather.gd makes one square per drop or flake. UV = its corner (-1 to 1) + 4 for each kind; COLOR = four
// numbers of chance; VERTEX = two more, or a fixed place on the field (S). The numbers are the ones of draw() in
// tools/art/places/ambientes.js, where Wesley approved the weather.
uniform float sc = 20.0;
uniform vec2 origin;
uniform vec4 area;            // part of the field on the screen: x, y, width, height (S)
uniform float night = 0.0;
uniform vec3 fog_tone : source_color = vec3(0.91, 0.93, 0.93);
varying flat int kind;
varying vec2 at;
varying vec4 tone;
varying float more;

const int RAIN = 0;
const int SPLASH = 1;
const int SNOW = 2;
const int ASH = 3;
const int LEAF = 4;
const int FOG = 5;
const int SAND = 6;
const int STREAK = 7;
const int EMBER = 8;
const int FIREFLY = 9;
const int BUBBLE = 10;
const int SMOKE = 11;
const int STEAM = 12;
const int GHOST = 13;

float chance(float a, float b) {
	return fract(sin(a * 127.1 + b * 311.7) * 43758.5453);
}

// v runs through the area and a little past its edges, again and again
float run(float v, float from, float len, float past) {
	return from - past + mod(v, len + 2.0 * past);
}

void vertex() {
	kind = int(floor((UV.x + 2.0) / 4.0));
	at = vec2(UV.x - 4.0 * float(kind), UV.y);
	vec4 r = COLOR;
	vec2 b = VERTEX;
	float t = TIME;
	vec2 p = vec2(0.0);     // middle (S)
	vec2 half_size = vec2(0.1);
	float turn = 0.0;
	more = r.w;
	tone = vec4(1.0);
	float wide = area.z * b.x + area.x;
	float high = area.w * b.y + area.y;
	if (kind == RAIN) {
		float v = 26.0 + r.x * 10.0;
		float l = 1.1 + r.y * 0.9;
		p = vec2(run(b.x * 97.0 - t * v * 0.22, area.x, area.z, 1.0), run(b.y * 89.0 + t * v, area.y, area.w, 1.5));
		half_size = vec2(0.0275 + r.z * 0.0175, l * 0.52);
		turn = 0.2165;
		tone = vec4(0.8, 0.87, 0.93, 0.36 + r.w * 0.34);
	} else if (kind == SPLASH) {
		float u = t * 1.8 + r.x;
		float q = fract(u);
		p = area.xy + area.zw * vec2(chance(b.x, floor(u)), chance(b.y, floor(u)));
		half_size = vec2(0.13 + q * 0.42, 0.09 + q * 0.25);
		tone = vec4(0.87, 0.92, 0.96, 0.75 * (1.0 - q));
	} else if (kind == SNOW) {
		p = vec2(run(b.x * 97.0 + sin(t * 0.8 + r.y * 40.0) * 0.7 + t * 0.4, area.x, area.z, 0.3), run(b.y * 89.0 + t * (1.2 + r.x * 1.8), area.y, area.w, 0.3));
		half_size = vec2(0.06 + r.x * 0.12);
		tone = vec4(1.0, 1.0, 1.0, 0.6 + r.x * 0.35);
	} else if (kind == ASH) {
		p = vec2(run(b.x * 97.0 + sin(t * 0.6 + r.y * 40.0) * 0.9 + t * 0.5, area.x, area.z, 0.3), run(b.y * 89.0 + t * (0.8 + r.x), area.y, area.w, 0.3));
		half_size = vec2(1.0, 0.55) * (0.07 + r.x * 0.13);
		turn = r.y * 6.0 + t * 0.6;
		tone = r.z > 0.33 ? vec4(0.77, 0.745, 0.753, 0.55 + r.x * 0.4) : vec4(0.275, 0.25, 0.267, 0.6 + r.x * 0.3);
	} else if (kind == LEAF) {
		float fast = r.w > 0.5 ? 3.4 : 0.7;
		p = vec2(run(b.x * 97.0 + t * fast + sin(t * 1.4 + r.y * 40.0) * 0.9, area.x, area.z, 0.4), run(b.y * 89.0 + t * (1.1 + r.x), area.y, area.w, 0.4));
		half_size = vec2(0.92, 0.5) * (r.w > 0.5 ? 0.3 : 0.24);
		turn = t * 1.5 + r.y * 40.0;
		if (r.w > 0.5) {
			tone.rgb = r.z < 0.33 ? vec3(0.878, 0.541, 0.208) : (r.z < 0.66 ? vec3(0.937, 0.749, 0.322) : vec3(0.788, 0.314, 0.173));
		} else {
			tone.rgb = r.z < 0.33 ? vec3(0.788, 0.541, 0.235) : (r.z < 0.66 ? vec3(0.541, 0.604, 0.267) : vec3(0.71, 0.384, 0.184));
		}
	} else if (kind == FOG) {
		float s = 6.0 + r.y * 6.0;
		p = vec2(run(b.x * 97.0 + t * (0.5 + r.x * 0.5), area.x, area.z, s), high);
		half_size = vec2(s, s * 0.36);
		tone = vec4(fog_tone, r.w);
	} else if (kind == SAND) {
		float s = 5.0 + r.y * 7.0;
		p = vec2(run(b.x * 97.0 + t * (5.0 + r.x * 3.0), area.x, area.z, s), high);
		half_size = vec2(s, s * 0.3);
		tone = night > 0.5 ? vec4(0.59, 0.45, 0.31, 0.5) : vec4(0.894, 0.722, 0.47, 0.5);
	} else if (kind == STREAK) {
		float v = 14.0 + r.x * 12.0;
		float l = 1.0 + r.y * 2.6;
		p = vec2(run(b.x * 97.0 + t * v, area.x, area.z, 2.0), high);
		p.y += sin(p.x * 0.4 + r.z * 40.0) * 0.3;
		half_size = vec2(l * 0.5, 0.02 + r.z * 0.025);
		turn = 0.12;
		tone = vec4(1.0, 0.925, 0.77, 0.25 + r.w * 0.4);
	} else if (kind == EMBER) {
		p = vec2(wide + sin(t + r.y * 40.0) * 0.6, area.y + area.w - mod(b.y * 89.0 + t * (1.0 + r.x), area.w));
		half_size = vec2(0.04 + r.x * 0.07);
		tone = r.z < 0.5 ? vec4(1.0, 0.59, 0.2, 0.9) : vec4(1.0, 0.84, 0.43, 0.9);
	} else if (kind == FIREFLY) {
		p = vec2(wide + sin(t * 0.6 + r.y * 40.0) * 0.8, high + cos(t * 0.5 + r.y * 80.0) * 0.6);
		half_size = vec2(0.55);
		tone = vec4(0.85, 0.97, 0.6, max(0.0, sin(t * 1.6 + r.z * 40.0)) * 0.7 + 0.3);
	} else if (kind == BUBBLE) {
		float q = fract(t * 0.5 + r.x);
		p = b;
		half_size = vec2(0.18 + q * 0.6, 0.12 + q * 0.38);
		tone = vec4(0.8, 0.88, 0.78, 0.6 * (1.0 - q));
	} else if (kind == SMOKE) {   // r.y = size of the volcano / 8
		float q = fract(t * 0.2 + r.x);
		p = b + vec2(0.5 + q * 3.6, -0.3 + sin(q * 4.0 + r.z * 40.0) * 0.3 - q * 1.5);
		half_size = vec2((0.45 + q * 1.1) * r.y * 6.0);
		tone = vec4(r.w > 0.5 ? vec3(0.84, 0.86, 0.88) : vec3(0.243, 0.216, 0.235), (r.w > 0.5 ? 0.5 : 0.62) * (1.0 - q) * min(1.0, q * 4.0));
	} else if (kind == STEAM) {
		float q = fract(t * 0.4 + r.x);
		p = b + vec2(q * 2.0, -q * 0.9);
		half_size = vec2(0.7 + q * 1.5);
		tone = vec4(0.88, 0.894, 0.91, 0.42 * sin(q * 3.14));
	} else {   // GHOST: green flames over the graves
		p = vec2(wide + sin(t * 0.5 + r.y * 40.0) * 1.1, high + cos(t * 0.4 + r.z * 40.0) * 0.9);
		half_size = vec2(1.7);
		tone = vec4(0.47, 1.0, 0.67, 0.4);
		more = t * 1.5;
	}
	vec2 c = at * half_size;
	c = vec2(c.x * cos(turn) - c.y * sin(turn), c.x * sin(turn) + c.y * cos(turn));
	VERTEX = origin + (p + c) * sc;
}

void fragment() {
	float d = length(at);
	vec4 c = tone;
	if (kind == RAIN || kind == STREAK) {
		c.a *= 1.0 - smoothstep(0.6, 1.0, kind == RAIN ? abs(at.x) : abs(at.y));
	} else if (kind == SPLASH || kind == BUBBLE) {
		c.a *= 1.0 - smoothstep(0.08, 0.2, abs(d - 0.8));
	} else if (kind == SNOW || kind == EMBER) {
		c.a *= 1.0 - smoothstep(0.7, 1.0, d);
	} else if (kind == LEAF) {
		c.rgb = mix(c.rgb, vec3(0.051, 0.059, 0.071), smoothstep(0.62, 0.74, d));
		c.a *= 1.0 - smoothstep(0.88, 1.0, d);
	} else if (kind == FIREFLY) {
		c.a *= max(1.0 - smoothstep(0.13, 0.2, d), 0.5 * (1.0 - smoothstep(0.0, 1.0, d)));
	} else if (kind == GHOST) {
		float lobes = 0.17 + 0.09 * cos(5.0 * (atan(at.y, at.x) - more));
		c.a *= (1.0 - d) * (1.0 - d);
		c = mix(vec4(c.rgb, max(c.a, 0.0)), vec4(0.47, 0.94, 0.67, 0.6), 1.0 - smoothstep(lobes, lobes + 0.03, d));
		c = mix(c, vec4(0.88, 1.0, 0.92, 0.95), 1.0 - smoothstep(0.08, 0.11, d));
	} else if (kind != ASH) {   // soft clouds
		c.a *= d > 1.0 ? 0.0 : (d < 0.5 ? mix(1.0, 0.6, d * 2.0) : mix(0.6, 0.0, d * 2.0 - 1.0));
	}
	COLOR = c;
}
