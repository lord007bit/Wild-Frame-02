shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

global uniform vec2 wf_wind_dir;
global uniform float wf_wind_speed;
global uniform float wf_wind_gust;
global uniform float wf_rain_wetness;

uniform vec4 shallow_color : source_color = vec4(0.16, 0.30, 0.28, 0.72);
uniform vec4 deep_color : source_color = vec4(0.03, 0.09, 0.11, 0.96);
uniform vec4 foam_color : source_color = vec4(0.86, 0.89, 0.88, 0.92);
uniform vec3 sky_reflection_tint : source_color = vec3(0.62, 0.74, 0.84);
uniform vec2 flow_direction = vec2(0.08, 0.04);
uniform float flow_speed : hint_range(0.0, 2.0) = 0.22;
uniform float wave_scale : hint_range(0.01, 2.0) = 0.18;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.28;
uniform float absorption_depth_m : hint_range(0.2, 16.0) = 3.8;
uniform float foam_depth_m : hint_range(0.05, 1.5) = 0.38;
uniform vec2 wind_direction_xz = vec2(0.9487, 0.3162);
uniform float wind_speed_mps : hint_range(0.0, 24.0) = 3.2;
uniform float gust_strength : hint_range(0.0, 1.0) = 0.25;
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

varying vec3 v_world_pos;
varying float v_crest_factor;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 gerstner_train(vec2 xz, vec2 dir, float k, float amp, float steep, float phase_spd, float t) {
	float theta = dot(dir, xz) * k - t * phase_spd;
	float s = sin(theta);
	float c = cos(theta);
	return vec3(dir.x * (steep * amp * c), amp * s, dir.y * (steep * amp * c));
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 eff_wind_dir = normalize(wind_direction_xz + wf_wind_dir * 0.35 + vec2(0.0001, 0.0001));
	float eff_wind = max(wind_speed_mps, wf_wind_speed) * (1.0 + max(gust_strength, wf_wind_gust) * 0.28);
	float wind_factor = clamp(eff_wind / 11.0, 0.04, 1.35);

	vec2 dir_1 = eff_wind_dir;
	vec2 dir_2 = normalize(vec2(dir_1.x * 0.91 - dir_1.y * 0.41, dir_1.x * 0.41 + dir_1.y * 0.91));
	vec2 dir_3 = normalize(vec2(dir_1.x * 0.88 + dir_1.y * 0.47, -dir_1.x * 0.47 + dir_1.y * 0.88));

	vec3 g1 = gerstner_train(v_world_pos.xz, dir_1, 0.52, 0.055 * wind_factor, 0.42, 2.25, TIME);
	vec3 g2 = gerstner_train(v_world_pos.xz, dir_2, 0.94, 0.028 * wind_factor, 0.36, 3.05, TIME);
	vec3 g3 = gerstner_train(v_world_pos.xz, dir_3, 1.62, 0.014 * wind_factor, 0.30, 3.85, TIME);
	vec3 disp = g1 + g2 + g3;

	VERTEX += disp;
	v_crest_factor = clamp((disp.y / max(0.095 * wind_factor, 0.015)) * 0.5 + 0.5, 0.0, 1.0);
}

vec2 raindrop_ripple_slope(vec2 xz, float t, float rain_amt) {
	if (rain_amt <= 0.01) {
		return vec2(0.0);
	}
	vec2 total_grad = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 2.6 : 4.1;
		vec2 st = xz * scale + float(layer) * vec2(17.3, 29.7);
		vec2 cell = floor(st);
		vec2 frac_uv = fract(st);
		vec2 rnd = hash22(cell);
		float period = 1.35;
		float age = fract(t / period + rnd.x * 0.97 + rnd.y * 0.31) * period;
		vec2 drop_center = vec2(0.22) + rnd * 0.56;
		vec2 delta = frac_uv - drop_center;
		float r = length(delta) + 0.001;
		float wave_front = age * 0.62;
		float ring_env = exp(-abs(r - wave_front) * 14.0) * exp(-age * 2.4) * smoothstep(0.52, 0.08, r);
		float osc = cos((r - wave_front) * 44.0);
		total_grad += (delta / r) * (osc * ring_env);
	}
	return total_grad * (rain_amt * 0.42);
}

vec3 procedural_wave_normal(vec2 xz, float t, float eff_wind, float rain_amt) {
	vec2 wind_d = normalize(wind_direction_xz + flow_direction * 0.45 + vec2(0.001, 0.001));
	vec2 cross_d = vec2(-wind_d.y, wind_d.x);
	float wind_norm_boost = clamp(0.45 + eff_wind * 0.085, 0.35, 1.75);
	float advect = flow_speed + eff_wind * 0.038;

	vec2 uv1 = xz * wave_scale - wind_d * (t * advect);
	vec2 uv2 = xz * (wave_scale * 1.85) - (wind_d * 0.72 + cross_d * 0.42) * (t * advect * 1.38);
	vec2 uv3 = xz * (wave_scale * 3.40) - (wind_d * 0.64 - cross_d * 0.52) * (t * advect * 1.92);

	float gx = cos(uv1.x * 6.2831) * 0.50 + cos(uv2.x * 6.2831 + uv2.y * 3.1415) * 0.34 + cos(uv3.x * 6.2831) * 0.16;
	float gz = sin(uv1.y * 6.2831) * 0.50 + sin(uv2.y * 6.2831 - uv2.x * 3.1415) * 0.34 + sin(uv3.y * 6.2831) * 0.16;
	vec2 slope = vec2(gx, gz) * (normal_strength * wind_norm_boost);
	slope += raindrop_ripple_slope(xz, t, rain_amt);
	return normalize(vec3(-slope.x, 1.0, -slope.y));
}

void fragment() {
	float eff_rain = max(rain_intensity, wf_rain_wetness);
	float eff_wind = max(wind_speed_mps, wf_wind_speed) * (1.0 + max(gust_strength, wf_wind_gust) * 0.25);
	vec3 w_norm = procedural_wave_normal(v_world_pos.xz, TIME, eff_wind, eff_rain);
	NORMAL = normalize((VIEW_MATRIX * vec4(w_norm, 0.0)).xyz);

	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_p.xyz /= max(abs(view_p.w), 0.00001);
	float scene_linear_z = -view_p.z;
	float water_linear_z = -VERTEX.z;
	float water_depth = max(0.0, scene_linear_z - water_linear_z);

	float depth_factor = clamp(1.0 - exp(-water_depth / absorption_depth_m), 0.0, 1.0);
	vec2 refract_uv = clamp(SCREEN_UV + w_norm.xz * 0.016 * clamp(water_depth, 0.0, 1.0), vec2(0.001), vec2(0.999));
	vec3 seabed = texture(screen_tex, refract_uv).rgb;

	vec3 body_col = mix(shallow_color.rgb, deep_color.rgb, depth_factor);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.5);
	vec3 refl_col = mix(body_col * 1.25, sky_reflection_tint, 0.58);
	vec3 col = mix(mix(seabed, body_col, clamp(0.45 + depth_factor * 0.52, 0.0, 1.0)), refl_col, fresnel * 0.62);

	float shore_foam = 1.0 - smoothstep(0.02, foam_depth_m, water_depth);
	float wind_whitecaps = smoothstep(7.2, 13.5, eff_wind) * smoothstep(0.72, 0.96, v_crest_factor) * 0.55;
	float rain_glint = eff_rain * clamp(length(w_norm.xz) * 0.85, 0.0, 0.22);
	float foam_ripple = 0.5 + 0.5 * sin(v_world_pos.x * 2.6 + v_world_pos.z * 2.3 - TIME * 2.2);
	float total_foam = clamp(shore_foam * (0.55 + 0.45 * foam_ripple) + wind_whitecaps + rain_glint, 0.0, 0.88);
	col = mix(col, foam_color.rgb, total_foam);

	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.04, 0.26, clamp(eff_wind / 14.0, 0.0, 1.0) * 0.65 + eff_rain * 0.35 + total_foam * 0.4), 0.03, 0.45);
	SPECULAR = 0.68;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, depth_factor) + fresnel * 0.25 + total_foam * 0.2, 0.55, 0.99);
}
