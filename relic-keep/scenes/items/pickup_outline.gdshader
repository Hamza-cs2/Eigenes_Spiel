shader_type canvas_item;
// G3: 1 px coloured outline around a sprite's opaque pixels (rarity colour on world pickups).
// The quad is grown by `width` texels on each side so the outline fits outside the icon.

uniform vec4 outline_color : source_color = vec4(1.0);
uniform float width = 1.0;

varying vec4 vertex_color;

void vertex() {
	vertex_color = COLOR;
	vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 grow = (tex_size + 2.0 * width) / tex_size;
	VERTEX *= grow;
	UV = (UV - 0.5) * grow + 0.5;
}

// Alpha of the texture at uv, 0 outside the texture (the grown border).
float inside(vec2 uv) {
	return (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) ? 0.0 : 1.0;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * inside(UV);
	if (c.a < 0.5) {
		vec2 o = TEXTURE_PIXEL_SIZE * width;
		vec2 r = UV + vec2(o.x, 0.0);
		vec2 l = UV - vec2(o.x, 0.0);
		vec2 d = UV + vec2(0.0, o.y);
		vec2 u = UV - vec2(0.0, o.y);
		float n = max(max(texture(TEXTURE, r).a * inside(r), texture(TEXTURE, l).a * inside(l)),
				max(texture(TEXTURE, d).a * inside(d), texture(TEXTURE, u).a * inside(u)));
		c = n > 0.5 ? outline_color : vec4(0.0);
	}
	COLOR = c * vertex_color;
}
