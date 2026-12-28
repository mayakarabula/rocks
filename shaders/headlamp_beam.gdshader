shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 beam_color : source_color = vec4(0.95, 0.72, 0.38, 1.0);
uniform float beam_strength = 0.28;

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
	// UV.y runs from the lamp (0) to the far end of the cone (1).
	float along = clamp(UV.y, 0.0, 1.0);
	float radial = abs(UV.x - 0.5) * 2.0;
	float fade = pow(1.0 - along, 1.35) * (1.0 - radial * 0.55);
	float dither = bayer4(FRAGCOORD.xy);
	float amount = fade * beam_strength;
	// Ordered dither keeps the cheap cone from reading as a hard plastic wedge.
	amount *= mix(0.72, 1.12, dither);
	ALBEDO = beam_color.rgb * amount;
	ALPHA = amount;
}
