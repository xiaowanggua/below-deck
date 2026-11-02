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
			_:
				o[k] = v


func delete(targets: Array) -> void:
	var refs := targets.map(func(t: Variant) -> Dictionary: return ref_of(t))
	edit("Agent 删除 %d 个" % refs.size(), {all = true}, func() -> void: ed.ops.delete(refs))


## Paints deck cells: brush is a grid character (C X K . O v @ #) or "room" (+ room_type; a new
## room unless the first cell is already in one). Returns the room key for room brushes.
func paint(layer: int, cells: Array, brush: String, room_type := "store") -> String:
	var cs := cells.map(func(c: Variant) -> Vector2i: return c if c is Vector2i else Vector2i(int(c[0]), int(c[1])))
	var made := {}
	edit("Agent 画格子", {structure = true}, func() -> void:
		var t := brush
		if brush == "room":
			var m: Array = doc.zone().layers[layer].map
			var first: Vector2i = cs[0]
			var start := (m[first.y] as String)[first.x]
			t = start if ShipLayout.is_room(start) else ed.ops.free_letter(layer)
			made.key = "%d:%s" % [layer, t]
			if not doc.zone().rooms.has(made.key):
				doc.zone().rooms[made.key] = {type = room_type}
		ed.ops.fill_cells(layer, cs, t)
		ed.ops.cleanup_rooms())
	return String(made.get("key", ""))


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
