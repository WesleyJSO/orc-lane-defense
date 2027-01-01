shader_type canvas_item;
// Text that swells a little and back, by the clock (the golden xN of glow.gd).
uniform vec2 mid = vec2(0.0);

void vertex() {
	VERTEX = mid + (VERTEX - mid) * (1.0 + 0.05 * sin(TIME * 4.2));
}
