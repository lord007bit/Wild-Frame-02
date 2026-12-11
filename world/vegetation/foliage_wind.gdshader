shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform vec2 wf_wind_dir;
global uniform float wf_wind_speed;
global uniform float wf_wind_gust;
global uniform float wf_rain_wetness;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool use_albedo_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal_tex = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float alpha_scissor : hint_range(0.0, 0.95) = 0.0;
uniform float base_roughness : hint_range(0.1, 1.0) = 0.86;
uniform float canopy_height_m : hint_range(0.5, 32.0) = 4.2;
uniform float sway_flexibility : hint_range(0.0, 0.6) = 0.11;
uniform float flutter_amp : hint_range(0.0, 0.25) = 0.045;

varying vec3 v_instance_color;

void vertex() {
	v_instance_color = COLOR.rgb;
	// The renderer needs a tangent basis for NORMAL_MAP. Some imported tree surfaces
	// carry none (no UVs at import), which made Forward+ print one warning per foliage
	// instance. Writing TANGENT here keeps a valid basis on every mesh: real tangents are
	// only re-orthogonalised; missing ones get one perpendicular to the normal.
	float bin_sign = dot(cross(NORMAL, TANGENT), BINORMAL) < 0.0 ? -1.0 : 1.0;
	vec3 tan_ortho = TANGENT - NORMAL * dot(NORMAL, TANGENT);
	if (dot(tan_ortho, tan_ortho) < 1e-6) {
		vec3 tan_ref = abs(NORMAL.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		tan_ortho = cross(tan_ref, NORMAL);
	}
	TANGENT = normalize(tan_ortho);
	BINORMAL = cross(NORMAL, TANGENT) * bin_sign;
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase_seed = dot(world_origin.xz, vec2(0.137, 0.193));

	vec2 w_dir = normalize(wf_wind_dir + vec2(0.0001, 0.0001));
	float eff_wind = wf_wind_speed * (1.0 + wf_wind_gust * (0.55 + 0.45 * sin(TIME * 1.35 + phase_seed)));
	float h_norm = clamp(VERTEX.y / max(canopy_height_m, 0.4), 0.0, 1.35);
	float bend_weight = h_norm * h_norm;

	float main_sway = (0.62 + 0.38 * sin(TIME * (1.15 + eff_wind * 0.14) + phase_seed)) * eff_wind * 0.085 * sway_flexibility;
	float gust_bob = cos(TIME * 2.35 + phase_seed * 1.7) * eff_wind * 0.025 * sway_flexibility;
	vec2 world_bend_xz = w_dir * (main_sway * bend_weight) + vec2(-w_dir.y, w_dir.x) * (gust_bob * bend_weight);

	float leaf_flutter = sin(TIME * (5.2 + eff_wind * 0.45) + VERTEX.x * 3.7 + VERTEX.z * 4.1 + phase_seed) * flutter_amp * clamp(eff_wind / 6.0, 0.1, 1.6) * clamp(h_norm, 0.0, 1.0);

	vec3 local_wind_dir = normalize((inverse(MODEL_MATRIX) * vec4(world_bend_xz.x, 0.0, world_bend_xz.y, 0.0)).xyz + vec3(0.0001));
	float bend_len = length(world_bend_xz);
	VERTEX.xz += local_wind_dir.xz * bend_len;
	VERTEX += NORMAL * leaf_flutter;
}

void fragment() {
	vec4 tex_c = use_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	if (alpha_scissor > 0.01 && tex_c.a < alpha_scissor) {
		discard;
	}
	vec3 base_rgb = tex_c.rgb * albedo_tint.rgb * v_instance_color;
	float wetness = clamp(wf_rain_wetness, 0.0, 1.0);
	ALBEDO = base_rgb * mix(1.0, 0.78, wetness);
	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = mix(base_roughness, 0.34, wetness * 0.72);
	SPECULAR = mix(0.22, 0.54, wetness);
}
