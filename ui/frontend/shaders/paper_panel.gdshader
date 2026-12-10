shader_type canvas_item;
// Field-journal paper fibre. Modulates whatever the panel draws (sheet and drop shadow
// keep their own colour and alpha), adding fine laid-paper fibres. Matte; no glow.
uniform float fibre_amount : hint_range(0.0, 0.2) = 0.05;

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
	COLOR.rgb *= 1.0 - fibre_amount * (fibre - 0.5) * 2.0;
}
