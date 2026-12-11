shader_type canvas_item;
// GPU photo post for full-resolution captures (playtest #14 / #15). The source is the
// capture SubViewport, which is already tonemapped by the shared Environment exactly like
// the live view, so the camera's exposure and white balance are applied *relative* to it
// in display-referred space: at gain 1 and neutral WB the photo equals what the viewfinder
// showed (the old CPU chain re-tonemapped the frame, so photos never matched). Highlights
// roll off softly and clip only when genuinely overexposed. Then handheld shake / subject
// motion blur, sensor grain and a lens vignette. Depth of field is rendered by the capture
// camera's CameraAttributesPractical before this pass.

uniform vec3 wb_gains = vec3(1.0);
uniform float exposure_gain = 1.0;
uniform float vignette_strength = 0.22;
uniform float iso_noise_sigma = 0.006;
uniform float noise_seed = 1.0;
uniform vec2 shake_blur = vec2(0.0); // pixels, direction * length
uniform vec2 subject_blur = vec2(0.0); // pixels, direction * length
uniform vec4 subject_rect = vec4(0.0); // uv x, y, w, h

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 display_expose(vec3 c, vec3 wb, float gain) {
	vec3 lin = pow(max(c, vec3(0.0)), vec3(2.2)) * wb * gain;
	vec3 shoulder = 0.8 + 0.2 * (1.0 - exp(-(lin - 0.8) / 0.2));
	vec3 rolled = mix(lin, shoulder, step(vec3(0.8), lin));
	return pow(clamp(rolled, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2));
}

vec3 directional_blur(sampler2D tex, vec2 uv, vec2 blur_uv) {
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		float t = float(i) / 8.0 - 0.5;
		acc += texture(tex, uv + blur_uv * t).rgb;
	}
	return acc / 9.0;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 col = texture(TEXTURE, UV).rgb;
	if (dot(shake_blur, shake_blur) > 0.2) {
		col = directional_blur(TEXTURE, UV, shake_blur * px);
	}
	vec2 rel = (UV - subject_rect.xy) / max(subject_rect.zw, vec2(1e-4));
	if (dot(subject_blur, subject_blur) > 0.4 && all(greaterThan(rel, vec2(0.0))) && all(lessThan(rel, vec2(1.0)))) {
		float edge = smoothstep(0.0, 0.18, min(min(rel.x, 1.0 - rel.x), min(rel.y, 1.0 - rel.y)));
		col = mix(col, directional_blur(TEXTURE, UV, subject_blur * px), edge);
	}
	col = display_expose(col, wb_gains, exposure_gain);
	vec2 centered = UV - vec2(0.5);
	float r2 = dot(centered, centered);
	col *= clamp(1.0 - r2 * vignette_strength * 1.6, 0.3, 1.0);
	float lum_mask = 1.0 - 0.6 * dot(col, vec3(0.299, 0.587, 0.114));
	float n = (hash12(FRAGCOORD.xy + vec2(noise_seed * 37.0, noise_seed * 91.0)) - 0.5) * 2.0;
	col = clamp(col + vec3(n * iso_noise_sigma * lum_mask), vec3(0.0), vec3(1.0));
	COLOR = vec4(col, 1.0);
}
