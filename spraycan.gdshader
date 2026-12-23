// The Bug Spray can, in the same chunky style as the flip-flop: nearest texels, light in dithered bands.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D albedo : source_color, filter_nearest_mipmap, repeat_disable;
uniform float light_bands = 3.0;
uniform float light_wrap = 0.5;  // light that wraps around: held in the hand, it still shows its shape when turned from the lamp
uniform float glow = 0.3;  // so it never goes black in the shadows of the player's own hand

float bayer(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 i = ivec2(mod(p, 4.0));
	return (m[i.y * 4 + i.x] + 0.5) / 16.0;
}

void fragment() {
	ALBEDO = texture(albedo, UV).rgb;
	EMISSION = ALBEDO * glow;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT) * (1.0 - light_wrap) + light_wrap, 0.0, 1.0) * ATTENUATION;
	d = floor(d * light_bands + bayer(FRAGCOORD.xy)) / light_bands;
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
