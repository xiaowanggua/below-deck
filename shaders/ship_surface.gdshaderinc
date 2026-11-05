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
// paint wear only in patches: the chip pattern of the texture shows where the world-space noise
// says so and stays clean paint elsewhere, so the texture's tiling stops repeating the same chips
uniform float wear_patches : hint_range(0.0, 1.0) = 0.0;
// floor heights of the ship's decks (sorted, unused slots -1000): grime, leaks and the painted
// band are measured from the deck below each pixel
uniform vec4 decks_a = vec4(-1000.0);
uniform vec4 decks_b = vec4(-1000.0);
uniform float band_h = 0.0;     // darker painted band along the foot of walls; 0 = none
uniform vec4 band_color : source_color = vec4(0.3, 0.33, 0.31, 1.0);
uniform float grime : hint_range(0.0, 1.5) = 0.5;
uniform float grime_height = 0.45;
uniform vec4 grime_color : source_color = vec4(0.16, 0.13, 0.09, 1.0);
uniform float leaks : hint_range(0.0, 1.5) = 0.0;
uniform vec4 leak_color : source_color = vec4(0.33, 0.16, 0.07, 1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float puddles : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
// welded steel deck plating: thin seams on a world-space grid plus a slightly different tone per
// plate (0 = none; only the hold's tank top uses it — on walls it read as brickwork). Walls would
// use seam_wall (along the wall, height above the deck), decks seam_flat (in plan), in metres.
uniform float seams : hint_range(0.0, 1.0) = 0.0;
uniform vec2 seam_wall = vec2(2.0, 1.5);
uniform vec2 seam_flat = vec2(2.0, 3.0);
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

// height above the deck this pixel stands on (100 when no deck is below)
float deck_height(float y) {
	float f = -1000.0;
	for (int i = 0; i < 4; i++) {
		if (decks_a[i] <= y + 0.03) { f = max(f, decks_a[i]); }
		if (decks_b[i] <= y + 0.03) { f = max(f, decks_b[i]); }
	}
	return f < -999.0 ? 100.0 : y - f;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	float h = deck_height(w_pos.y);
	float vertical = 1.0 - abs(w_nrm.y);
	vec4 alb = texture(albedo_tex, uv);
	vec3 nmap = texture(normal_tex, uv).rgb;
	float rough = texture(rough_tex, uv).g;
	float metal = texture(metal_tex, uv).r;
	float ao = texture(ao_tex, uv).r;

	float ac = albedo_contrast;
	float worn = 1.0;
	if (wear_patches > 0.0) {
		float wn = world_noise(w_pos, w_nrm, 0.21).a * 0.7 + world_noise(w_pos, w_nrm, 0.83).r * 0.3;
		worn = mix(1.0, 0.12 + 1.5 * smoothstep(0.45, 0.72, wn), wear_patches);
		ac *= worn;
		nmap = mix(vec3(0.5, 0.5, 1.0), nmap, clamp(worn, 0.35, 1.0));
	}
	vec3 avg = textureLod(albedo_tex, vec2(0.5), 12.0).rgb;
	vec3 tnt = tint.rgb;
	if (band_h > 0.0) {
		// two-tone paint: the band ends in a crisp line, with a thin lighter stripe above it
		float bm = step(0.6, vertical) * (1.0 - smoothstep(band_h - 0.004, band_h + 0.004, h));
		float stripe = step(0.6, vertical) * smoothstep(band_h + 0.03, band_h + 0.034, h) * (1.0 - smoothstep(band_h + 0.07, band_h + 0.074, h));
		tnt = mix(tnt, band_color.rgb, bm);
		tnt = mix(tnt, band_color.rgb * 0.6, stripe);
	}
	vec3 col = mix(avg, alb.rgb, ac) * tnt;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), desaturate);
	// wear contrast also flattens the chip pattern in the roughness / metal maps
	rough = mix(textureLod(rough_tex, vec2(0.5), 12.0).g, rough, min(ac, 1.0));
	metal = mix(textureLod(metal_tex, vec2(0.5), 12.0).r, metal, min(ac, 1.0));
	ao = mix(textureLod(ao_tex, vec2(0.5), 12.0).r, ao, min(ac, 1.0));
	rough = clamp(rough * roughness_mul + roughness_add, 0.02, 1.0);
	metal = clamp(metal * metallic_mul + metallic_add, 0.0, 1.0);

	// macro variation to break up tiling
	vec4 nz = world_noise(w_pos, w_nrm, 0.07);
	vec4 nz2 = world_noise(w_pos, w_nrm, 0.31);
	float var = (nz.r - 0.5) * 2.0;
	col *= 1.0 + var * macro_var;
	rough = clamp(rough + (nz2.g - 0.5) * 0.15 * macro_var * 4.0, 0.02, 1.0);

	// plating: each plate painted a touch differently, a dark weld line between plates with a
	// faint bead beside it, a little dirt collected along the seams
	if (seams > 0.0) {
		vec3 an = abs(w_nrm);
		bool flat_face = an.y > max(an.x, an.z);
		vec2 sp = flat_face ? w_pos.xz : vec2(an.x > an.z ? w_pos.z : w_pos.x, h);
		vec2 size = flat_face ? seam_flat : seam_wall;
		vec2 cell = sp / size;
		vec2 f = fract(cell);
		vec2 dm = min(f, 1.0 - f) * size;
		if (!flat_face && h > 50.0) {
			dm.y = 1.0;                       // no deck below: no horizontal seams to measure
		}
		float d = min(dm.x, dm.y);
		float aa = max(fwidth(d), 1e-4);
		float line = 1.0 - smoothstep(0.007, 0.009 + aa * 1.5, d);
		float bead = smoothstep(0.03, 0.012, d) * (1.0 - line);
		float dirt = smoothstep(0.14, 0.0, d);
		float tone = texture(noise_tex, floor(cell) * 0.37 + vec2(0.13, 0.71)).r - 0.5;
		col *= 1.0 + tone * 0.14 * seams;
		col *= 1.0 - (line * 0.38 + dirt * 0.07) * seams;
		col *= 1.0 + bead * 0.06 * seams;
		rough = mix(rough, 0.9, line * 0.6 * seams);
		ao *= 1.0 - line * 0.6 * seams;
	}

	// grime: a soft dark line where walls meet the deck, and worn traffic patches on floors
	float g = smoothstep(grime_height, 0.0, h) * vertical * (0.6 + 0.4 * smoothstep(0.3, 0.7, nz.g));
	g += (1.0 - vertical) * step(0.5, w_nrm.y) * 0.3 * smoothstep(0.4, 0.8, nz.g); // dirty floors
	g *= grime * (0.7 + 0.6 * nz2.r);
	g = clamp(g, 0.0, 1.0);
	col = mix(col, col * grime_color.rgb * 2.2, g * 0.7);
	rough = mix(rough, 0.85, g * 0.5);
	metal *= 1.0 - g * 0.7;

	// rust leaks: a few runs here and there, starting high on the wall and thinning out downwards
	if (leaks > 0.0) {
		vec3 an = abs(w_nrm);
		float horiz = an.x > an.z ? w_pos.z : w_pos.x;
		float deck = w_pos.y - h;
		float src = smoothstep(0.58, 0.78, texture(noise_tex, vec2(horiz * 0.045, deck * 0.137 + 0.31)).g);
		float reach = mix(0.6, 2.2, texture(noise_tex, vec2(horiz * 0.21, deck * 0.09)).b);
		float fall = smoothstep(2.9 - reach, 2.9, h) * step(h, 3.6);
		vec4 st = texture(streak_tex, vec2(horiz * 0.16, -w_pos.y * 0.09));
		float l = st.r * vertical * leaks * src * fall;
		l = clamp(l * 1.5, 0.0, 1.0);
		col = mix(col, col * leak_color.rgb * 2.4, l * 0.6);
		rough = mix(rough, 0.75, l * 0.5);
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
