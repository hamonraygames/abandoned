shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform sampler2D depth : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float distance_at(vec2 uv, mat4 inv_projection) {
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, texture(depth, uv).r, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float here = distance_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec2 steps[4] = { vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1) };
	float edge = 0.0;
	for (int i = 0; i < 4; i++) {
		// a much farther neighbour means we are on a silhouette
		float there = distance_at(SCREEN_UV + steps[i] * px, INV_PROJECTION_MATRIX);
		edge = max(edge, smoothstep(0.3, 0.7, there - here));
	}
	vec3 colour = texture(screen, SCREEN_UV).rgb;
	ALBEDO = mix(colour, colour * vec3(0.5, 0.45, 0.6), edge * smoothstep(40.0, 26.0, here));
}
