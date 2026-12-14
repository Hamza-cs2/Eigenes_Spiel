shader_type canvas_item;
// Rounded vignette: darkens the screen edges with a rounded-rectangle falloff. Replace freely.

uniform float strength : hint_range(0.0, 1.0) = 0.45; // alpha at the very corner
uniform float inner : hint_range(0.0, 1.0) = 0.55;    // where the darkening starts (0 = center, 1 = edge)
uniform float roundness : hint_range(1.0, 8.0) = 3.0; // 2 = ellipse, higher = squarer with rounded corners
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.02, 1.0);

void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;                 // 0 center .. 1 edge
	float r = pow(pow(d.x, roundness) + pow(d.y, roundness), 1.0 / roundness);
	float a = smoothstep(inner, 1.25, r) * strength;
	COLOR = vec4(tint.rgb, a);
}
