shader_type spatial;
render_mode unshaded, cull_back;
// Monochrome console display in the ship's single light colour: scanlines, a scrolling column of
// bars (the lock list) and a progress band; turns into a solid open pattern when unlocked.

uniform float progress = 0.0;
uniform float unlocked = 0.0;
uniform vec3 tint : source_color = vec3(0.86, 0.94, 0.92);

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }

void fragment() {
	vec2 uv = UV;
	float scan = 0.75 + 0.25 * sin(uv.y * 220.0);
	float row = floor((uv.y + TIME * 0.06) * 14.0);
	float bar = step(uv.x, 0.15 + hash(vec2(row, 3.0)) * 0.7) * step(0.08, uv.x) * step(0.3, fract((uv.y + TIME * 0.06) * 14.0));
	float frame = step(uv.x, 0.03) + step(0.97, uv.x) + step(uv.y, 0.04) + step(0.96, uv.y);
	float band = step(0.84, uv.y) * step(uv.y, 0.92) * step(uv.x, 0.08 + progress * 0.84) * step(0.08, uv.x);
	float open_pat = unlocked * (0.5 + 0.5 * step(0.5, fract(uv.x * 6.0 - TIME * 0.8)));
	float v = max(max(bar * 0.35, frame * 0.6), max(band, open_pat * 0.6));
	float flick = 0.92 + 0.08 * hash(vec2(floor(TIME * 30.0), 1.0));
	ALBEDO = tint * v * scan * flick * 0.95 + tint * 0.015;
}
