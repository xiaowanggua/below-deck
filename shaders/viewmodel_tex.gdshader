shader_type spatial;
// The stolen forearm (textured model) in first person: depth squashed towards the camera like
// the rest of the viewmodel, veins throbbing darker as the body is used up.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform float use_orm = 1.0;
uniform float swell = 0.0;          // 0..1 aiming / striking
uniform float wear = 0.0;           // 0..1 how far the body is spent

void vertex() {
	VERTEX += NORMAL * swell * (0.009 + 0.003 * sin(TIME * 13.0));  // straining, twitching
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, 0.96);
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float l = dot(a, vec3(0.3, 0.59, 0.11));
	// reddish veins in the texture swell and darken
	float vein = clamp((a.r - a.g) * 3.0, 0.0, 1.0);
	a = mix(a, a * vec3(0.55, 0.12, 0.12), vein * (0.3 + 0.5 * swell + 0.4 * wear));
	a = mix(a, vec3(l) * vec3(0.8, 0.78, 0.8), wear * 0.25);
	ALBEDO = a;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = mix(0.6, orm.g, use_orm);
	METALLIC = 0.0;
	AO = mix(1.0, orm.r, use_orm);
	SPECULAR = 0.35 + swell * 0.2;
}
