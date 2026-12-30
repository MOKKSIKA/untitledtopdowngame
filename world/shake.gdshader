shader_type canvas_item;
// Leans a plant sideways while its roots stay in place.

uniform float bend = 0.0; // pixels at the top
uniform float middle = 0.0; // the sprite's middle in the texture, in pixels: tells its top corners from its bottom ones

void vertex() {
	if (UV.y < middle * TEXTURE_PIXEL_SIZE.y) {
		VERTEX.x += bend;
	}
}
