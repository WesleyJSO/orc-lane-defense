shader_type canvas_item;
// Trees and plants in the wind, moved by the graphics chip: COLOR.r = how much the thing sways (of 2), COLOR.gb =
// where in the two waves it is.
uniform float wind = 1.0;
uniform float sc = 20.0;

void vertex() {
	float sway = COLOR.r * 2.0 * wind;
	float a = COLOR.g * TAU;
	float b = COLOR.b * TAU;
	float f = sin(TIME * 1.5 + a) * 0.6 + sin(TIME * 2.7 + b) * 0.4;
	VERTEX += vec2(0.07, 0.03) * f * sway * sc;
	COLOR = vec4(1.0);
}
