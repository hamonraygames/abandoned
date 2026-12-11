shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// square "painted" flecks over the colours baked into the mesh
	float fine = hash(floor(world.xz * 17.0));
	float broad = hash(floor(world.xz * 6.5 + 40.0));
	ALBEDO = COLOR.rgb * (0.78 + 0.34 * fine) * (0.86 + 0.28 * broad);
	ROUGHNESS = 1.0;
}
