shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float bands = 32.0;
uniform float scanline_strength = 0.05;
uniform float dither_strength = 0.9;
uniform float pixel_size = 2.666;

float bayer4(vec2 frag) {
	ivec2 p = ivec2(mod(frag, 4.0));
	int index = p.x + p.y * 4;
	float values[16] = float[](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (values[index] + 0.5) / 16.0;
}

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	// Ordered dither before quantize so lamp falloff breaks into a PS2-style
	// pattern instead of hard concentric bands.
	float threshold = (bayer4(floor(FRAGCOORD.xy / max(pixel_size, 1.0))) - 0.5) * dither_strength;
	col = clamp(col + vec3(threshold / bands), 0.0, 1.0);
	col = floor(col * bands + 0.5) / bands;
	float scan = mod(floor(FRAGCOORD.y / max(pixel_size, 1.0)), 2.0) < 1.0 ? 1.0 - scanline_strength : 1.0;
	col = clamp(col * scan, 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
