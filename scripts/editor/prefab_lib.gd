class_name PrefabLib
extends RefCounted
## Reusable groups saved under maps/prefabs/: a few items and crew (a guard post, a container yard)
## or a whole furnished room. Room prefabs remember which wall each piece stood against, so placed
## into a room of another size they still line up with its walls.

const DIR := "res://maps/prefabs"
const SIDES := {n = Vector3(0, 0, -1), s = Vector3(0, 0, 1), w = Vector3(-1, 0, 0), e = Vector3(1, 0, 0)}

var ed: Node


func _init(editor: Node) -> void:
	ed = editor


func list() -> Array:
	var out := []
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			var d: Dictionary = MapIO.load_json(DIR.path_join(f))
			if not d.is_empty():
				d._file = f
				out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name", "")) < str(b.get("name", "")))
	return out


func delete(d: Dictionary) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(d._file)))


## Saves the selection (or the selected room with everything in it). Returns the file name.
func save_selection(pname: String) -> String:
	var doc: MapDoc = ed.doc
	var sel: Array = ed.selection
	var room_key := ""
	for r: Dictionary in sel:
		if r.k == "room":
			room_key = r.id
	var items := []
	var crew := []
	var data := {format = MapIO.FORMAT, name = pname, kind = "group"}
	if room_key != "":
		var bb := EdObj.room_bounds(doc, room_key)
		var origin := Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
		data.kind = "room"
		data.room_type = (doc.zone().rooms as Dictionary).get(room_key, {}).get("type", "store")
		data.size = [snappedf(bb.size.x, 0.01), snappedf(bb.size.z, 0.01)]
		var l := int(room_key.get_slice(":", 0))
		for it: Dictionary in doc.zone().get("items", []):
			if int(it.get("layer", 0)) != l:
				continue
			var p: Vector3 = it.pos
			if p.x < bb.position.x - 0.05 or p.x > bb.end.x + 0.05 or p.z < bb.position.z - 0.05 or p.z > bb.end.z + 0.05:
				continue
			var o := _rel_item(it, origin)
			o.anchor = _anchor(it, bb)
			items.append(o)
		for c: Dictionary in doc.zone().get("crew", []):
			var cp := EdObj.xform(doc, EdObj.ref("crew", c.id)).origin
			if int(c.l) == l and bb.grow(0.05).has_point(Vector3(cp.x, bb.position.y + 0.5, cp.z)):
				crew.append(_rel_crew(c, cp, origin))
	else:
		var refs: Array = ed.ops.with_children(sel)
		var c0 := Vector3.ZERO
		var n := 0
		for r: Dictionary in refs:
			c0 += ed.ops.anchor_of(r)
			n += 1
		if n == 0:
			return ""
		c0 /= n
		var floor_y: float = ed.preview.grid.layer_y(ed.preview.cur_layer)
		var origin2 := Vector3(snappedf(c0.x, 0.5), floor_y, snappedf(c0.z, 0.5))
		for r: Dictionary in refs:
			var o: Dictionary = doc.get_obj(r)
			if r.k == "item":
				items.append(_rel_item(o, origin2))
			elif r.k == "crew":
				crew.append(_rel_crew(o, EdObj.xform(doc, r).origin, origin2))
	data.items = items
	data.crew = crew
	var file := pname.validate_filename().replace(" ", "_") + ".json"
	MapIO.save_json(DIR.path_join(file), data)
	return file


func _rel_item(it: Dictionary, origin: Vector3) -> Dictionary:
	var p: Vector3 = it.pos - origin
	return {type = it.type, pos = [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)], yaw = it.get("yaw", 0.0), p = it.get("p", {})}


func _rel_crew(c: Dictionary, world: Vector3, origin: Vector3) -> Dictionary:
	var doc: MapDoc = ed.doc
	var p := world - origin
	var out := {pos = [snappedf(p.x, 0.01), 0, snappedf(p.z, 0.01)], yaw = c.yaw, model = c.model, anim = c.anim}
	for k: String in ["role", "seat", "stats"]:
		if c.has(k):
			out[k] = (c[k] as Variant).duplicate(true) if c[k] is Dictionary or c[k] is Array else c[k]
	# patrol points relative to the crew member (so the group can be dropped anywhere)
	var pts := []
	for q: Variant in c.get("patrol", []):
		var ql := int(q.z) if q is Vector3i else int(c.l)
		var wp := ZoneDefs.cell_center(doc.zone(), ql, Vector2i(q.x, q.y))
		pts.append([snappedf(wp.x - origin.x, 0.01), snappedf(wp.z - origin.z, 0.01), ql - int(c.l)])
	if not pts.is_empty():
		out.patrol = pts
	return out


## Which room wall the item stands against: {side, t (from the wall's start), inset} or {}.
func _anchor(it: Dictionary, bb: AABB) -> Dictionary:
	var wb: AABB = (ed.rel as EditorRelations).world_box(it.id)
	var best := {}
	var bd := 0.35
	var cands := {n = wb.position.z - bb.position.z, s = bb.end.z - wb.end.z, w = wb.position.x - bb.position.x, e = bb.end.x - wb.end.x}
	for side in cands:
		if absf(cands[side]) < bd:
			bd = absf(cands[side])
			var along := (it.pos as Vector3).x - bb.position.x if side in ["n", "s"] else (it.pos as Vector3).z - bb.position.z
			best = {side = side, t = snappedf(along, 0.001), inset = snappedf(cands[side], 0.001)}
	return best


## Places a prefab's items and crew around pos turned by yaw (quarter turns). Returns new refs.
func place(data: Dictionary, pos: Vector3, yaw: float, layer: int) -> Array:
	var doc: MapDoc = ed.doc
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var out := []
	for it: Dictionary in data.get("items", []):
		var p: Vector3 = pos + b * MapIO.v3(it.pos)
		out.append(ed.ops.add_item(it.type, p, wrapf(float(it.get("yaw", 0.0)) + yaw, -180.0, 180.0), layer, it.get("p", {})))
	var g: ZoneGrid = ed.preview.grid
	for c: Dictionary in data.get("crew", []):
		var wp: Vector3 = pos + b * MapIO.v3(c.pos)
		var cell := g.cell_of(wp)
		var cc := g.center(layer, cell)
		var cr := {id = doc.new_id("c"), l = layer, c = cell, off = Vector2(wp.x - cc.x, wp.z - cc.z), yaw = wrapf(float(c.yaw) + yaw, -180.0, 180.0),
			model = c.model, anim = c.anim, patrol = []}
		for k: String in ["role", "seat", "stats"]:
			if c.has(k):
				cr[k] = (c[k] as Variant).duplicate(true) if c[k] is Dictionary or c[k] is Array else c[k]
		for q: Variant in c.get("patrol", []):
			var pw := pos + b * Vector3(float(q[0]), 0, float(q[1]))
			var pc := g.cell_of(pw)
			var dl := int(q[2]) if (q as Array).size() > 2 else 0
			cr.patrol.append(Vector3i(pc.x, pc.y, layer + dl) if dl != 0 else Vector2i(pc.x, pc.y))
		doc.zone().crew.append(cr)
		out.append(EdObj.ref("crew", cr.id))
	return out


## Lays a room prefab out in an existing room: pieces that stood against a wall go against the
## matching wall at the same distance from its start (kept inside the room); the rest keep their
## offset from the middle. Returns new refs.
func fit_room(data: Dictionary, room_key: String) -> Array:
	var doc: MapDoc = ed.doc
	var bb := EdObj.room_bounds(doc, room_key)
	var l := int(room_key.get_slice(":", 0))
	var center := Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var out := []
	for it: Dictionary in data.get("items", []):
		var rel := MapIO.v3(it.pos)
		var p := center + rel
		var a: Dictionary = it.get("anchor", {})
		if not a.is_empty():
			var t := float(a.t)
			match a.side:
				"n": p = Vector3(bb.position.x + t, center.y + rel.y, bb.position.z + float(a.inset) + (p.z - (center.z + rel.z)))
				"s": p = Vector3(bb.position.x + t, center.y + rel.y, bb.end.z - float(a.inset))
				"w": p = Vector3(bb.position.x + float(a.inset), center.y + rel.y, bb.position.z + t)
				"e": p = Vector3(bb.end.x - float(a.inset), center.y + rel.y, bb.position.z + t)
			if a.side == "n":
				p.z = bb.position.z + float(a.inset) + _half_depth(it)
			elif a.side == "s":
				p.z = bb.end.z - float(a.inset) - _half_depth(it)
			elif a.side == "w":
				p.x = bb.position.x + float(a.inset) + _half_depth(it)
			else:
				p.x = bb.end.x - float(a.inset) - _half_depth(it)
		p.x = clampf(p.x, bb.position.x + 0.2, bb.end.x - 0.2)
		p.z = clampf(p.z, bb.position.z + 0.2, bb.end.z - 0.2)
		out.append(ed.ops.add_item(it.type, p, float(it.get("yaw", 0.0)), l, it.get("p", {})))
	return out


func _half_depth(it: Dictionary) -> float:
	var t := ItemTypes.get_type(it.get("type", ""))
	if t == null:
		return 0.25
	var bb := t.local_box(ItemTypes.params_of({type = it.type, p = it.get("p", {})}))
	return bb.size.z * 0.5 if bb.size != Vector3.ZERO else 0.25
