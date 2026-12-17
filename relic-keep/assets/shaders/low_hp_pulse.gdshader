shader_type canvas_item;
// Low-HP warning: red glow creeping in from the screen edges. `alpha` is driven by low_hp_pulse.gd. Replace freely.

uniform float alpha : hint_range(0.0, 1.0) = 0.0;
uniform float inner : hint_range(0.0, 1.0) = 0.35;
uniform float roundness : hint_range(1.0, 8.0) = 2.5;
uniform vec4 tint : source_color = vec4(0.75, 0.02, 0.04, 1.0);

void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float r = pow(pow(d.x, roundness) + pow(d.y, roundness), 1.0 / roundness);
	COLOR = vec4(tint.rgb, smoothstep(inner, 1.2, r) * alpha);
}
