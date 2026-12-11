shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_nearest;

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
	vec2 p = UV * vec2(5.0, 6.0) + vec2(TIME * 0.06, 0.0);
	float mist = noise(p) * 0.65 + noise(p * 2.3 - vec2(TIME * 0.09, 0.0)) * 0.35;
	float far = smoothstep(0.38, 0.0, UV.y);   // mostly over the distant forest
	float fog = smoothstep(0.35, 0.85, mist) * (0.04 + 0.26 * far);

	float dark = smoothstep(0.45, 0.95, distance(UV, vec2(0.5))) * 0.35;
	// grade towards the painting: lifted blue shadows, softer colour
	vec3 scene = texture(screen, SCREEN_UV).rgb;
	scene = mix(vec3(dot(scene, vec3(0.3, 0.6, 0.1))), scene, 0.86);
	scene = scene * 0.99 + vec3(0.030, 0.040, 0.072) * (1.0 - scene);
	scene = mix(scene, vec3(0.40, 0.47, 0.70), fog) * (1.0 - dark);
	COLOR = vec4(scene, 1.0);
}
