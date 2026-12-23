// The poison cloud: a mist that fills a dome, half a sphere standing on the floor. One closed mesh only marks which pixels to look at.
// Each pixel walks its view ray through the dome (and stops at whatever solid thing is in the way), adding up
// drifting noise that fades out toward the sides, the top and the bottom. Opacity comes in a few dithered steps,
// like the light on everything else, so it reads as chunky mist, not a smooth fog.
shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// The color follows the opacity: thin mist is one green, the body of it another (a different one each cloud), and
// the thick core goes dark and murky.
uniform vec4 thin_color : source_color = vec4(0.18, 0.80, 0.443, 1.0);   // #2ecc71
uniform vec4 body_color : source_color = vec4(0.29, 0.87, 0.5, 1.0);     // #8be02c to #4ade80, picked per cloud
uniform vec4 core_color : source_color = vec4(0.122, 0.227, 0.18, 1.0);  // #1f3a2e
// day.gd moves these along as the cloud ages. flow is the cloud's own clock, and it slows down so the gas settles.
// lift is how far the gas has drifted up (it floats up at first, and sinks later).
uniform float flow = 0.0;
uniform float lift = 0.0;
uniform float swirl_speed = 0.18;  // barely a turn: gas drifts about, it does not circle like water in a drain
uniform float swirl_twist = 0.2;
uniform float turbulence = 0.75;  // the real motion: pushed about in every direction, slowly
uniform float fade = 1.0;
uniform float radius = 0.9;  // of the mist itself, the mesh is a little wider
uniform float thickness = 1.8;  // how quickly a ray through the mist turns opaque
uniform float max_alpha = 0.7;
uniform float alpha_steps = 4.0;
const int STEPS = 7;

varying vec3 frag_local;
varying vec3 cam_local;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

float bayer(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	ivec2 i = ivec2(mod(p, 4.0));
	return (m[i.y * 4 + i.x] + 0.5) / 16.0;
}

// Mist density at a point in the cylinder's space: lumpy, drifting, thin at the edges.
float mist(vec3 p) {
	float t = flow;
	p.y -= lift;  // the gas moves, the dome it fills does not
	// The whole cloud turns, faster in the middle and twisting with height, and the flow is stirred up on top of that.
	float r = length(p.xz) / radius;
	float turn = t * swirl_speed * (1.4 - clamp(r, 0.0, 1.0)) + p.y / radius * swirl_twist;
	float s = sin(turn);
	float c = cos(turn);
	p.xz = vec2(c * p.x - s * p.z, s * p.x + c * p.z);
	p += (vec3(noise(p * 2.0 + vec3(t * 0.18, t * 0.05, 3.1)), noise(p * 2.0 + vec3(-t * 0.07, t * 0.15, 7.7)), noise(p * 2.0 + vec3(5.3, -t * 0.06, -t * 0.16))) - 0.5) * turbulence;
	float big = noise(p * 2.3 + vec3(t * 0.10, t * 0.04, -t * 0.08));
	float fine = noise(p * 5.0 + vec3(-t * 0.18, t * 0.12, t * 0.07));
	float wisp = noise(p * 11.0 + vec3(t * 0.15, -t * 0.2, t * 0.1));
	float clumps = smoothstep(0.12, 0.88, big * 0.45 + fine * 0.35 + wisp * 0.2);  // a wide ramp: mist, not blobs
	vec3 shell = p + vec3(0.0, lift, 0.0);
	float side = 1.0 - smoothstep(0.5, 1.0, length(shell) / radius);  // thins out toward the surface of the dome
	float floor_fade = smoothstep(0.0, 0.08, shell.y / radius);
	return clumps * side * floor_fade;
}

void vertex() {
	frag_local = VERTEX;
	cam_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 ro = cam_local;
	vec3 rd = normalize(frag_local - cam_local);
	// Where the ray is inside the dome: inside the sphere, and above the floor.
	float b = dot(ro, rd);
	float disc = b * b - (dot(ro, ro) - radius * radius);
	if (disc < 0.0) {
		discard;
	}
	float root = sqrt(disc);
	float t0 = max(-b - root, 0.0);
	float t1 = -b + root;
	if (abs(rd.y) < 1e-5) {
		if (ro.y < 0.0) {
			discard;
		}
	} else {
		float floor_hit = -ro.y / rd.y;
		if (rd.y > 0.0) {
			t0 = max(t0, floor_hit);
		} else {
			t1 = min(t1, floor_hit);
		}
	}

	// Stop at the first solid thing along this pixel's ray, so furniture and walls cut the mist cleanly.
	float depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	t1 = min(t1, length(scene.xyz / scene.w) / length(MODEL_MATRIX[0].xyz));
	if (t1 <= t0) {
		discard;
	}

	float step_length = (t1 - t0) / float(STEPS);
	float t = t0 + step_length * bayer(FRAGCOORD.xy);  // the start moves per pixel, so the layers don't show
	float total = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = ro + rd * t;
		float d = mist(p);
		total += d;
		t += step_length;
	}
	float opacity = 1.0 - exp(-total * step_length * thickness);
	float shown = opacity * max_alpha;
	vec3 color = mix(thin_color.rgb, body_color.rgb, smoothstep(0.0, 0.45, shown));
	color = mix(color, core_color.rgb, smoothstep(0.5, 0.78, shown));
	float alpha = floor(shown * alpha_steps + bayer(FRAGCOORD.xy + 2.0)) / alpha_steps;
	ALBEDO = color;
	ALPHA = alpha * fade;
}
