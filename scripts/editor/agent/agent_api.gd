class_name AgentApi
extends RefCounted
## What agent commands and `exec` scripts work with. `ed` is the running MapEditor and `doc` its
## MapDoc (the zone dictionaries the game builds from); the helpers below turn editor state into
## plain JSON and make the common edits — each one undo step, or part of the enclosing exec step.
##
## Refs: an object is {k, id} with k in item, crew, door, window, stairs, console, entry, exit,
## spawn, room ("layer:letter"), cell ("layer,x,y"). Helpers also accept "item:i12" strings and a
## bare item id "i12".

var ed: MapEditor
var doc: MapDoc
var logger: AgentLogger
var bridge: Node
var out: Array = []              ## lines an exec script wrote with log()
var _dirty := false              ## changed inside an exec step, preview not rebuilt yet
var _shot_n := 0


func _init(editor: MapEditor) -> void:
	ed = editor
	doc = editor.doc


# ------------------------------------------------------------------ JSON

## Godot values -> JSON-friendly (vectors become arrays, colours [r, g, b, a]).
static func js(v: Variant) -> Variant:
	var t := typeof(v)
	if t == TYPE_VECTOR2 or t == TYPE_VECTOR2I:
		return [v.x, v.y]
	if t == TYPE_VECTOR3 or t == TYPE_VECTOR3I:
		return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
	if t == TYPE_VECTOR4:
		return [v.x, v.y, v.z, v.w]
	if t == TYPE_COLOR:
		return [v.r, v.g, v.b, v.a]
	if t == TYPE_STRING_NAME or t == TYPE_NODE_PATH:
		return String(v)
	if t == TYPE_FLOAT:
		return snappedf(v, 0.0001)
	if t == TYPE_DICTIONARY:
		var d := {}
		for k: Variant in v:
			d[String(k) if typeof(k) != TYPE_STRING else k] = js(v[k])
		return d
	if t == TYPE_ARRAY:
		var a := []
		for x: Variant in v:
			a.append(js(x))
		return a
	if t == TYPE_OBJECT:
		return str(v)
	if t >= TYPE_PACKED_BYTE_ARRAY:
		return js(Array(v))
	return v


static func vec3(v: Variant, fallback := Vector3.ZERO) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	if v is Dictionary:
		return Vector3(float(v.get("x", 0)), float(v.get("y", 0)), float(v.get("z", 0)))
	return fallback


## {k, id}, "item:i12" or a bare item id -> ref.
static func ref_of(v: Variant) -> Dictionary:
	if v is Dictionary and (v as Dictionary).has("k"):
		return EdObj.ref(String(v.k), String(v.get("id", v.k)))
	var s := String(v)
	if s.contains(":") and s.get_slice(":", 0) in EdObj.KIND_NAMES:
		return EdObj.ref(s.get_slice(":", 0), s.substr(s.find(":") + 1))
	if s in ["console", "entry", "exit", "spawn"]:
		return EdObj.ref(s, s)
	return EdObj.ref("item", s)


func describe(r: Dictionary) -> Dictionary:
	var o := doc.get_obj(r)
	var d := {ref = r, label = EdObj.label(doc, r), layer = EdObj.layer_of(doc, r)}
	if r.k != "cell":
		d.pos = js(EdObj.xform(doc, r).origin)
	if r.k == "item":
		d.type = o.get("type", "")
		d.yaw = o.get("yaw", 0.0)
		d.p = js(o.get("p", {}))
	elif r.k == "room":
		d.type = o.get("type", "")
		d.cells = EdObj.room_cells(doc, r.id).size()
	return d


# ------------------------------------------------------------------ edits

## Runs fn as an edit: its own undo step, or part of the exec step in progress.
func edit(label: String, what: Dictionary, fn: Callable) -> void:
	if doc.is_editing():
		fn.call()
		_dirty = true
	else:
		doc.edit(label, what, fn)


## Adds an item; layer -1 = the deck under pos. Returns its id.
func add_item(type: String, pos: Variant, yaw := 0.0, layer := -1, p := {}) -> String:
	if ItemTypes.get_type(type) == null:
		push_error("unknown item type '%s' (see catalog)" % type)
		return ""
	var at := vec3(pos)
	var l := layer if layer >= 0 else ed.preview.grid.layer_at_y(at.y + 0.1)
	var made := {}                   # lambdas capture locals by value: hand the id back in a dict
	edit("Agent 放置 %s" % type, {items_all = true}, func() -> void: made.id = ed.ops.add_item(type, at, yaw, l, p).id)
	return String(made.get("id", ""))


## Sets fields of an object: pos, yaw, layer, seed, and p (merged into the item's parameters).
## Other keys are written as they are (doors: kind, state, w; crew: model, anim, patrol...).
func set_fields(target: Variant, fields: Dictionary) -> void:
	var r := ref_of(target)
	var o := doc.get_obj(r)
	if o.is_empty():
		push_error("no such object %s" % r)
		return
	edit("Agent 修改 %s" % EdObj.label(doc, r), {all = true}, func() -> void: _apply_fields(r, o, fields))


func _apply_fields(r: Dictionary, o: Dictionary, fields: Dictionary) -> void:
	for k: String in fields:
		var v: Variant = fields[k]
		match k:
			"pos":
				if r.k == "item":
					o.pos = vec3(v)
				else:
					ed.ops.place(r, o.duplicate(true), vec3(v))
			"p":
				var p: Dictionary = (o.get("p", {}) as Dictionary).duplicate(true)
				p.merge(v, true)
				o.p = p
			"cell", "c", "dir":
				o[k] = Vector2i(int(v[0]), int(v[1]))
			"off":
				var off := Vector2.ZERO
				if v is Array and (v as Array).size() >= 2:
					off = Vector2(float(v[0]), float(v[1]))
				elif v is Vector2:
					off = v
				o.off = off
			"patrol":
				var pts := []
				for q: Variant in (v if v is Array else []):
					if q is Array and (q as Array).size() >= 3:
						pts.append(Vector3i(int(q[0]), int(q[1]), int(q[2])))
					elif q is Array and (q as Array).size() >= 2:
						pts.append(Vector2i(int(q[0]), int(q[1])))
					elif q is Vector2i or q is Vector3i:
						pts.append(q)
				o.patrol = pts
			_:
				o[k] = v


func delete(targets: Array) -> void:
	var refs := targets.map(func(t: Variant) -> Dictionary: return ref_of(t))
	edit("Agent 删除 %d 个" % refs.size(), {all = true}, func() -> void: ed.ops.delete(refs))


## Paints deck cells: brush is a grid character (C X K . O v @ #) or "room" (+ room_type; continues
## the room any of the cells already belongs to, else makes a new one). Painting past the end of
## the map grows it first. Returns {cells, room, dropped, prepended, rows}.
func paint(layer: int, cells: Array, brush: String, room_type := "store") -> Dictionary:
	var cs := cells.map(func(c: Variant) -> Vector2i: return c if c is Vector2i else Vector2i(int(c[0]), int(c[1])))
	var made := {}
	edit("Agent 画格子", {structure = true, items_all = true}, func() -> void:
		var ext := ed.ops.extend_grid(cs)
		var kept: Array = ext.cells
		made.dropped = ext.get("dropped", 0)
		made.prepended = ext.get("prepended", 0)
		made.rows = ext.get("rows", 0)
		if kept.is_empty():
			return
		var t := brush
		if brush == "room":
			var m: Array = doc.zone().layers[layer].map
			var start := String(_char(layer, kept[0]))
			if not ShipLayout.is_room(start):
				for c: Vector2i in kept:            # continue a room the drag already touches
					var u := String(_char(layer, c))
					if ShipLayout.is_room(u):
						start = u
						break
			t = start if ShipLayout.is_room(start) else ed.ops.free_letter(layer)
			made.room = "%d:%s" % [layer, t]
			if not doc.zone().rooms.has(made.room):
				doc.zone().rooms[made.room] = {type = room_type}
			kept = kept.filter(func(c: Vector2i) -> bool:
				var u := String(_char(layer, c))
				return u == t or not (ShipLayout.is_room(u) or u == "O"))
		ed.ops.fill_cells(layer, kept, t)
		ed.ops.cleanup_rooms()
		made.cells = kept.size())
	return made


## The deck character at l / c, "" outside the map.
func _char(l: int, c: Vector2i) -> String:
	var z := doc.zone()
	if l < 0 or l >= (z.layers as Array).size():
		return ""
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size() or c.x < 0 or c.x >= (m[c.y] as String).length():
		return ""
	return (m[c.y] as String)[c.x]


# ------------------------------------------------------------------ fixtures

## Places a door, window, stairs, console, entry, exit or crew member. `p`: layer, cell [x, y],
## dir [x, y] (door / window / console / entry / exit / stairs), plus the kind's own fields.
func place_fixture(kind: String, p: Dictionary) -> Dictionary:
	var z := doc.zone()
	var l := int(p.get("layer", ed.preview.cur_layer))
	if l < 0 or l >= (z.layers as Array).size():
		return {error = "layer %d does not exist" % l}
	var cv: Variant = p.get("cell")
	var c := Vector2i.ZERO
	if cv is Vector2i:
		c = cv
	elif cv is Array and (cv as Array).size() >= 2:
		c = Vector2i(int(cv[0]), int(cv[1]))
	else:
		return {error = "cell must be [x, y]"}
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size() or c.x < 0 or c.x >= (m[c.y] as String).length():
		return {error = "cell (%d, %d) is outside the deck — paint there first" % [c.x, c.y]}
	var d := Vector2i.ZERO
	if p.get("dir") is Vector2i:
		d = p.dir
	elif p.get("dir") is Array and (p.dir as Array).size() >= 2:
		d = Vector2i(int(p.dir[0]), int(p.dir[1]))
	if kind in ["door", "window", "console", "entry", "exit"] and d == Vector2i.ZERO:
		return {error = "dir must be [x, y] for a %s" % kind}
	var what := {structure = true, crew = kind == "crew"}
	var made := {}
	edit("Agent 放置%s" % kind, what, func() -> void: made.ref = _place_into(kind, l, c, d, p))
	if made.get("error", "") != "":
		return {error = made.error}
	return get_full(made.ref)


func _place_into(kind: String, l: int, c: Vector2i, d: Vector2i, p: Dictionary) -> Variant:
	var z := doc.zone()
	var f: Dictionary = p.get("fields", {}) if p.get("fields") is Dictionary else {}
	match kind:
		"door":
			# a door's cell is on the room side
			if not ShipLayout.is_room(String(_char(l, c))) and ShipLayout.is_room(String(_char(l, c + d))):
				c += d
				d = -d
			var o := {id = doc.new_id("d"), l = l, cell = c, dir = d, w = float(p.get("w", 1.0))}
			for k: String in ["style", "state", "needs_hands", "lamp", "h", "sill", "leaf", "frame", "window", "open_angle", "hinge", "auto_close"]:
				if p.has(k):
					o[k] = p[k]
				elif f.has(k):
					o[k] = f[k]
			z.doors.append(o)
			return EdObj.ref("door", o.id)
		"window":
			var o := {id = doc.new_id("w"), l = l, cell = c, dir = d, kind = String(p.get("kind", "rect"))}
			for k: String in ["w", "h", "sill", "r"]:
				if p.has(k):
					o[k] = p[k]
			z.windows.append(o)
			return EdObj.ref("window", o.id)
		"stairs":
			if l + 1 >= (z.layers as Array).size():
				return {error = "stairs need a deck above"}
			if d == Vector2i.ZERO:
				return {error = "dir must be [x, y] for stairs"}
			var o := {id = doc.new_id("s"), l = l, cell = c, dir = d, len = int(p.get("len", 3)), w = float(p.get("w", 1.2))}
			for k: String in ["step", "rails"]:
				if p.has(k):
					o[k] = p[k]
			z.stairs.append(o)
			return EdObj.ref("stairs", o.id)
		"console":
			z.console = {l = l, cell = c, dir = d}
			if p.get("opens") is Array:
				z.console.opens = p.opens.duplicate()
			return EdObj.ref("console", "console")
		"entry", "exit":
			var o := {l = l, cell = c, dir = d}
			for k: String in ["to", "form", "reset", "after_unlock"]:
				if p.has(k):
					o[k] = p[k]
			z[kind] = o
			return EdObj.ref(kind, kind)
		"crew":
			var off := Vector2.ZERO
			if p.get("off") is Array and (p.off as Array).size() >= 2:
				off = Vector2(float(p.off[0]), float(p.off[1]))
			var o := {id = doc.new_id("c"), l = l, c = c, off = off, yaw = float(p.get("yaw", 0.0)),
				model = String(p.get("model", "deckhand")), anim = String(p.get("anim", "Idle_Loop")), patrol = []}
			for k: String in ["role", "seat", "stats"]:
				if p.has(k):
					o[k] = p[k]
			for q: Variant in (p.get("patrol", []) as Array):
				if q is Array and (q as Array).size() >= 3:
					o.patrol.append(Vector3i(int(q[0]), int(q[1]), int(q[2])))
				elif q is Array and (q as Array).size() >= 2:
					o.patrol.append(Vector2i(int(q[0]), int(q[1])))
			z.crew.append(o)
			return EdObj.ref("crew", o.id)
	return {error = "unknown kind '%s' (door, window, stairs, console, entry, exit, crew)" % kind}


## A duct mouth's opening direction: [x, y], or "auto" to infer it again.
func set_mouth(layer: int, cell: Vector2i, dir: Variant) -> Dictionary:
	var z := doc.zone()
	var key := "%d,%d,%d" % [layer, cell.x, cell.y]
	edit("Agent 管道口朝向", {structure = true}, func() -> void:
		var m: Dictionary = z.get("mouths", {})
		if dir is Array and (dir as Array).size() >= 2:
			m[key] = Vector2i(int(dir[0]), int(dir[1]))
		else:
			m.erase(key)
		z.mouths = m)
	return {mouths = AgentApi.js(z.get("mouths", {}))}


## Throws items of one type around a point (default: what the user is looking at, see focus_point).
func scatter(type: String, around: Variant, count := 4, radius := 1.5, spin := true, p := {}) -> Dictionary:
	var center := vec3(around)
	var out := {}                 # lambdas assign captured locals by value: hand the result back in a dict
	edit("Agent 散布 %s" % type, {items_all = true}, func() -> void:
		out.made = ed.ops.scatter_into(type, center, ed.preview.cur_layer, count, radius, spin, p))
	var made: Array = out.get("made", [])
	if made.is_empty():
		return {error = "nothing could be placed around %s (is it on the deck?)" % center}
	return {placed = made.size(), ids = made.map(func(r: Dictionary) -> String: return r.id)}


# ------------------------------------------------------------------ view context

## What the user is looking at: camera pose, the point the view centre hits (focus_point), the
## selection, the zone and (optionally) a screenshot. This is the first thing an agent should read
## when the user says "here" / "this room".
func context(p := {}) -> Dictionary:
	var z := doc.zone()
	var ctr := Vector2(ed.vp.get_visible_rect().size) * 0.5
	var focus := focus_point()
	var d := {
		zone = {id = doc.ids[doc.zi], name = z.get("name", ""), layer = ed.preview.cur_layer,
			layers = (z.layers as Array).size()},
		view = ed.view_mode, render = ed.render[ed.view_mode], cut = ed.preview.cut, brightness = ed.preview.brightness,
		tool = ed.tool.id,
		camera = {eye = js(ed.rig.eye), yaw = ed.rig.yaw, pitch = ed.rig.pitch,
			forward = js(ed.rig.forward())} if ed.view_mode == "3d" else {target = js(ed.rig.target), ortho = ed.rig.ortho_size},
		focus = focus,
		selection = ed.selection.map(func(r: Dictionary) -> Dictionary:
			var o := describe(r)
			o.data = js(doc.get_obj(r))
			return o),
	}
	if p.get("shot", true):
		var shot := await screenshot({inline = true, max_width = int(p.get("max_width", 1024)), ui = false, settle = int(p.get("settle", 6))})
		d.shot = {path = shot.path, width = shot.width, height = shot.height, png_base64 = shot.get("png_base64", "")}
	return d


## The world point under the middle of the view: what the user is pointing at. On the floor (or on
## an object) in 3D, the centre cell in 2D. {pos, ref, label, room} or {pos} when it is empty space.
func focus_point() -> Dictionary:
	var ctr := Vector2(ed.vp.get_visible_rect().size) * 0.5
	if ed.view_mode == "2d":
		var g := ed.preview.grid
		var c := g.cell_of(ed.rig.target)
		var pos := g.center(ed.preview.cur_layer, c)
		return {pos = js(pos), cell = [c.x, c.y], room = EdObj.space_name(doc.zone(), ed.preview.cur_layer, c)}
	var hit: Dictionary = ed.picker.pick(ctr)
	if hit.is_empty():
		return {pos = js(ed.rig.view_center_on_deck()), room = ""}
	var ref: Dictionary = hit.get("ref", {})
	var at: Vector3 = hit.get("point", ed.rig.view_center_on_deck())
	var out := {pos = js(at), room = EdObj.space_name(doc.zone(), ed.preview.cur_layer, ed.preview.grid.cell_of(at))}
	if not ref.is_empty() and ref.k != "cell":
		out.ref = ref
		out.label = EdObj.label(doc, ref)
	return out


# ------------------------------------------------------------------ queries

## Objects of the open zone. Filter keys: kind, type, layer, room ("layer:letter"), near [x,y,z]
## with radius, text (in the label), limit.
func find(f := {}) -> Array:
	var kinds: Array = [f.kind] if f.has("kind") else ["item", "crew", "door", "window", "stairs", "room", "console", "entry", "exit", "spawn"]
	var near: Variant = vec3(f.near) if f.has("near") else null
	var radius := float(f.get("radius", 3.0))
	var out2 := []
	for k: String in kinds:
		var refs := []
		match k:
			"room":
				for key: String in doc.zone().get("rooms", {}):
					refs.append(EdObj.ref("room", key))
			"console", "entry", "exit", "spawn":
				if doc.zone().get(k) is Dictionary:
					refs.append(EdObj.ref(k, k))
			_:
				for o: Dictionary in doc.list_for(k):
					refs.append(EdObj.ref(k, o.id))
		for r: Dictionary in refs:
			var o := doc.get_obj(r)
			if f.has("type") and String(o.get("type", o.get("model", ""))) != String(f.type):
				continue
			if f.has("layer") and EdObj.layer_of(doc, r) != int(f.layer):
				continue
			if f.has("room") and r.k == "item":
				var c := ed.preview.grid.cell_of(o.pos)
				if "%d:%s" % [int(o.get("layer", 0)), ed.preview.grid.ch(int(o.get("layer", 0)), c)] != String(f.room):
					continue
			if near != null and r.k != "room" and EdObj.xform(doc, r).origin.distance_to(near) > radius:
				continue
			if f.has("text") and not EdObj.label(doc, r).contains(String(f.text)):
				continue
			out2.append(describe(r))
			if out2.size() >= int(f.get("limit", 200)):
				return out2
	return out2


## The full stored data of an object, plus its label and world position.
func get_full(target: Variant) -> Dictionary:
	var r := ref_of(target)
	var o := doc.get_obj(r)
	if o.is_empty() and r.k != "cell":
		return {}
	var d := describe(r)
	d.data = js(o)
	if r.k == "item":
		d.params = js(ItemTypes.params_of(o))
	return d


func status() -> Dictionary:
	var z := doc.zone()
	var ne := ed.issues.filter(func(i: Dictionary) -> bool: return i.sev == "err").size()
	return {
		zone = doc.ids[doc.zi], zone_name = z.get("name", ""), zones = doc.ids,
		campaign = ZoneDefs.campaign.map(func(i: int) -> String: return ZoneDefs.id_of(i)),
		layer = ed.preview.cur_layer, layers = (z.layers as Array).map(func(l: Dictionary) -> Dictionary: return {y = l.y, h = l.get("h", 0.0)}),
		view = ed.view_mode, render = ed.render[ed.view_mode], cut = ed.preview.cut, brightness = ed.preview.brightness,
		camera = {eye = js(ed.rig.eye), yaw = ed.rig.yaw, pitch = ed.rig.pitch, speed = ed.rig.speed} if ed.view_mode == "3d" else {target = js(ed.rig.target), ortho = ed.rig.ortho_size},
		tool = ed.tool.id, selection = ed.selection.map(func(r: Dictionary) -> Dictionary: return {ref = r, label = EdObj.label(doc, r)}),
		counts = {items = (z.items as Array).size(), crew = (z.crew as Array).size(), rooms = (z.rooms as Dictionary).size(), doors = (z.doors as Array).size()},
		unsaved = doc.dirty.keys().map(func(i: int) -> String: return doc.ids[i]),
		issues = {errors = ne, warnings = ed.issues.size() - ne},
		history = doc.undo_stack.slice(maxi(0, doc.undo_stack.size() - 8)).map(func(u: Dictionary) -> String: return u.label),
		fps = Engine.get_frames_per_second(),
	}


func issues() -> Array:
	ed._validate()
	return ed.issues.map(func(i: Dictionary) -> Dictionary: return {sev = i.sev, msg = i.msg, at = js(i.at), layer = i.get("layer", 0), ref = i.get("ref", {})})


# ------------------------------------------------------------------ view

## Camera and view: eye [x,y,z], yaw, pitch (degrees), focus (ref: frame it), view "3d" / "2d",
## render "game" / "edit", brightness (1..5), layer, cut "full" / "half" / "low", target / ortho (2D).
func camera(o: Dictionary) -> void:
	if o.has("view"):
		ed.set_view_mode(String(o.view))
		if String(o.view) == "2d" and not o.has("target"):
			# look at the whole zone, not wherever the old camera was
			var bb := _zone_bounds()
			ed.rig.target = Vector3(bb.get_center().x, ed.preview.grid.layer_y(ed.preview.cur_layer), bb.get_center().z)
			if not o.has("ortho"):
				ed.rig.ortho_size = clampf(maxf(bb.size.x, bb.size.z) * 0.75, 8.0, 160.0)
	if o.has("layer"):
		ed.set_layer(int(o.layer))
	if o.has("render"):
		ed.set_game_light(String(o.render) == "game")
	if o.has("cut"):
		ed.set_cut(String(o.cut))
	if o.has("brightness"):
		ed.preview.set_brightness(float(o.brightness))
	if o.has("eye"):
		ed.rig.eye = vec3(o.eye)
	if o.has("yaw"):
		ed.rig.yaw = float(o.yaw)
	if o.has("pitch"):
		ed.rig.pitch = float(o.pitch)
	if o.has("target"):
		ed.rig.target = vec3(o.target)
	if o.has("ortho"):
		ed.rig.ortho_size = float(o.ortho)
	ed.rig.set_mode(ed.view_mode)
	if o.has("focus"):
		var refs: Array = o.focus if o.focus is Array else [o.focus]
		ed.select(refs.map(func(t: Variant) -> Dictionary: return ref_of(t)))
		ed.focus_selection()
	ed.redraw()


## The open zone's footprint on the current deck (for framing).
func _zone_bounds() -> AABB:
	var z := doc.zone()
	var rows := 0
	for ly: Dictionary in z.layers:
		rows = maxi(rows, (ly.map as Array).size())
	var y := ed.preview.grid.layer_y(ed.preview.cur_layer)
	return AABB(Vector3(ZoneDefs.X0, y, ZoneDefs.Z0 + int(z.row0) * ZoneDefs.S), Vector3(32, 3, rows * ZoneDefs.S))


## Renders and saves a picture. o: camera keys (see camera()), settle (frames, default 8),
## ui (whole window instead of the 3D view), max_width, path, inline (also return base64 PNG).
func screenshot(o := {}) -> Dictionary:
	if _dirty:
		ed.preview.rebuild_all()
		_dirty = false
	camera(o)
	for i in int(o.get("settle", 8)):
		await ed.get_tree().process_frame
	var img: Image = (ed.get_viewport() if o.get("ui", false) else ed.vp).get_texture().get_image()
	var mw := int(o.get("max_width", 0))
	if mw > 0 and img.get_width() > mw:
		img.resize(mw, int(img.get_height() * float(mw) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	var path := String(o.get("path", ""))
	if path == "":
		_shot_n += 1
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/agent_shots"))
		path = ProjectSettings.globalize_path("res://.godot/agent_shots/shot_%03d.png" % _shot_n)
	elif path.begins_with("res://") or path.begins_with("user://"):
		path = ProjectSettings.globalize_path(path)
	img.save_png(path)
	var res := {path = path, width = img.get_width(), height = img.get_height()}
	if o.get("inline", false):
		res.png_base64 = Marshalls.raw_to_base64(img.save_png_to_buffer())
	return res


## Writes a line into the exec result.
func log(v: Variant) -> void:
	out.append(str(v))


## Rebuilds the preview now (inside an exec step it otherwise waits for the end).
func refresh() -> void:
	ed.preview.rebuild_all()
	_dirty = false
	ed.redraw()
