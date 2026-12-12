shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

void vertex() {
	VERTEX += NORMAL * 0.035;
}

void fragment() {
	ALBEDO = vec3(0.62, 0.55, 0.45);
}
