shader_type canvas_item;
// Splash aperture: a six-bladed iris mask that opens to reveal the plate texture.
// `aperture` 0 = closed, 1 = fully open. Blade edges get a thin warm rim.
uniform float aperture : hint_range(0.0, 1.0) = 0.0;
uniform float blades = 6.0;
uniform float rotation = 0.0;
uniform vec4 rim_color : source_color = vec4(0.839, 0.604, 0.263, 1.0);
uniform vec4 ink_color : source_color = vec4(0.055, 0.075, 0.067, 1.0);
uniform float aspect = 1.7778;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float ang = atan(p.y, p.x) + rotation;
	float seg = TAU / blades;
	float a = mod(ang, seg) - seg * 0.5;
	// Distance to a regular polygon edge (blade line) at this angle.
	float poly = length(p) * cos(a) / cos(seg * 0.5);
	float radius = mix(0.0, 1.18, aperture * aperture);
	float inside = 1.0 - smoothstep(radius - 0.004, radius + 0.004, poly);
	float rim = smoothstep(radius - 0.012, radius - 0.002, poly) * inside * (1.0 - aperture);
	vec4 plate = texture(TEXTURE, UV);
	vec3 col = mix(ink_color.rgb, plate.rgb, inside);
	col = mix(col, rim_color.rgb, rim * 0.85);
	COLOR = vec4(col, 1.0);
}
