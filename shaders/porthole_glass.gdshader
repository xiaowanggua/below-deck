shader_type spatial;
// Thick porthole glass: rain beads and runnels refract the scene behind, grime collects at the rim.
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float radius = 0.2;
uniform float rain = 1.0;
uniform vec3 tint : source_color = vec3(0.8, 0.88, 0.86);
global uniform float lightning;

float drops(vec2 uv, float t, out vec2 grad) {
	// beads: thresholded cellular noise; runnels: stretched noise moving down
	vec4 a = texture(noise_tex, uv * 0.9 + vec2(0.0, t * 0.015));
	vec4 b = texture(noise_tex, vec2(uv.x * 2.2, uv.y * 0.35 + t * 0.12));
	float bead = smoothstep(0.66, 0.74, a.b);
	float run = smoothstep(0.72, 0.8, b.g) * smoothstep(0.3, 0.6, a.r);
	float e = 0.02;
	float bx = smoothstep(0.66, 0.74, texture(noise_tex, (uv + vec2(e, 0.0)) * 0.9 + vec2(0.0, t * 0.015)).b);
	float by = smoothstep(0.66, 0.74, texture(noise_tex, (uv + vec2(0.0, e)) * 0.9 + vec2(0.0, t * 0.015)).b);
	grad = vec2(bx - bead, by - bead) / e;
	return clamp(bead + run, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV / radius; // UV is metric from the cap generator, centred on the porthole
	float r = length(p);
	vec2 grad;
	float d = drops(UV * 3.0, TIME, grad) * rain;
	vec2 offs = grad * 0.004 * rain;
	float rim = smoothstep(0.55, 1.0, r);
	float lod = 1.5 + d * 2.5 + rim * 2.0;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + offs, lod).rgb;
	vec3 grime = vec3(0.09, 0.085, 0.07);
	vec3 col = bg * tint * (1.0 - rim * 0.65) + grime * rim * 0.05;
	col += vec3(0.5, 0.6, 0.7) * lightning * (0.15 + d * 0.6);
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ROUGHNESS = mix(0.05, 0.3, rim);
	SPECULAR = 0.6;
	ALPHA = 1.0;
}
