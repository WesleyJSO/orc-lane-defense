shader_type canvas_item;
// A picture that lights up until it is all white (star_party.gd).
uniform float k = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.98, 0.9), k);
}
