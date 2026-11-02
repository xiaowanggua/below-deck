class_name EditorSnap
extends RefCounted
## Snapping for placing and moving things: grid steps, flush against walls (turning to face out),
## edge / centre alignment with nearby objects, and resting on the floor or on top of other items.

const ALIGN := 0.12
const SIDE := {Vector3(0, 0, 1): "北墙", Vector3(0, 0, -1): "南墙", Vector3(1, 0, 0): "西墙", Vector3(-1, 0, 0): "东墙"}

var grid_on := true
var step := 0.5
var surface_on := true
var object_on := true
var wall_on := true
var mount_on := true            ## ceiling lights snap to the deckhead, wall plates to their height
var angle := 15.0
var suspended := false          ## Ctrl held: everything off
var guides: Array = []          ## [[a, b], ...] alignment lines from the last snap, world space
var note := ""                  ## what the last snap stuck to, for the status bar

var ed: Node


func _init(editor: Node) -> void:
	ed = editor


func snap_len(v: float, fine := 0.05) -> float:
	if suspended:
		return snappedf(v, 0.01)
	return snappedf(v, step if grid_on else fine)


func snap_angle(a: float) -> float:
	return a if suspended else snappedf(a, angle)


## World AABB of a local box at pos / yaw.
static func world_box(box: AABB, pos: Vector3, yaw: float) -> AABB:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	return xf * box


## Snaps an item about to stand at pos with yaw. Returns {pos, yaw}.
func item(pos: Vector3, yaw: float, box: AABB, layer: int, mount: String, exclude: Array) -> Dictionary:
	guides.clear()
	note = ""
	var pv: EditorPreview = ed.preview
	var grid := pv.grid
	if grid == null or suspended:
		return {pos = pos, yaw = yaw}
	var floor_y := grid.layer_y(layer)
	if grid_on:
		pos.x = snappedf(pos.x, step)
		pos.z = snappedf(pos.z, step)
		note = "网格 %s m" % str(step)
	var walled := false
	if wall_on and mount == "wall":
		var f := grid.nearest_face(layer, pos, 0.9)
		if not f.is_empty():
			var n: Vector3 = f.n
			yaw = rad_to_deg(atan2(n.x, n.z))
			var back := -box.position.z
			if f.along_x:
				pos.z = float(f.at) + n.z * back
			else:
				pos.x = float(f.at) + n.x * back
			walled = true
			note = "贴%s" % SIDE.get(n.round(), "墙")
	if object_on:
		pos = _align(pos, yaw, box, layer, exclude, walled)
	if mount == "floor" or mount == "surface":
		pos.y = floor_y
		if surface_on:
			var top := _surface_under(pos, layer, exclude)
			if top > floor_y + 0.01:
				pos.y = top
				note = "放在物体顶面"
	elif mount == "ceiling" and mount_on:
		if pos.y < floor_y + 0.5:
			pos.y = grid.layer_top(layer) - 0.02
	return {pos = pos, yaw = yaw}


## Aligns the item's edges with neighbours' edges (or centre with centre) and with wall faces.
func _align(pos: Vector3, yaw: float, box: AABB, layer: int, exclude: Array, walled: bool) -> Vector3:
	var me := world_box(box, pos, yaw)
	var best_x := ALIGN
	var best_z := ALIGN
	var dx := 0.0
	var dz := 0.0
	var gx := []
	var gz := []
	var doc: MapDoc = ed.doc
	var pv: EditorPreview = ed.preview
	var y := me.position.y + 0.02
	for it: Dictionary in doc.zone().get("items", []):
		if exclude.has(it.id) or int(it.get("layer", 0)) != layer:
			continue
		var ob := world_box(EdObj.local_box(doc, EdObj.ref("item", it.id), pv.item_box(it.id)), it.pos, float(it.get("yaw", 0.0)))
		if ob.size.x * ob.size.z > 30.0 or ob.get_center().distance_to(me.get_center()) > 8.0:
			continue
		var pairs_x := [[me.position.x, ob.position.x], [me.position.x, ob.end.x], [me.end.x, ob.position.x], [me.end.x, ob.end.x], [me.get_center().x, ob.get_center().x]]
		for pr: Array in pairs_x:
			var d := float(pr[1]) - float(pr[0])
			if absf(d) < best_x:
				best_x = absf(d)
				dx = d
				gx = [Vector3(pr[1], y, minf(ob.position.z, me.position.z)), Vector3(pr[1], y, maxf(ob.end.z, me.end.z))]
		var pairs_z := [[me.position.z, ob.position.z], [me.position.z, ob.end.z], [me.end.z, ob.position.z], [me.end.z, ob.end.z], [me.get_center().z, ob.get_center().z]]
		for pr2: Array in pairs_z:
			var d2 := float(pr2[1]) - float(pr2[0])
			if absf(d2) < best_z:
				best_z = absf(d2)
				dz = d2
				gz = [Vector3(minf(ob.position.x, me.position.x), y, pr2[1]), Vector3(maxf(ob.end.x, me.end.x), y, pr2[1])]
	if not walled and layer < pv.grid.faces.size():
		# flush against wall faces too, without turning
		for f: Dictionary in pv.grid.faces[layer]:
			var at: float = f.at
			if f.along_x:
				if me.end.x <= float(f.a0) or me.position.x >= float(f.a1):
					continue
				for v: float in [me.position.z, me.end.z]:
					var d3 := at - v
					if absf(d3) < best_z:
						best_z = absf(d3)
						dz = d3
						gz = []
			else:
				if me.end.z <= float(f.a0) or me.position.z >= float(f.a1):
					continue
				for v2: float in [me.position.x, me.end.x]:
					var d4 := at - v2
					if absf(d4) < best_x:
						best_x = absf(d4)
						dx = d4
						gx = []
	if not gx.is_empty():
		guides.append(gx)
	if not gz.is_empty():
		guides.append(gz)
	if dx != 0.0 or dz != 0.0:
		note = (note + " · " if note != "" else "") + "对齐"
	return pos + Vector3(dx, 0, dz)


## Height of the highest item top under the point (or -INF).
func _surface_under(pos: Vector3, layer: int, exclude: Array) -> float:
	var doc: MapDoc = ed.doc
	var pv: EditorPreview = ed.preview
	var best := -INF
	for it: Dictionary in doc.zone().get("items", []):
		if exclude.has(it.id) or int(it.get("layer", 0)) != layer:
			continue
		var t := ItemTypes.get_type(it.get("type", ""))
		if t == null or t.mount == "wall" or t.mount == "ceiling" or t.cat == "贴花" or t.cat == "灯光" or t.id == "fog_volume":
			continue
		var ob := world_box(EdObj.local_box(doc, EdObj.ref("item", it.id), pv.item_box(it.id)), it.pos, float(it.get("yaw", 0.0)))
		if pos.x > ob.position.x + 0.02 and pos.x < ob.end.x - 0.02 and pos.z > ob.position.z + 0.02 and pos.z < ob.end.z - 0.02:
			if ob.end.y < pv.grid.layer_y(layer) + 2.6:
				best = maxf(best, ob.end.y)
	return best
