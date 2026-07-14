shader_type canvas_item;
// Post-process for the 3D→2D pixel look. Runs on the SubViewportContainer that
// displays the low-res (480x270) 3D render. It does NOT pixelate — the low
// SubViewport resolution + nearest upscale already does that. This locks every
// model, whatever pack it came from, into ONE cold palette + light dither, the
// way "A Short Hike" gets its coherence. Grade cold, crush toward deep blue,
// quantize with an ordered dither, then vignette.

uniform float levels = 10.0;          // color steps per channel (lower = flatter/"drawn")
uniform float dither_amt = 0.85;      // strength of ordered dither (breaks banding)
uniform float dither_px = 2.0;        // device px per internal texel (aligns dither to pixels)
uniform float saturation = 0.6;       // pull the world toward muted
uniform vec3  cold_tint : source_color = vec3(0.86, 0.94, 1.08); // cool the whole frame
uniform vec3  shadow_tint : source_color = vec3(0.10, 0.13, 0.22); // deep blue in the darks
uniform float vignette = 0.42;        // edge darkening

// 4x4 Bayer matrix, normalized to [0,1)
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
	               3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};
	return m[i] / 16.0;
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;

	// desaturate toward muted
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);

	// cool tint + lift the darks toward deep blue (dusk)
	c *= cold_tint;
	c = mix(shadow_tint, c, smoothstep(0.0, 0.35, l) * 0.5 + 0.5);

	// ordered-dither palette quantization, snapped to the internal pixel grid
	float d = (bayer(floor(FRAGCOORD.xy / dither_px)) - 0.5) * dither_amt / levels;
	c = floor(c * levels + 0.5 + d) / levels;

	// vignette
	vec2 v = UV - 0.5;
	float vig = 1.0 - dot(v, v) * vignette * 2.4;
	c *= clamp(vig, 0.0, 1.0);

	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
