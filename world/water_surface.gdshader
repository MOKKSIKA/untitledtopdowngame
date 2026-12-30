shader_type canvas_item;
// Draws the moving water inside the shape of a water tile, so the shore gets a rounded edge.

uniform sampler2D ocean : filter_nearest; // 8 frames of 16x16 side by side
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
uniform float frames_per_second = 5.0;

varying highp vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	ivec2 pixel = ivec2(mod(floor(world_position), 16.0));
	pixel.x += int(mod(TIME * frames_per_second, 8.0)) * 16;
	vec4 water = texelFetch(ocean, pixel, 0);
	COLOR = vec4(water.rgb, water.a * opacity * step(0.01, COLOR.a));
}
