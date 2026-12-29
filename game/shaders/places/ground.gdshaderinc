// The ground of the nine places, one colour per pixel: a port of ground() in tools/art/places/ambientes.js, where
// Wesley approved it. Each place has its own small .gdshader that defines its name and includes this file, so that a
// phone only compiles what the place needs. It is drawn once per map into a picture (scripts/place_ground.gd), so it
// may be slow. Colours are the ones on the screen (sRGB). ALPHA = how much the spot glows (lava).
render_mode blend_disabled;

const int MAX_SEGS = 72;
uniform vec4 segs[128];        // pieces of road: from, to (S)
uniform float seg_w[128];      // half the width of each
uniform int seg_n = 0;
uniform vec3 discs[64];        // round places of the road: x, y, radius
uniform int disc_n = 0;
uniform vec2 clears[8];       // tower clearings
uniform int clear_n = 0;
uniform vec4 ponds[2];        // x, y, radius, how much wider than high
uniform int pond_n = 0;
uniform vec4 relief[10];      // mountains, volcanoes, tables: x, y, radius, spurs
uniform int relief_n = 0;
uniform vec4 fields[2];       // corn: x, y, half width, half height
uniform float field_a = 0.0;  // turned by
uniform int field_n = 0;
uniform vec3 land[8];         // sand that reaches into the sea
uniform int land_n = 0;
uniform vec2 river;           // row of the stream, how far it swings
uniform float river_f = 0.33;
uniform int seed = 0;
uniform int sky = 0;          // 0 clear, 1 rain, 2 snow, 3 ash, 4 autumn leaves
uniform float sc = 20.0;      // px per S
uniform vec2 origin;          // px of field point 0, 0
varying vec2 pos;

const vec3 INK = vec3(0.051, 0.059, 0.071);
const float BASE = 43.4;
#define H(h) (vec3(float((h) >> 16), float(((h) >> 8) & 255), float((h) & 255)) / 255.0)

float ss(float a, float b, float x) {
	x = clamp((x - a) / (b - a), 0.0, 1.0);
	return x * x * (3.0 - 2.0 * x);
}

float h2(int x, int y, int s) {
	uint n = uint(x) * 374761393u + uint(y) * 668265263u + uint(s) * 1274126177u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float(n ^ (n >> 16u)) / 4294967296.0;
}

float vn(float x, float y, int s) {
	int i = int(floor(x));
	int j = int(floor(y));
	float u = x - floor(x);
	float v = y - floor(y);
	float a = u * u * (3.0 - 2.0 * u);
	float b = v * v * (3.0 - 2.0 * v);
	return mix(mix(h2(i, j, s), h2(i + 1, j, s), a), mix(h2(i, j + 1, s), h2(i + 1, j + 1, s), a), b);
}

float fbm(float x, float y, int s) {
	return vn(x, y, s) * 0.57 + vn(x * 2.03 + 7.0, y * 2.03, s + 1) * 0.28 + vn(x * 4.1, y * 4.1 + 3.0, s + 2) * 0.15;
}

// cells: distance to the middle, distance to the border, number of the cell
vec3 vor(float x, float y, int s) {
	int i = int(floor(x));
	int j = int(floor(y));
	float a = 9.0;
	float b = 9.0;
	ivec2 at = ivec2(0);
	for (int q = j - 1; q <= j + 1; q++) {
		for (int p = i - 1; p <= i + 1; p++) {
			vec2 d2 = vec2(float(p) + 0.5 + (h2(p, q, s) - 0.5) * 0.85 - x, float(q) + 0.5 + (h2(p, q, s + 9) - 0.5) * 0.85 - y);
			float d = length(d2);
			if (d < a) {
				b = a;
				a = d;
				at = ivec2(p, q);
			} else if (d < b) {
				b = d;
			}
		}
	}
	return vec3(a, b - a, h2(at.x, at.y, s + 5));
}

// distance to the road, less than 0 on it
float road(float x, float y) {
	vec2 p = vec2(x, y);
	float d = 99.0;
	for (int i = 0; i < seg_n; i++) {
		vec2 a = segs[i].xy;
		vec2 e = segs[i].zw - a;
		float l = dot(e, e);
		float u = l > 0.0 ? clamp(dot(p - a, e) / l, 0.0, 1.0) : 0.0;
		d = min(d, length(p - a - u * e) - seg_w[i]);
	}
	for (int i = 0; i < disc_n; i++) {
		d = min(d, length(p - discs[i].xy) - discs[i].z);
	}
	return min(d, length(vec2(max(abs(x - 17.0) - 6.0, 0.0), max(42.4 - y, 0.0))) - 1.0);
}

float stream(float x) {
	return river.x + sin(x * river_f) * river.y;
}

vec3 pick3(float id, vec3 a, vec3 b, vec3 c) {
	int i = int(id) % 3;
	return i == 0 ? a : (i == 1 ? b : c);
}

bool inked(vec3 q) {
	return distance(q, INK) < 0.004;
}

#if defined(MONTANHA) || defined(LAVA)
// height of the mountains at a spot: steps with spurs
float height(float x, float y, int s) {
	float top = -9.0;
	for (int i = 0; i < relief_n; i++) {
		vec4 p = relief[i];
		vec2 d = vec2(x, y) - p.xy;
		float u = length(d) / p.z;
		if (u > 1.5) {
			continue;
		}
		float an = atan(d.y, d.x) / TAU * p.w + (fbm(x * 0.3, y * 0.3, s + 51) - 0.5) * 5.0 + p.z;
		float q = abs(fract(an) - 0.5) * 2.0;
		top = max(top, 1.0 - u + (q - 0.5) * 0.12 * min(1.0, u * 1.6) + (fbm(x * 0.42 + p.z, y * 0.42, s + 55) - 0.5) * 0.85 * min(1.0, u * 2.0 + 0.2) + (vn(x * 1.6, y * 1.6, s + 52) - 0.5) * 0.05);
	}
	return top;
}

int step_of(float h) {
	return h > 0.76 ? 3 : (h > 0.54 ? 2 : (h > 0.32 ? 1 : (h > 0.1 ? 0 : -1)));
}
#endif

#ifdef DESERTO
// how deep a spot lies inside a table mountain
float table(float x, float y, vec4 p, int s) {
	return p.z * (1.0 + (fbm(x * 0.42, y * 0.42, s + 61) - 0.5) * 1.15 + (vn(x * 1.9, y * 1.9, s + 62) - 0.5) * 0.13) - length(vec2(x, y) - p.xy);
}
#endif

void vertex() {
	pos = (VERTEX - origin) / sc;
}

// ---------- the road ----------
vec3 road_ground(float x, float y, float d, float wob, float mid, float big, float px, int s, inout float e) {
#ifdef PANTANO
	float f = -1.0;
#else
	float f = road(x - DROP * 0.35, y - DROP) + wob;
#endif
	vec3 v;
	vec3 q = mix(FLOOR, FLOOR2, ss(0.5 - px, 0.5 + px, mid) * 0.7);
#ifdef CAMPOS
	v = vor(x * 1.7, y * 1.9, s + 6);
	float pr = 0.1 + v.z * 0.22;
	if (v.z > 0.7 && v.x < pr + 0.07) {
		q = v.x > pr ? mix(q, INK, 0.35) : (v.z > 0.86 ? H(0xd3c8ac) : H(0xa59a82));
	}
	if (d > -0.2 - mid * 0.9) {
		q = mix(q, H(0x8f9a5f), 0.75);
	}
#endif
#ifdef FLORESTA
	v = vor(x * 2.7, y * 2.7, s + 6);
	if (v.z > 0.62 && v.x < 0.27) {
		int i = int(v.z * 997.0) % 4;
		q = mix(q, i == 0 ? H(0xb0713a) : (i == 1 ? H(0x6f7a3c) : (i == 2 ? H(0xc08d42) : H(0x5b4a30))), 0.75);
	}
	if (d > -1.5 + big * 1.6) {
		q = mix(q, H(0x5a6b3b), 0.7 * ss(0.42, 0.47, vn(x * 1.4, y * 1.4, s + 8)));
	}
#endif
#ifdef PANTANO
	float mud = fbm(x * 0.55, y * 0.8, s + 7);
	if (mud > 0.6 && d < -0.35) {
		q = H(0x5f6a4e);
		if (mud < 0.613) {
			q = mix(q, INK, 0.45);
		}
		if (mud > 0.68) {
			q = H(0x7a8762);
		}
	}
	v = vor(x * 3.0, y * 3.0, s + 6);
	if (v.z > 0.86 && v.x < 0.2) {
		q = mix(q, INK, 0.25);
	}
	if (d > -0.35) {
		q = mix(q, H(0x6d8a4a), 0.8);
	}
#endif
#ifdef DESERTO
	v = vor(x * 0.75, y * 0.95, s + 6);
	if (v.y < 0.045 && v.z > 0.25) {
		q = mix(q, H(0x8a6a42), 0.42);
	}
	if (sin((y + mid * 2.2) * 6.5) > 0.86 && big > 0.5) {
		q = mix(q, HIGH3, 0.6);
	}
#endif
#ifdef LAVA
	v = vor(x * 0.8, y * 0.95, s + 6);
	if (v.z > 0.5) {
		q = mix(q, FLOOR2, 0.8);
	}
	if (v.z > 0.8) {
		q = mix(q, H(0x948788), 0.7);
	}
	if (v.y < 0.07) {
		q = mix(q, INK, 0.5);
		if (d > -1.1 && v.y < 0.035) {
			float t = ss(-1.1, -0.2, d);
			q = mix(q, H(0xff8a2c), t * 0.85);
			e = t * 0.5;
		}
	}
#endif
#ifdef MONTANHA
	v = vor(x * 1.9, y * 2.1, s + 6);
	float pr = 0.12 + v.z * 0.24;
	if (v.z > 0.55 && v.x < pr + 0.07) {
		q = v.x > pr ? mix(q, INK, 0.4) : (v.z > 0.8 ? H(0xc9c4b8) : H(0x908b82));
	}
	if (abs(y - stream(x)) < 1.7) {
		q = mix(q, INK, 0.35);
	}
#endif
#ifdef RUINAS
	vec3 e0 = vec3(99.0, 99.0, 1.0);   // the round square nearby has rings of slabs
	for (int i = 0; i < disc_n; i++) {
		if (distance(vec2(x, y), discs[i].xy) < distance(vec2(x, y), e0.xy)) {
			e0 = discs[i];
		}
	}
	vec2 c = vec2(x, y) - e0.xy;
	float rr = length(c);
	float RR = min(5.6, e0.z - 0.4);
	float g2;
	float id;
	if (rr < RR) {
		int ri = int(floor(rr / 1.12));
		float n = ri == 0 ? 1.0 : (ri == 1 ? 6.0 : (ri == 2 ? 12.0 : (ri == 3 ? 16.0 : (ri == 4 ? 22.0 : 26.0))));
		float an = fract(atan(c.y, c.x) / TAU + 1.0 + float(ri) * 0.03) * n;
		id = h2(ri, int(floor(an)), s);
		g2 = min(rr / 1.12 - float(ri), float(ri + 1) - rr / 1.12) * 1.12;
		if (ri > 0) {
			g2 = min(g2, min(fract(an), 1.0 - fract(an)) * TAU * rr / n);
		}
		q = ri == 4 ? (id > 0.5 ? H(0x8f6b56) : H(0x9d785f)) : (ri == 2 ? H(0x8c9aa0) : (ri == 0 ? H(0xc9a553) : (id > 0.5 ? H(0xcdc3a9) : H(0xbdb298))));
	} else {
		int ro = int(floor(y / 1.05));
		float u = x / 1.7 + ((ro & 1) == 1 ? 0.5 : 0.0) + h2(ro, 3, s) * 0.3;
		id = h2(int(floor(u)), ro, s);
		float w = y / 1.05 - float(ro);
		g2 = min(min(w, 1.0 - w) * 1.05, min(fract(u), 1.0 - fract(u)) * 1.7);
		if (id > 0.62) {
			q = H(0xd0c7ae);
		}
		if (id < 0.2) {
			q = H(0xaba187);
		}
	}
	if (id < 0.09 && rr > RR) {
		q = mix(H(0x7f7a55), H(0x8a9364), mid);
	}
	float mo = fbm(x * 0.9, y * 0.9, s + 8);
	if (g2 < 0.075) {
		q = mix(q, mo > 0.5 ? H(0x5f7038) : INK, mo > 0.5 ? 0.95 : 0.5);
	} else if (mo > 0.63) {
		q = mix(q, H(0x7f9150), 0.75);
	}
#endif
#ifdef CEMITERIO
	v = vor(x * 1.05, y * 1.15, s + 6);
	if (v.y < 0.05 && v.z > 0.4) {
		q = mix(q, INK, 0.35);
	}
	v = vor(x * 2.3, y * 2.3, s + 7);
	if (v.z > 0.9 && v.x < 0.2) {
		q = v.x > 0.14 ? mix(q, INK, 0.45) : H(0xe0d9c5);
	}
#endif
#ifdef PRAIA
	if (sin((y + sin(x * 0.8) * 0.5 + mid * 1.6) * 5.2) > 0.8) {
		q = mix(q, H(0xe3cd9f), 0.65);
	}
	v = vor(x * 1.8, y * 1.8, s + 6);
	if (v.z > 0.88 && v.x < 0.17) {
		q = v.x > 0.11 ? mix(q, INK, 0.4) : (v.z > 0.94 ? H(0xf3ece0) : H(0xd99a86));
	}
#endif
	if (sky == 4) {
		v = vor(x * 2.1, y * 2.1, s + 17);
		if (v.z > 0.45 && v.x < 0.3) {
			q = mix(q, pick3(v.z * 997.0, H(0xd0752c), H(0xdba13a), H(0xb84f2a)), 0.9);
		}
	} else if (sky == 1) {   // puddles
		q = mix(q, INK, 0.2);
		float m = fbm(x * 0.42 + 3.0, y * 0.6, s + 11);
		if (m > 0.63 && d < -0.45) {
#ifdef LAVA
			vec3 t = mix(q, H(0x6c6f7e), 0.72);
#else
			vec3 t = mix(q, H(0x6f8896), 0.72);
#endif
			q = m < 0.638 ? mix(q, INK, 0.45) : mix(t, H(0xb4c6d0), ss(0.685, 0.695, m) * 0.5);
		}
	} else if (sky >= 2) {
		float m = fbm(x * 0.8, y * 0.8, s + 12) + ss(-1.5, -0.1, d) * 0.24;
#ifdef LAVA
		float t = ss(0.66, 0.68, m - 0.1);
#else
		float t = ss(0.56, 0.58, m);
#endif
		q = mix(q, mix(sky == 3 ? H(0x918c8f) : H(0xd8e3ec), sky == 3 ? H(0xa7a2a4) : H(0xeef3f7), ss(0.5, 0.6, mid)), t * 0.9);
	}
	if (f > 0.0) {   // face of the bank, above the road
		vec3 t = mix(CLIFF, INK, 0.12);
		float u = f / DROP;
#ifdef DESERTO
		int st = int(abs(floor((u + vn(x * 1.3, y * 0.3, s) * 0.22) * 4.0))) % 4;
		t = mix(CLIFF, st == 0 ? H(0xc08350) : (st == 1 ? H(0xa86d40) : (st == 2 ? H(0x8a5531) : H(0xb57848))), 0.85);
#endif
#ifdef FLORESTA
		t = vn(x * 3.5, y * 0.8, s) > 0.55 ? H(0x4d3a25) : CLIFF;
#endif
#ifdef CAMPOS
		t = mix(CLIFF, H(0x86693f), vn(x * 2.2, y * 2.2, s) > 0.52 ? 0.8 : 0.0);
#endif
#ifdef MONTANHA
		t = vn(x * 2.6, y * 0.5, s) > 0.5 ? H(0x6d6a66) : CLIFF;
		if (u < 0.16) {
			t = H(0x8f8c86);
		}
#endif
#ifdef RUINAS
		float b = x * 1.1 + floor(u * 2.0) * 0.5;
		t = h2(int(floor(b)), int(floor(u * 2.0)), s) > 0.5 ? H(0x8a836f) : CLIFF;
		if (fract(b) < 0.09) {
			t = INK;
		}
#endif
#ifdef PRAIA
		t = vn(x * 2.0, y * 2.0, s) > 0.5 ? H(0xbd9c6a) : CLIFF;
#endif
#ifdef CEMITERIO
		t = vn(x * 2.6, y * 0.8, s) > 0.5 ? H(0x453e4b) : CLIFF;
#endif
#ifdef LAVA
		t = vn(x * 2.5, y * 0.6, s) > 0.5 ? H(0x38292a) : CLIFF;
		if (u < 0.22) {
			t = mix(t, H(0xff7a22), 0.55);
			e = 0.3;
		}
#endif
		q = mix(q, t, ss(0.0, px * 1.4, f));
		if (f < 0.09) {
			q = mix(q, INK, 0.55);
		}
	}
#ifndef PANTANO
	else if (f > -0.35) {
		q = mix(q, INK, 0.2 * ss(-0.35, 0.0, f));
	}
#endif
	if (d > -px * 1.2) {
		q = mix(q, INK, ss(-px * 1.2, 0.0, d));
	}
	return q;
}

// ---------- beside the road ----------
vec3 land_ground(float x, float y, float d, float wob, float mid, float big, float px, int s, inout float e) {
	vec3 v;
	vec3 q = mix(HIGH, HIGH2, ss(0.5 - px * 0.4, 0.5 + px * 0.4, big));
	q = mix(q, HIGH3, ss(0.6 - px * 0.5, 0.6 + px * 0.5, mid) * 0.8);
	bool water = false;
	float fld = 0.0;
	float rl = 9.0;
	float hot = 0.0;
#ifdef CAMPOS
	for (int i = 0; i < field_n; i++) {
		vec4 F = fields[i];
		vec2 a = vec2(cos(field_a), sin(field_a));
		float u = (x - F.x) * a.x + (y - F.y) * a.y;
		float w = -(x - F.x) * a.y + (y - F.y) * a.x;
		float m = min(F.z - abs(u), F.w - abs(w)) + (vn(x * 3.0, y * 3.0, s) - 0.5) * 0.2;
		if (m > 0.0 && d > 0.8) {
			float r = fract(w * 1.9);
			q = r < 0.3 ? H(0xa97f36) : (r < 0.55 ? H(0xc99d47) : H(0xdcb55b));
			if (vn(x * 7.0, y * 7.0, s) > 0.72) {
				q = mix(q, H(0xf0d283), 0.7);
			}
			if (m < 0.1) {
				q = INK;
			}
			fld = r < 0.45 ? 1.0 : 0.01;
		}
	}
#endif
#ifdef FLORESTA
	v = vor(x * 2.2, y * 2.2, s + 6);
	if (v.z > 0.72 && v.x < 0.25) {
		q = mix(q, pick3(v.z * 991.0, H(0x8a5a30), H(0x55702f), H(0xa07a38)), 0.65);
	}
#endif
#ifdef DESERTO
	float du = y + x * 0.28 + sin(x * 0.42 + big * 7.0) * 0.9 + big * 3.0;
	float dr = fract(du * 0.62);
	q = mix(mix(HIGH3, HIGH, ss(0.0, 0.35, dr)), HIGH2, ss(0.55, 0.97, dr));
	if (dr > 0.965) {
		q = mix(q, H(0xa37d49), 0.7);
	}
	if (sin(du * 15.0 + sin(x * 1.7) * 0.8) > 0.8 && dr > 0.25 && dr < 0.8 && mid > 0.45) {
		q = mix(q, H(0xb8935a), 0.35);
	}
#endif
	if (sky == 4) {
		v = vor(x * 2.0, y * 2.0, s + 17);
		if (v.z > 0.3 && v.x < 0.33) {
			q = mix(q, pick3(v.z * 991.0, H(0xc96f2b), H(0xd99c38), H(0xa94827)), 0.85);
		}
	}
#ifdef MONTANHA
	{   // terraces of rock with a face to the lower right, grass on the flat, a stream in a gorge
		float n = fbm(x * 0.17, y * 0.17, s + 31) * 7.5 + 0.6;
		float n2 = fbm((x - 0.3) * 0.17, (y - 0.55) * 0.17, s + 31) * 7.5 + 0.6;
		float fl = floor(n);
		float f2 = floor(n2);
		float fr = n - fl;
		int i = clamp(int(fl) - 2, 0, 5);
		q = i == 0 ? H(0x74797e) : (i == 1 ? H(0x7f8488) : (i == 2 ? H(0x8b9092) : (i == 3 ? H(0x979b9b) : (i == 4 ? H(0xa5a8a4) : H(0xb1b3ad)))));
		if (mid > 0.57) {
			q = mix(q, H(0x7f8f63), 0.9);
		} else if (mid > 0.555) {
			q = mix(q, H(0x5f6b4c), 0.8);
		}
		if (f2 > fl) {
			q = vn(x * 2.8, y * 0.6, s) > 0.5 ? H(0x64676a) : H(0x4f5256);
		}
		if (fr < 0.05 || (f2 > fl && fbm((x - 0.27) * 0.17, (y - 0.5) * 0.17, s + 31) * 7.5 + 0.6 < f2)) {
			q = mix(q, INK, 0.75);
		} else if (fr < 0.16) {
			q = mix(q, H(0xc3c5bf), 0.45);
		}
		float ry = abs(y - stream(x)) - 1.05 - (vn(x * 1.3, y * 0.4, s) - 0.5) * 0.5;
		if (ry < 0.42) {
			q = ry > 0.3 ? INK : (vn(x * 2.5, y * 0.5, s) > 0.5 ? H(0x5f6265) : H(0x4c4f52));
			if (ry < 0.04) {
				q = INK;
			}
			if (ry < 0.0) {
				water = true;
				q = H(0x4f8ba0);
				if (sin((y + sin(x * 1.1) * 0.35 + mid) * 8.0 + x * 0.6) > 0.72) {
					q = H(0x8fc0cc);
				}
				if (ry > -0.14) {
					q = H(0xd9ebee);
				}
			}
		}
	}
#endif
#ifdef RUINAS
	{   // slabs of old floors in the grass
		int ro = int(floor(y / 1.5));
		float u = x / 1.9 + ((ro & 1) == 1 ? 0.5 : 0.0);
		float id = h2(int(floor(u)), ro, s + 3);
		float w = y / 1.5 - float(ro);
		float g2 = min(min(w, 1.0 - w) * 1.5, min(fract(u), 1.0 - fract(u)) * 1.9) + (vn(x * 4.0, y * 4.0, s) - 0.5) * 0.12;
		if (big + id * 0.42 > 0.79 && g2 > 0.05) {
			q = g2 < 0.12 ? mix(q, INK, 0.6) : (id > 0.7 ? H(0xb9b096) : (id > 0.35 ? H(0xaca388) : H(0x9d947b)));
			if (mid > 0.6) {
				q = mix(q, H(0x7f9150), 0.6);
			}
		}
	}
#endif
#ifdef CEMITERIO
	v = vor(x * 0.8, y * 0.9, s + 6);
	if (v.y < 0.035 && v.z > 0.55) {
		q = mix(q, INK, 0.5);
	}
	if (mid > 0.62) {
		q = mix(q, H(0x6b7355), 0.55);
	}
#endif
#ifdef PRAIA
	{   // sand near the road, the sea farther out, foam along the shore
		float e2 = d - wob - 1.75 - big * 2.6 - (17.0 - abs(x - 17.0)) * 0.03;
		for (int i = 0; i < clear_n; i++) {
			e2 = min(e2, distance(clears[i], vec2(x, y)) - 2.3 + (mid - 0.5));
		}
		for (int i = 0; i < land_n; i++) {
			e2 = min(e2, distance(land[i].xy, vec2(x, y)) - land[i].z + (mid - 0.5) * 1.4);
		}
		e2 = min(e2, (BASE - 1.7 - y) * 0.8 + (mid - 0.5) * 3.0);
		if (sin((y + x * 0.35 + mid * 3.0) * 4.4) > 0.9 && e2 < -0.7) {
			q = mix(q, HIGH2, 0.9);
		}
		if (e2 > -0.62) {
			q = H(0xcfb685);
		}
		if (e2 > 0.0) {
			water = true;
			q = e2 > 2.1 ? H(0x3f93a6) : (e2 > 0.95 ? H(0x55abb6) : H(0x7cc6c5));
			if (e2 > 0.5 && sin((e2 + (mid - 0.5) * 0.9) * 4.6) > 0.93) {
				q = mix(q, H(0xe8f6f3), 0.8);
			}
			if (e2 > 1.6 && sin((y + sin(x * 0.9) * 0.4) * 4.5) > 0.965) {
				q = mix(q, H(0xa9dcdc), 0.7);
			}
		}
		if (abs(e2 - 0.08) < 0.16) {
			q = H(0xfbfdf9);
		}
		if (abs(e2 + 0.12) < 0.05) {
			q = mix(q, INK, 0.45);
		}
	}
#endif
#ifdef PANTANO
	{   // water with mud islands
		float isl = fbm(x * 0.3, y * 0.3, s + 21) - 0.545;
		for (int i = 0; i < clear_n; i++) {
			isl = max(isl, (1.9 - distance(clears[i], vec2(x, y)) + (mid - 0.5) * 1.2) * 0.12);
		}
		isl = max(isl, BASE - y < 1.3 ? 0.2 : -1.0);
		float bank = road(x - 0.12, y - DROP) + wob;
		water = true;
		if (isl > 0.0) {
			water = false;
			q = mix(H(0x5f7146), H(0x6e8351), ss(0.6 - px, 0.6 + px, mid));
			if (isl < 0.018) {
				q = H(0x6b5a3d);
			}
			if (isl < 0.004) {
				q = INK;
			}
		} else {
			if (sin((fbm(x * 0.35, y * 0.55, s + 22) * 9.0 + y * 0.5) * 5.0) > 0.965) {
				q = mix(q, H(0x86a58a), 0.55);
			}
			if (isl > -0.03) {
				q = mix(q, H(0x33483c), 0.55);
			}
			v = vor(x * 3.1, y * 3.1, s + 23);
			if (big > 0.56 && v.x < 0.42 && v.z > 0.25) {
				q = mix(q, H(0x7f9f4c), 0.85);   // duckweed
			}
			if (d < 0.5) {
				q = mix(q, H(0x33483c), 0.45);
			}
		}
		if (bank < 0.0 || d < 0.13) {
			water = false;
			if (bank < 0.0) {
				q = vn(x * 3.0, y * 0.7, s) > 0.5 ? H(0x5d4a30) : CLIFF;
			}
			if (d < 0.12 || (bank > -0.09 && bank <= 0.0)) {
				q = INK;
			}
		}
	}
#endif
#ifdef LAVA
	{   // the lava follows the noise; the cracks between the plates carry its heat
		float n = fbm(x * 0.13 + 2.0, y * 0.13, s + 31);
		float r2 = abs(n - 0.5) * 17.0 / 1.6 - 0.42 - (fbm(x * 0.8, y * 0.8, s + 32) - 0.5) * 0.5;
		for (int i = 0; i < clear_n; i++) {
			r2 = max(r2, 2.1 - distance(clears[i], vec2(x, y)));
		}
		r2 = max(r2, 1.15 - d);
		v = vor(x * 0.52 + mid * 0.5, y * 0.62, s + 33);
		q = v.z > 0.66 ? HIGH3 : (v.z > 0.33 ? HIGH : HIGH2);
		q = mix(q, HIGH2, ss(0.55, 0.56, mid) * 0.45);
		if (v.y > 0.05 && v.y < 0.11) {
			q = mix(q, H(0x6d6160), 0.55);
		}
		hot = ss(1.35, 0.1, r2);
		float cw = 0.03 + 0.05 * hot;
		if (v.y < cw) {
			float t = hot * hot;
			q = mix(INK, mix(H(0xb5331a), H(0xffb648), ss(cw * 0.8, 0.0, v.y) * t), ss(0.05, 0.35, t));
			e = t;
		} else if (hot > 0.5) {
			q = mix(q, H(0x8a3b22), (hot - 0.5) * 0.5);
		}
		if (r2 < 0.16) {
			q = INK;
			e = 0.0;
		}
		if (r2 < 0.0) {
			float fl = fbm(x * 0.55 + n * 6.0, y * 0.55 - n * 6.0, s + 34);
			q = r2 > -0.12 ? H(0xc23c17) : mix(H(0xf4661d), H(0xffb03d), ss(0.44, 0.46, fl));
			if (fl > 0.6 && r2 < -0.2) {
				q = H(0xffdf7c);
			}
			e = 1.0;
			v = vor(x * 1.5, y * 1.7, s + 35);
			if (v.z > 0.72 && v.y > 0.22 && r2 < -0.12) {
				q = mix(H(0x3a2a2a), H(0x7a2c1a), ss(0.34, 0.22, v.y));
				e = 0.0;
			}
		}
	}
#endif
#if defined(MONTANHA) || defined(LAVA)
	if (relief_n > 0) {   // mountains and volcanoes in flat steps with ink lines, no shading (Wesley, 2026-12-28)
		float fade = ss(0.25, 2.2, d);
#ifdef MONTANHA
		fade *= ss(1.5, 2.6, abs(y - stream(x)));
#endif
		float low = (1.0 - fade) * 1.2;
		float h = height(x, y, s) - low;
		if (h > 0.1) {
			int n = step_of(h);
			int up = step_of(height(x - 0.42, y - 0.26, s) - low);
#ifdef LAVA
			q = n == 0 ? H(0x463c3f) : (n == 1 ? H(0x544a4c) : (n == 2 ? H(0x63585a) : H(0x706567)));
			vec3 face = H(0x352c2f);
			float line = 0.8;
#else
			q = n == 0 ? H(0x878d90) : (n == 1 ? H(0x9a9f9f) : (n == 2 ? H(0xeef3f6) : H(0xfbfdfd)));
			vec3 face = n > 1 || (up > 1 && n == 1) ? H(0xbccbd7) : H(0x686e73);
			float line = n > 1 ? 0.45 : 0.8;
#endif
			if (up > n) {
				q = face;
			}
			bool edge = step_of(height(x - 0.05, y, s) - low) != n || step_of(height(x + 0.05, y, s) - low) != n
				|| step_of(height(x, y - 0.05, s) - low) != n || step_of(height(x, y + 0.05, s) - low) != n;
			if (edge) {
				q = mix(q, INK, line);
			}
			rl = edge ? -9.0 : (n > 1 ? 0.9 : (up > n ? -0.3 : 0.3));
#ifdef LAVA
			e = 0.0;
			hot = 0.0;
			for (int i = 0; i < relief_n; i++) {   // the crater and three streams running down
				vec2 c = vec2(x, y) - relief[i].xy;
				float D0 = length(c);
				float r = relief[i].z;
				float cr = D0 - r * 0.24 - (vn(x * 1.6, y * 1.6, s + 53) - 0.5) * 0.35;
				float st = 9.0;
				float an = atan(c.y, c.x) + (vn(x * 0.8, y * 0.8, s + 54) - 0.5) * 0.9;
				if (D0 < r) {
					for (int k = 0; k < 3; k++) {
						float z = k == 0 ? 0.5 : (k == 1 ? 2.6 : 4.4);
						st = min(st, abs(mod(an - z - relief[i].x + PI, TAU) - PI) * D0 - 0.2);
					}
				}
				float m = min(cr, st);
				if (m < 0.14 && D0 < r * 1.3) {
					q = INK;
					if (m < 0.0) {
						q = m > -0.1 ? H(0xd9481a) : (cr < -0.45 ? H(0xffdf7c) : H(0xff9a30));
						e = 1.0;
					}
				}
			}
#endif
		}
	}
#endif
#ifdef DESERTO
	for (int i = 0; i < relief_n; i++) {   // table mountains: layers of rock around a flat top
		vec4 p = relief[i];
		if (distance(p.xy, vec2(x, y)) > p.z * 2.0 + 1.0) {
			continue;
		}
		float m = table(x, y, p, s);
		if (m > 0.0) {
			float L = (table(x + 0.15, y, p, s) - table(x - 0.15, y, p, s)) * 0.86 + (table(x, y + 0.15, p, s) - table(x, y - 0.15, p, s)) * 0.51;
			float u = m / (L > 0.0 ? 0.62 : 1.25);
			if (u < 1.0) {
				int st = min(4, int(floor(u * 4.0 + vn(x * 0.9, y * 0.9, s + 63) * 0.5)));
				if (L > 0.0) {
					q = st == 0 ? H(0xc98a58) : (st == 1 ? H(0xdba06a) : (st == 2 ? H(0xc07d4c) : (st == 3 ? H(0xe0ab76) : H(0xd59a64))));
				} else {
					q = st == 0 ? H(0x7c472a) : (st == 1 ? H(0x935735) : (st == 2 ? H(0x7f4a2c) : (st == 3 ? H(0x9c603b) : H(0x88502f))));
				}
			} else {
				q = mix(H(0xdba673), H(0xcf9660), ss(0.5 - px, 0.5 + px, mid));
				if (vor(x * 0.8, y * 0.9, s + 64).y < 0.045) {
					q = mix(q, H(0x7c4a2b), 0.55);
				}
			}
			if (abs(u - 1.0) < 0.05) {
				q = mix(q, INK, 0.8);
			}
			if (m < 0.11) {
				q = INK;
			}
		} else if (d > 0.2 && table(x - 0.75, y - 0.45, p, s) > 0.0) {
			q = mix(q, INK, 0.26);
		}
	}
#endif
#if defined(CAMPOS) || defined(DESERTO)
	if (pond_n > 0) {
		float pd = 99.0;
		for (int i = 0; i < pond_n; i++) {
			pd = min(pd, length(vec2((x - ponds[i].x) / ponds[i].w, y - ponds[i].y)) - ponds[i].z);
		}
		pd += (fbm(x * 0.5, y * 0.5, s + 40) - 0.5) * 1.0;
		if (pd < 0.45 && d > 0.5) {
#ifdef DESERTO
			q = pd > 0.0 ? H(0x8fa052) : (pd < -0.55 ? H(0x3c8c90) : H(0x4fa3a0));
#else
			q = pd > 0.0 ? H(0xa2925f) : (pd < -0.55 ? H(0x4b8199) : H(0x5b93a8));
#endif
			if (pd < -0.3 && sin((y + mid * 1.5) * 7.0) > 0.93) {
				q = mix(q, H(0xcfe6ea), 0.6);
			}
			if (abs(pd) < 0.055) {
				q = INK;
			}
			water = pd < 0.0;
		}
	}
#endif
	if (!water && d > 0.3) {
		for (int i = 0; i < clear_n; i++) {   // trodden earth where a tower may stand
			float u = distance(clears[i], vec2(x, y)) - 1.95;
			if (u < 0.65) {
				u -= (fbm(x * 0.9, y * 0.9, s + 71) - 0.5) * 1.3;
			}
			if (u < 0.0) {
				v = vor(x * 2.4, y * 2.4, s + 72);
#if defined(FLORESTA) || defined(PANTANO)
				float k = 0.8;
#else
				float k = 0.5;
#endif
				q = mix(q, v.z > 0.8 && v.x < 0.2 ? mix(FLOOR2, INK, 0.25) : mix(FLOOR, FLOOR2, ss(0.5, 0.52, mid)), k * ss(0.0, -0.22, u));
				e = 0.0;
			}
		}
	}
	if (sky == 1) {
		q = mix(q, INK, e > 0.3 ? 0.0 : 0.2);
#ifndef LAVA
		if (!water && d > 0.7 && fld == 0.0) {
			float m = fbm(x * 0.5 + 9.0, y * 0.75, s + 13);
			if (m > 0.67) {
				q = m < 0.68 ? mix(q, INK, 0.4) : H(0x8399a3);
			}
		}
#endif
	} else if (sky == 2 || sky == 3) {
		bool ash = sky == 3;
		vec3 W1 = ash ? H(0xa7a2a4) : H(0xeef3f7);
		vec3 W2 = ash ? H(0x918c8f) : H(0xd8e3ec);
		float m = fbm(x * 0.34, y * 0.34, s + 14);
		if (water && !inked(q)) {
			q = mix(H(0xa8cbdb), H(0xc4dfea), ss(0.5, 0.51, mid));   // ice
			if (vor(x * 0.7, y * 0.8, s + 15).y < 0.025) {
				q = mix(q, W1, 0.8);
			}
			if (m > 0.52) {
				q = mix(q, W2, 0.85);
			}
		} else {
			float corn = fld > 0.0 ? 0.2 : 0.0;  // loose patches over the corn, not stripes
			float t = ss((ash ? 0.47 : 0.30) + corn, (ash ? 0.49 : 0.32) + corn, m + ss(0.05, 0.5, d) * 0.06 - hot * 0.5);
			if (e > 0.05) {
				t = 0.0;
			}
			vec3 wcol = mix(mix(W2, W1, ss(0.47, 0.49, big)), H(0xc6d5e1), ss(0.62, 0.63, mid) * 0.7);
			if (!inked(q)) {
				q = mix(q, wcol, t * 0.95);
			}
			if (rl < 9.0 && t > 0.1) {
				q = mix(q, ash ? H(0x4b4448) : H(0x7f97ad), rl < -5.0 ? 0.95 : (rl < -0.55 ? 0.62 : (rl < 0.0 ? 0.5 : (rl < 0.65 ? 0.1 : 0.0))));
			}
		}
	}
	// ink along the road, broken up by grass in the green places
#ifndef PANTANO
#if defined(FLORESTA) || defined(CAMPOS) || defined(PRAIA)
	float ow = 0.07 + 0.055 * vn(x * 5.0, y * 5.0, s);
#else
	float ow = 0.12;   // as thick as the outline of the towers (Wesley, 2026-12-29)
#endif
	if (d < ow) {
		q = INK;
	} else if (sky == 2) {
		if (d < ow + 0.3) {
			q = H(0xeef3f7);
		}
	}
#ifdef DESERTO
	else if (d < ow + 0.28) {
		q = mix(q, HIGH3, 0.8);
	}
#endif
#ifdef CAMPOS
	else if (d < ow + 0.25 + 0.3 * vn(x * 4.0, y * 4.0, s + 3)) {
		q = mix(q, HIGH3, 0.75);
	}
#endif
#endif
	return q;
}

void fragment() {
	int s = seed * 100;
	float x = pos.x;
	float y = pos.y;
	float px = 1.3 / sc;
	float wob = (fbm(x * 0.75, y * 0.75, s + 1) - 0.5) * EDGE * 1.5 + (vn(x * 3.2, y * 3.2, s + 2) - 0.5) * EDGE * 0.22;
	float d = road(x, y) + wob;
	float big = fbm(x * 0.23, y * 0.23, s + 3);
	float mid = fbm(x * 0.62, y * 0.62, s + 4);
	float e = 0.0;
	vec3 q = d < 0.0 ? road_ground(x, y, d, wob, mid, big, px, s, e) : land_ground(x, y, d, wob, mid, big, px, s, e);
	COLOR = vec4(q, e);
}
