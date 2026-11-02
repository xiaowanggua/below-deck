class_name EdOps
extends RefCounted
## Edits shared by tools, panels and shortcuts: moving any kind of object with its own constraints,
## deleting, duplicating, stretching rooms and painting cells. Callers wrap them in doc.begin /
## doc.commit; these only change the zone dictionary.

const S := ZoneDefs.S
const ROOM_LETTERS := "abcdefghijklmnpqrstuwxyz"     # no 'o' (looks like 'O'), no 'v' (duct)

var ed: Node


func _init(editor: Node) -> void:
	ed = editor


func doc() -> MapDoc:
	return ed.doc


func grid() -> ZoneGrid:
	return (ed.preview as EditorPreview).grid


## World anchor point used when dragging an object.
func anchor_of(r: Dictionary) -> Vector3:
	return EdObj.xform(doc(), r).origin


## Puts the object of ref r (whose data before the drag is orig) at world point p (already snapped
## for items), keeping each kind's own rules: cells for crew and markers, wall edges for doors,
## windows, the console and the zone entry, whole cells for stairs.
func place(r: Dictionary, orig: Dictionary, p: Vector3, yaw := NAN) -> void:
	var o := doc().get_obj(r)
	if o.is_empty():
		return
	var g := grid()
	match r.k:
		"item":
			o.pos = p
			if not is_nan(yaw):
				o.yaw = yaw
		"crew", "spawn":
			var l := int(o.get("l", 0))
			var c := g.cell_of(p)
			var cc := g.center(l, c)
			if r.k == "crew":
				o.c = c
			else:
				o.cell = c
			o.off = Vector2(snappedf(p.x - cc.x, 0.01), snappedf(p.z - cc.z, 0.01))
			if not is_nan(yaw):
				o.yaw = yaw
		"exit":
			o.cell = g.cell_of(p)
		"door", "window", "console", "entry":
			var e := g.nearest_edge(int(o.get("l", 0)), p, 2.5)
			if e.is_empty():
				return
			var c2: Vector2i = e.c
			var d2: Vector2i = e.d
			if r.k == "door":
				# a door's cell is on the room side
				var t := g.ch(int(o.l), c2)
				var u := g.ch(int(o.l), c2 + d2)
				if not ShipLayout.is_room(t) and ShipLayout.is_room(u):
					c2 = c2 + d2
					d2 = -d2
			o.cell = c2
			o.dir = d2
		"stairs":
			var d3: Vector2i = o.dir
			var cell := g.cell_of(p + Vector3(d3.x, 0, d3.y) * S * 0.5)
			o.cell = cell


## Moves several objects together by the anchor's offset; items resting on moved items follow.
func move_group(refs: Array, origs: Dictionary, anchor: Dictionary, target: Vector3, yaw := NAN) -> void:
	var a0: Vector3 = origs[_key(anchor)].get("_anchor", Vector3.ZERO)
	var delta := target - a0
	for r: Dictionary in refs:
		var orig: Dictionary = origs.get(_key(r), {})
		if orig.is_empty():
			continue
		var p: Vector3 = orig._anchor + delta
		var y := yaw if EdObj.same(r, anchor) else NAN
		if r.k == "item" and not EdObj.same(r, anchor):
			p = (orig.pos as Vector3) + delta
		place(r, orig, p, y)


static func _key(r: Dictionary) -> String:
	return "%s:%s" % [r.k, r.id]


## Snapshot of the refs (and the anchor points) before a drag.
func snapshot(refs: Array) -> Dictionary:
	var out := {}
	for r: Dictionary in refs:
		var o := doc().get_obj(r).duplicate(true)
		o._anchor = anchor_of(r)
		out[_key(r)] = o
	return out


## The selection plus every item resting on a selected item.
func with_children(refs: Array) -> Array:
	var ids := []
	for r: Dictionary in refs:
		if r.k == "item":
			ids.append(r.id)
	var all_ids: Array = (ed.rel as EditorRelations).with_children(ids)
	var out := refs.duplicate()
	for id in all_ids:
		if not ids.has(id):
			out.append(EdObj.ref("item", id))
	return out


func delete(refs: Array) -> void:
	var gone := with_children(refs)
	for r: Dictionary in gone:
		if r.k in ["item", "crew", "door", "window", "stairs", "console", "entry", "exit"]:
			doc().remove_obj(r)
		if r.k == "door":
			var con: Variant = doc().zone().get("console")
			if con is Dictionary and (con as Dictionary).has("opens"):
				(con.opens as Array).erase(r.id)
		elif r.k == "room":
			fill_cells(int(r.id.get_slice(":", 0)), EdObj.room_cells(doc(), r.id), "#")


## One-shot jitter, to break up rows that look too tidy: each selected item slides up to `move`
## metres and turns up to `turn` degrees (wall items only slide along their wall, ceiling items do
## not turn); whatever rests on an item comes along. The result is plain positions like any other.
func jitter(refs: Array, move := 0.08, turn := 6.0, rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var rel := ed.rel as EditorRelations
	var ids := {}
	for r: Dictionary in refs:
		if r.k == "item":
			ids[r.id] = true
	for r: Dictionary in refs:
		if r.k != "item" or ids.has(rel.parent_of(r.id)):
			continue            # follows its parent
		var it := doc().get_obj(r)
		var t := ItemTypes.get_type(it.get("type", ""))
		var mount := t.mount if t else "floor"
		var yaw := float(it.get("yaw", 0.0))
		var d := Vector3(rng.randf_range(-move, move), 0, rng.randf_range(-move, move))
		var dy := rng.randf_range(-turn, turn)
		if mount == "wall":
			d = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(yaw)) * rng.randf_range(-move, move)
			dy = 0.0
		elif mount == "ceiling":
			dy = 0.0
		var group := with_children([r])
		move_group(group, snapshot(group), r, anchor_of(r) + d, wrapf(yaw + dy, -180.0, 180.0))


## Copies of the objects, offset by `shift`; returns the new refs.
func duplicate(refs: Array, shift := Vector3(0.5, 0, 0.5)) -> Array:
	var out := []
	var z := doc().zone()
	for r: Dictionary in with_children(refs):
		var o := doc().get_obj(r)
		if o.is_empty():
			continue
		match r.k:
			"item":
				var n := o.duplicate(true)
				n.id = doc().new_id("i")
				n.pos = (o.pos as Vector3) + shift
				n.seed = randi() & 0x7fffffff
				z.items.append(n)
				out.append(EdObj.ref("item", n.id))
			"crew":
				var c := o.duplicate(true)
				c.id = doc().new_id("c")
				c.off = (c.off as Vector2) + Vector2(shift.x, shift.z)
				z.crew.append(c)
				out.append(EdObj.ref("crew", c.id))
	return out


# ------------------------------------------------------------------ cells and rooms

func set_cell(l: int, c: Vector2i, t: String) -> void:
	var z := doc().zone()
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size():
		return
	var row: String = m[c.y]
	if c.x < 0 or c.x >= row.length():
		return
	m[c.y] = row.substr(0, c.x) + t + row.substr(c.x + 1)


func fill_cells(l: int, cells: Array, t: String) -> void:
	for c: Vector2i in cells:
		set_cell(l, c, t)
	cleanup_rooms()


## A letter not yet used for a room on layer l.
func free_letter(l: int) -> String:
	var z := doc().zone()
	var used := {}
	for row: String in z.layers[l].map:
		for ch in row:
			used[ch] = true
	for ch2 in ROOM_LETTERS:
		if not used.has(ch2) and not (z.rooms as Dictionary).has("%d:%s" % [l, ch2]):
			return ch2
	return ""


## Drops room entries whose letter no longer appears on their layer, and doors that no longer
## touch their room.
func cleanup_rooms() -> void:
	var z := doc().zone()
	for key in (z.rooms as Dictionary).keys():
		if EdObj.room_cells(doc(), key).is_empty():
			z.rooms.erase(key)


## Stretches a room: side n/s/e/w moves to grid line `edge` (cell index of the new boundary),
## based on the cells as they were at drag start (start_map). Items flush against that wall move
## with it. Returns false when nothing changed.
func resize_room(key: String, side: String, edge: int, start_map: Array, start_items: Dictionary) -> bool:
	var z := doc().zone()
	var l := int(key.get_slice(":", 0))
	var t := key.get_slice(":", 1)
	z.layers[l].map = start_map.duplicate()
	var cells := EdObj.room_cells(doc(), key)
	if cells.is_empty():
		return false
	var mn := Vector2i(999, 999)
	var mx := Vector2i(-1, -1)
	for c: Vector2i in cells:
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
		mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
	var orig_map: Array = start_map
	var changed := false
	var shift := 0
	match side:
		"e":
			edge = maxi(edge, mn.x + 1)
			shift = edge - (mx.x + 1)
			for x in range(mx.x + 1, edge):
				for y in range(mn.y, mx.y + 1):
					changed = _claim(l, Vector2i(x, y), t) or changed
			for x in range(edge, mx.x + 1):
				for y in range(mn.y, mx.y + 1):
					changed = _release(l, Vector2i(x, y), t) or changed
		"w":
			edge = mini(edge, mx.x)
			shift = edge - mn.x
			for x in range(edge, mn.x):
				for y in range(mn.y, mx.y + 1):
					changed = _claim(l, Vector2i(x, y), t) or changed
			for x in range(mn.x, edge):
				for y in range(mn.y, mx.y + 1):
					changed = _release(l, Vector2i(x, y), t) or changed
		"s":
			edge = maxi(edge, mn.y + 1)
			shift = edge - (mx.y + 1)
			for y in range(mx.y + 1, edge):
				for x in range(mn.x, mx.x + 1):
					changed = _claim(l, Vector2i(x, y), t) or changed
			for y in range(edge, mx.y + 1):
				for x in range(mn.x, mx.x + 1):
					changed = _release(l, Vector2i(x, y), t) or changed
		"n":
			edge = mini(edge, mx.y)
			shift = edge - mn.y
			for y in range(edge, mn.y):
				for x in range(mn.x, mx.x + 1):
					changed = _claim(l, Vector2i(x, y), t) or changed
			for y in range(mn.y, edge):
				for x in range(mn.x, mx.x + 1):
					changed = _release(l, Vector2i(x, y), t) or changed
	# things standing against the moving wall go with it
	var d := Vector3.ZERO
	match side:
		"e": d = Vector3(shift * S, 0, 0)
		"w": d = Vector3(shift * S, 0, 0)
		"s": d = Vector3(0, 0, shift * S)
		"n": d = Vector3(0, 0, shift * S)
	for id in start_items:
		var it := doc().find_item(id)
		if not it.is_empty():
			it.pos = (start_items[id] as Vector3) + d
	return changed


func _claim(l: int, c: Vector2i, t: String) -> bool:
	var u := grid().ch(l, c) if grid() else "#"
	var z := doc().zone()
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size() or c.x < 0 or c.x >= (m[c.y] as String).length():
		return false
	u = (m[c.y] as String)[c.x]
	if u == t or u == "O" or (ShipLayout.is_room(u) and u != t):
		return false
	set_cell(l, c, t)
	return true


func _release(l: int, c: Vector2i, t: String) -> bool:
	var z := doc().zone()
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size():
		return false
	if (m[c.y] as String)[c.x] != t:
		return false
	set_cell(l, c, "#")
	return true


## Items whose back stands within 0.15 m of the given room wall: id -> pos at drag start.
func items_on_wall(key: String, side: String) -> Dictionary:
	var out := {}
	var l := int(key.get_slice(":", 0))
	var bb := EdObj.room_bounds(doc(), key)
	if bb.size == Vector3.ZERO:
		return out
	for it: Dictionary in doc().zone().get("items", []):
		if int(it.get("layer", 0)) != l:
			continue
		var wb := (ed.rel as EditorRelations).world_box(it.id)
		if wb.end.x < bb.position.x - 0.2 or wb.position.x > bb.end.x + 0.2 or wb.end.z < bb.position.z - 0.2 or wb.position.z > bb.end.z + 0.2:
			continue
		var near := false
		match side:
			"e": near = absf(wb.end.x - bb.end.x) < 0.15
			"w": near = absf(wb.position.x - bb.position.x) < 0.15
			"s": near = absf(wb.end.z - bb.end.z) < 0.15
			"n": near = absf(wb.position.z - bb.position.z) < 0.15
		if near:
			out[it.id] = it.pos
	return out


## Grows the deck grid so the given cells exist: rows before the first or after the last are
## added (filled solid) to every layer, and when rows are added at the top the whole map shifts
## down (row0 and every stored row reference) so nothing already placed moves in the world.
## Columns are the hull's width and are not grown. Returns {cells (kept), dropped}.
func extend_grid(cells: Array) -> Dictionary:
	var z := doc().zone()
	var layers: Array = z.layers
	var width := 16
	for ly: Dictionary in layers:
		if not (ly.map as Array).is_empty():
			width = maxi(width, ((ly.map as Array)[0] as String).length())
	var keep := []
	for c: Vector2i in cells:
		if c.x >= 0 and c.x < width:
			keep.append(c)
	if keep.is_empty():
		return {cells = [], dropped = cells.size()}
	var mn := 0
	var mx := 0
	for c: Vector2i in keep:
		mn = mini(mn, c.y)
		mx = maxi(mx, c.y)
	var rows_now := 0
	for ly: Dictionary in layers:
		rows_now = maxi(rows_now, (ly.map as Array).size())
	var prepend := maxi(-mn, 0)
	if prepend > 0:
		_shift_rows(prepend)
		mx += prepend
	var target := maxi(mx + 1, prepend + rows_now if prepend > 0 else mx + 1)
	for ly: Dictionary in layers:
		var m: Array = ly.map
		while m.size() < target:
			m.append("#".repeat(maxi(((m[0] as String).length() if not m.is_empty() else width), width)))
		ly.map = m
	return {cells = keep, dropped = cells.size() - keep.size(), prepended = prepend, rows = target}


## Moves every stored row reference down by n and prepends n solid rows to each layer.
func _shift_rows(n: int) -> void:
	var z := doc().zone()
	z.row0 = int(z.row0) - n
	for ly: Dictionary in z.layers:
		var m: Array = ly.map
		var width := ((m[0] as String).length() if not m.is_empty() else 16)
		var fresh := []
		for i in n:
			fresh.append("#".repeat(width))
		fresh.append_array(m)
		ly.map = fresh
	for key in ["doors", "windows", "stairs"]:
		for o: Dictionary in z.get(key, []):
			var c: Vector2i = o.cell
			o.cell = c + Vector2i(0, n)
	for key in ["console", "entry", "exit"]:
		if z.get(key) is Dictionary:
			var o: Dictionary = z[key]
			o.cell = (o.cell as Vector2i) + Vector2i(0, n)
	if z.get("spawn") is Dictionary:
		var sp: Dictionary = z.spawn
		sp.cell = (sp.cell as Vector2i) + Vector2i(0, n)
	var mouths := {}
	for k: String in z.get("mouths", {}):
		var parts := k.split(",")
		mouths["%s,%s,%d" % [parts[0], parts[1], int(parts[2]) + n]] = (z.mouths as Dictionary)[k]
	z.mouths = mouths
	for c: Dictionary in z.get("crew", []):
		c.c = (c.c as Vector2i) + Vector2i(0, n)
		var pts := []
		for q: Variant in c.get("patrol", []):
			pts.append(q + Vector3i(0, n, 0) if q is Vector3i else (q as Vector2i) + Vector2i(0, n))
		c.patrol = pts


## Throws `count` items of `type` around a world point, kept apart and resting on the floor or on
## whatever is below; returns their refs. Callers wrap this in begin / commit.
func scatter_into(type: String, center: Vector3, layer: int, count: int, radius: float, spin := true, p := {}) -> Array:
	var t := ItemTypes.get_type(type)
	if t == null:
		return []
	var bb := t.local_box(ItemTypes.params_of({type = type, p = p}))
	var rad := maxf(bb.size.x, bb.size.z) * 0.55 if bb.size != Vector3.ZERO else 0.35
	var floor_y := grid().layer_y(layer)
	var placed: Array[Vector3] = []
	var made := []
	for i in count:
		for attempt in 12:
			var a := randf() * TAU
			var d := sqrt(randf()) * radius
			var q := center + Vector3(cos(a) * d, 0, sin(a) * d)
			if placed.any(func(o: Vector3) -> bool: return o.distance_to(q) < rad * 2.0):
				continue
			var cell := grid().cell_of(q)
			var ch := grid().ch(layer, cell)
			if not ZoneDefs.walkable(ch) or ch == "O":
				continue
			var yaw := randf_range(-180.0, 180.0) if spin else 0.0
			var sn: Dictionary = ed.snap.item(Vector3(q.x, floor_y, q.z), yaw, bb, layer, t.mount, [])
			var pos: Vector3 = sn.pos
			pos.x = q.x
			pos.z = q.z
			made.append(add_item(type, pos, yaw, layer, p))
			placed.append(q)
			break
	return made


## Adds an item of `type` at pos / yaw; returns its ref.
func add_item(type: String, pos: Vector3, yaw: float, layer: int, p := {}) -> Dictionary:
	var it := {id = doc().new_id("i"), type = type, layer = layer, pos = pos, yaw = yaw, seed = randi() & 0x7fffffff, p = p.duplicate(true)}
	doc().zone().items.append(it)
	return EdObj.ref("item", it.id)
