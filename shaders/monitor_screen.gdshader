shader_type spatial;
render_mode cull_back;
// An idle monitor: dark glass with dim rows of text and a faint scanline, in the ship's single light
// colour. UVs are in metres (Kit boxes), so the text size stays the same on every screen.

uniform vec3 tint : source_color = vec3(0.86, 0.94, 0.92);
uniform float energy = 0.45;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }

void fragment() {
	vec2 p = UV;
	float seed = hash(floor(NODE_POSITION_WORLD.xz * 3.0));
	float line = floor(p.y * 55.0 - TIME * 0.15 * step(0.7, seed));
	float in_line = step(0.25, fract(p.y * 55.0)) * step(fract(p.y * 55.0), 0.8);
	float len = hash(vec2(line, seed)) * 0.9;
	float word = step(0.18, hash(vec2(floor(p.x * 34.0), line + seed * 13.0)));
	float txt = in_line * word * step(fract(p.x * 0.5 + seed), len) * step(0.2, hash(vec2(line, 7.0 + seed)));
	float scan = 0.85 + 0.15 * sin(p.y * 900.0);
	float glow = 0.06 + txt * 0.85;
	float flick = 0.96 + 0.04 * hash(vec2(floor(TIME * 24.0), seed));
	ALBEDO = vec3(0.012, 0.014, 0.014);
	ROUGHNESS = 0.32;
	SPECULAR = 0.3;
	EMISSION = tint * glow * scan * flick * energy;
}
