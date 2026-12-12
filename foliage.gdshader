shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D picture : source_color, filter_nearest;
uniform float sway = 0.03;
uniform float variety = 0.0;

instance uniform float cleared = 0.0;

varying vec3 world_pos;
varying float along;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos = world;
	along = VERTEX.y;
	// the bottom of a grass card (uv.y near 1) stays rooted
	float loose = sway > 0.045 ? 1.0 - UV.y : 1.0;
	float gust = sin(TIME * 1.6 + world.x * 1.3 + world.z * 0.9) + 0.5 * sin(TIME * 3.1 + world.x * 3.0);
	VERTEX.x += gust * sway * loose;
	VERTEX.z += gust * sway * 0.5 * loose;
}

void fragment() {
	if (along < cleared) {
		discard;
	}
	// narrower or fuller, and sparser or denser, from tree to tree
	float width = mix(1.0, 0.65 + 0.7 * smoothstep(0.25, 0.75, noise(world_pos.xz * 0.27 + 70.0)), variety);
	vec2 uv = vec2(0.5 + (UV.x - 0.5) / width, UV.y);
	vec4 tex = texture(picture, uv);
	if (uv.x < 0.0 || uv.x > 1.0) {
		tex.a = 0.0;
	}
	// smooth over the ground, so a tree keeps one tone but its neighbour differs
	float tone = smoothstep(0.25, 0.75, noise(world_pos.xz * 0.35));
	float hue = smoothstep(0.3, 0.7, noise(world_pos.xz * 0.22 + 30.0));
	vec3 shade = vec3(0.8 + 0.9 * tone);
	shade *= mix(vec3(0.95, 1.3, 1.0), vec3(1.7, 1.9, 0.55), hue);   // blue-green to yellow-green
	shade *= 0.85 + 0.3 * smoothstep(0.0, 6.0, world_pos.y);          // lighter towards the tips
	ALBEDO = tex.rgb * COLOR.rgb * mix(vec3(1.0), shade, variety);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.2 + 0.55 * smoothstep(0.25, 0.75, noise(world_pos.xz * 0.31 + 11.0)), variety);
	// light foliage from above, whichever way each card is turned
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.8, 0.45, 0.0)).xyz);
}
