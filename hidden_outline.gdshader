shader_type spatial;
// a rim around the man, drawn only where something stands in front of him
render_mode unshaded, depth_test_inverted, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

void vertex() {
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX += NORMAL * 0.028;
	// pulled towards the camera, so grass or what he carries does not count
	VERTEX += normalize(eye - VERTEX) * 0.75;
}

void fragment() {
	ALBEDO = vec3(0.85, 0.82, 0.7);
	ALPHA = 0.75;
}
