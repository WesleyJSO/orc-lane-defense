shader_type canvas_item;
render_mode blend_add;
// The light of the lava over units and darkness: TEXTURE = the blurred heat, ground = the sharp picture (by night).
uniform sampler2D ground : filter_linear, repeat_disable;
uniform float soft = 0.42;
uniform float sharp = 0.0;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb * soft * (0.9 + 0.1 * sin(TIME * 1.8));
	if (sharp > 0.0) {
		vec4 g = texture(ground, UV);
		c += g.rgb * g.a * sharp;
	}
	COLOR = vec4(c, 1.0);
}
