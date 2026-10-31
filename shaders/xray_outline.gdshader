shader_type spatial;
// Pass 2: the body pushed out a few pixels along its normals, drawn only outside the stencil
// footprint (a pure silhouette line) and only where a nearer surface hides the body.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_front, shadows_disabled, blend_mix, fog_disabled;
stencil_mode read, compare_not_equal, 1;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.93, 0.96, 1.0);
uniform float width = 0.0042;
instance uniform float xray = 0.0;

void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vp.xyz += vn * width * max(-vp.z, 0.4);
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	float scene = texture(depth_tex, SCREEN_UV).r;
	// reverse-z: a larger stored depth is nearer, i.e. something stands between us and the body
	float hidden = step(FRAGCOORD.z + 0.00002, scene);
	ALBEDO = tint;
	ALPHA = xray * hidden * 0.9;
}
