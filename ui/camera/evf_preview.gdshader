shader_type canvas_item;
// Electronic-viewfinder exposure simulation (playtest #14): while the camera is raised the
// live view shows the camera's exposure and white balance with the same display-referred
// maths as the capture post shader (photography/shaders/capture_post.gdshader), so what the
// viewfinder shows is what the photo records.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 wb_gains = vec3(1.0);
uniform float exposure_gain = 1.0;

vec3 display_expose(vec3 c, vec3 wb, float gain) {
	vec3 lin = pow(max(c, vec3(0.0)), vec3(2.2)) * wb * gain;
	vec3 shoulder = 0.8 + 0.2 * (1.0 - exp(-(lin - 0.8) / 0.2));
	vec3 rolled = mix(lin, shoulder, step(vec3(0.8), lin));
	return pow(clamp(rolled, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2));
}

void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	COLOR = vec4(display_expose(col, wb_gains, exposure_gain), 1.0);
}
