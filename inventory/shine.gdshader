shader_type canvas_item;
// A soft glint that runs over the golden edge of the selected slot now and then.

const float SCALE = 4.0; // like in inventory_screen.gd
const float PAUSE = 3.5; // seconds from one glint to the next
const float RUN = 0.9; // seconds it takes
const float START = -6.0; // x + y in the picture
const float END = 52.0;

void fragment() {
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE / SCALE); // whole pixels of the picture, so it looks drawn
	float glint = mix(START, END, mod(TIME, PAUSE) / RUN);
	float strength = 1.0 - smoothstep(2.0, 6.0, abs(pixel.x + pixel.y - glint));
	if (COLOR.r > 0.5) { // the gold only
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.98, 0.88), strength * 0.85);
	}
}
