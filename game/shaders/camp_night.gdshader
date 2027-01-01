shader_type canvas_item;
// Horde Night: darkness with round holes that move every frame (bonfire, torches). spots = x, y, radius in px.
uniform vec4 dark : source_color;
uniform vec4 warm : source_color = vec4(0.62, 0.27, 0.05, 0.13); // firelight, stronger towards its edge
uniform vec3 spots[16];
uniform int count = 0;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	float lit = 0.0;
	float near = 2.0; // 0 at a fire, 1 at the edge of its light
	for (int i = 0; i < count; i++) {
		float d = distance(pos, spots[i].xy) / max(spots[i].z, 1.0);
		near = min(near, d);
		lit = max(lit, 1.0 - smoothstep(0.78, 1.08, d));
	}
	vec4 fire = vec4(warm.rgb, warm.a * mix(0.35, 1.0, smoothstep(0.1, 0.8, near)));
	COLOR = mix(dark, fire, lit);
}
