shader_type canvas_item;
// An icon or a number that swells and takes some light when something lands in it (counters.gd).
// In a shader, so a container that lays its children out again does not undo it.
uniform vec2 mid = vec2(0.0);
uniform float k = 0.0;      // 0..1
uniform vec4 light : source_color = vec4(1.0);

void vertex() {
	VERTEX = mid + (VERTEX - mid) * (1.0 + 0.3 * k);
}

void fragment() {
	float bright = max(COLOR.r, max(COLOR.g, COLOR.b));   // the dark outline stays dark
	COLOR.rgb = mix(COLOR.rgb, light.rgb, 0.55 * k * bright);
}
