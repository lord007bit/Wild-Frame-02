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
// Distant tree impostor (authored LOD3 crossed cards, playtest #20): both cards turn to
// face the camera around Y, a per-pixel dither picks one view so they never z-fight,
// alpha keeps its coverage in low mips, the sky-coloured fringe texels are pulled to the
// canopy colour, and lighting uses a canopy normal so it matches the LOD2 mesh.
uniform bool impostor_mode = false;
uniform vec3 impostor_fringe_color : source_color = vec3(0.10, 0.14, 0.09);

varying vec3 v_instance_color;
varying float v_card_x;
varying float v_card_x_share;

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
	v_card_x = 1.0;
	v_card_x_share = 1.0;
	if (impostor_mode) {
		vec3 cam_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		vec2 d = normalize(cam_local.xz + vec2(0.0001, 0.0));
		bool card_x = abs(VERTEX.x) >= abs(VERTEX.z);
		// Signed position along the card: +X for the XY card, -Z for the ZY card.
		float along = card_x ? VERTEX.x : -VERTEX.z;
		vec2 right = vec2(d.y, -d.x);
		VERTEX.xz = right * along;
		// Share of pixels for the XY card = how squarely the camera faces its plane.
		v_card_x = card_x ? 1.0 : 0.0;
		v_card_x_share = d.y * d.y;
		NORMAL = normalize(vec3(d.x, 0.0, d.y) * 0.45 + vec3(0.0, 0.55, 0.0));
	}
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

float wf_dither(vec2 frag) {
	return fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec4 tex_c = use_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	float alpha = tex_c.a;
	if (impostor_mode) {
		// Exactly one of the two camera-facing cards survives per pixel.
		bool want_x = wf_dither(FRAGCOORD.xy) < v_card_x_share;
		if (want_x != (v_card_x > 0.5)) {
			discard;
		}
		// Coverage-preserving alpha: low mips average alpha down, so scale it back up.
		vec2 texel_uv = UV * vec2(textureSize(albedo_tex, 0));
		float mip = 0.5 * log2(max(max(dot(dFdx(texel_uv), dFdx(texel_uv)), dot(dFdy(texel_uv), dFdy(texel_uv))), 1.0));
		alpha *= 1.0 + max(mip, 0.0) * 0.28;
		tex_c.rgb = mix(impostor_fringe_color, tex_c.rgb, smoothstep(alpha_scissor, alpha_scissor + 0.4, tex_c.a));
	}
	if (alpha_scissor > 0.01 && alpha < alpha_scissor) {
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
	if (impostor_mode) {
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
	}
}
