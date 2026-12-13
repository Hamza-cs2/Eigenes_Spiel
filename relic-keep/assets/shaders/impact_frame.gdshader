shader_type canvas_item;
// Juice: impact frame. Turns the screen into hard black/white silhouettes for 1-3 frames on big hits.
// invert = 1 swaps black and white (alternate frames). Replace freely.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float threshold = 0.32;
uniform float invert = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float v = step(threshold, l);
	v = mix(v, 1.0 - v, invert);
	COLOR = vec4(vec3(v), 1.0);
}
