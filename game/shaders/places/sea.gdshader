shader_type canvas_item;
// Shows the picture of a beach and moves its sea (Wesley, 2026-12-29): waves run up the sand and back with their foam,
// crests roll in and the open water glitters. ALPHA of the picture = distance to the shore, more in the water (SHORE in
// ground.gdshaderinc); 0 = dry land, which costs nothing.
uniform vec2 span = vec2(36.0, 48.0);   // size of the picture (S)
uniform vec2 from = vec2(0.0);          // its corner (S)
uniform float px = 0.05;                // one pixel (S)
uniform float dim = 0.0;                // the rain makes it darker

const vec3 INK = vec3(0.051, 0.059, 0.071);
const vec3 WET = vec3(0.757, 0.659, 0.471);
const vec3 SHOAL = vec3(0.486, 0.776, 0.773);
const vec3 MIDDLE = vec3(0.333, 0.671, 0.714);
const vec3 DEEP = vec3(0.247, 0.576, 0.651);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.03) {
		vec2 p = from + UV * span;
		float e = c.a * 5.0 - 1.2;          // S from the shore
		float bend = sin(p.x * 1.9 + sin(p.y * 1.3) * 1.4) * 0.5 + sin(p.y * 2.3 + p.x * 0.7) * 0.5;   // -1 to 1
		float a = TIME * 1.15 + sin(p.x * 0.31 + p.y * 0.23) * 1.5;
		float wave = 0.36 + 0.29 * sin(a) + 0.08 * sin(a * 2.0 + 0.8) + 0.05 * bend;   // where the water ends now: never past -0.06, so that no puddle comes out of dry sand
		float in_sea = smoothstep(wave - px, wave + px, e);
		// sand the wave has just left
		vec3 q = mix(c.rgb, mix(WET, INK, dim), smoothstep(-0.12, -0.12 + px, e + 0.04 * bend));
		vec3 w = mix(SHOAL, MIDDLE, smoothstep(0.0, px, e - 0.95 - wave * 0.6 - 0.08 * bend));
		w = mix(w, DEEP, smoothstep(0.0, px, e - 2.1 - wave * 0.3 - 0.12 * bend));
		// swell: lighter patches that wander over the deep water
		float swell = sin(p.x * 0.55 + sin(p.y * 0.5 + TIME * 0.2) * 1.6 - TIME * 0.35) + sin(p.y * 1.1 + sin(p.x * 0.45) * 1.5 + TIME * 0.5);
		w = mix(w, MIDDLE, 0.38 * smoothstep(0.55, 0.55 + px * 2.0, swell) * smoothstep(2.2, 2.4, e));
		// crests that roll in, in pieces
		float roll = sin((e + bend * 0.16) * 3.3 + TIME * 1.0);
		float piece = smoothstep(-0.55, -0.25, sin(p.x * 0.9 + sin(p.y * 0.8) * 1.7 + p.y * 0.5 + TIME * 0.12));
		w = mix(w, vec3(0.91, 0.965, 0.953), 0.75 * smoothstep(0.93, 0.955, roll) * piece * smoothstep(0.45, 0.8, e) * (1.0 - smoothstep(2.6, 3.3, e)));
		// short lights on the open water
		float line = sin((p.y + sin(p.x * 0.9 + TIME * 0.35) * 0.35) * 4.5 + TIME * 0.45);
		float dash = sin(p.x * 2.1 - TIME * 0.55 + floor(p.y * 0.716) * 2.4);
		w = mix(w, vec3(0.663, 0.863, 0.863), 0.7 * smoothstep(0.93, 0.955, line) * smoothstep(-0.1, 0.15, dash) * smoothstep(1.5, 1.8, e));
		// foam at the edge
		float foam = abs(e - wave - 0.09);
		w = mix(w, vec3(0.984, 0.992, 0.976), 1.0 - smoothstep(0.13 + 0.05 * bend, 0.13 + 0.05 * bend + px, foam));
		q = mix(q, mix(w, INK, dim), in_sea);
		// its thin dark line on the sand
		q = mix(q, INK, 0.42 * (1.0 - smoothstep(0.03, 0.03 + px, abs(e - wave + 0.04))) * (1.0 - in_sea));
		c.rgb = q;
	}
	COLOR = vec4(c.rgb, 1.0);
}
