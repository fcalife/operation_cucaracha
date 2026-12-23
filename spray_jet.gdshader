// The jet of gas that shoots out of the can's nozzle while it's pressed. One MultiMesh in the player's hand: every
// particle is a camera-facing quad that is born, flies out, swells and fades entirely in here. It uses the same three
// smoke tiles as the flecks, in the cloud's dithered style, white-hot at the nozzle and green as it spreads.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D tiles : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(0.45, 0.85, 0.2, 1.0);
uniform vec3 nozzle = vec3(0.0);  // where the spout is, in the player's space
uniform float elapsed = -1.0;  // seconds since the press began, negative when not spraying
uniform float press = 0.3;  // how long particles keep being born
uniform float life = 0.5;
uniform float reach = 1.0;
uniform vec2 size = vec2(0.05, 0.3);  // at birth and at the end of its life
uniform float alpha_steps = 4.0;

varying float age;
varying float tile;

float hash(float x) {
	return fract(sin(x * 127.1 + 13.7) * 43758.5453);
}

float bayer(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 i = ivec2(mod(p, 4.0));
	return (m[i.y * 4 + i.x] + 0.5) / 16.0;
}

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	age = (elapsed - seed * press) / life;
	float on = step(0.0, age) * step(age, 1.0) * step(0.0, elapsed);
	float a = clamp(age, 0.0, 1.0);
	// A narrow cone straight ahead, each particle on its own line, and they slow down as they go.
	vec3 dir = normalize(vec3((hash(seed * 91.0) - 0.5) * 0.5, (hash(seed * 57.0) - 0.5) * 0.4, -1.0));
	float travel = reach * (1.0 - (1.0 - a) * (1.0 - a)) * (0.7 + 0.3 * hash(seed * 23.0));
	vec4 view = MODELVIEW_MATRIX * vec4(nozzle + dir * travel, 1.0);
	view.xy += VERTEX.xy * mix(size.x, size.y, sqrt(a)) * on;
	POSITION = PROJECTION_MATRIX * view;
	tile = floor(hash(seed * 33.0) * 2.99);
}

void fragment() {
	vec4 t = texture(tiles, vec2((UV.x + tile) / 3.0, UV.y));
	float fresh = 1.0 - clamp(age * 2.0, 0.0, 1.0);
	float alpha = t.a * 0.9 * pow(clamp(1.0 - age, 0.0, 1.0), 1.3) * smoothstep(0.0, 0.06, age);
	alpha = floor(alpha * alpha_steps + bayer(FRAGCOORD.xy)) / alpha_steps;
	ALBEDO = mix(tint.rgb, vec3(0.9, 1.0, 0.85), fresh) * (0.7 + 0.5 * t.r);
	ALPHA = alpha;
}
