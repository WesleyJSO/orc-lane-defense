shader_type canvas_item;
// Big letters with a colour from top to bottom (result_band.gd).
uniform vec4 top : source_color;
uniform vec4 bottom : source_color;
uniform float from_y = 0.0;
uniform float to_y = 100.0;
varying float y;

void vertex() {
	y = VERTEX.y;
}

void fragment() {
	COLOR.rgb = mix(top.rgb, bottom.rgb, smoothstep(from_y, to_y, y));
}
