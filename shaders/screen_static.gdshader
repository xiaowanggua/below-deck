shader_type spatial;
// Old CRT showing static with a rolling bar.
render_mode unshaded, cull_back;

uniform float energy = 2.2;
uniform vec3 tint : source_color = vec3(0.75, 0.85, 1.0);

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 uv = UV;
	float t = floor(TIME * 24.0);
	float n = hash(floor(uv * vec2(220.0, 160.0)) + t * 1.37);
	float scan = 0.82 + 0.18 * sin(uv.y * 900.0);
	float roll = smoothstep(0.0, 0.08, fract(uv.y * 0.6 - TIME * 0.17)) * 0.35 + 0.65;
	vec2 c = uv - 0.5;
	float vig = smoothstep(0.75, 0.25, length(c * vec2(1.0, 1.25)));
	float v = n * scan * roll * vig;
	ALBEDO = tint * v * energy;
}
