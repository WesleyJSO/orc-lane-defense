shader_type canvas_item;
// Shows the picture of PlaceGround: its alpha says how much a spot glows, not how clear it is.

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb, 1.0);
}
