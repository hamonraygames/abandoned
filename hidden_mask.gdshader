shader_type spatial;
// marks where the man is drawn, so the outline only goes around him
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

void fragment() {
	ALPHA = 0.0;
}
