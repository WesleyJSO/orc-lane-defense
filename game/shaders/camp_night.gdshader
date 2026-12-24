shader_type canvas_item;
// Horde Night: darkness with round holes that move every frame (bonfire, torches). spots = x, y, radius in px.
uniform vec4 dark : source_color;
uniform vec3 spots[16];
uniform int count = 0;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	float lit = 0.0;
	for (int i = 0; i < count; i++) {
		lit = max(lit, 1.0 - smoothstep(0.78, 1.08, distance(pos, spots[i].xy) / max(spots[i].z, 1.0)));
	}
	COLOR = vec4(dark.rgb, dark.a * (1.0 - lit));
}
