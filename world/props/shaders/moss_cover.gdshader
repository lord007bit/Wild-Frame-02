shader_type spatial;
// Stage 8 moss cover overlay (used as `material_overlay`). Triplanar CC0 forest moss
// that settles only on up-facing surfaces of rocks and logs, broken up at a large scale
// so it reads as growth, not paint. Opaque-ish mix; no emission.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float tile_m = 0.75;
uniform float coverage : hint_range(0.0, 1.0) = 0.55;
uniform float sharpness = 6.0;

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 wts) {
	return texture(tex, p.zy / tile_m).rgb * wts.x
		+ texture(tex, p.xz / tile_m).rgb * wts.y
		+ texture(tex, p.xy / tile_m).rgb * wts.z;
}

void fragment() {
	vec3 n = normalize(w_nrm);
	vec3 wts = pow(abs(n), vec3(4.0));
	wts /= max(wts.x + wts.y + wts.z, 0.0001);
	float up = clamp((n.y - (1.0 - coverage)) * sharpness, 0.0, 1.0);
	float breakup = texture(moss_albedo, w_pos.xz / (tile_m * 9.0) + vec2(0.37, 0.11)).g;
	vec3 orm = triplanar(moss_orm, w_pos, wts);
	ALBEDO = triplanar(moss_albedo, w_pos, wts);
	ROUGHNESS = clamp(orm.g, 0.6, 1.0);
	AO = orm.r;
	ALPHA = up * smoothstep(0.12, 0.42, breakup);
}
