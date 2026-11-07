shader_type canvas_item;
// Film finish: subtle barrel distortion, edge chromatic aberration, unsharp mask, lift/gamma/gain
// grade with teal shadows, vignette, luminance-weighted animated grain, fades and letterbox.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float distortion = 0.03;
uniform float ca_amount = 0.0016;
uniform float sharpen = 0.06;
uniform vec3 lift = vec3(0.001, 0.004, 0.006);   // a hint of teal in the blacks only
uniform vec3 gamma = vec3(1.0, 1.0, 1.02);
uniform vec3 gain = vec3(1.02, 1.0, 0.97);
uniform float saturation = 0.9;
uniform float contrast = 1.0;     // contrast comes from the AgX curve (tonemap_agx_contrast)
uniform float vignette = 0.3;
uniform float grain = 0.032;
uniform float fade = 0.0;
uniform vec3 fade_color : source_color = vec3(0.0);
uniform float flash = 0.0;
uniform float letterbox = 0.0;
uniform float shake_blur = 0.0;
uniform float hurt = 0.0;       // recent damage: red pulse at the edges
uniform float monster = 0.0;    // the parasite's eye: wider lens, heavier vignette
uniform float veil = 0.0;       // looking out through a stolen body
uniform float low = 0.0;        // close to death: dark flesh creeps in from the edges, beating
uniform float blood = 0.0;      // blood on the lens after a kill, running down as it fades
uniform float blood_seed = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Blood on the lens: a few irregular splats hugging the edges, fine spray, thin runs below them.
// Returns coverage; .y of the result is a "thickness" used to darken the centres.
vec2 blood_mask(vec2 uv, float aspect, float amount, float seed) {
	float m = 0.0;
	float thick = 0.0;
	vec2 p = vec2(uv.x * aspect, uv.y);
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		vec2 h = vec2(hash(vec2(fi * 7.13, seed)), hash(vec2(seed, fi * 3.71)));
		// splats sit near the left / right edges and the top corners
		vec2 c = vec2(h.x < 0.5 ? h.x * 0.32 : 1.0 - (1.0 - h.x) * 0.32, mix(0.04, 0.8, h.y));
		vec2 d = p - vec2(c.x * aspect, c.y);
		float r = mix(0.025, 0.075, hash(vec2(fi + 4.0, seed))) * (0.6 + 0.4 * amount);
		float ang = atan(d.y, d.x);
		float edge = 0.65 + 0.5 * vnoise(vec2(ang * 2.5 + fi * 9.0, seed)) + 0.25 * vnoise(vec2(ang * 9.0, fi));
		float dist = length(d) / (r * edge);
		float splat = smoothstep(1.0, 0.75, dist);
		m = max(m, splat);
		thick = max(thick, smoothstep(0.9, 0.2, dist));
		// satellite droplets
		for (int j = 0; j < 3; j++) {
			float fj = float(j);
			vec2 o = (vec2(hash(vec2(fi, fj + seed)), hash(vec2(fj, fi - seed))) - 0.5) * r * 5.0;
			m = max(m, smoothstep(1.0, 0.6, length(d - o) / (r * 0.18 * (0.5 + hash(o)))));
		}
		// a thin run sliding down as it dries
		float run = r * 1.5 + (1.0 - amount) * 0.22;
		float sx = abs(d.x + sin(d.y * 40.0) * 0.004) / (r * 0.12);
		m = max(m, step(0.0, d.y) * step(d.y, run) * smoothstep(1.0, 0.3, sx) * (1.0 - d.y / run) * 0.85);
	}
	// fine spray towards the edges
	float spray = step(0.992 - amount * 0.01, hash(floor(p * 220.0) + seed)) * smoothstep(0.5, 0.95, length(uv - 0.5) * 1.7);
	return vec2(clamp(m + spray, 0.0, 1.0), thick);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 ca = c * vec2(aspect, 1.0);
	float r2 = dot(ca, ca);
	float dist_k = distortion + monster * 0.07;
	vec2 duv = 0.5 + c * (1.0 - dist_k * r2) / (1.0 - dist_k * 0.25);
	vec2 dir = c * ca_amount * (0.5 + r2 * 3.0);
	float lod = shake_blur;
	vec3 col;
	col.r = textureLod(screen_tex, duv + dir, lod).r;
	col.g = textureLod(screen_tex, duv, lod).g;
	col.b = textureLod(screen_tex, duv - dir, lod).b;
	vec3 blur = textureLod(screen_tex, duv, 1.6).rgb;
	col = max(col + (col - blur) * sharpen, vec3(0.0));

	// grade
	col = pow(col, 1.0 / gamma);
	col = col * gain + lift * (1.0 - col);
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(l), col, saturation);
	col = (col - 0.32) * contrast + 0.32;   // pivot low: most of the frame is shadow
	col = max(col, vec3(0.0));

	// vignette (elliptical, slightly stronger at the bottom like a matte box)
	float v = smoothstep(0.95, 0.2, length(ca * vec2(0.9, 1.05) + vec2(0.0, 0.03)));
	col *= mix(1.0, v, vignette + monster * 0.1);
	float edge = 1.0 - v;
	col = mix(col, col * vec3(0.62, 0.3, 0.28), clamp(veil * edge * 1.4, 0.0, 1.0));
	float beat = 0.6 + 0.4 * sin(TIME * 9.0);
	col = mix(col, vec3(0.35, 0.02, 0.01), clamp(hurt * edge * 1.6 * beat, 0.0, 0.85));
	if (low > 0.0) {
		// lub-dub, about 70 per minute, faster when worse
		float bt = fract(TIME * mix(1.0, 1.6, low));
		float pulse = exp(-bt * 14.0) + 0.6 * exp(-max(bt - 0.2, 0.0) * 14.0) * step(0.2, bt);
		float rr = length(ca * vec2(0.85, 1.0));
		vec2 dir = normalize(ca + 1e-4);
		float veins = vnoise(dir * 4.0 + rr * 6.0 + TIME * 0.05) * 0.6 + vnoise(dir * 11.0 - rr * 14.0) * 0.4;
		float reach = 0.56 - low * 0.3 - pulse * 0.07 * (0.4 + low);
		float m = smoothstep(reach, reach + 0.24, rr + (veins - 0.5) * 0.18);
		float gl = dot(col, vec3(0.2126, 0.7152, 0.0722));
		col = mix(col, vec3(gl), low * 0.7);
		col = mix(col, col * vec3(0.55, 0.08, 0.06), m * (0.55 + 0.4 * low));
		col = mix(col, vec3(0.1, 0.0, 0.0), m * m * low * 0.75);
		// every beat the whole frame dims and flushes red
		col *= 1.0 - pulse * 0.2 * low;
		col = mix(col, col * vec3(1.3, 0.55, 0.5), pulse * 0.35 * low);
	}
	if (blood > 0.0) {
		vec2 bm = blood_mask(uv, aspect, blood, blood_seed);
		// translucent at the rims, nearly black-red where it's thick; tints what's behind
		vec3 tint = col * vec3(0.55, 0.06, 0.05);
		vec3 bc = mix(tint + vec3(0.06, 0.0, 0.0), vec3(0.09, 0.0, 0.0), bm.y * 0.8);
		col = mix(col, bc, bm.x * smoothstep(0.0, 0.3, blood) * 0.8);
	}

	// grain: stronger in mid/shadow tones, animated at 24 fps
	float t = floor(TIME * 24.0);
	float g = hash(FRAGCOORD.xy + t * 17.13) + hash(FRAGCOORD.xy * 1.7 - t * 3.7) - 1.0;
	float lw = 1.0 - smoothstep(0.15, 0.9, l);
	col += g * grain * (0.35 + 0.65 * lw);

	col = mix(col, vec3(1.0), flash);
	col = mix(col, fade_color, fade);
	float lb = step(uv.y, letterbox) + step(1.0 - letterbox, uv.y);
	col *= 1.0 - lb;
	COLOR = vec4(col, 1.0);
}
