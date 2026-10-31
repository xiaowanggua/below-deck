shader_type spatial;
// Dark standing water (flooded compartments, tanks). Opaque so SSR can reflect the lamps.
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 deep_color : source_color = vec4(0.012, 0.016, 0.014, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.05, 0.06, 0.045, 1.0);
uniform float ripple_strength = 0.6;
uniform float ripple_speed = 0.06;
uniform float oil = 0.35;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h(vec2 p) {
	float t = TIME * ripple_speed;
	return texture(noise_tex, p * 0.35 + vec2(t, t * 0.6)).g * 0.6
		+ texture(noise_tex, p * 0.9 - vec2(t * 0.7, -t)).r * 0.4;
}

void fragment() {
	vec2 p = w_pos.xz;
	float e = 0.03;
	float c = h(p);
	float dx = h(p + vec2(e, 0.0)) - c;
	float dz = h(p + vec2(0.0, e)) - c;
	vec3 n = normalize(vec3(-dx / e * 0.06 * ripple_strength, 1.0, -dz / e * 0.06 * ripple_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec4 nz = texture(noise_tex, p * 0.12);
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, nz.r * 0.6);
	// faint oil sheen
	vec3 sheen = 0.5 + 0.5 * cos(6.2831 * (nz.g * 2.0 + vec3(0.0, 0.33, 0.67)));
	ALBEDO += sheen * 0.012 * oil * smoothstep(0.5, 0.8, nz.b);
	ROUGHNESS = 0.03 + nz.a * 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.55;
}
