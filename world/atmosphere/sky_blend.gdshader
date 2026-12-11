shader_type sky;
// Cross-fading HDRI sky (playtest #27, X12). Two equirect panoramas blend over ~20 s
// instead of swapping instantly, and the day-night palette (the same colours the
// procedural sky uses) is mixed in so dawn/dusk/night colour keeps updating on top of
// the photographed skies instead of being lost when the panorama takes over.

uniform sampler2D pano_a : source_color, filter_linear, hint_default_black;
uniform sampler2D pano_b : source_color, filter_linear, hint_default_black;
uniform float blend : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 1.0;
uniform vec3 tint_top : source_color = vec3(0.19, 0.37, 0.62);
uniform vec3 tint_horizon : source_color = vec3(0.64, 0.75, 0.83);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.25;
uniform float tint_energy = 1.0;

void sky() {
	vec3 a = texture(pano_a, SKY_COORDS).rgb;
	vec3 b = texture(pano_b, SKY_COORDS).rgb;
	vec3 photo = mix(a, b, blend) * energy;
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 palette = mix(tint_horizon, tint_top, pow(up, 0.55)) * tint_energy;
	// Below the horizon fade toward a darkened horizon tint (ground haze).
	palette = mix(palette, tint_horizon * 0.55 * tint_energy, clamp(-EYEDIR.y * 4.0, 0.0, 1.0));
	// Multiply-tint keeps the photographed clouds; the additive part carries the palette.
	vec3 lum = vec3(dot(photo, vec3(0.2126, 0.7152, 0.0722)));
	vec3 tinted = mix(photo, lum * palette * 1.6, tint_amount * 0.6) + palette * tint_amount * 0.15;
	COLOR = tinted;
}
