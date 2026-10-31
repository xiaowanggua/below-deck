shader_type spatial;
// Storm ocean: Gerstner swell in the sea's own frame (the sea pivot is counter-rotated to fake
// ship motion), foam on crests, and a hole where the hull is so water never enters the ship.
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 deep_color : source_color = vec4(0.004, 0.012, 0.016, 1.0);
uniform vec4 scatter_color : source_color = vec4(0.02, 0.07, 0.07, 1.0);
uniform vec4 foam_color : source_color = vec4(0.55, 0.6, 0.6, 1.0);
uniform float amplitude = 1.0;
uniform float flash = 0.0;
// hull footprint in ship (= world) space
uniform float hull_half_width = 9.3;
uniform float hull_z_min = -26.0;
uniform float hull_z_max = 37.5;
uniform float bow_tip_z = -44.0;

// x,y = direction, z = steepness, w = wavelength
const vec4 WAVES[6] = vec4[](
	vec4(0.9, 0.42, 0.20, 46.0),
	vec4(0.7, -0.7, 0.16, 31.0),
	vec4(0.96, 0.27, 0.14, 19.0),
	vec4(0.3, 0.95, 0.12, 13.0),
	vec4(-0.4, 0.92, 0.10, 8.5),
	vec4(0.82, -0.57, 0.08, 5.3)
);

varying vec3 w_pos;
varying float crest;

vec3 gerstner(vec4 wave, vec3 p, inout vec3 tangent, inout vec3 binormal, float t) {
	float k = 6.28318 / wave.w;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(wave.xy);
	float f = k * (dot(d, p.xz) - c * t);
	float a = wave.z / k * amplitude;
	float s = sin(f);
	float co = cos(f);
	tangent += vec3(-d.x * d.x * (wave.z * amplitude * s), d.x * (wave.z * amplitude * co), -d.x * d.y * (wave.z * amplitude * s));
	binormal += vec3(-d.x * d.y * (wave.z * amplitude * s), d.y * (wave.z * amplitude * co), -d.y * d.y * (wave.z * amplitude * s));
	return vec3(d.x * (a * co), a * s, d.y * (a * co));
}

void vertex() {
	vec3 p = VERTEX;
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		disp += gerstner(WAVES[i], p, tangent, binormal, TIME);
	}
	VERTEX = p + disp;
	NORMAL = normalize(cross(binormal, tangent));
	crest = disp.y;
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// cut out the hull footprint
	float hw = hull_half_width;
	if (w_pos.z < hull_z_min) {
		hw *= clamp((w_pos.z - bow_tip_z) / (hull_z_min - bow_tip_z), 0.0, 1.0);
	}
	if (abs(w_pos.x) < hw && w_pos.z < hull_z_max && w_pos.z > bow_tip_z) {
		discard;
	}
	vec2 uv = w_pos.xz;
	float t = TIME;
	vec4 n1 = texture(noise_tex, uv * 0.045 + vec2(t * 0.012, t * 0.006));
	vec4 n2 = texture(noise_tex, uv * 0.17 - vec2(t * 0.02, -t * 0.011));
	vec3 detail = vec3((n1.g - 0.5) * 0.5 + (n2.r - 0.5) * 0.35, 0.0, (n1.r - 0.5) * 0.5 + (n2.g - 0.5) * 0.35);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(detail, 0.0)).xyz * 0.6);

	float foam = smoothstep(0.9, 2.3, crest * (0.8 + n2.b)) * smoothstep(0.35, 0.6, n1.b + n2.a * 0.3);
	foam += smoothstep(0.82, 0.95, n2.b) * 0.15; // streaks of spindrift
	// hull wash: churned water hugging the hull
	float hull_d = abs(abs(w_pos.x) - hull_half_width);
	foam += smoothstep(2.5, 0.0, hull_d) * smoothstep(0.4, 0.7, n1.a) * 0.6;
	foam = clamp(foam, 0.0, 1.0);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 body = mix(deep_color.rgb, scatter_color.rgb, clamp(crest * 0.25 + 0.2, 0.0, 1.0) * (1.0 - fres));
	ALBEDO = mix(body, foam_color.rgb, foam);
	ROUGHNESS = mix(0.06, 0.8, foam);
	SPECULAR = 0.5;
	EMISSION = vec3(0.35, 0.4, 0.45) * flash * (0.04 + fres * 0.3);
}
