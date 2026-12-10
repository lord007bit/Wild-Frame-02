shader_type canvas_item;
// Field-journal paper: fine fibre noise and a soft inner shadow on a warm sheet.
// Matte and opaque; no glow.
uniform vec4 paper_color : source_color = vec4(0.925, 0.902, 0.855, 1.0);
uniform float fibre_amount : hint_range(0.0, 0.2) = 0.045;
uniform float edge_shadow : hint_range(0.0, 1.0) = 0.22;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.7431);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = FRAGCOORD.xy;
	float fibre = vnoise(px * vec2(0.9, 0.06)) * 0.6 + vnoise(px * 0.35) * 0.4;
	vec2 e = min(UV, 1.0 - UV);
	float edge = 1.0 - smoothstep(0.0, 0.06, min(e.x, e.y));
	vec3 col = paper_color.rgb * (1.0 - fibre_amount * (fibre - 0.5) * 2.0) * (1.0 - edge * edge_shadow);
	COLOR = vec4(col, paper_color.a * COLOR.a);
}
