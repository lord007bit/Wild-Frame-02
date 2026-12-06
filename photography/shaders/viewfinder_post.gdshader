shader_type canvas_item;
// Real-time GPU viewfinder optical preview shader (`photography/shaders/`, PLAN.md §5.2, §21.2).
// Previews White Balance, Exposure Triangle tonemap, wide-aperture Vignette,
// Chromatic Aberration, and ISO sensor grain live at 60 FPS.

uniform vec3 wb_gains = vec3(1.0, 1.0, 1.0);
uniform float exposure_gain : hint_range(0.02, 32.0) = 1.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float ca_offset_uv : hint_range(0.0, 0.01) = 0.0012;
uniform float iso_noise_sigma : hint_range(0.0, 0.2) = 0.008;
uniform float noise_seed = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float r2 = dot(centered, centered);
	vec2 ca_vec = centered * ca_offset_uv * (0.5 + r2 * 2.0);

	float cr = texture(TEXTURE, clamp(UV + ca_vec, vec2(0.0), vec2(1.0))).r;
	float cg = texture(TEXTURE, UV).g;
	float cb = texture(TEXTURE, clamp(UV - ca_vec, vec2(0.0), vec2(1.0))).b;
	vec3 col = vec3(cr, cg, cb);

	// 1. White balance
	col *= wb_gains;

	// 2. Exposure triangle filmic curve
	col *= exposure_gain;
	col = clamp((col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14), vec3(0.0), vec3(1.0));

	// 3. Optical cos^4 corner vignette
	float vig = clamp(1.0 - r2 * vignette_strength * 1.85, 0.25, 1.0);
	col *= vig;

	// 4. Sensor ISO luminance grain
	float n = (hash12(UV * vec2(1920.0, 1080.0) + vec2(noise_seed * 37.0, noise_seed * 91.0)) - 0.5) * 2.0;
	col = clamp(col + vec3(n * iso_noise_sigma), vec3(0.0), vec3(1.0));

	COLOR = vec4(col, 1.0);
}
