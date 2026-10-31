// Uber surface for the ship: PBR maps + world-space weathering (floor grime, rust leaks,
// puddles, frost) and macro variation to hide tiling. Included by ship_surface*.gdshader.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D opacity_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D streak_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D frost_albedo : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D frost_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint : source_color = vec4(1.0);
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;
uniform float albedo_contrast : hint_range(0.0, 1.5) = 1.0;
uniform bool use_vertex_color = true;
uniform float uv_scale = 0.5;
uniform float metallic_mul : hint_range(0.0, 1.0) = 1.0;
uniform float metallic_add : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_mul = 1.0;
uniform float roughness_add = 0.0;
uniform float normal_depth = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.7;
uniform float specular_amt : hint_range(0.0, 1.0) = 0.5;
#ifdef CUTOUT
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
#endif

uniform float macro_var : hint_range(0.0, 1.0) = 0.18;
uniform float grime : hint_range(0.0, 1.5) = 0.5;
uniform float grime_height = 0.7;
uniform vec4 grime_color : source_color = vec4(0.16, 0.13, 0.09, 1.0);
uniform float leaks : hint_range(0.0, 1.5) = 0.0;
uniform vec4 leak_color : source_color = vec4(0.33, 0.16, 0.07, 1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float puddles : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float emission_mul = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// biplanar-ish projection of the noise texture in world space
vec4 world_noise(vec3 p, vec3 n, float scale) {
	vec3 an = abs(n);
	vec2 uv = an.y > max(an.x, an.z) ? p.xz : (an.x > an.z ? p.zy : p.xy);
	return texture(noise_tex, uv * scale);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 alb = texture(albedo_tex, uv);
	vec3 nmap = texture(normal_tex, uv).rgb;
	float rough = texture(rough_tex, uv).g;
	float metal = texture(metal_tex, uv).r;
	float ao = texture(ao_tex, uv).r;

	vec3 avg = textureLod(albedo_tex, vec2(0.5), 12.0).rgb;
	vec3 col = mix(avg, alb.rgb, albedo_contrast) * tint.rgb;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), desaturate);
	// wear contrast also flattens the chip pattern in the roughness / metal maps
	rough = mix(textureLod(rough_tex, vec2(0.5), 12.0).g, rough, albedo_contrast);
	metal = mix(textureLod(metal_tex, vec2(0.5), 12.0).r, metal, albedo_contrast);
	rough = clamp(rough * roughness_mul + roughness_add, 0.02, 1.0);
	metal = clamp(metal * metallic_mul + metallic_add, 0.0, 1.0);

	// macro variation to break up tiling
	vec4 nz = world_noise(w_pos, w_nrm, 0.07);
	vec4 nz2 = world_noise(w_pos, w_nrm, 0.31);
	float var = (nz.r - 0.5) * 2.0;
	col *= 1.0 + var * macro_var;
	rough = clamp(rough + (nz2.g - 0.5) * 0.15 * macro_var * 4.0, 0.02, 1.0);

	// grime pooling near each deck's floor (decks are 4 m apart)
	float h = mod(w_pos.y + 8.0, 4.0);
	float vertical = 1.0 - abs(w_nrm.y);
	float g = smoothstep(grime_height, 0.0, h) * vertical;
	g += (1.0 - vertical) * step(0.5, w_nrm.y) * 0.35 * smoothstep(0.35, 0.75, nz.g); // dirty floors
	g *= grime * (0.55 + 0.9 * nz2.r);
	g = clamp(g, 0.0, 1.0);
	col = mix(col, grime_color.rgb * (0.6 + 0.6 * nz2.a), g * 0.85);
	rough = mix(rough, 0.85, g * 0.5);
	metal *= 1.0 - g * 0.7;

	// rust leaks running down vertical surfaces from above
	if (leaks > 0.0) {
		vec3 an = abs(w_nrm);
		float horiz = an.x > an.z ? w_pos.z : w_pos.x;
		float top = 1.0 - mod(w_pos.y + 8.0, 4.0) / 4.0; // stronger near each ceiling
		vec4 st = texture(streak_tex, vec2(horiz * 0.21, -w_pos.y * 0.11));
		float l = st.r * vertical * leaks * (0.4 + 0.6 * top) * smoothstep(0.3, 0.7, st.g + nz.r * 0.4);
		l = clamp(l * 1.6, 0.0, 1.0);
		col = mix(col, leak_color.rgb * (0.7 + 0.5 * nz2.b), l * 0.8);
		rough = mix(rough, 0.75, l * 0.6);
		metal *= 1.0 - l * 0.8;
	}

	// wetness and standing water on upward faces
	float up = smoothstep(0.7, 0.95, w_nrm.y);
	float puddle = up * puddles * smoothstep(0.45, 0.62, nz.b * 0.7 + nz.r * 0.5);
	float wet = clamp(wetness * (0.5 + 0.5 * nz.g) + puddle, 0.0, 1.0);
	col *= mix(1.0, 0.55, wet * (1.0 - metal));
	rough = mix(rough, 0.06, wet);
	float flat_n = puddle;

	// frost: upward and sheltered faces collect it first
	float fr = 0.0;
	if (frost > 0.0) {
		vec3 an = abs(w_nrm);
		vec2 fuv = an.y > max(an.x, an.z) ? w_pos.xz : (an.x > an.z ? w_pos.zy : w_pos.xy);
		vec3 fa = texture(frost_albedo, fuv * 0.6).rgb;
		fr = frost * smoothstep(0.25, 0.75, nz2.g * 0.6 + (w_nrm.y * 0.5 + 0.5) * 0.6 + nz.r * 0.2);
		fr = clamp(fr * 1.4, 0.0, 1.0);
		col = mix(col, fa * vec3(0.86, 0.93, 1.0), fr);
		rough = mix(rough, 0.55, fr);
		metal *= 1.0 - fr;
		nmap = mix(nmap, texture(frost_normal, fuv * 0.6).rgb, fr * 0.8);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = specular_amt;
	AO = mix(1.0, ao, ao_strength);
	AO_LIGHT_AFFECT = 0.25;
	NORMAL_MAP = mix(nmap, vec3(0.5, 0.5, 1.0), flat_n * 0.9);
	NORMAL_MAP_DEPTH = normal_depth;
	if (emission_mul > 0.0) {
		EMISSION = emission_color.rgb * emission_mul;
	}
#ifdef CUTOUT
	ALPHA = texture(opacity_tex, uv).r;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
#endif
}
