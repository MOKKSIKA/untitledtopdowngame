shader_type canvas_item;
// The picture of the map has the ground code + 1 of each tile, this gives them their colors.

uniform sampler2D colors : filter_nearest;

void fragment() {
	// Zoomed out, several tiles share a pixel of the screen: then it gets the color between them.
	vec2 part = fwidth(UV) * 0.25;
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 place = UV + part * vec2(float(i % 2) * 2.0 - 1.0, float(i / 2) * 2.0 - 1.0);
		sum += texelFetch(colors, ivec2(int(texture(TEXTURE, place).r * 255.0 + 0.5), 0), 0);
	}
	COLOR = sum / 4.0;
}
