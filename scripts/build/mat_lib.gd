@tool
class_name MatLib
extends RefCounted
## Material library: PBR texture sets (ambientCG, CC0) on the weathering uber shader, plus
## special-purpose materials. Materials are created lazily and cached by name.

const TEX := "res://assets/textures/%s/%s.jpg"
const GEN := "res://assets/generated/%s.png"

const SURFACE_SHADER := preload("res://shaders/ship_surface.gdshader")
const CUTOUT_SHADER := preload("res://shaders/ship_surface_cutout.gdshader")

## name -> parameters. `tex` = ambientCG id, `s` = tiles per metre, others map to shader uniforms.
const DEFS := {
	# --- architecture (walls stay mid-tone so the lamps make pools of light instead of washing out)
	&"wall_paint": {tex = "PaintedMetal012", s = 0.75, tint = Color(0.60, 0.61, 0.58), contrast = 0.35, grime = 0.55, leaks = 0.45, rough_add = 0.30, nd = 0.3, metal_mul = 0.3, specular = 0.12, band = 1.05, band_col = Color(0.24, 0.27, 0.28), wear = 1.0},
	&"wall_paint_clean": {tex = "PaintedMetal012", s = 0.75, tint = Color(0.68, 0.66, 0.61), contrast = 0.25, grime = 0.3, leaks = 0.1, nd = 0.25, metal_mul = 0.3, rough_add = 0.32, specular = 0.12, wear = 1.0},
	&"wall_mint": {tex = "PaintedMetal010", s = 0.6, tint = Color(0.56, 0.63, 0.59), contrast = 0.3, grime = 0.4, leaks = 0.3, nd = 0.35, metal_mul = 0.3, rough_add = 0.30, specular = 0.12, wear = 1.0},
	&"wall_ext": {tex = "PaintedMetal010", s = 0.4, tint = Color(0.66, 0.66, 0.64), contrast = 0.8, grime = 0.3, leaks = 0.8, wet = 0.25, puddles = 0.0, wear = 1.0, specular = 0.14, rough_add = 0.30},
	&"wall_hold": {tex = "PaintedMetal010", s = 0.35, tint = Color(0.46, 0.48, 0.46), contrast = 0.5, grime = 0.6, leaks = 0.6, nd = 0.5, metal_mul = 0.35, rough_add = 0.30, specular = 0.12, wear = 1.0},
	&"ceiling_hold": {tex = "MetalPlates009", s = 0.3, tint = Color(0.36, 0.37, 0.37), grime = 0.3, leaks = 0.0, rough_add = 0.30, specular = 0.10},
	&"roof": {tex = "PaintedMetal010", s = 0.4, tint = Color(0.5, 0.51, 0.5), contrast = 0.6, grime = 0.3, leaks = 0.5, wet = 0.25, puddles = 0.0, wear = 1.0},
	&"container_red": {tex = "CorrugatedSteel005", s = 0.6, tint = Color(0.50, 0.17, 0.13), grime = 0.5, leaks = 0.35, rough_add = 0.12, specular = 0.3},
	&"container_blue": {tex = "CorrugatedSteel005", s = 0.6, tint = Color(0.15, 0.25, 0.37), grime = 0.5, leaks = 0.35, rough_add = 0.12, specular = 0.3},
	&"container_grey": {tex = "CorrugatedSteel005", s = 0.6, tint = Color(0.42, 0.44, 0.42), grime = 0.5, leaks = 0.35, rough_add = 0.12, specular = 0.3},
	&"container_green": {tex = "CorrugatedSteel005", s = 0.6, tint = Color(0.19, 0.30, 0.23), grime = 0.5, leaks = 0.35, rough_add = 0.12, specular = 0.3},
	&"container_white": {tex = "CorrugatedSteel005", s = 0.6, tint = Color(0.64, 0.64, 0.61), grime = 0.6, leaks = 0.45, rough_add = 0.12, specular = 0.3},
	&"ceiling_paint": {tex = "PaintedMetal012", s = 0.6, tint = Color(0.68, 0.68, 0.66), contrast = 0.15, grime = 0.0, leaks = 0.0, nd = 0.25, metal_mul = 0.3, rough_add = 0.30, specular = 0.10, wear = 1.0},
	&"frame_paint": {tex = "PaintedMetal012", s = 0.9, tint = Color(0.50, 0.51, 0.49), contrast = 0.4, grime = 0.4, leaks = 0.15, nd = 0.4, metal_mul = 0.3, rough_add = 0.28, specular = 0.14, wear = 1.0},
	&"floor_paint": {tex = "PaintedMetal006", s = 0.45, tint = Color(0.41, 0.44, 0.44), desat = 0.55, contrast = 0.6, grime = 0.45, wet = 0.0, puddles = 0.0, rough_mul = 1.0, rough_add = 0.32, wear = 1.0, specular = 0.4},
	&"floor_paint_dry": {tex = "PaintedMetal006", s = 0.45, tint = Color(0.42, 0.45, 0.45), desat = 0.55, contrast = 0.6, grime = 0.4, wet = 0.0, puddles = 0.0, rough_add = 0.32, wear = 1.0, specular = 0.4},
	&"floor_red": {tex = "PaintedMetal004", s = 0.4, tint = Color(0.44, 0.31, 0.28), desat = 0.5, contrast = 0.5, grime = 0.5, wet = 0.0, puddles = 0.0, rough_add = 0.32, wear = 1.0, specular = 0.4},
	&"diamond": {tex = "DiamondPlate003", s = 0.9, tint = Color(0.60, 0.60, 0.58), grime = 0.45, wet = 0.0, puddles = 0.03, rough_add = 0.18, specular = 0.4},
	&"deck_ext": {tex = "DiamondPlate008A", s = 0.8, tint = Color(0.7, 0.72, 0.72), grime = 0.3, wet = 0.75, puddles = 0.85, leaks = 0.0},
	&"diamond_dark":{tex = "DiamondPlate008A", s = 0.9, tint = Color(0.72, 0.72, 0.72), grime = 0.35, wet = 0.0, puddles = 0.03, rough_add = 0.1},
	&"grating": {tex = "MetalWalkway004", s = 1.2, tint = Color(0.55, 0.55, 0.53), cutout = true, grime = 0.0},
	&"grating_rust": {tex = "MetalWalkway002", s = 1.0, tint = Color(0.72, 0.68, 0.64), cutout = true, grime = 0.0},
	&"mesh_fence": {tex = "Fence008A", s = 1.0, tint = Color(0.62, 0.62, 0.6), cutout = true, grime = 0.0},
	&"rust": {tex = "Rust007", s = 0.5, metal_mul = 0.0, grime = 0.2},
	&"rust_plates": {tex = "MetalPlates011", s = 0.4, grime = 0.3},
	&"plates": {tex = "MetalPlates009", s = 0.5, tint = Color(0.62, 0.62, 0.61), grime = 0.35, leaks = 0.15, specular = 0.18, rough_add = 0.30},
	&"plates_dark": {tex = "MetalPlates009", s = 0.25, tint = Color(0.44, 0.46, 0.45), contrast = 0.8, grime = 0.6, leaks = 0.0, specular = 0.14, rough_add = 0.34, metal_mul = 0.5, seams = 1.0, seam_flat = Vector2(2.4, 6.0)},
	&"corrugated": {tex = "CorrugatedSteel005", s = 0.5, tint = Color(0.66, 0.66, 0.66), grime = 0.2},
	&"tiles_white": {tex = "Tiles107", s = 0.55, metal_mul = 0.0, tint = Color(0.62, 0.64, 0.62), grime = 0.5, leaks = 0.2, wet = 0.0, puddles = 0.0, rough_add = 0.28},
	&"tiles_checker": {tex = "Tiles074", s = 0.45, metal_mul = 0.0, tint = Color(0.7, 0.68, 0.64), contrast = 0.7, grime = 0.4, wet = 0.0, puddles = 0.0, rough_add = 0.28},
	# --- metals & paints for props (paint chips toned down: full-contrast chips read as black blotches)
	&"stainless": {tex = "Metal009", s = 0.8, rough_mul = 1.35, rough_add = 0.05, grime = 0.15},
	&"galv": {tex = "Metal024", s = 0.8, tint = Color(0.78, 0.78, 0.78), grime = 0.2, rough_add = 0.18},
	&"metal_rusty": {tex = "Metal022", s = 0.7, grime = 0.2},
	&"pipe_paint": {tex = "PaintedMetal012", s = 1.0, tint = Color(0.74, 0.74, 0.72), contrast = 0.5, grime = 0.0, leaks = 0.1, rough_add = 0.15, wear = 1.0},
	&"paint_red": {tex = "PaintedMetal004", s = 0.8, contrast = 0.7, tint = Color(0.85, 0.82, 0.8), grime = 0.2, rough_add = 0.08, wear = 1.0},
	&"paint_blue": {tex = "PaintedMetal002", s = 0.8, contrast = 0.7, tint = Color(0.62, 0.68, 0.74), grime = 0.2, rough_add = 0.08, wear = 1.0},
	&"paint_yellow": {tex = "PaintedMetal001", s = 0.8, contrast = 0.7, tint = Color(0.82, 0.76, 0.64), grime = 0.25, rough_add = 0.08, wear = 1.0},
	&"paint_green": {tex = "PaintedMetal006", s = 0.6, contrast = 0.7, tint = Color(0.62, 0.7, 0.65), grime = 0.3, leaks = 0.2, rough_add = 0.08, wear = 1.0},
	&"paint_black": {tex = "PaintedMetal012", s = 0.8, contrast = 0.5, tint = Color(0.09, 0.09, 0.09), grime = 0.2, rough_add = 0.05, wear = 1.0},
	&"paint_grey": {tex = "PaintedMetal012", s = 0.6, contrast = 0.6, tint = Color(0.34, 0.35, 0.35), grime = 0.3, rough_add = 0.08, wear = 1.0},
	# --- other materials
	&"wood": {tex = "Wood089", s = 0.9, metal_mul = 0.0, grime = 0.2},
	&"fabric": {tex = "Fabric030", s = 1.6, metal_mul = 0.0, grime = 0.3, specular = 0.3},
	&"leather": {tex = "Leather026", s = 1.2, metal_mul = 0.0, tint = Color(0.55, 0.32, 0.22), grime = 0.2},
	&"rubber": {tex = "Rubber004", s = 1.0, metal_mul = 0.0, tint = Color(0.35, 0.35, 0.35), grime = 0.2},
	&"plastic": {tex = "Plastic010", s = 1.0, metal_mul = 0.0, grime = 0.3, rough_add = 0.1},
	&"cardboard": {tex = "Plastic010", s = 1.0, metal_mul = 0.0, tint = Color(0.5, 0.39, 0.26), rough_add = 0.5, grime = 0.2, specular = 0.2},
	# --- frozen hold variants
	&"wall_frost": {tex = "PaintedMetal012", s = 0.75, contrast = 0.25, nd = 0.4, tint = Color(0.62, 0.66, 0.69), grime = 0.2, leaks = 0.2, frost = 0.85, metal_mul = 0.35, rough_add = 0.30, specular = 0.12},
	&"floor_frost": {tex = "DiamondPlate003", s = 0.9, tint = Color(0.56, 0.58, 0.6), grime = 0.3, frost = 0.65, wet = 0.0, puddles = 0.0},
	&"steel_frost": {tex = "MetalPlates009", s = 0.5, tint = Color(0.66, 0.68, 0.71), frost = 0.9},
	&"cardboard_frost": {tex = "Plastic010", s = 1.0, metal_mul = 0.0, tint = Color(0.5, 0.4, 0.28), rough_add = 0.5, frost = 0.7, specular = 0.2},
	&"ice": {tex = "Ice002", s = 0.6, metal_mul = 0.0, tint = Color(0.75, 0.85, 0.9), desat = 0.7, rough_mul = 0.6, rough_add = 0.1, grime = 0.0},
}

## Chinese names for the materials the editor lists; anything else shows its id.
const MATERIAL_LABELS := {
	"wall_paint": "油漆舱壁", "wall_paint_clean": "干净油漆", "wall_mint": "薄荷绿", "wall_ext": "船壳", "wall_hold": "货舱舱壁",
	"wall_frost": "结霜舱壁", "floor_paint": "油漆地板", "floor_paint_dry": "油漆地板（干）", "floor_red": "红地板",
	"floor_frost": "结霜地板", "diamond": "花纹钢板", "diamond_dark": "暗花纹钢板", "deck_ext": "外甲板",
	"grating": "格栅", "grating_rust": "锈格栅", "roof": "顶板", "ceiling_paint": "漆天花板", "ceiling_hold": "货舱顶",
	"frame_paint": "结构漆", "plates": "钢板", "plates_dark": "暗钢板", "corrugated": "波纹钢", "rust": "锈蚀钢板",
	"rust_plates": "锈板", "tiles_white": "白瓷砖", "tiles_checker": "棋盘格瓷砖", "paint_grey": "灰漆", "paint_green": "绿漆",
	"paint_blue": "蓝漆", "paint_black": "黑漆", "paint_red": "红漆", "paint_yellow": "黄漆", "pipe_paint": "管道漆",
	"stainless": "不锈钢", "galv": "镀锌钢", "metal_rusty": "锈钢", "wood": "木", "fabric": "布", "leather": "皮革",
	"rubber": "橡胶", "plastic": "塑料", "cardboard": "纸板", "cardboard_frost": "冻纸箱", "steel_frost": "结霜钢", "ice": "冰",
}

static var _decks: Array = []


## [[id, label], ...] of every material in DEFS, sorted by id (for editor choice fields).
static func material_options(empty_label := "") -> Array:
	var out := []
	if empty_label != "":
		out.append(["", empty_label])
	var names := DEFS.keys()
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for m: StringName in names:
		out.append([String(m), MATERIAL_LABELS.get(String(m), String(m))])
	return out

var _cache := {}
var _noise: Texture2D
var _streaks: Texture2D


func _init() -> void:
	_noise = load(GEN % "noise_rgba")
	_streaks = load(GEN % "streaks")


func get_mat(mat_name: StringName) -> Material:
	if _cache.has(mat_name):
		return _cache[mat_name]
	var m: Material
	if DEFS.has(mat_name):
		m = _surface(DEFS[mat_name])
	else:
		m = _special(mat_name)
	if m == null:
		push_warning("MatLib: unknown material '%s'" % mat_name)
		m = StandardMaterial3D.new()
	_cache[mat_name] = m
	return m


## A private copy (e.g. for flickering emissives).
func unique(mat_name: StringName) -> Material:
	return get_mat(mat_name).duplicate()


## Floor heights of every deck in the ship (sorted, padded to 8 with -1000) for the shader's
## grime line, leaks and wall band. Read from the zone files once.
static func deck_heights() -> Array:
	if _decks.is_empty():
		var ys := {}
		for zi in ZoneDefs.count():
			for l: Dictionary in ZoneDefs.zone(zi).get("layers", []):
				ys[snappedf(float(l.get("y", 0.0)), 0.01)] = true
		var arr := ys.keys()
		arr.sort()
		if arr.size() > 8:
			push_warning("MatLib: more than 8 deck heights, the highest are ignored by the surface shader")
			arr = arr.slice(0, 8)
		while arr.size() < 8:
			arr.append(-1000.0)
		_decks = arr
	return _decks


static func tex(id: String, map: String) -> Texture2D:
	var path := TEX % [id, map]
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _surface(d: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var cutout: bool = d.get("cutout", false)
	m.shader = CUTOUT_SHADER if cutout else SURFACE_SHADER
	var id: String = d.tex
	m.set_shader_parameter("albedo_tex", tex(id, "Color"))
	m.set_shader_parameter("normal_tex", tex(id, "NormalGL"))
	m.set_shader_parameter("rough_tex", tex(id, "Roughness"))
	var metal := tex(id, "Metalness")
	m.set_shader_parameter("metal_tex", metal)
	m.set_shader_parameter("metallic_mul", d.get("metal_mul", 1.0 if metal else 0.0))
	var ao := tex(id, "AmbientOcclusion")
	if ao:
		m.set_shader_parameter("ao_tex", ao)
	if cutout:
		m.set_shader_parameter("opacity_tex", tex(id, "Opacity"))
	m.set_shader_parameter("noise_tex", _noise)
	m.set_shader_parameter("streak_tex", _streaks)
	m.set_shader_parameter("uv_scale", d.get("s", 0.5))
	m.set_shader_parameter("tint", d.get("tint", Color.WHITE))
	m.set_shader_parameter("desaturate", d.get("desat", 0.0))
	m.set_shader_parameter("albedo_contrast", d.get("contrast", 1.0))
	m.set_shader_parameter("normal_depth", d.get("nd", 1.0))
	m.set_shader_parameter("roughness_mul", d.get("rough_mul", 1.0))
	m.set_shader_parameter("roughness_add", d.get("rough_add", 0.0))
	m.set_shader_parameter("grime", d.get("grime", 0.5))
	m.set_shader_parameter("leaks", d.get("leaks", 0.0))
	m.set_shader_parameter("wetness", d.get("wet", 0.0))
	m.set_shader_parameter("puddles", d.get("puddles", 0.0))
	m.set_shader_parameter("specular_amt", d.get("specular", 0.5))
	var decks := deck_heights()
	m.set_shader_parameter("decks_a", Vector4(decks[0], decks[1], decks[2], decks[3]))
	m.set_shader_parameter("decks_b", Vector4(decks[4], decks[5], decks[6], decks[7]))
	m.set_shader_parameter("wear_patches", d.get("wear", 0.0))
	m.set_shader_parameter("band_h", d.get("band", 0.0))
	m.set_shader_parameter("band_color", d.get("band_col", Color(0.3, 0.33, 0.31)))
	m.set_shader_parameter("seams", d.get("seams", 0.0))
	if d.has("seam_wall"):
		m.set_shader_parameter("seam_wall", d.seam_wall)
	if d.has("seam_flat"):
		m.set_shader_parameter("seam_flat", d.seam_flat)
	var frost: float = d.get("frost", 0.0)
	m.set_shader_parameter("frost", frost)
	if frost > 0.0:
		m.set_shader_parameter("frost_albedo", tex("Snow006", "Color"))
		m.set_shader_parameter("frost_normal", tex("Snow006", "NormalGL"))
	return m


func _std(albedo: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	return m


func _emissive(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.2)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


func _special(mat_name: StringName) -> Material:
	match mat_name:
		&"black_rubber":
			return _std(Color(0.03, 0.03, 0.03), 0.65)
		&"chrome":
			return _std(Color(0.7, 0.7, 0.7), 0.34, 1.0)
		&"brass":
			return _std(Color(0.72, 0.55, 0.3), 0.35, 1.0)
		&"mirror":
			var mm := _std(Color(0.75, 0.76, 0.74), 0.12, 1.0)
			return mm
		&"glass":
			var g := StandardMaterial3D.new()
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color = Color(0.55, 0.62, 0.62, 0.18)
			g.roughness = 0.08
			g.metallic_specular = 0.7
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			return g
		&"glass_dirty":
			var gd := StandardMaterial3D.new()
			gd.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gd.albedo_color = Color(0.42, 0.45, 0.4, 0.42)
			gd.roughness = 0.35
			gd.cull_mode = BaseMaterial3D.CULL_DISABLED
			return gd
		&"porthole_glass":
			var pg := ShaderMaterial.new()
			pg.shader = load("res://shaders/porthole_glass.gdshader")
			pg.set_shader_parameter("noise_tex", _noise)
			return pg
		&"window_glass":
			var wg := ShaderMaterial.new()
			wg.shader = load("res://shaders/porthole_glass.gdshader")
			wg.set_shader_parameter("noise_tex", _noise)
			wg.set_shader_parameter("radius", 1000.0)
			return wg
		&"fluoro":
			return _emissive(ShipBuilder.LIGHT_COL, 7.0)
		&"fluoro_off":
			return _std(Color(0.75, 0.77, 0.76), 0.3)
		&"bulb_warm":
			return _emissive(ShipBuilder.LIGHT_COL, 8.0)
		&"bulb_sodium":
			return _emissive(ShipBuilder.LIGHT_COL, 9.0)
		&"bulb_cold":
			return _emissive(ShipBuilder.LIGHT_COL, 8.0)
		&"screen":
			var sc := ShaderMaterial.new()
			sc.shader = load("res://shaders/monitor_screen.gdshader")
			sc.set_shader_parameter("tint", ShipBuilder.LIGHT_COL)
			return sc
		&"lamp_red":
			return _emissive(Color(1.0, 0.08, 0.04), 6.0)
		&"led_red":
			return _emissive(Color(1.0, 0.1, 0.05), 0.8)
		&"led_green":
			return _emissive(Color(0.2, 1.0, 0.3), 0.8)
		&"led_amber":
			return _emissive(Color(1.0, 0.6, 0.1), 0.8)
		&"heater_glow":
			return _emissive(Color(1.0, 0.25, 0.05), 3.0)
		&"lamp_glass":
			var lg := StandardMaterial3D.new()
			lg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lg.albedo_color = Color(1.0, 0.95, 0.85, 0.35)
			lg.emission_enabled = true
			lg.emission = ShipBuilder.LIGHT_COL
			lg.emission_energy_multiplier = 1.5
			lg.roughness = 0.2
			return lg
		&"gauge":
			var gm := StandardMaterial3D.new()
			gm.albedo_texture = load(GEN % "gauge_face")
			gm.roughness = 0.25
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			return gm
		&"water":
			var w := ShaderMaterial.new()
			w.shader = load("res://shaders/water_surface.gdshader")
			w.set_shader_parameter("noise_tex", _noise)
			return w
		&"bloody_water":
			var bw := ShaderMaterial.new()
			bw.shader = load("res://shaders/water_surface.gdshader")
			bw.set_shader_parameter("noise_tex", _noise)
			bw.set_shader_parameter("deep_color", Color(0.09, 0.006, 0.004))
			bw.set_shader_parameter("shallow_color", Color(0.22, 0.02, 0.015))
			return bw
		&"screen_static":
			var ss := ShaderMaterial.new()
			ss.shader = load("res://shaders/screen_static.gdshader")
			return ss
		&"flesh":
			return _std(Color(0.45, 0.12, 0.1), 0.35)
		&"black":
			return _std(Color(0.01, 0.01, 0.01), 0.9)
		&"invisible":
			var inv := StandardMaterial3D.new()
			inv.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			inv.albedo_color = Color(0, 0, 0, 0)
			return inv
	return null
