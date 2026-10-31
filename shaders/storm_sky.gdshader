shader_type sky;
// Night storm sky: heavy low cloud deck, faint moon glow, lightning flashes inside the clouds.

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 zenith_color : source_color = vec3(0.006, 0.008, 0.011);
uniform vec3 horizon_color : source_color = vec3(0.022, 0.027, 0.032);
uniform vec3 cloud_color : source_color = vec3(0.03, 0.034, 0.04);
uniform vec3 moon_dir = vec3(0.35, 0.45, -0.82);
uniform float flash = 0.0;
uniform vec2 flash_pos = vec2(0.3, -0.6);

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, zenith_color, pow(h, 0.45));
	if (d.y > -0.05) {
		float dy = max(d.y, 0.03);
		vec2 cuv = d.xz / dy * 0.06;
		float t = TIME * 0.004;
		float c = texture(noise_tex, cuv + vec2(t, t * 0.4)).r * 0.65
			+ texture(noise_tex, cuv * 2.7 - vec2(t * 1.7, 0.0)).g * 0.35;
		float dens = smoothstep(0.25, 0.75, c);
		vec3 md = normalize(moon_dir);
		float moon = pow(max(dot(d, md), 0.0), 18.0);
		col = mix(col, cloud_color * (0.6 + 0.8 * c), dens);
		col += vec3(0.05, 0.06, 0.07) * moon * (1.0 - dens * 0.8);
		// lightning lights up the cloud base from within
		float fd = distance(d.xz, flash_pos);
		float glow = exp(-fd * 2.2) * (0.4 + c);
		col += vec3(0.55, 0.6, 0.75) * flash * (glow * 2.0 + dens * 0.25) * smoothstep(-0.05, 0.15, d.y);
	} else {
		col = horizon_color * 0.4;
	}
	COLOR = col;
}
