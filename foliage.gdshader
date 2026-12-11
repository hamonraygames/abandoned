shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D picture : source_color, filter_nearest;
uniform float sway = 0.03;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the bottom of a grass card (uv.y near 1) stays rooted
	float loose = sway > 0.045 ? 1.0 - UV.y : 1.0;
	float gust = sin(TIME * 1.6 + world.x * 1.3 + world.z * 0.9) + 0.5 * sin(TIME * 3.1 + world.x * 3.0);
	VERTEX.x += gust * sway * loose;
	VERTEX.z += gust * sway * 0.5 * loose;
}

void fragment() {
	vec4 tex = texture(picture, UV);
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// light foliage from above, whichever way each card is turned
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.8, 0.45, 0.0)).xyz);
}
