shader_type spatial;

uniform sampler2D sheet : source_color, filter_nearest_mipmap;
uniform float lift = 1.0;

varying float side;

void vertex() {
	// close to head-on show only the front painting, close to side-on only the side one
	vec3 to_camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	float turned = atan(abs(to_camera.x), abs(to_camera.z));
	side = smoothstep(0.96, 1.4, turned) - (1.0 - smoothstep(0.17, 0.61, turned));
}

void fragment() {
	float mix_side = clamp(COLOR.r + side, 0.0, 1.0);
	ALBEDO = min(mix(texture(sheet, UV).rgb, texture(sheet, UV2).rgb, mix_side) * lift, vec3(1.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
