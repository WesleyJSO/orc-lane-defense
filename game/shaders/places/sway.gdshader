shader_type canvas_item;
// Trees and plants in the wind, moved by the graphics chip: COLOR.r = how much the thing sways (of 2), COLOR.gb =
// where in the two waves it is. Crabs (COLOR.a < 1) walk instead: 1 - a = how far to each side (S), b = the way
// they walk (of TAU), g = where in the walk they are.
uniform float wind = 1.0;
uniform float sc = 20.0;

// a walk from 0 to 1 in four little steps
float steps(float a, float b, float u) {
	float x = clamp((u - a) / (b - a), 0.0, 1.0) * 4.0;
	return min(1.0, (floor(x) + smoothstep(0.0, 0.75, fract(x))) / 4.0);
}

void vertex() {
	if (COLOR.a < 0.995) {
		float u = fract(TIME * (0.1 + 0.03 * COLOR.b) + COLOR.g);   // to one side, wait, on, wait, back, wait
		float at = steps(0.06, 0.18, u) + steps(0.34, 0.46, u) - 2.0 * steps(0.62, 0.84, u) - 1.0;
		bool goes = (u > 0.06 && u < 0.18) || (u > 0.34 && u < 0.46) || (u > 0.62 && u < 0.84);
		vec2 way = vec2(cos(COLOR.b * TAU), sin(COLOR.b * TAU));
		VERTEX += (way * at * (1.0 - COLOR.a) + vec2(-way.y, way.x) * (goes ? 0.035 * sin(TIME * 26.0) : 0.0)) * sc;
	} else {
		float sway = COLOR.r * 2.0 * wind;
		float a = COLOR.g * TAU;
		float b = COLOR.b * TAU;
		float f = sin(TIME * 1.5 + a) * 0.6 + sin(TIME * 2.7 + b) * 0.4;
		VERTEX += vec2(0.07, 0.03) * f * sway * sc;
	}
	COLOR = vec4(1.0);
}
