shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Motion smear of the first-person lash: a translucent dark-blood ribbon swept between the last few
// frames of the tentacle. Vertex alpha fades with age and towards the root. Depth squashed towards
// the camera like the rest of the viewmodel.

uniform vec3 tint : source_color = vec3(0.30, 0.035, 0.03);

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, 0.96);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	ALPHA = COLOR.a;
}
