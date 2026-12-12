shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 grid;
uniform float dither = 0.008;

const vec3 PALETTE[32] = {
	vec3(0.04, 0.06, 0.10),
	vec3(0.07, 0.10, 0.16),
	vec3(0.10, 0.15, 0.22),
	vec3(0.14, 0.20, 0.30),
	vec3(0.20, 0.27, 0.38),
	vec3(0.28, 0.36, 0.50),
	vec3(0.38, 0.46, 0.62),
	vec3(0.50, 0.58, 0.74),
	vec3(0.07, 0.13, 0.12),
	vec3(0.10, 0.19, 0.16),
	vec3(0.15, 0.26, 0.20),
	vec3(0.21, 0.33, 0.24),
	vec3(0.29, 0.40, 0.28),
	vec3(0.36, 0.45, 0.30),
	vec3(0.12, 0.10, 0.12),
	vec3(0.19, 0.15, 0.17),
	vec3(0.27, 0.21, 0.21),
	vec3(0.35, 0.28, 0.26),
	vec3(0.44, 0.36, 0.32),
	vec3(0.52, 0.44, 0.40),
	vec3(0.24, 0.22, 0.30),
	vec3(0.33, 0.31, 0.40),
	vec3(0.43, 0.41, 0.52),
	vec3(0.55, 0.53, 0.62),
	vec3(0.98, 0.88, 0.62),
	vec3(0.88, 0.50, 0.22),
	vec3(0.62, 0.30, 0.16),
	vec3(0.80, 0.60, 0.48),
	vec3(1.00, 0.78, 0.30),
	vec3(0.95, 0.95, 1.00),
	vec3(0.72, 0.50, 0.22),
	vec3(0.85, 0.25, 0.15)
};

const mat4 BAYER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0), vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0), vec4(15.0, 7.0, 13.0, 5.0));

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 cell = floor(SCREEN_UV * grid);
	vec2 snapped = (cell + 0.5) / grid;
	vec2 UV_ = snapped;
	vec2 p = UV_ * vec2(5.0, 6.0) + vec2(TIME * 0.06, 0.0);
	float mist = noise(p) * 0.65 + noise(p * 2.3 - vec2(TIME * 0.09, 0.0)) * 0.35;
	float far = smoothstep(0.38, 0.0, UV_.y);   // mostly over the distant forest
	float fog = smoothstep(0.35, 0.85, mist) * (0.03 + 0.18 * far);

	float dark = smoothstep(0.45, 0.95, distance(UV_, vec2(0.5))) * 0.35;
	// grade towards the painting: lifted blue shadows, softer colour
	vec3 scene = texture(screen, snapped).rgb;
	scene = mix(vec3(dot(scene, vec3(0.3, 0.6, 0.1))), scene, 0.86);
	scene = scene * 0.99 + vec3(0.030, 0.040, 0.072) * (1.0 - scene);
	scene = mix(scene, vec3(0.40, 0.47, 0.70), fog) * (1.0 - dark);
	ivec2 c = ivec2(cell) % 4;
	scene = pow(scene, vec3(0.88)) * 1.05;   // lift the shadows so the dark palette steps stay readable
	scene += (BAYER[c.x][c.y] / 16.0 - 0.5) * dither;
	vec3 best = PALETTE[0];
	float nearest = 1e9;
	for (int i = 0; i < 32; i++) {
		vec3 d = PALETTE[i] - scene;
		float dist = dot(d, d);
		if (dist < nearest) { nearest = dist; best = PALETTE[i]; }
	}
	COLOR = vec4(best, 1.0);
}
