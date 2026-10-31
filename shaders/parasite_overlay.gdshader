shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
// Overlay drawn on a possessed crew member: dark veins creeping from an origin point (neck /
// shoulder) outwards; `amount` grows the infected radius, `pulse` throbs it.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 origin_l = vec3(0.0, 1.45, 0.0);   // model-space infection origin
uniform vec3 origin_r = vec3(0.0, 1.45, 0.0);
uniform float amount = 0.0;
uniform float pulse = 0.0;

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	float d = min(distance(v_pos, origin_l), distance(v_pos, origin_r));
	float reach = amount * 0.6;
	float n = texture(noise_tex, v_pos.xy * 3.1 + v_pos.zx * 1.7).r;
	float n2 = texture(noise_tex, v_pos.yz * 7.0).g;
	float edge = reach + (n - 0.5) * 0.18;
	float inside = 1.0 - smoothstep(edge - 0.04, edge + 0.02, d);
	float veins = smoothstep(0.46, 0.5, n2) * (1.0 - smoothstep(0.5, 0.54, n2));
	float a = inside * clamp(veins * 1.6 + smoothstep(reach * 0.55, 0.0, d) * 0.55, 0.0, 1.0);
	float throb = 0.75 + 0.25 * sin(TIME * 4.0 + d * 12.0) * pulse;
	ALBEDO = vec3(0.07, 0.01, 0.015) * throb;
	ALPHA = a * 0.92;
}
