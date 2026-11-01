class_name EditorPicker
extends RefCounted
## What is under the cursor: items, crew, fixtures (oriented-box tests) and otherwise the deck cell
## (physics ray against the shell, or the current deck plane).

var ed: Node     ## MapEditor


func _init(editor: Node) -> void:
	ed = editor


static func ray_box(o: Vector3, d: Vector3, xf: Transform3D, box: AABB) -> float:
	var inv := xf.affine_inverse()
	var lo := inv * o
	var ld := inv.basis * d
	var tmin := -INF
	var tmax := INF
	for i in 3:
		if absf(ld[i]) < 1e-8:
			if lo[i] < box.position[i] or lo[i] > box.end[i]:
				return -1.0
		else:
			var t1 := (box.position[i] - lo[i]) / ld[i]
			var t2 := (box.end[i] - lo[i]) / ld[i]
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0):
		return -1.0
	return maxf(tmin, 0.0)


## Every pickable object ref on the visible layers.
func candidates() -> Array:
	var doc: MapDoc = ed.doc
	var pv: EditorPreview = ed.preview
	var out := []
	var z := doc.zone()
	for it: Dictionary in z.get("items", []):
		out.append(EdObj.ref("item", it.id))
	for c: Dictionary in z.get("crew", []):
		out.append(EdObj.ref("crew", c.id))
	for k in ["door", "window", "stairs"]:
		for o: Dictionary in doc.list_for(k):
			out.append(EdObj.ref(k, o.id))
	for k2 in ["console", "entry", "spawn", "exit"]:
		if z.get(k2) is Dictionary:
			out.append(EdObj.ref(k2, k2))
	var visible := []
	for r: Dictionary in out:
		var l := EdObj.layer_of(doc, r)
		if ed.view_mode == "2d":
			if l != pv.cur_layer:
				continue
		elif (l > pv.cur_layer and not pv.show_above) or (l < pv.cur_layer and not pv.show_below):
			continue
		visible.append(r)
	return visible


func pick(screen: Vector2) -> Dictionary:
	var doc: MapDoc = ed.doc
	var pv: EditorPreview = ed.preview
	var r: Array = ed.rig.ray(screen)
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	var best := {}
	var bt := INF
	var bvol := INF
	var fallback := {}
	var ft := INF
	for ref: Dictionary in candidates():
		var xf := EdObj.xform(doc, ref)
		var box := EdObj.local_box(doc, ref, pv.item_box(ref.id) if ref.k == "item" else AABB())
		if ref.k == "item":
			var t := ItemTypes.get_type(doc.get_obj(ref).get("type", ""))
			if t and t.cat == "灯光":
				box = box.merge(AABB(Vector3(-0.15, -0.15, -0.15), Vector3(0.3, 0.3, 0.3)))
		var t2 := ray_box(o, d, xf, box)
		if t2 < 0.0:
			continue
		var vol := box.size.x * box.size.y * box.size.z
		if vol > 60.0:
			if t2 < ft:
				ft = t2
				fallback = {ref = ref, point = o + d * t2, t = t2}
			continue
		if t2 < bt - 0.05 or (absf(t2 - bt) <= 0.05 and vol < bvol):
			bt = t2
			bvol = vol
			best = {ref = ref, point = o + d * t2, t = t2}
	# the shell: anything nearer than the object hit wins and selects the deck cell
	var surf := _shell_hit(o, d)
	if not surf.is_empty() and float(surf.t) < bt - 0.2:
		return surf
	if not best.is_empty():
		return best
	if not surf.is_empty():
		return surf
	if not fallback.is_empty():
		return fallback
	var p: Variant = ed.rig.on_plane(screen, pv.grid.layer_y(pv.cur_layer)) if pv.grid else null
	if p != null:
		return {ref = _cell_ref(pv.cur_layer, p), point = p, t = o.distance_to(p)}
	return {}


func _shell_hit(o: Vector3, d: Vector3) -> Dictionary:
	var pv: EditorPreview = ed.preview
	if pv.grid == null:
		return {}
	if ed.view_mode == "2d":
		var y := pv.grid.layer_y(pv.cur_layer)
		var p: Variant = Plane(Vector3.UP, y).intersects_ray(o, d)
		return {} if p == null else {ref = _cell_ref(pv.cur_layer, p), point = p, t = o.distance_to(p)}
	var space := pv.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 400.0)
	q.collision_mask = 1
	var exclude: Array[RID] = []
	for i in 6:
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var col: Object = hit.collider
		if col is Node and pv.structure_root.is_ancestor_of(col as Node):
			var p2: Vector3 = hit.position
			var inside := p2 - (hit.normal as Vector3) * 0.05
			var l := pv.grid.layer_at_y(inside.y + 0.1)
			if (l > pv.cur_layer and not pv.show_above) or (l < pv.cur_layer and not pv.show_below):
				l = pv.cur_layer
			return {ref = _cell_ref(l, inside), point = p2, t = o.distance_to(p2), normal = hit.normal}
		exclude.append(hit.rid)
	return {}


func _cell_ref(l: int, p: Vector3) -> Dictionary:
	var pv: EditorPreview = ed.preview
	var c := pv.grid.cell_of(p)
	var t := pv.grid.ch(l, c)
	if ShipLayout.is_room(t):
		return EdObj.ref("room", "%d:%s" % [l, t])
	return EdObj.ref("cell", "%d,%d,%d" % [l, c.x, c.y])
