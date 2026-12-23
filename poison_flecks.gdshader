// Specks that drift up through the poison cloud, a little detail on top of poison_cloud.gdshader. One MultiMesh per
// cloud: every fleck is a camera-facing quad that moves entirely in here, so the CPU never touches it after spawning.
// Per instance: the transform is its spot on the floor, custom data is (height phase, tile / 2, size, speed).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D flecks : source_color, filter_nearest_mipmap, repeat_disable;  // three square tiles side by side
uniform vec4 tint : source_color = vec4(0.45, 0.85, 0.2, 1.0);
uniform float fade = 1.0;
uniform vec3 center = vec3(0.0);  // where the cloud stands, the flecks go round it with the mist
uniform float flow = 0.0;  // the cloud's own clock and drift, see poison_cloud.gdshader
uniform float lift = 0.0;
uniform float swirl_speed = 0.04;
uniform float height = 0.7;  // how high they rise
uniform float radius = 0.9;  // of the dome they stay inside
uniform float max_alpha = 0.7;
uniform float alpha_steps = 4.0;

varying float life;
varying float tile;

float bayer(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 i = ivec2(mod(p, 4.0));
	return (m[i.y * 4 + i.x] + 0.5) / 16.0;
}

void vertex() {
	float scale = length(MODEL_MATRIX[0].xyz);  // the cloud's growth
	float rise = fract(INSTANCE_CUSTOM.x + flow * INSTANCE_CUSTOM.w + lift * 2.5 / height);  // lift carries them up and later down
	float seed = INSTANCE_CUSTOM.x * 40.0;
	vec2 around = (MODEL_MATRIX[3].xz - center.xz) * sqrt(max(1.0 - rise * rise * 0.8, 0.0));  // draws in toward the top of the dome
	float turn = -flow * swirl_speed * (1.4 - clamp(length(around) / radius, 0.0, 1.0));
	around = vec2(cos(turn) * around.x - sin(turn) * around.y, sin(turn) * around.x + cos(turn) * around.y);
	vec3 world = vec3(center.x + around.x, MODEL_MATRIX[3].y, center.z + around.y) + vec3(sin(flow * (0.4 + fract(seed) * 0.7) + seed) + 0.5 * sin(flow * 1.7 + seed * 3.0), rise * height / 0.18, cos(flow * (0.35 + fract(seed * 1.7) * 0.8) + seed * 2.0) + 0.5 * cos(flow * 1.3 + seed * 5.0)) * 0.18 * scale;  // each one wanders on its own
	vec4 view = VIEW_MATRIX * vec4(world, 1.0);
	view.xy += VERTEX.xy * INSTANCE_CUSTOM.z * scale;
	POSITION = PROJECTION_MATRIX * view;
	life = smoothstep(0.0, 0.15, rise) * (1.0 - smoothstep(0.75, 1.0, rise));
	tile = floor(INSTANCE_CUSTOM.y * 2.0 + 0.5);
}

void fragment() {
	vec4 t = texture(flecks, vec2((UV.x + tile) / 3.0, UV.y));
	float alpha = t.a * max_alpha * life * fade;
	alpha = floor(alpha * alpha_steps + bayer(FRAGCOORD.xy)) / alpha_steps;
	ALBEDO = tint.rgb * (0.6 + 0.6 * t.r);
	ALPHA = alpha;
}
