// Moves every particle from its birth values alone, so the CPU writes each one only once.
// The instance transform carries data instead of a transform. See _write in effects.gd for the layout.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, unshaded;

uniform float now = 0.0;

const float FLOOR_Y = 0.012;

vec3 turn(vec3 v, vec3 axis, float angle) {
	return v * cos(angle) + cross(axis, v) * sin(angle) + axis * dot(axis, v) * (1.0 - cos(angle));
}

void vertex() {
	vec3 velocity = MODEL_MATRIX[0].xyz;
	float age = now - MODEL_MATRIX[1].x;
	float life = MODEL_MATRIX[1].y;
	float gravity = MODEL_MATRIX[1].z;
	float drag = MODEL_MATRIX[2].x;
	vec3 start = MODEL_MATRIX[3].xyz;
	vec3 size = INSTANCE_CUSTOM.xyz;
	float spin = INSTANCE_CUSTOM.w;

	// Falling particles stop where they land, and flatten.
	float flight = max(age, 0.0);
	float flatten = 1.0;
	if (gravity > 0.0) {
		float landing = (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * gravity * start.y)) / gravity;
		if (flight > landing) {
			flight = landing;
			flatten = 0.4;
		}
	}
	float coast = drag > 0.0 ? (1.0 - exp(-drag * flight)) / drag : flight;
	vec3 center = start + velocity * coast;
	center.y = max(center.y - 0.5 * gravity * flight * flight, min(start.y, FLOOR_Y));

	float visible_size = 0.0;
	if (age >= 0.0 && age < life) {
		visible_size = smoothstep(-0.02, 0.04, age) * (1.0 - smoothstep(0.6, 1.0, age / life));
	}

	// Without spin it only turns flat on the floor, which is what splats need.
	float seed = float(INSTANCE_ID) * 2.4;
	vec3 axis = spin == 0.0 ? vec3(0.0, 1.0, 0.0) : normalize(vec3(sin(seed * 1.7), 0.4, cos(seed * 1.7)));
	float angle = seed + spin * flight;
	vec3 local = turn(VERTEX * size * visible_size, axis, angle);
	local.y *= flatten;

	VERTEX = (VIEW_MATRIX * vec4(center + local, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
