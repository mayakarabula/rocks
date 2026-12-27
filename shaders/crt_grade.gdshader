shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float bands = 22.0;
uniform float scanline_strength = 0.055;
uniform float dither_strength = 0.028;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	col = floor(col * bands + 0.5) / bands;
	float scan = mod(FRAGCOORD.y, 2.0) < 1.0 ? 1.0 - scanline_strength : 1.0;
	float dither = (hash(FRAGCOORD.xy) - 0.5) * dither_strength;
	col = clamp(col * scan + vec3(dither), 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
