// The swarm's roach. Instance color is the flash: rgb is the tint, a is how much of it to show.
// Instance custom data: x is the gait phase (0 to 1, advanced by how far the roach walks), y is how much it moves
// its legs (1 walking, 0 still), z is its brightness and w its warmth (red against green), so no two look alike.
// The mesh's UV2 says what moves, see tools/make_roach.py: x is the swing weight, y is the leg group (0 or 0.5 for
// a tripod gait), or 2+ for an antenna.
// The look is chunky on purpose: nearest-neighbor texture, light in a few dithered bands.
shader_type spatial;
// Drawn with the see-through things, after the poison cloud (render_priority in roach_mesh.gd), so that roaches
// show on top of the mist instead of inside it. Nothing here is actually see-through.
render_mode depth_draw_always, cull_disabled, specular_disabled;

uniform sampler2D albedo : source_color, filter_nearest_mipmap, repeat_disable;
uniform float leg_swing = 0.016;  // meters, fore and aft at the foot
uniform float leg_lift = 0.009;
uniform float antenna_sway = 0.012;
uniform float light_bands = 3.0;
uniform float warmth_range = 0.15;

varying vec2 look;

// Ordered dither threshold in (0, 1), a 4 by 4 pattern over screen pixels, used by the light bands below.
float bayer(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 i = ivec2(mod(p, 4.0));
	return (m[i.y * 4 + i.x] + 0.5) / 16.0;
}

// The poison clouds, as (x, z, radius, strength): domes standing on the floor. A roach inside one is dimmed a little
// toward the cloud's green, since it's drawn on top of the mist and would otherwise look pasted on. Zero strength is unused.
const int FOG_CLOUDS = 8;
uniform vec4 fog_clouds[FOG_CLOUDS];
uniform vec3 fog_color : source_color = vec3(0.3, 0.8, 0.45);
uniform float fog_dim = 0.22;
varying vec3 world_pos;

void vertex() {
	look = INSTANCE_CUSTOM.zw;
	float phase = INSTANCE_CUSTOM.x;
	float amount = INSTANCE_CUSTOM.y;
	if (UV2.y >= 1.5) {
		VERTEX.x += sin((phase * 0.5 + UV2.y) * TAU) * UV2.x * antenna_sway * amount;
	} else {
		float a = (phase + UV2.y) * TAU;
		VERTEX.z += sin(a) * UV2.x * leg_swing * amount;
		VERTEX.y += max(cos(a), 0.0) * UV2.x * leg_lift * amount;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(albedo, UV).rgb * look.x * vec3(1.0 + warmth_range * look.y, 1.0, 1.0 - warmth_range * look.y);
	ALBEDO = mix(c, COLOR.rgb, COLOR.a * 0.85);
	float fog = 0.0;
	for (int i = 0; i < FOG_CLOUDS; i++) {
		vec4 cloud = fog_clouds[i];
		float inside = 1.0 - smoothstep(0.3, 1.0, length(world_pos - vec3(cloud.x, 0.0, cloud.y)) / max(cloud.z, 0.001));
		fog = max(fog, inside * cloud.w);
	}
	ALBEDO = mix(ALBEDO, fog_color, fog * fog_dim);
	ROUGHNESS = 0.8;
	ALPHA = 1.0;  // writing it is what puts the roach in the see-through pass
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	d = floor(d * light_bands + bayer(FRAGCOORD.xy)) / light_bands;
	DIFFUSE_LIGHT += d * LIGHT_COLOR / PI;
}
