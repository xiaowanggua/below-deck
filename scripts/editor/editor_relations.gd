class_name EditorRelations
extends RefCounted
## Relations worked out from where things are, never stored, so they can't go stale:
## - an item resting on another item's top is its child and travels with it;
## - an item flush against a wall is anchored to it: the inspector shows which wall and how far from
##   the corner, and stretching the room carries it along with that wall.

const SIDE := EditorSnap.SIDE

var ed: Node


func _init(editor: Node) -> void:
	ed = editor


func world_box(id: String) -> AABB:
	var doc: MapDoc = ed.doc
	var it := doc.find_item(id)
	if it.is_empty():
		return AABB()
	var box := EdObj.local_box(doc, EdObj.ref("item", id), (ed.preview as EditorPreview).item_box(id))
	return EditorSnap.world_box(box, it.pos, float(it.get("yaw", 0.0)))


## Items resting directly on this one (not recursive).
func children_of(id: String) -> Array:
	var doc: MapDoc = ed.doc
	var me := world_box(id)
	var it := doc.find_item(id)
	var out := []
	if me.size == Vector3.ZERO or it.is_empty():
		return out
	for o: Dictionary in doc.zone().get("items", []):
		if o.id == id or int(o.get("layer", 0)) != int(it.get("layer", 0)):
			continue
		var t := ItemTypes.get_type(o.get("type", ""))
		if t == null or t.mount == "wall" or t.mount == "ceiling" or t.cat == "灯光":
			continue
		var p: Vector3 = o.pos
		if absf(p.y - me.end.y) < 0.07 and p.x > me.position.x and p.x < me.end.x and p.z > me.position.z and p.z < me.end.z:
			out.append(o.id)
	return out


## This item and everything resting on it, all the way up.
func with_children(ids: Array) -> Array:
	var out := ids.duplicate()
	var i := 0
	while i < out.size() and out.size() < 200:
		for c in children_of(out[i]):
			if not out.has(c):
				out.append(c)
		i += 1
	return out


## What the item rests on, or "".
func parent_of(id: String) -> String:
	var doc: MapDoc = ed.doc
	var it := doc.find_item(id)
	if it.is_empty():
		return ""
	for o: Dictionary in doc.zone().get("items", []):
		if o.id != id and children_of(o.id).has(id):
			return o.id
	return ""


## The wall the item stands flush against: {n, side, from_corner, corner_name, face} or {}.
func wall_anchor(id: String) -> Dictionary:
	var doc: MapDoc = ed.doc
	var pv: EditorPreview = ed.preview
	var it := doc.find_item(id)
	if it.is_empty() or pv.grid == null:
		return {}
	var wb := world_box(id)
	var l := int(it.get("layer", 0))
	var best := {}
	var bd := 0.15
	for f: Dictionary in (pv.grid.faces[l] if l < pv.grid.faces.size() else []):
		var n: Vector3 = f.n
		var at: float = f.at
		var lo := wb.position.x if f.along_x else wb.position.z
		var hi := wb.end.x if f.along_x else wb.end.z
		if hi <= float(f.a0) or lo >= float(f.a1):
			continue
		var side_coord := (wb.position.z if n.z > 0 else wb.end.z) if f.along_x else (wb.position.x if n.x > 0 else wb.end.x)
		var d := absf(side_coord - at)
		if d < bd:
			bd = d
			best = f
	if best.is_empty():
		return {}
	var nn: Vector3 = (best.n as Vector3).round()
	var out := {n = nn, side = SIDE.get(nn, "墙"), face = best}
	# distance from the room's corner on the left when facing the wall
	var c := pv.grid.cell_of(it.pos)
	var t := pv.grid.ch(l, c)
	if ShipLayout.is_room(t):
		var rb := EdObj.room_bounds(doc, "%d:%s" % [l, t])
		if best.along_x:
			out.from_corner = wb.position.x - rb.position.x
			out.corner_name = "西墙角"
		else:
			out.from_corner = wb.position.z - rb.position.z
			out.corner_name = "北墙角"
	return out
