shader_type spatial;
// Cloth / glove / skin for the first-person arms; depth squashed towards the camera like the flesh
// so the arms never sink into walls.
uniform vec3 albedo : source_color = vec3(0.5);
uniform float roughness = 0.8;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, 0.96);
}

void fragment() {
	float n = texture(noise_tex, UV * vec2(2.0, 6.0)).r;
	ALBEDO = albedo * (0.82 + 0.3 * n);
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
}
