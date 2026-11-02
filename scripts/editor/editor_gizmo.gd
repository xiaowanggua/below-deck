class_name EditorGizmo
extends Node3D
## 3D strokes for the editor: selection boxes, alignment guides, patrol routes, the rotate ring and
## crew sight cones. Everything is rebuilt each time the editor redraws (it is cheap).

const YEL := Color(0.91, 0.71, 0.18)
const COLD := Color(0.58, 0.83, 0.79)
const RED := Color(0.9, 0.35, 0.31)
## X / Y / Z move-arrow colours (the usual red / green / blue).
const AXIS_COL := {x = Color(0.92, 0.36, 0.33), y = Color(0.46, 0.85, 0.4), z = Color(0.34, 0.62, 0.96)}

var _top: MeshInstance3D       ## drawn over everything
var _depth: MeshInstance3D     ## depth-tested (floor fills)
var _im_top := ImmediateMesh.new()
var _im_depth := ImmediateMesh.new()
var _lines: Array = []         ## [a, b, col]
var _tris: Array = []          ## [a, b, c, col]


func _ready() -> void:
	var m1 := StandardMaterial3D.new()
	m1.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m1.vertex_color_use_as_albedo = true
	m1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m1.no_depth_test = true
	m1.render_priority = 10
	_top = MeshInstance3D.new()
	_top.mesh = _im_top
	_top.material_override = m1
	_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_top)
	var m2 := StandardMaterial3D.new()
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.vertex_color_use_as_albedo = true
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	m2.render_priority = 5
	_depth = MeshInstance3D.new()
	_depth.mesh = _im_depth
	_depth.material_override = m2
	_depth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_depth)


func clear() -> void:
	_lines.clear()
	_tris.clear()


func line(a: Vector3, b: Vector3, col := YEL) -> void:
	_lines.append([a, b, col])


func dashed(a: Vector3, b: Vector3, col := YEL, dash := 0.3) -> void:
	var len := a.distance_to(b)
	var n := maxi(1, int(len / dash))
	for i in range(0, n, 2):
		line(a.lerp(b, float(i) / n), a.lerp(b, minf(float(i + 1) / n, 1.0)), col)


func box(xf: Transform3D, bb: AABB, col := YEL) -> void:
	var c := []
	for i in 8:
		c.append(xf * (bb.position + bb.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)))
	for e: Array in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		line(c[e[0]], c[e[1]], col)


func circle(center: Vector3, r: float, col := YEL, seg := 48) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		line(center + Vector3(cos(a0), 0, sin(a0)) * r, center + Vector3(cos(a1), 0, sin(a1)) * r, col)


## A filled fan on a horizontal plane: points[0] is the apex.
func fan(points: Array, col: Color) -> void:
	for i in range(1, points.size() - 1):
		_tris.append([points[0], points[i], points[i + 1], col])


func commit() -> void:
	_im_top.clear_surfaces()
	if not _lines.is_empty():
		_im_top.surface_begin(Mesh.PRIMITIVE_LINES)
		for l: Array in _lines:
			_im_top.surface_set_color(l[2])
			_im_top.surface_add_vertex(l[0])
			_im_top.surface_set_color(l[2])
			_im_top.surface_add_vertex(l[1])
		_im_top.surface_end()
	_im_depth.clear_surfaces()
	if not _tris.is_empty():
		_im_depth.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: Array in _tris:
			for k in 3:
				_im_depth.surface_set_color(t[3])
				_im_depth.surface_add_vertex(t[k])
		_im_depth.surface_end()
