shader_type canvas_item;
render_mode blend_disabled;
// Small blurred picture of what glows on the ground (its alpha), drawn once per map by PlaceGround.

void fragment() {
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int i = -4; i <= 4; i++) {
		for (int j = -4; j <= 4; j++) {
			float w = exp(-float(i * i + j * j) / 9.0);
			vec4 c = texture(TEXTURE, UV + vec2(float(i), float(j)) * TEXTURE_PIXEL_SIZE * 7.0);
			sum += c.rgb * c.a * w;
			all += w;
		}
	}
	COLOR = vec4(sum / all, 1.0);
}
