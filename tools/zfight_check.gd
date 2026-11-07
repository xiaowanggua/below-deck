extends Node
## Automatic Z-fighting checker: builds zones exactly like the game, collects every rendered triangle
## in world space and reports pairs of coplanar, same-facing triangles that overlap by more than
## 4 cm^2 (two surfaces fighting for the same depth).
##
## godot --headless --path . res://tools/zfight_check.tscn
##   [-- --zone=hold,engine] [--out=/tmp/zfight.json] [--no-occlusion] [--tris]
##
## Default zones: ZoneDefs.campaign plus the tutorial. Exits 1 when any issue is found.
## --no-occlusion also reports faces buried inside double-skinned walls; --tris dumps triangle
## vertices into the JSON for debugging.
##
## Speed: ~650k triangles for the whole ship. Triangles are bucketed by quantized plane first
## (normal quantized to 1e-3 per component, plane distance in 2 mm bins, probing the neighbouring
## distance bin), then inside a plane bucket a 2D grid hash on the plane (0.5 m cells) limits pair
## tests to neighbours. Only then does the expensive Geometry2D.intersect_polygons run.

const NORMAL_Q := 1000.0             ## normal component quantization (1e-3 ~ 0.06 deg)
const PLANE_TOL := 0.002             ## coplanar within 2 mm
const NORMAL_DOT := 0.999            ## same-facing (opposite faces are back-to-back, not z-fighting)
const AREA_MIN := 0.0004             ## 4 cm^2 overlap area
const GRID_2D := 0.5                 ## plane-space hash cell (m)
const CLUSTER := 0.6                 ## issues cluster by 0.6 m world cells
const VM_LAYER := 1 << 19            ## render layer 20: the first-person viewmodel
const DEFAULT_OUT := "/tmp/zfight.json"

# --- per-zone triangle soup (3 vertices per triangle in world space) ---
var _root: Node3D
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _plane_d := PackedFloat32Array()
var _tri_node := PackedInt32Array()
var _tri_surf := PackedInt32Array()
var _node_paths: Array[String] = []
var _node_mats: Array = []           ## node index -> Array[String], one label per mesh surface
var _dups := 0
var _hits: Array = []                ## [area, Vector3 pos, Vector3 normal, tri_a, tri_b]
var _cur_n := Vector3.UP
var _cur_t1 := Vector3.RIGHT
var _cur_t2 := Vector3.BACK
var _dump_tris := false
var _use_occlusion := true
var _space: PhysicsDirectSpaceState3D
const OCCLUDE_PROBE := 0.16          ## a face buried behind another wall within this distance is hidden


## MultiMesh instance transforms are not readable back under the headless dummy renderer
## (get_instance_transform() returns identity). This subclass snapshots each batch as the builder
## flushes it and attaches the transforms to the new node, so the checker sees real positions.
class BatchSpy extends ShipBuilder:
	func _flush_batches() -> void:
		var snap := {}
		for mesh in _mm:
			snap[mesh] = (_mm[mesh] as Array).duplicate()
		var before := dyn_root.get_child_count()
		super._flush_batches()
		var meshes := snap.keys()
		var n := mini(meshes.size(), dyn_root.get_child_count() - before)
		for i in n:
			var node := dyn_root.get_child(before + i)
			if node is MultiMeshInstance3D:
				(node as MultiMeshInstance3D).set_meta(&"zfight_xfs", snap[meshes[i]])


func _ready() -> void:
	var want: Array[String] = []
	var out_path := DEFAULT_OUT
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zone="):
			for id in a.trim_prefix("--zone=").split(",", false):
				if not want.has(id):
					want.append(id)
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
		elif a == "--tris":
			_dump_tris = true
		elif a == "--no-occlusion":
			_use_occlusion = false
	ZoneDefs.ensure()
	var zis: Array[int] = []
	if want.is_empty():
		for zi in ZoneDefs.campaign:
			if not zis.has(zi):
				zis.append(zi)
		if ZoneDefs.tutorial >= 0 and not zis.has(ZoneDefs.tutorial):
			zis.append(ZoneDefs.tutorial)
	else:
		for id in want:
			var zi := ZoneDefs.index_of(id)
			if zi < 0:
				push_error("zfight: unknown zone '%s'" % id)
				print("zfight: unknown zone '%s'" % id)
				get_tree().quit(2)
				return
			if not zis.has(zi):
				zis.append(zi)
	if zis.is_empty():
		print("zfight: no zones")
		get_tree().quit(0)
		return

	var t0 := Time.get_ticks_msec()
	var sb := BatchSpy.new()
	sb.build_in_editor = false
	add_child(sb)
	sb.begin()
	for zi in zis:
		if sb.zones.has(zi):
			continue
		await sb.build_zone(zi)
		var waited := 0
		while not sb.zones.has(zi) and waited < 60000:
			await get_tree().process_frame
			waited += 16
		if not sb.zones.has(zi):
			push_error("zfight: zone %s did not finish building" % ZoneDefs.id_of(zi))
	# NavigationServer bakes on its own threads; quitting mid-bake crashes on shutdown. Wait them out.
	var nav_wait := Time.get_ticks_msec()
	while true:
		var all_ready := true
		for zi in zis:
			all_ready = all_ready and sb.zone_ready(zi)
		if all_ready or Time.get_ticks_msec() - nav_wait > 60000:
			break
		await get_tree().process_frame
	var build_ms := Time.get_ticks_msec() - t0
	# collision bodies need a few physics steps before the occlusion rays can see them all
	for _i in 3:
		await get_tree().physics_frame

	var report := {"zones": [], "issues_total": 0, "elapsed_ms": 0}
	var total_issues := 0
	var total_tris := 0
	var total_dups := 0
	print("zfight: built %d zone(s) in %.1f s" % [zis.size(), build_ms / 1000.0])
	for zi in zis:
		var zone_t0 := Time.get_ticks_msec()
		var res := _check_zone(zi, sb.zones[zi].root as Node3D)
		var issues: Array = res.issues
		total_issues += issues.size()
		total_tris += int(res.triangles)
		total_dups += int(res.duplicates)
		var zone_ms := Time.get_ticks_msec() - zone_t0
		# readable summary: top 30 by overlap area
		print("")
		print("%-14s %d tri, %d duplicate pair(s), %d issue(s)  (%d ms)" % [
			ZoneDefs.id_of(zi), int(res.triangles), int(res.duplicates), issues.size(), zone_ms])
		for i in mini(30, issues.size()):
			var it: Dictionary = issues[i]
			var p: Array = it.pos
			var nm: Array = it.normal
			print("  #%-2d %8.1f cm2  @ (%.2f, %.2f, %.2f)  n=(%.2f, %.2f, %.2f)  x%d" % [
				i + 1, float(it.area) * 10000.0, p[0], p[1], p[2], nm[0], nm[1], nm[2], int(it.hits)])
			print("      A %s  [%s]" % [it.node_a, it.surface_a])
			print("      B %s  [%s]" % [it.node_b, it.surface_b])
			print("      items: %s" % it.items_text)
		if issues.size() > 30:
			print("  ... %d more (see %s)" % [issues.size() - 30, out_path])
		report.zones.append({
			id = ZoneDefs.id_of(zi),
			zone = zi,
			triangles = int(res.triangles),
			duplicate_pairs = int(res.duplicates),
			issues = issues,
		})

	var elapsed := Time.get_ticks_msec() - t0
	report.issues_total = total_issues
	report.elapsed_ms = elapsed
	report.triangle_total = total_tris
	report.duplicate_pairs_total = total_dups
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	else:
		push_error("zfight: cannot write %s" % out_path)
	print("")
	print("zfight: %d issue(s), %d triangle(s), %d duplicate pair(s) in %.1f s -> %s" % [
		total_issues, total_tris, total_dups, elapsed / 1000.0, out_path])
	get_tree().quit(1 if total_issues > 0 else 0)


# ============================================================ per zone

func _check_zone(zi: int, root: Node3D) -> Dictionary:
	_root = root
	if _use_occlusion and root.is_inside_tree():
		_space = root.get_world_3d().direct_space_state
	else:
		_space = null
	_verts = PackedVector3Array()
	_normals = PackedVector3Array()
	_plane_d = PackedFloat32Array()
	_tri_node = PackedInt32Array()
	_tri_surf = PackedInt32Array()
	_node_paths = []
	_node_mats = []
	_dups = 0
	_hits = []

	for n in root.find_children("*", "MeshInstance3D", true, false):
		_collect_mesh(n as MeshInstance3D)
	for n in root.find_children("*", "MultiMeshInstance3D", true, false):
		_collect_multimesh(n as MultiMeshInstance3D)

	var tri_count := int(_normals.size())
	if tri_count > 1:
		_find_pairs()
	var issues := _cluster(zi)
	return {triangles = tri_count, duplicates = _dups, issues = issues}


# ============================================================ collecting triangles

func _collect_mesh(mi: MeshInstance3D) -> void:
	if not _usable(mi):
		return
	var mesh := mi.mesh
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var node := _add_node(mi)
	var xf := mi.global_transform
	for s in mesh.get_surface_count():
		var mat := mi.get_active_material(s)
		var label := _surface_label(mesh, s, mat)
		(_node_mats[node] as Array).append(label)
		if _is_transparent(mat):
			continue
		_add_surface(mesh.surface_get_arrays(s), xf, node, s)


func _collect_multimesh(mmi: MultiMeshInstance3D) -> void:
	if not _usable(mmi):
		return
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null:
		return
	var mesh := mm.mesh
	var count := mm.instance_count
	if mm.visible_instance_count >= 0:
		count = mini(count, mm.visible_instance_count)
	if count <= 0 or mesh.get_surface_count() == 0:
		return
	var node := _add_node(mmi)
	var over := mmi.material_override
	if _dump_tris:
		print("  mmi %s instances=%d mesh=%s" % [String(_root.get_path_to(mmi)), count, mesh.resource_name])
	for s in mesh.get_surface_count():
		var mat: Material = over if over != null else mesh.surface_get_material(s)
		(_node_mats[node] as Array).append(_surface_label(mesh, s, mat))
	var arrays_of_surface: Array = []
	for s in mesh.get_surface_count():
		var mat: Material = over if over != null else mesh.surface_get_material(s)
		arrays_of_surface.append(null if _is_transparent(mat) else mesh.surface_get_arrays(s))
	var base := mmi.global_transform
	var snap: Array = mmi.get_meta(&"zfight_xfs", [])
	if snap.is_empty() and DisplayServer.get_name() == "headless":
		# not one of ShipBuilder's batches: the dummy renderer cannot read its transforms back,
		# and assuming identity would invent overlaps at the origin
		push_warning("zfight: no captured instance transforms for %s, skipped" % _node_paths[node])
		return
	for i in count:
		var local: Transform3D = snap[i] if i < snap.size() else mm.get_instance_transform(i)
		var xf := base * local
		for s in mesh.get_surface_count():
			var arrays = arrays_of_surface[s]
			if arrays != null:
				_add_surface(arrays, xf, node, s)


func _usable(mi: GeometryInstance3D) -> bool:
	# decals / particles are not MeshInstance3D/MultiMeshInstance3D at all; nothing else to skip here
	if not mi.visible or not mi.is_visible_in_tree():
		return false
	if mi.layers == 0:
		return false                       # no render layer: never drawn
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false                       # shadow-only geometry never reaches the colour buffer
	if (mi.layers & VM_LAYER) != 0 and (mi.layers & 1) == 0:
		return false                       # first-person viewmodel layer
	return true


func _add_node(n: GeometryInstance3D) -> int:
	var i := _node_paths.size()
	_node_paths.append(String(_root.get_path_to(n)))
	_node_mats.append([])
	return i


func _surface_label(mesh: Mesh, s: int, mat: Material) -> String:
	var nm := ""
	if mesh is ArrayMesh:
		nm = String((mesh as ArrayMesh).surface_get_name(s))
	if nm != "" and nm != "<unnamed>":
		return nm
	if mat != null:
		if mat.resource_name != "":
			return String(mat.resource_name)
		if mat.resource_path != "":
			return mat.resource_path.get_file()
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
			var sp := (mat as ShaderMaterial).shader.resource_path
			if sp != "":
				return sp.get_file()
	return "surface%d" % s


func _is_transparent(mat: Material) -> bool:
	if mat == null:
		return false
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if mat is ShaderMaterial:
		var sh := (mat as ShaderMaterial).shader
		if sh != null:
			var code := sh.code
			if code.contains("blend_add") or code.contains("blend_premul_alpha"):
				return true
			if code.contains("ALPHA"):
				return true
	return false


func _add_surface(arrays: Array, xf: Transform3D, node: int, surf: int) -> void:
	if arrays.is_empty():
		return
	var vv: Variant = arrays[Mesh.ARRAY_VERTEX]
	if not (vv is PackedVector3Array):
		return
	var v: PackedVector3Array = vv
	if v.is_empty():
		return
	var nv: Variant = arrays[Mesh.ARRAY_NORMAL]
	var has_normals := nv is PackedVector3Array and (nv as PackedVector3Array).size() == v.size()
	var normals: PackedVector3Array = nv if has_normals else PackedVector3Array()
	var iv: Variant = arrays[Mesh.ARRAY_INDEX]
	var idx := PackedInt32Array()
	if iv is PackedInt32Array:
		idx = iv
	var count := idx.size() if not idx.is_empty() else v.size()
	var nb := xf.basis.inverse().transposed()
	for t in range(0, count - 2, 3):
		var i0 := idx[t] if not idx.is_empty() else t
		var i1 := idx[t + 1] if not idx.is_empty() else t + 1
		var i2 := idx[t + 2] if not idx.is_empty() else t + 2
		if i0 < 0 or i1 < 0 or i2 < 0 or i0 >= v.size() or i1 >= v.size() or i2 >= v.size():
			continue
		var w0 := xf * v[i0]
		var w1 := xf * v[i1]
		var w2 := xf * v[i2]
		var cr := (w1 - w0).cross(w2 - w0)
		var area := cr.length() * 0.5
		if area < AREA_MIN:
			continue                      # cannot contribute a 4 cm^2 overlap
		var n := Vector3.ZERO
		if has_normals:
			n = nb * (normals[i0] + normals[i1] + normals[i2])
		# use the geometric face normal for the plane (the averaged vertex normal is only used to
		# orient it: winding and shading normals can disagree, e.g. Kit's reversed quads)
		var fn := cr.normalized()
		if n.dot(fn) < 0.0:
			fn = -fn
		n = fn
		var base := _verts.size()
		_verts.append(w0)
		_verts.append(w1)
		_verts.append(w2)
		_normals.append(n)
		_plane_d.append(n.dot(w0))
		_tri_node.append(node)
		_tri_surf.append(surf)


# ============================================================ pair search

func _find_pairs() -> void:
	# group by quantized normal, then by 2 mm plane-distance bin
	var groups := {}
	for t in _normals.size():
		var n := _normals[t]
		var nkey := Vector3i(roundi(n.x * NORMAL_Q), roundi(n.y * NORMAL_Q), roundi(n.z * NORMAL_Q))
		var db := floori(_plane_d[t] / PLANE_TOL)
		var bins = groups.get(nkey)
		if bins == null:
			bins = {}
			groups[nkey] = bins
		var arr = bins.get(db)
		if arr == null:
			arr = []
			bins[db] = arr
		arr.append(t)
	for nkey in groups:
		var k: Vector3i = nkey
		var bins: Dictionary = groups[k]
		var dkeys := bins.keys()
		dkeys.sort()
		var n := Vector3(k.x, k.y, k.z) / NORMAL_Q
		if n.length_squared() < 1e-12:
			continue
		# each d bin is tested together with the previous bin: that covers the 2 mm probe
		# without testing the same pair twice (pairs in the previous bin were tested already)
		var prev: Array = []
		for db in dkeys:
			var cur: Array = bins[db]
			if cur.size() + prev.size() > 1:
				var combined: Array = []
				combined.append_array(prev)
				combined.append_array(cur)
				_check_plane(combined, n.normalized(), prev.size())
			prev = cur


func _check_plane(list: Array, n: Vector3, active_from := 0) -> void:
	_cur_n = n
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	_cur_t1 = up.cross(n).normalized()
	_cur_t2 = n.cross(_cur_t1)
	var m := list.size()
	var proj := PackedVector2Array()
	proj.resize(m * 3)
	var bbox := PackedFloat32Array()
	bbox.resize(m * 4)
	var seen := PackedInt32Array()
	seen.resize(m)
	seen.fill(-1)
	# project every triangle into this plane's 2D frame (clockwise, as Geometry2D wants)
	for b in m:
		var t: int = list[b]
		var ib := t * 3
		var p0 := Vector2(_verts[ib].dot(_cur_t1), _verts[ib].dot(_cur_t2))
		var p1 := Vector2(_verts[ib + 1].dot(_cur_t1), _verts[ib + 1].dot(_cur_t2))
		var p2 := Vector2(_verts[ib + 2].dot(_cur_t1), _verts[ib + 2].dot(_cur_t2))
		var poly := PackedVector2Array([p0, p1, p2])
		if not Geometry2D.is_polygon_clockwise(poly):
			poly.reverse()
		proj[b * 3] = poly[0]
		proj[b * 3 + 1] = poly[1]
		proj[b * 3 + 2] = poly[2]
		bbox[b * 4] = minf(poly[0].x, minf(poly[1].x, poly[2].x))
		bbox[b * 4 + 1] = minf(poly[0].y, minf(poly[1].y, poly[2].y))
		bbox[b * 4 + 2] = maxf(poly[0].x, maxf(poly[1].x, poly[2].x))
		bbox[b * 4 + 3] = maxf(poly[0].y, maxf(poly[1].y, poly[2].y))

	var grid := {}
	for b in m:
		var t: int = list[b]
		var x0 := floori(bbox[b * 4] / GRID_2D)
		var y0 := floori(bbox[b * 4 + 1] / GRID_2D)
		var x1 := floori(bbox[b * 4 + 2] / GRID_2D)
		var y1 := floori(bbox[b * 4 + 3] / GRID_2D)
		# compare with everything already inserted into the cells this triangle covers
		if b >= active_from:
			for gy in range(y0, y1 + 1):
				for gx in range(x0, x1 + 1):
					var cell = grid.get(Vector2i(gx, gy))
					if cell == null:
						continue
					for ai in cell:
						if seen[ai] == b:
							continue
						seen[ai] = b
						_test_pair(list[ai], t, proj, bbox, ai, b)
		# then insert it
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				var key := Vector2i(gx, gy)
				var cell = grid.get(key)
				if cell == null:
					cell = []
					grid[key] = cell
				cell.append(b)


func _test_pair(a: int, b: int, proj: PackedVector2Array, bbox: PackedFloat32Array, ai: int, bi: int) -> void:
	if _normals[a].dot(_normals[b]) <= NORMAL_DOT:
		return                            # opposite faces of touching solids are not z-fighting
	if absf(_plane_d[a] - _plane_d[b]) > PLANE_TOL:
		return
	# 2D bounding boxes must overlap in an area big enough to matter
	var w := minf(bbox[ai * 4 + 2], bbox[bi * 4 + 2]) - maxf(bbox[ai * 4], bbox[bi * 4])
	if w <= 0.0:
		return
	var h := minf(bbox[ai * 4 + 3], bbox[bi * 4 + 3]) - maxf(bbox[ai * 4 + 1], bbox[bi * 4 + 1])
	if h <= 0.0 or w * h <= AREA_MIN:
		return
	if _tri_node[a] == _tri_node[b] and _tri_surf[a] == _tri_surf[b] and _exact_dup(a, b):
		_dups += 1                        # same surface, same node: invisible duplicate, count only
		return
	var pa := PackedVector2Array([proj[ai * 3], proj[ai * 3 + 1], proj[ai * 3 + 2]])
	var pb := PackedVector2Array([proj[bi * 3], proj[bi * 3 + 1], proj[bi * 3 + 2]])
	var polys := Geometry2D.intersect_polygons(pa, pb)
	if polys.is_empty():
		return
	var area := 0.0
	var cu := 0.0
	var cv := 0.0
	for p: PackedVector2Array in polys:
		var ar := absf(_poly_area(p))
		if ar <= 0.0:
			continue
		var c := Vector2.ZERO
		for q in p:
			c += q
		c /= float(p.size())
		area += ar
		cu += c.x * ar
		cv += c.y * ar
	if area <= AREA_MIN:
		return
	cu /= area
	cv /= area
	var d := (_plane_d[a] + _plane_d[b]) * 0.5
	var pos := _cur_t1 * cu + _cur_t2 * cv + _cur_n * d
	if _space != null and _hidden_behind(pos, _normals[a]):
		return                            # both sides walled in within 25 cm: the flicker can't be seen
	_hits.append([area, pos, _normals[a], a, b])


## True when there is geometry within OCCLUDE_PROBE on *both* sides of the plane. Two skins of a
## room-to-room wall touch at the boundary and the floor slab edge runs through that seam; those
## coplanar faces are real but buried inside the wall, so they never flicker on screen.
func _hidden_behind(pos: Vector3, n: Vector3) -> bool:
	for s: float in [-1.0, 1.0]:
		var from := pos + n * (OCCLUDE_PROBE * s)
		var to := pos + n * (0.005 * s)
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collide_with_areas = false
		var hit := _space.intersect_ray(q)
		if hit.is_empty():
			return false
	return true


func _exact_dup(a: int, b: int) -> bool:
	var ia := a * 3
	var ib := b * 3
	var used := [false, false, false]
	for i in 3:
		var p := _verts[ia + i]
		var found := false
		for j in 3:
			if used[j]:
				continue
			if p.distance_squared_to(_verts[ib + j]) <= 1e-8:   # 0.1 mm
				used[j] = true
				found = true
				break
		if not found:
			return false
	return true


static func _poly_area(p: PackedVector2Array) -> float:
	var s := 0.0
	var n := p.size()
	for i in n:
		var q := p[(i + 1) % n]
		s += p[i].x * q.y - q.x * p[i].y
	return s * 0.5


func _tri_points(t: int) -> Array:
	return [[_verts[t * 3].x, _verts[t * 3].y, _verts[t * 3].z],
		[_verts[t * 3 + 1].x, _verts[t * 3 + 1].y, _verts[t * 3 + 1].z],
		[_verts[t * 3 + 2].x, _verts[t * 3 + 2].y, _verts[t * 3 + 2].z]]


# ============================================================ clustering / report

func _cluster(zi: int) -> Array:
	var cells := {}
	for h: Array in _hits:
		var pos: Vector3 = h[1]
		var key := Vector3i(floori(pos.x / CLUSTER), floori(pos.y / CLUSTER), floori(pos.z / CLUSTER))
		var c = cells.get(key)
		if c == null:
			c = {area = 0.0, pos = Vector3.ZERO, normal = h[2], hits = 0, best = 0.0, h = h}
			cells[key] = c
		c.area = float(c.area) + float(h[0])
		c.pos = (c.pos as Vector3) + pos * float(h[0])
		c.hits = int(c.hits) + 1
		if float(h[0]) > float(c.best):
			c.best = float(h[0])
			c.h = h
	var items: Array = ZoneDefs.zone(zi).get("items", [])
	var out: Array = []
	for key in cells:
		var c: Dictionary = cells[key]
		var area := float(c.area)
		if area <= 0.0:
			continue
		var pos: Vector3 = (c.pos as Vector3) / area
		var h: Array = c.h
		var a: int = h[3]
		var b: int = h[4]
		var near: Array = []
		for it: Dictionary in items:
			var ip: Vector3 = it.get("pos", Vector3.ZERO)
			var dist := ip.distance_to(pos)
			if dist <= 1.5:
				near.append({id = String(it.get("id", "")), type = String(it.get("type", "")),
					dist = snappedf(dist, 0.01), pos = [ip.x, ip.y, ip.z]})
		near.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.dist) < float(y.dist))
		if near.size() > 3:
			near.resize(3)
		var bits: Array[String] = []
		for it: Dictionary in near:
			bits.append("%s %s %.2fm" % [it.id, it.type, float(it.dist)])
		var n: Vector3 = h[2]
		var node_a: String = _node_paths[_tri_node[a]]
		var node_b: String = _node_paths[_tri_node[b]]
		var issue := {
			pos = [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
			area = snappedf(area, 0.000001),
			normal = [snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)],
			hits = int(c.hits),
			node_a = node_a,
			surface_a = _node_mats[_tri_node[a]][_tri_surf[a]],
			node_b = node_b,
			surface_b = _node_mats[_tri_node[b]][_tri_surf[b]],
			tri_a = a,
			tri_b = b,
			items = near,
			items_text = "none" if bits.is_empty() else "; ".join(bits),
		}
		if _dump_tris:
			issue.va = _tri_points(a)
			issue.vb = _tri_points(b)
		out.append(issue)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.area) > float(y.area))
	return out
