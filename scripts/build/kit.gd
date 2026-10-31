@tool
class_name Kit
extends RefCounted
## Procedural geometry kit. Primitives are batched per material into one ArrayMesh per chunk,
## collision triangles are batched per footstep surface type into one static body per chunk.
## UVs are in metres (materials set their own tiling), tangents come from MikkTSpace.

const SURF_METAL := &"metal"
const SURF_GRATE := &"grate"
const SURF_WET := &"wet"
const SURF_TILE := &"tile"
const SURF_WOOD := &"wood"
const SURF_SOFT := &"soft"
const SURF_SOFT_NONAV := &"__none"

class Batch:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

var mats: MatLib
var root: Node3D                       ## parent for flushed chunks
var xf := Transform3D.IDENTITY          ## current transform applied to emitted geometry
var tint := Color.WHITE                 ## vertex colour for emitted geometry
var surface: StringName = SURF_METAL    ## footstep surface for emitted collision
var holes: Array[AABB] = []             ## world-space openings cut out of `cut` boxes
var chunk_count := 0
var tri_count := 0
var nav_faces := PackedVector3Array()   ## every collision triangle, for navmesh baking
var collect_nav := true

var cell_size := 0.0                   ## >0: split static geometry into spatial cells (better culling)
var _cells := {}                        ## Vector3i -> {material -> Batch}
var _col := {}
var _xf_stack: Array[Transform3D] = []
var _tint_stack: Array[Color] = []


func _init(p_mats: MatLib, p_root: Node3D = null) -> void:
	mats = p_mats
	root = p_root


# ---------------------------------------------------------------- state stacks

func push(t: Transform3D) -> void:
	_xf_stack.push_back(xf)
	xf = xf * t


func push_at(pos: Vector3, yaw_deg := 0.0, scale := 1.0) -> void:
	push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * scale), pos))


func pop() -> void:
	xf = _xf_stack.pop_back()


func push_tint(col: Color) -> void:
	_tint_stack.push_back(tint)
	tint = col


func pop_tint() -> void:
	tint = _tint_stack.pop_back()


# ---------------------------------------------------------------- low level

func _batch(mat: StringName, anchor := Vector3.ZERO) -> Batch:
	var cell := Vector3i.ZERO
	if cell_size > 0.0:
		cell = Vector3i((anchor / cell_size).floor())
	var mats_in_cell: Dictionary = _cells.get(cell, {})
	if mats_in_cell.is_empty():
		_cells[cell] = mats_in_cell
	var b: Batch = mats_in_cell.get(mat)
	if b == null:
		b = Batch.new()
		mats_in_cell[mat] = b
	return b


func _col_add(tris: PackedVector3Array) -> void:
	var arr: PackedVector3Array = _col.get(surface, PackedVector3Array())
	arr.append_array(tris)
	_col[surface] = arr


## Adds a planar quad (p0..p3 counter-clockwise seen from the front) with explicit uvs.
func quad(mat: StringName, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, col := false) -> void:
	var w0 := xf * p0
	var w1 := xf * p1
	var w2 := xf * p2
	var w3 := xf * p3
	var b := _batch(mat, (w0 + w2) * 0.5)
	var nrm := (w1 - w0).cross(w2 - w0)
	if nrm.length_squared() < 1e-12:
		nrm = (w2 - w0).cross(w3 - w0)
	nrm = nrm.normalized()
	var base := b.v.size()
	b.v.append_array([w0, w1, w2, w3])
	b.n.append_array([nrm, nrm, nrm, nrm])
	b.uv.append_array([uv0, uv1, uv2, uv3])
	b.c.append_array([tint, tint, tint, tint])
	# Godot front faces are clockwise, so emit reversed winding
	b.idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	tri_count += 2
	if col:
		_col_add(PackedVector3Array([w0, w2, w1, w0, w3, w2]))


func tri(mat: StringName, p0: Vector3, p1: Vector3, p2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, col := false) -> void:
	var w0 := xf * p0
	var b := _batch(mat, w0)
	var w1 := xf * p1
	var w2 := xf * p2
	var nrm := (w1 - w0).cross(w2 - w0).normalized()
	var base := b.v.size()
	b.v.append_array([w0, w1, w2])
	b.n.append_array([nrm, nrm, nrm])
	b.uv.append_array([uv0, uv1, uv2])
	b.c.append_array([tint, tint, tint])
	b.idx.append_array([base, base + 2, base + 1])
	tri_count += 1
	if col:
		_col_add(PackedVector3Array([w0, w2, w1]))


## Collision-only box (e.g. invisible stair ramps).
func col_box(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var w: Array[Vector3] = []
	for p in c:
		w.append(xf * (center + basis * p))
	var faces := [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [7, 6, 2, 3], [0, 1, 5, 4]]
	var tris := PackedVector3Array()
	for f in faces:
		tris.append_array([w[f[0]], w[f[2]], w[f[1]], w[f[0]], w[f[3]], w[f[2]]])
	_col_add(tris)


## Navmesh-only obstacle box (for props that collide through their own bodies).
func nav_box(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var w: Array[Vector3] = []
	for p in c:
		w.append(xf * (center + basis * p))
	for f in [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [7, 6, 2, 3], [0, 1, 5, 4]]:
		nav_faces.append_array([w[f[0]], w[f[2]], w[f[1]], w[f[0]], w[f[3]], w[f[2]]])


# ---------------------------------------------------------------- boxes

## Box with per-face metric UVs. `uvs` scales UVs (use <1 for larger texture features).
func box(mat: StringName, center: Vector3, size: Vector3, basis := Basis.IDENTITY, col := true, uvs := 1.0, skip_faces := 0) -> void:
	var h := size * 0.5
	var cb := basis.inverse() * center if basis != Basis.IDENTITY else center
	# face definitions: normal axis, sign, corners in local box space
	var x0 := -h.x; var x1 := h.x; var y0 := -h.y; var y1 := h.y; var z0 := -h.z; var z1 := h.z
	var faces := [
		# +X
		[Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), 0, 1],
		# -X
		[Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), 0, -1],
		# +Y
		[Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), 1, 1],
		# -Y
		[Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), 1, -1],
		# +Z
		[Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), 2, 1],
		# -Z
		[Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), 2, -1],
	]
	for fi in 6:
		if skip_faces & (1 << fi):
			continue
		var f: Array = faces[fi]
		var pts: Array[Vector3] = [f[0], f[1], f[2], f[3]]
		var uv: Array[Vector2] = []
		for p in pts:
			var lp: Vector3 = (cb + p) * uvs
			match f[4]:
				0: uv.append(Vector2(-lp.z * f[5], -lp.y))
				1: uv.append(Vector2(lp.x, lp.z * f[5]))
				_: uv.append(Vector2(lp.x * f[5], -lp.y))
		quad(mat, center + basis * pts[0], center + basis * pts[1], center + basis * pts[2], center + basis * pts[3],
			uv[0], uv[1], uv[2], uv[3], col)


const FACE_PX := 1
const FACE_NX := 2
const FACE_PY := 4
const FACE_NY := 8
const FACE_PZ := 16
const FACE_NZ := 32


func aabb(mat: StringName, mn: Vector3, mx: Vector3, col := true, uvs := 1.0, skip_faces := 0) -> void:
	box(mat, (mn + mx) * 0.5, (mx - mn).abs(), Basis.IDENTITY, col, uvs, skip_faces)


## Structural box: subtracts registered holes (doors, hatches, portholes) before emitting.
func cut_aabb(mat: StringName, mn: Vector3, mx: Vector3, col := true, uvs := 1.0) -> void:
	var pieces: Array[AABB] = [AABB(mn, mx - mn)]
	for hole in holes:
		var next: Array[AABB] = []
		for p in pieces:
			next.append_array(_subtract(p, hole))
		pieces = next
	for p in pieces:
		if p.size.x > 0.002 and p.size.y > 0.002 and p.size.z > 0.002:
			aabb(mat, p.position, p.end, col, uvs)


static func _subtract(a: AABB, h: AABB) -> Array[AABB]:
	if not a.intersects(h):
		return [a]
	var out: Array[AABB] = []
	var rest := a
	for axis in 3:
		var amin := rest.position[axis]
		var amax := rest.end[axis]
		var hmin := h.position[axis]
		var hmax := h.end[axis]
		if hmin > amin:
			var piece := rest
			piece.size[axis] = hmin - amin
			out.append(piece)
			rest.position[axis] = hmin
			rest.size[axis] = amax - hmin
		if hmax < amax:
			var piece2 := rest
			piece2.position[axis] = hmax
			piece2.size[axis] = amax - hmax
			out.append(piece2)
			rest.size[axis] = hmax - rest.position[axis]
	return out


# ---------------------------------------------------------------- sweeps / cylinders

func _perp(t: Vector3) -> Vector3:
	var a := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
	return t.cross(a).normalized()


## Sweeps a circle of radius r along a centreline. radii may vary per point (empty = constant r).
func sweep(mat: StringName, pts: PackedVector3Array, r: float, sides := 12, cap_start := true, cap_end := true,
		radii := PackedFloat32Array(), col := false, uv_around := -1.0) -> void:
	var count := pts.size()
	if count < 2:
		return
	var b := _batch(mat, xf * pts[count / 2])
	var tangents: Array[Vector3] = []
	for i in count:
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == count - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = (pts[i + 1] - pts[i]).normalized() + (pts[i] - pts[i - 1]).normalized()
		tangents.append(t.normalized())
	var nrm := _perp(tangents[0])
	var dist := 0.0
	var ring_start: Array[int] = []
	var circ := TAU * r if uv_around <= 0.0 else uv_around
	var nx := xf.basis.inverse().transposed()
	for i in count:
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
			# parallel transport
			var axis := tangents[i - 1].cross(tangents[i])
			if axis.length_squared() > 1e-10:
				var ang := tangents[i - 1].angle_to(tangents[i])
				nrm = nrm.rotated(axis.normalized(), ang)
			nrm = (nrm - tangents[i] * nrm.dot(tangents[i])).normalized()
		var bin := tangents[i].cross(nrm)
		var rr := radii[i] if radii.size() == count else r
		# mitre: stretch ring in the bend plane so wall thickness stays even
		var scale := 1.0
		if i > 0 and i < count - 1:
			var d := (pts[i + 1] - pts[i]).normalized().dot((pts[i] - pts[i - 1]).normalized())
			scale = 1.0 / maxf(cos(acos(clampf(d, -1.0, 1.0)) * 0.5), 0.3)
		ring_start.append(b.v.size())
		for s in sides + 1:
			var a := TAU * s / sides
			var dir := nrm * cos(a) + bin * sin(a)
			var offset := dir * rr
			if scale != 1.0:
				var bend_dir := (pts[i + 1] - pts[i]).normalized() - (pts[i] - pts[i - 1]).normalized()
				if bend_dir.length_squared() > 1e-8:
					bend_dir = bend_dir.normalized()
					offset += bend_dir * offset.dot(bend_dir) * (scale - 1.0)
			b.v.append(xf * (pts[i] + offset))
			b.n.append((nx * dir).normalized())
			b.uv.append(Vector2(float(s) / sides * circ, dist))
			b.c.append(tint)
	for i in count - 1:
		var r0 := ring_start[i]
		var r1 := ring_start[i + 1]
		for s in sides:
			b.idx.append_array([r0 + s, r1 + s, r0 + s + 1, r0 + s + 1, r1 + s, r1 + s + 1])
			tri_count += 2
			if col:
				_col_add(PackedVector3Array([b.v[r0 + s], b.v[r1 + s], b.v[r0 + s + 1], b.v[r0 + s + 1], b.v[r1 + s], b.v[r1 + s + 1]]))
	if cap_start:
		_cap(b, pts[0], -tangents[0], ring_start[0], sides)
	if cap_end:
		_cap(b, pts[count - 1], tangents[count - 1], ring_start[count - 1], sides)


func _cap(b: Batch, center: Vector3, outward: Vector3, ring: int, sides: int) -> void:
	var wc := xf * center
	var wn := (xf.basis.inverse().transposed() * outward).normalized()
	var base := b.v.size()
	b.v.append(wc)
	b.n.append(wn)
	b.uv.append(Vector2.ZERO)
	b.c.append(tint)
	var tang := _perp(wn)
	var bit := wn.cross(tang)
	for s in sides + 1:
		var p := b.v[ring + s]
		b.v.append(p)
		b.n.append(wn)
		var d := p - wc
		b.uv.append(Vector2(d.dot(tang), d.dot(bit)))
		b.c.append(tint)
	for s in sides:
		var i0 := base + 1 + s
		var i1 := base + 2 + s
		# orientation depends on outward direction relative to ring winding
		var face_n := (b.v[i0] - wc).cross(b.v[i1] - wc)
		if face_n.dot(wn) > 0.0:
			b.idx.append_array([base, i1, i0])
		else:
			b.idx.append_array([base, i0, i1])
		tri_count += 1


func cyl(mat: StringName, a: Vector3, b: Vector3, r: float, sides := 12, caps := true, col := false) -> void:
	sweep(mat, PackedVector3Array([a, b]), r, sides, caps, caps, PackedFloat32Array(), col)


func cone(mat: StringName, a: Vector3, b: Vector3, ra: float, rb: float, sides := 12, caps := true) -> void:
	sweep(mat, PackedVector3Array([a, b]), ra, sides, caps, caps, PackedFloat32Array([ra, rb]))


## Pipe through polyline corners with rounded elbows of radius `bend` (default 2.5 r).
func pipe(mat: StringName, corners: PackedVector3Array, r: float, sides := 12, bend := -1.0, caps := false, col := false) -> PackedVector3Array:
	var path := pipe_path(corners, r * 2.5 if bend < 0.0 else bend)
	sweep(mat, path, r, sides, caps, caps, PackedFloat32Array(), col)
	return path


static func pipe_path(corners: PackedVector3Array, bend: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.append(corners[0])
	for i in range(1, corners.size() - 1):
		var p := corners[i]
		var d0 := (p - corners[i - 1]).normalized()
		var d1 := (corners[i + 1] - p).normalized()
		var ang := d0.angle_to(d1)
		if ang < 0.01:
			continue
		var cut := minf(bend * tan(ang * 0.5), minf(p.distance_to(corners[i - 1]), p.distance_to(corners[i + 1])) * 0.49)
		var s := p - d0 * cut
		var e := p + d1 * cut
		var steps := maxi(2, int(ang / deg_to_rad(15.0)))
		for k in steps + 1:
			var t := float(k) / steps
			# quadratic bezier through the corner approximates the circular arc
			var q := s.lerp(p, t).lerp(p.lerp(e, t), t)
			out.append(q)
	out.append(corners[corners.size() - 1])
	return out


func torus(mat: StringName, center: Vector3, axis: Vector3, big_r: float, r: float, seg := 24, sides := 8, arc := TAU) -> void:
	var n := axis.normalized()
	var u := _perp(n)
	var v := n.cross(u)
	var pts := PackedVector3Array()
	var closed := is_equal_approx(arc, TAU)
	var steps := seg if closed else maxi(2, int(seg * arc / TAU))
	for i in steps + 1:
		var a := arc * i / steps
		pts.append(center + (u * cos(a) + v * sin(a)) * big_r)
	sweep(mat, pts, r, sides, not closed, not closed)


func sphere(mat: StringName, center: Vector3, r: float, rings := 8, seg := 12, squash := Vector3.ONE) -> void:
	var b := _batch(mat, xf * center)
	var base := b.v.size()
	var nx := xf.basis.inverse().transposed()
	for i in rings + 1:
		var phi := PI * i / rings
		for j in seg + 1:
			var th := TAU * j / seg
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			b.v.append(xf * (center + d * squash * r))
			b.n.append((nx * (d / squash)).normalized())
			b.uv.append(Vector2(float(j) / seg * TAU * r, phi * r))
			b.c.append(tint)
	for i in rings:
		for j in seg:
			var a := base + i * (seg + 1) + j
			var c := a + seg + 1
			b.idx.append_array([a, c, a + 1, a + 1, c, c + 1])
			tri_count += 2


# ---------------------------------------------------------------- extrusions

## Extrudes a 2D polygon (in a plane spanned by `ax`/`ay` at `origin`) along `ax.cross(ay)` by depth.
func extrude(mat: StringName, poly: PackedVector2Array, origin: Vector3, ax: Vector3, ay: Vector3, depth: float, col := false, uvs := 1.0) -> void:
	var az := ax.cross(ay).normalized() * depth
	var tris := Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		return
	var b := _batch(mat, xf * origin)
	var nx := xf.basis.inverse().transposed()
	var clockwise := Geometry2D.is_polygon_clockwise(poly)
	for side in 2:
		var off := az if side == 1 else Vector3.ZERO
		var nrm := (nx * (az if side == 1 else -az)).normalized()
		var base := b.v.size()
		for p in poly:
			b.v.append(xf * (origin + ax * p.x + ay * p.y + off))
			b.n.append(nrm)
			b.uv.append(p * uvs)
			b.c.append(tint)
		for t in range(0, tris.size(), 3):
			var i0 := base + tris[t]
			var i1 := base + tris[t + 1]
			var i2 := base + tris[t + 2]
			var fn := (b.v[i1] - b.v[i0]).cross(b.v[i2] - b.v[i0])
			if (fn.dot(nrm) > 0.0):
				b.idx.append_array([i0, i2, i1])
			else:
				b.idx.append_array([i0, i1, i2])
			tri_count += 1
			if col:
				_col_add(PackedVector3Array([b.v[i0], b.v[i1], b.v[i2]]))
	var perim := 0.0
	var count := poly.size()
	for i in count:
		var p0 := poly[i]
		var p1 := poly[(i + 1) % count]
		var a0 := origin + ax * p0.x + ay * p0.y
		var a1 := origin + ax * p1.x + ay * p1.y
		var seg_len := p0.distance_to(p1)
		var outward := (a1 - a0).cross(az)
		# polygon winding decides which side is outside
		if clockwise:
			outward = -outward
		var q0 := a0
		var q1 := a1
		var q2 := a1 + az
		var q3 := a0 + az
		var u0 := perim * uvs
		var u1 := (perim + seg_len) * uvs
		var dv := depth * uvs
		var fn := (q1 - q0).cross(q2 - q0)
		if fn.dot(outward) >= 0.0:
			quad(mat, q0, q1, q2, q3, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, dv), Vector2(u0, dv), col)
		else:
			quad(mat, q1, q0, q3, q2, Vector2(u1, 0), Vector2(u0, 0), Vector2(u0, dv), Vector2(u1, dv), col)
		perim += seg_len


## Ring between two polygons with equal vertex counts (e.g. rounded door frames), extruded by depth.
func extrude_ring(mat: StringName, outer: PackedVector2Array, inner: PackedVector2Array, origin: Vector3, ax: Vector3, ay: Vector3, depth: float, col := false) -> void:
	var az := ax.cross(ay).normalized() * depth
	var count := outer.size()
	for i in count:
		var j := (i + 1) % count
		var o0 := origin + ax * outer[i].x + ay * outer[i].y
		var o1 := origin + ax * outer[j].x + ay * outer[j].y
		var i0 := origin + ax * inner[i].x + ay * inner[i].y
		var i1 := origin + ax * inner[j].x + ay * inner[j].y
		# front & back faces
		quad(mat, o1, o0, i0, i1, outer[j], outer[i], inner[i], inner[j], col)
		quad(mat, o0 + az, o1 + az, i1 + az, i0 + az, outer[i], outer[j], inner[j], inner[i], col)
		var l := outer[i].distance_to(outer[j])
		# outer and inner rims
		quad(mat, o0, o1, o1 + az, o0 + az, Vector2(0, 0), Vector2(l, 0), Vector2(l, depth), Vector2(0, depth), col)
		quad(mat, i1, i0, i0 + az, i1 + az, Vector2(0, 0), Vector2(l, 0), Vector2(l, depth), Vector2(0, depth), col)


static func rounded_rect(w: float, h: float, r: float, seg := 4, center := Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var hw := w * 0.5
	var hh := h * 0.5
	r = minf(r, minf(hw, hh))
	var corners := [Vector2(hw - r, hh - r), Vector2(-hw + r, hh - r), Vector2(-hw + r, -hh + r), Vector2(hw - r, -hh + r)]
	for ci in 4:
		for s in seg + 1:
			var a := PI * 0.5 * ci + PI * 0.5 * s / seg
			pts.append(center + corners[ci] + Vector2(cos(a), sin(a)) * r)
	return pts


# ---------------------------------------------------------------- output

func has_geometry() -> bool:
	return not _cells.is_empty()


static func _mesh_from(batches: Dictionary, lib: MatLib, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	var names := batches.keys()
	names.sort()
	for mat_name in names:
		var b: Batch = batches[mat_name]
		if b.idx.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_TEX_UV] = b.uv
		arrays[Mesh.ARRAY_COLOR] = b.c
		arrays[Mesh.ARRAY_INDEX] = b.idx
		var st := SurfaceTool.new()
		st.create_from_arrays(arrays)
		st.generate_tangents()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, lib.get_mat(mat_name))
		mesh.surface_set_name(mesh.get_surface_count() - 1, mat_name)
	return mesh


## Builds one multi-surface ArrayMesh (one surface per material, all cells merged) and clears.
func build_mesh() -> ArrayMesh:
	var merged := {}
	for cell in _cells:
		var cell_batches: Dictionary = _cells[cell]
		for mat_name in cell_batches:
			var src: Batch = cell_batches[mat_name]
			var dst: Batch = merged.get(mat_name)
			if dst == null:
				merged[mat_name] = src
				continue
			var off := dst.v.size()
			dst.v.append_array(src.v)
			dst.n.append_array(src.n)
			dst.uv.append_array(src.uv)
			dst.c.append_array(src.c)
			for i in src.idx:
				dst.idx.append(i + off)
	_cells.clear()
	return _mesh_from(merged, mats)


func build_collision(body_parent: Node3D, name_prefix: String) -> void:
	for surf in _col:
		var tris: PackedVector3Array = _col[surf]
		if tris.is_empty():
			continue
		if collect_nav and surf != SURF_SOFT_NONAV:
			nav_faces.append_array(tris)
		var body := StaticBody3D.new()
		body.name = "%s_col_%s" % [name_prefix, surf]
		body.set_meta(&"surface", surf)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(tris)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		body_parent.add_child(body)
	_col.clear()


## Emits everything batched so far as static meshes under `root` (one per spatial cell).
func flush(chunk_name: String, cast_shadows := true) -> void:
	for cell: Vector3i in _cells:
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d_%d_%d" % [chunk_name, cell.x, cell.y, cell.z]
		mi.mesh = _mesh_from(_cells[cell], mats)
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	_cells.clear()
	build_collision(root, chunk_name)
	chunk_count += 1
