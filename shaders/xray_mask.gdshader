shader_type spatial;
// Pass 1 of the parasite's prey sense: marks the body's screen footprint in the stencil buffer
// (through walls too) without drawing anything, so the outline pass can skip the interior.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, shadows_disabled, blend_mix, fog_disabled;
stencil_mode write, compare_always, 1;

instance uniform float xray = 0.0;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
