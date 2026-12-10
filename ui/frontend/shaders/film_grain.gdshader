shader_type canvas_item;
// Front-end film grain + soft corner falloff. Quiet and alpha-blended: no glow, no
// colour cast. Grain is re-seeded 24x per second for a film-stock shimmer.
uniform float grain_amount : hint_range(0.0, 0.2) = 0.05;
uniform float vignette_amount : hint_range(0.0, 1.0) = 0.42;
uniform vec4 ink_color : source_color = vec4(0.055, 0.075, 0.067, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy / 1.5);
	float g = hash(px + vec2(floor(TIME * 24.0) * 17.0, 3.0)) - 0.5;
	vec2 d = UV - vec2(0.5);
	float vig = smoothstep(0.32, 0.92, length(d * vec2(1.05, 1.25))) * vignette_amount;
	float grain_a = abs(g) * grain_amount;
	vec3 grain_col = g > 0.0 ? vec3(1.0) : vec3(0.0);
	float total = vig + grain_a;
	vec3 col = (ink_color.rgb * vig + grain_col * grain_a) / max(total, 0.0001);
	COLOR = vec4(col, clamp(total, 0.0, 1.0));
}
