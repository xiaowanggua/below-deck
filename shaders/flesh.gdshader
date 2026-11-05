shader_type spatial;
render_mode cull_back;
// Wet parasite flesh: dark arterial base, pale tendons along the length, pulsing veins, wet sheen
// kept moderate. Optional viewmodel depth squash so first-person tendrils never sink into walls.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 base_col : source_color = vec3(0.40, 0.075, 0.065);
uniform vec3 vein_col : source_color = vec3(0.10, 0.01, 0.02);
uniform vec3 tendon_col : source_color = vec3(0.62, 0.42, 0.36);
uniform float pulse = 0.0;
uniform float wiggle = 0.0;         // vertex wave amplitude (tendrils)
uniform float wiggle_speed = 3.0;
uniform float viewmodel = 0.0;      // 1: pull depth towards the camera
uniform float uv_len_scale = 1.0;

varying float v_along;

void vertex() {
	v_along = UV.y * uv_len_scale;
	if (wiggle > 0.0) {
		float w = sin(UV.y * 9.0 - TIME * wiggle_speed) * wiggle * UV.y;
		VERTEX += NORMAL * sin(UV.y * 23.0 + TIME * 5.0) * 0.004 + vec3(w, w * 0.5, 0.0);
	}
	if (viewmodel > 0.5) {
		// reverse-z: pull towards the near plane (z = w) so first-person flesh never clips walls
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		POSITION.z = mix(POSITION.z, POSITION.w, 0.96);
	}
}

void fragment() {
	vec2 uv = vec2(UV.x * 0.5, v_along * 0.6);
	vec4 n = texture(noise_tex, uv * 1.7);
	vec4 n2 = texture(noise_tex, uv * 5.3 + vec2(0.37, 0.11));
	float veins = smoothstep(0.47, 0.5, n.r) * (1.0 - smoothstep(0.5, 0.53, n.r));
	float tendon = smoothstep(0.62, 0.8, n2.g) * 0.6;
	float throb = 0.5 + 0.5 * sin(TIME * 5.0 + v_along * 4.0);
	vec3 col = mix(base_col, tendon_col, tendon);
	col = mix(col, vein_col, veins * 0.8);
	col *= 0.75 + 0.35 * n2.b;
	ALBEDO = col;
	ROUGHNESS = mix(0.32, 0.6, n2.r);
	SPECULAR = 0.45;
	// the veins darken and throb rather than glow: a hint of heat only when it strains
	EMISSION = vec3(0.11, 0.008, 0.006) * veins * pulse * throb;
	BACKLIGHT = vec3(0.4, 0.06, 0.04);
	NORMAL_MAP = vec3(0.5 + (n2.r - 0.5) * 0.5, 0.5 + (n2.g - 0.5) * 0.5, 1.0);
}
