shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.16, 0.30, 0.28, 0.72);
uniform vec4 deep_color : source_color = vec4(0.03, 0.09, 0.11, 0.96);
uniform vec4 foam_color : source_color = vec4(0.86, 0.89, 0.88, 0.92);
uniform vec2 flow_direction = vec2(0.08, 0.04);
uniform float flow_speed : hint_range(0.0, 2.0) = 0.22;
uniform float wave_scale : hint_range(0.01, 2.0) = 0.18;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.28;
uniform float absorption_depth_m : hint_range(0.2, 16.0) = 3.8;
uniform float foam_depth_m : hint_range(0.05, 1.5) = 0.38;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(v_world_pos.x * 0.45 + TIME * 1.4) * cos(v_world_pos.z * 0.42 - TIME * 1.1);
	VERTEX.y += ripple * 0.025;
}

vec3 procedural_wave_normal(vec2 xz, float t) {
	vec2 dir_a = normalize(flow_direction + vec2(0.001, 0.001));
	vec2 dir_b = vec2(-dir_a.y, dir_a.x);
	vec2 uv1 = xz * wave_scale - dir_a * (t * flow_speed);
	vec2 uv2 = xz * (wave_scale * 1.73) - (dir_a * 0.65 + dir_b * 0.45) * (t * flow_speed * 1.35);
	float gx = cos(uv1.x * 6.2831) * 0.55 + cos(uv2.x * 6.2831 + uv2.y * 3.1415) * 0.45;
	float gz = sin(uv1.y * 6.2831) * 0.55 + sin(uv2.y * 6.2831 - uv2.x * 3.1415) * 0.45;
	return normalize(vec3(-gx * normal_strength, 1.0, -gz * normal_strength));
}

void fragment() {
	vec3 w_norm = procedural_wave_normal(v_world_pos.xz, TIME);
	NORMAL = normalize((VIEW_MATRIX * vec4(w_norm, 0.0)).xyz);

	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_p.xyz /= max(abs(view_p.w), 0.00001);
	float scene_linear_z = -view_p.z;
	float water_linear_z = -VERTEX.z;
	float water_depth = max(0.0, scene_linear_z - water_linear_z);

	float depth_factor = clamp(1.0 - exp(-water_depth / absorption_depth_m), 0.0, 1.0);
	vec2 refract_uv = clamp(SCREEN_UV + w_norm.xz * 0.014 * clamp(water_depth, 0.0, 1.0), vec2(0.001), vec2(0.999));
	vec3 seabed = texture(screen_tex, refract_uv).rgb;

	vec3 body_col = mix(shallow_color.rgb, deep_color.rgb, depth_factor);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.5);
	vec3 col = mix(mix(seabed, body_col, clamp(0.45 + depth_factor * 0.52, 0.0, 1.0)), body_col * 1.35, fresnel * 0.55);

	float foam_mask = 1.0 - smoothstep(0.02, foam_depth_m, water_depth);
	float foam_ripple = 0.5 + 0.5 * sin(v_world_pos.x * 2.6 + v_world_pos.z * 2.3 - TIME * 2.2);
	col = mix(col, foam_color.rgb, clamp(foam_mask * (0.55 + 0.45 * foam_ripple), 0.0, 0.85));

	ALBEDO = col;
	ROUGHNESS = mix(0.06, 0.24, foam_mask * 0.6);
	SPECULAR = 0.65;
	ALPHA = clamp(mix(shallow_color.a, deep_color.a, depth_factor) + fresnel * 0.25 + foam_mask * 0.2, 0.55, 0.99);
}
