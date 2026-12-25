shader_type canvas_item;
// Darkness over the map, with holes where the lights are (light = small texture, 1 S per 0.5 px).
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec4 dark : source_color;
uniform vec2 light_origin;
uniform vec2 light_size;
varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	COLOR = vec4(dark.rgb, dark.a * (1.0 - texture(light, (pos - light_origin) / light_size).r));
}
