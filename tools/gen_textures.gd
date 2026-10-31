extends SceneTree
## One-off generator for procedural utility textures (noise, decals, light cookies).
## Run: godot --headless --path . --script res://tools/gen_textures.gd

const OUT := "res://assets/generated/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_noise_rgba()
	_streaks()
	_flashlight_cookie()
	_grime_decal()
	_blood_decal()
	_puddle_decal()
	_rust_leak_decal()
	_gauge_face()
	_scratch_decal()
	print("textures generated")
	quit()


func _fnl(type: int, freq: float, octaves: int, seed_v: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.fractal_octaves = octaves
	n.seed = seed_v
	return n


## R: low-frequency fbm, G: mid fbm, B: cellular spots, A: fine grain.
func _noise_rgba() -> void:
	var s := 512
	var r := _fnl(FastNoiseLite.TYPE_PERLIN, 0.008, 5, 11).get_seamless_image(s, s, false, false, 0.1, true)
	var g := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.03, 4, 23).get_seamless_image(s, s, false, false, 0.1, true)
	var cell := FastNoiseLite.new()
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.frequency = 0.02
	cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cell.fractal_type = FastNoiseLite.FRACTAL_FBM
	cell.fractal_octaves = 3
	cell.seed = 5
	var b := cell.get_seamless_image(s, s, false, false, 0.1, true)
	var a := _fnl(FastNoiseLite.TYPE_VALUE, 0.25, 2, 77).get_seamless_image(s, s, false, false, 0.1, true)
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			img.set_pixel(x, y, Color(r.get_pixel(x, y).r, g.get_pixel(x, y).r, b.get_pixel(x, y).r, a.get_pixel(x, y).r))
	img.save_png(OUT + "noise_rgba.png")


## Vertical drip / leak streaks, horizontally seamless. R: streak mask, G: secondary.
func _streaks() -> void:
	var w := 512
	var h := 512
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 3, 9)
	var n2 := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 2, 41)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for x in w:
		var ang := TAU * x / float(w)
		for y in h:
			var fy := y / float(h)
			# sample on a cylinder so the texture wraps horizontally
			var v := n.get_noise_3d(cos(ang) * 22.0, sin(ang) * 22.0, fy * 2.5)
			var v2 := n2.get_noise_3d(cos(ang) * 60.0, sin(ang) * 60.0, fy * 6.0)
			var streak := clampf(v * 1.6 + v2 * 0.6 - 0.15, 0.0, 1.0)
			streak *= smoothstep(1.0, 0.25, fy) # streaks fade towards the bottom
			var stain := clampf(n.get_noise_3d(cos(ang) * 6.0, sin(ang) * 6.0, fy * 1.5) * 0.5 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(streak, stain, 0.0, 1.0))
	img.save_png(OUT + "streaks.png")


## Flashlight projector: hot core, soft halo, faint reflector rings and imperfections.
func _flashlight_cookie() -> void:
	var s := 256
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.05, 3, 3)
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5) / s * 2.0 - Vector2.ONE
			var d := p.length()
			var core := pow(clampf(1.0 - d / 0.38, 0.0, 1.0), 1.4)
			var halo := pow(clampf(1.0 - d, 0.0, 1.0), 2.2) * 0.42
			var ring := exp(-pow((d - 0.42) / 0.035, 2.0)) * 0.22 + exp(-pow((d - 0.7) / 0.05, 2.0)) * 0.07
			var dark_ring := 1.0 - exp(-pow((d - 0.3) / 0.04, 2.0)) * 0.18
			var grain := 0.9 + 0.1 * n.get_noise_2d(x, y)
			var v := clampf((core + halo + ring) * dark_ring * grain, 0.0, 1.0)
			v *= smoothstep(1.0, 0.92, d)
			img.set_pixel(x, y, Color(v, v * 0.98, v * 0.93, 1.0))
	img.save_png(OUT + "flashlight_cookie.png")


func _blob_mask(p: Vector2, n: FastNoiseLite, scale: float, edge: float) -> float:
	var d := p.length()
	var warp := n.get_noise_2d(p.x * scale, p.y * scale) * 0.35 + n.get_noise_2d(p.x * scale * 3.1, p.y * scale * 3.1) * 0.12
	return smoothstep(edge, edge - 0.25, d + warp)


func _grime_decal() -> void:
	var s := 512
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 4, 17)
	var fine := _fnl(FastNoiseLite.TYPE_VALUE, 0.08, 3, 18)
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var p := Vector2(x, y) / s * 2.0 - Vector2.ONE
			var m := _blob_mask(p, n, 1.4, 0.9)
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf(m * (0.55 + 0.45 * f), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.09 + 0.05 * f, 0.08 + 0.04 * f, 0.06, a * 0.85))
	img.generate_mipmaps()
	img.save_png(OUT + "decal_grime.png")


func _blood_decal() -> void:
	var s := 512
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 5, 66)
	var fine := _fnl(FastNoiseLite.TYPE_CELLULAR, 0.05, 2, 67)
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var p := Vector2(x, y) / s * 2.0 - Vector2.ONE
			# main pool plus drag smear towards +x
			var pool := _blob_mask(p * Vector2(1.0, 1.3), n, 1.8, 0.62)
			var smear := smoothstep(0.35, 0.0, absf(p.y + n.get_noise_2d(p.x * 2.0, 3.0) * 0.2)) * smoothstep(0.95, 0.2, p.x) * smoothstep(-0.3, 0.1, p.x)
			smear *= 0.6 + 0.4 * fine.get_noise_2d(x * 2.0, y * 0.3)
			var a := clampf(maxf(pool, smear * 0.8), 0.0, 1.0)
			var darker := clampf(fine.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.16 + 0.08 * darker, 0.012, 0.01, a * 0.95))
	img.generate_mipmaps()
	img.save_png(OUT + "decal_blood.png")


## Puddle: alpha marks wet area. Used with an ORM texture of low roughness.
func _puddle_decal() -> void:
	var s := 512
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 4, 31)
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	var orm := Image.create(s, s, true, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var p := Vector2(x, y) / s * 2.0 - Vector2.ONE
			var m := _blob_mask(p * Vector2(1.0, 1.2), n, 1.2, 0.85)
			img.set_pixel(x, y, Color(0.02, 0.025, 0.025, m * 0.55))
			# ORM: occlusion 1, roughness low inside the puddle, metal 0
			orm.set_pixel(x, y, Color(1.0, lerpf(0.6, 0.03, m), 0.0, m))
	img.generate_mipmaps()
	orm.generate_mipmaps()
	img.save_png(OUT + "decal_puddle.png")
	orm.save_png(OUT + "decal_puddle_orm.png")


## Rust leak running down from a seam/rivet line (top of texture).
func _rust_leak_decal() -> void:
	var w := 256
	var h := 512
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 3, 52)
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := x / float(w) * 2.0 - 1.0
			var v := y / float(h)
			var width := 0.25 + 0.55 * n.get_noise_2d(u * 0.8, v * 1.5) * 0.5
			var core := smoothstep(width, 0.0, absf(u + n.get_noise_2d(v * 3.0, 7.0) * 0.25))
			var drips := clampf(n.get_noise_2d(u * 14.0, v * 0.6) * 1.5, 0.0, 1.0) * smoothstep(0.7, 0.0, absf(u))
			var fade := smoothstep(1.0, 0.15, v) * smoothstep(0.0, 0.04, v)
			var a := clampf(maxf(core * 0.8, drips * 0.6) * fade, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.3, 0.13, 0.05, a))
	img.generate_mipmaps()
	img.save_png(OUT + "decal_rust_leak.png")


## Claw-like scratches for walls/doors (alpha only darkens + a pale gouge rim).
func _scratch_decal() -> void:
	var s := 512
	var n := _fnl(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 1.0, 2, 90)
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for k in 4:
		var x0 := 0.22 + k * 0.17
		for y in s:
			var v := y / float(s)
			var cx := (x0 + 0.08 * v + n.get_noise_2d(k * 10.0, v * 3.0) * 0.03) * s
			var len_fade := smoothstep(0.05, 0.15, v) * smoothstep(0.95, 0.7 - k * 0.05, v)
			for dx in range(-7, 8):
				var x := int(cx) + dx
				if x < 0 or x >= s: continue
				var d := absf(dx) / 7.0
				var groove := smoothstep(0.55, 0.0, d)
				var rim := smoothstep(1.0, 0.6, d) * (1.0 - groove)
				var c := Color(0.05, 0.04, 0.035, groove * len_fade * 0.95)
				if rim > groove:
					c = Color(0.75, 0.72, 0.66, rim * len_fade * 0.5)
				var old := img.get_pixel(x, y)
				if c.a > old.a:
					img.set_pixel(x, y, c)
	img.generate_mipmaps()
	img.save_png(OUT + "decal_scratches.png")


## Pressure gauge dial: ticks, red zone, no lettering.
func _gauge_face() -> void:
	var s := 256
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	var c := Vector2(s, s) * 0.5
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var r := p.length() / (s * 0.5)
			var col := Color(0.86, 0.84, 0.76)
			# yellowed, dirty dial
			col = col.darkened(0.25 * smoothstep(0.4, 1.0, r))
			var ang := atan2(p.y, p.x)
			var a := fposmod(ang - PI * 0.75, TAU)  # 0 at start of scale (bottom-left), sweep 270deg
			if a <= PI * 1.5 and r > 0.62 and r < 0.84:
				var t := a / (PI * 1.5)
				var major := absf(fmod(t * 10.0 + 0.5, 1.0) - 0.5) < 0.035
				var minor := absf(fmod(t * 50.0 + 0.5, 1.0) - 0.5) < 0.06
				if t > 0.8 and r > 0.74:
					col = Color(0.6, 0.06, 0.04)
				if (major and r > 0.64) or (minor and r > 0.75):
					col = Color(0.06, 0.06, 0.06)
			if r > 0.92:
				col = Color(0.12, 0.12, 0.12)
			if r > 1.0:
				col = Color(0, 0, 0, 0)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	img.save_png(OUT + "gauge_face.png")
