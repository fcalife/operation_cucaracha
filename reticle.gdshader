// A solid line where a sphere the size of the attack meets the scene.
// It comes from the depth of what's already drawn, so it wraps around corners and furniture without knowing about them.
// The mesh only marks which pixels to look at.
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(1.0, 0.9, 0.2);

void fragment() {
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float radius = length(MODEL_MATRIX[0].xyz);
	float depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	scene.xyz /= scene.w;

	// About 2 pixels wide at any distance and tilt. The caps keep the edges of other things from lighting up.
	float pixel = -scene.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float from_center = length(scene.xyz - center);
	float width = max(min(fwidth(from_center), min(pixel * 6.0, radius * 0.35)), radius * 0.04);

	ALBEDO = color;
	ALPHA = step(abs(from_center - radius), width);
}
