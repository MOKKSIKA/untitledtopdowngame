shader_type canvas_item;
render_mode unshaded; // the ground it repaints already has the color of the night
// Darkens the ground under a shadow: towards red on warm colors, towards blue on cold ones.
// It repaints the ground instead of covering it, so overlapping shadows do not get darker.

uniform sampler2D ground : hint_screen_texture, filter_nearest;
uniform vec3 warm : source_color = vec3(0.78, 0.68, 0.54);
uniform vec3 cold : source_color = vec3(0.45, 0.55, 0.80);

void fragment() {
	vec3 color = texture(ground, SCREEN_UV).rgb;
	float warmth = smoothstep(-0.06, 0.06, color.r - color.b);
	COLOR = vec4(color * mix(cold, warm, warmth), 1.0);
}
