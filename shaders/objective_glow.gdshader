shader_type spatial;
// Where to go next: a pulsing pale rim over the door leaf / console, drawn on top of its own shading.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.85, 0.92, 1.0);

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float pulse = 0.55 + 0.45 * sin(TIME * 4.0);
	ALBEDO = tint * (0.1 + 0.55 * rim) * pulse;
}
