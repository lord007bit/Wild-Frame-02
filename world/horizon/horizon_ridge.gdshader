shader_type spatial;
// Distant reserve horizon (playtest #19): forest-to-rock ridge with a conifer tree-line
// cut out of the crest band. Lit by the sun/moon; Godot fog + aerial perspective blend
// it into the sky colour at every time of day, so no per-frame uniforms are needed.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec3 forest_color : source_color = vec3(0.10, 0.14, 0.10);
uniform vec3 rock_color : source_color = vec3(0.29, 0.31, 0.31);
uniform vec3 crest_color : source_color = vec3(0.40, 0.43, 0.45);
// Conifer silhouettes per full ring along the crest band (UV.x runs 0..1 around).
uniform float tree_count = 2600.0;
// Height (0..1 of the slope) where forest gives way to rock, plus its wobble.
uniform float tree_line = 0.55;
uniform float tree_line_wobble = 0.12;

float hash11(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	bool band = UV2.x > 0.5;
	if (band) {
		float cell = UV.x * tree_count;
		float id = floor(cell);
		float f = fract(cell);
		float tree_h = 0.3 + 0.7 * hash11(id);
		float profile = tree_h * (1.0 - abs(f - 0.5) * 2.0);
		if (UV2.y > profile) {
			discard;
		}
	}
	float t = UV.y;
	float wob = sin(UV.x * TAU * 23.0) * 0.5 + sin(UV.x * TAU * 61.0 + 1.7) * 0.3;
	float line = tree_line + wob * tree_line_wobble;
	vec3 col = mix(forest_color, rock_color, smoothstep(line - 0.06, line + 0.06, t));
	col = mix(col, crest_color, smoothstep(0.86, 1.0, t) * 0.55);
	if (band) {
		col = forest_color * 0.92;
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
