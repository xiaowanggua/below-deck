@tool
class_name MapIO
extends RefCounted
## Reading and writing map files. On disk a zone is plain JSON (cells as [x, y], positions as
## [x, y, z]); in memory the same dictionary uses Vector2i / Vector3 so the builders and the
## editor can work with it directly. stringify() keeps the files diff-friendly: one grid row,
## one item, one crew member per line.

const FORMAT := 1


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(txt)
	if data == null:
		push_error("map: cannot parse %s" % path)
		return {}
	return data


static func save_json(path: String, data: Variant) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(stringify(data) + "\n")
	f.close()
	return OK


# ------------------------------------------------------------------ zone <-> runtime

static func v2i(a: Variant) -> Vector2i:
	if a is Vector2i:
		return a
	return Vector2i(int(a[0]), int(a[1])) if a is Array and (a as Array).size() >= 2 else Vector2i.ZERO


static func v2(a: Variant) -> Vector2:
	if a is Vector2:
		return a
	return Vector2(float(a[0]), float(a[1])) if a is Array and (a as Array).size() >= 2 else Vector2.ZERO


static func v3(a: Variant) -> Vector3:
	if a is Vector3:
		return a
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() >= 3 else Vector3.ZERO


static func _fixture(d: Variant, keys := []) -> Variant:
	if not d is Dictionary:
		return null
	var o: Dictionary = (d as Dictionary).duplicate(true)
	o.l = int(o.get("l", 0))
	if o.has("cell"):
		o.cell = v2i(o.cell)
	if o.has("dir"):
		o.dir = v2i(o.dir)
	for k in keys:
		if o.has(k):
			o[k] = int(o[k])
	return o


static func zone_from_json(d: Dictionary) -> Dictionary:
	var z := {
		id = d.get("id", ""), name = d.get("name", ""), row0 = int(d.get("row0", 0)), style = d.get("style", "upper"),
		flags = d.get("flags", {}).duplicate(true), layers = [], rooms = {}, mouths = {},
		doors = [], windows = [], stairs = [], crew = [], items = [],
		console = _fixture(d.get("console")), entry = _fixture(d.get("entry")), exit = _fixture(d.get("exit")),
		tips = d.get("tips", {}), tips_touch = d.get("tips_touch", {}),
		event_tips = d.get("event_tips", {}), event_tips_touch = d.get("event_tips_touch", {}),
	}
	for ly: Dictionary in d.get("layers", []):
		var rows: Array = []
		for r in ly.get("rows", []):
			rows.append(String(r))
		z.layers.append({y = float(ly.get("y", 0.0)), h = float(ly.get("h", 0.0)), map = rows})
	for k: String in d.get("rooms", {}):
		z.rooms[k] = (d.rooms[k] as Dictionary).duplicate(true)
	for k: String in d.get("mouths", {}):
		z.mouths[k] = v2i(d.mouths[k])
	for o in d.get("doors", []):
		var dd: Dictionary = _fixture(o)
		dd.w = float(dd.get("w", 1.0))
		_door_from_kind(dd)
		z.doors.append(dd)
	for o in d.get("windows", []):
		z.windows.append(_fixture(o))
	for o in d.get("stairs", []):
		var st: Dictionary = _fixture(o, ["len"])
		st.w = float(st.get("w", 1.2))
		z.stairs.append(st)
	var sp: Variant = d.get("spawn")
	if sp is Dictionary:
		z.spawn = {l = int(sp.get("l", 0)), cell = v2i(sp.cell), yaw = float(sp.get("yaw", 0.0)), off = v2(sp.get("off", [0, 0]))}
	for c: Dictionary in d.get("crew", []):
		var cr := c.duplicate(true)
		cr.l = int(cr.get("l", 0))
		cr.c = v2i(cr.c)
		cr.off = v2(cr.get("off", [0, 0]))
		cr.yaw = float(cr.get("yaw", 0.0))
		var pts: Array = []
		for q: Array in cr.get("patrol", []):
			pts.append(Vector3i(int(q[0]), int(q[1]), int(q[2])) if q.size() > 2 else Vector2i(int(q[0]), int(q[1])))
		cr.patrol = pts
		# the old tutorial-only `gate` flag is a role now
		if not cr.has("role") and bool(cr.get("gate", false)):
			cr.role = "gate"
		cr.erase("gate")
		cr.role = String(cr.get("role", ""))
		if cr.role == "":
			cr.erase("role")
		if not (cr.get("stats", {}) as Dictionary) is Dictionary or (cr.get("stats", {}) as Dictionary).is_empty():
			cr.erase("stats")
		z.crew.append(cr)
	for it: Dictionary in d.get("items", []):
		var o := it.duplicate(true)
		o.pos = v3(o.get("pos", [0, 0, 0]))
		o.yaw = float(o.get("yaw", 0.0))
		o.layer = int(o.get("layer", 0))
		o.seed = int(o.get("seed", 1))
		if not o.has("p"):
			o.p = {}
		z.items.append(o)
	return z


## Door files used to carry a `kind` that mixed look, behaviour and initial state (hatch needs the
## host's hands, exit is locked, hatch_open starts open, frame has no leaf). Those are separate
## fields now; a kind still in an old file is folded in when it is loaded.
static func _door_from_kind(d: Dictionary) -> void:
	var kind := String(d.get("kind", ""))
	if kind == "":
		d.erase("kind")
		return
	if not d.has("style"):
		d.style = "frame" if kind == "frame" else "watertight"
	match kind:
		"hatch_open":
			d.state = "open"
		"hatch":
			d.needs_hands = true
			if not d.has("state"):
				d.state = "closed"
		"exit":
			d.state = "locked"
			d.lamp = "dying"
	d.erase("kind")


static func _cell(v: Vector2i) -> Array:
	return [v.x, v.y]


static func _vec(v: Vector3, digits := 1000.0) -> Array:
	return [roundf(v.x * digits) / digits, roundf(v.y * digits) / digits, roundf(v.z * digits) / digits]


static func _fix_out(o: Variant) -> Variant:
	if not o is Dictionary:
		return null
	var d: Dictionary = {}
	for k in o:
		var v: Variant = o[k]
		if v is Vector2i:
			d[k] = _cell(v)
		else:
			d[k] = v
	return d


static func zone_to_json(z: Dictionary) -> Dictionary:
	var d := {format = FORMAT, id = z.id, name = z.get("name", z.id), row0 = z.get("row0", 0), style = z.get("style", "upper")}
	if not (z.get("flags", {}) as Dictionary).is_empty():
		d.flags = z.flags
	d.layers = []
	for ly: Dictionary in z.layers:
		var o := {y = ly.y}
		if float(ly.get("h", 0.0)) > 0.0:
			o.h = ly.h
		o.rows = ly.map
		d.layers.append(o)
	d.rooms = z.get("rooms", {})
	if not (z.get("mouths", {}) as Dictionary).is_empty():
		var m := {}
		for k in z.mouths:
			m[k] = _cell(z.mouths[k])
		d.mouths = m
	for key in ["doors", "windows", "stairs"]:
		var arr := []
		for o in z.get(key, []):
			arr.append(_fix_out(o))
		d[key] = arr
	for key in ["console", "entry", "exit"]:
		if z.get(key) != null:
			d[key] = _fix_out(z[key])
	if z.has("spawn"):
		var sp: Dictionary = z.spawn
		d.spawn = {l = sp.l, cell = _cell(sp.cell), yaw = sp.yaw}
		if (sp.off as Vector2) != Vector2.ZERO:
			d.spawn.off = [snappedf(sp.off.x, 0.01), snappedf(sp.off.y, 0.01)]
	var crew := []
	for c: Dictionary in z.get("crew", []):
		var o := {}
		for k in c:
			var v: Variant = c[k]
			match k:
				"c": o.c = _cell(v)
				"off":
					if (v as Vector2) != Vector2.ZERO:
						o.off = [snappedf(v.x, 0.01), snappedf(v.y, 0.01)]
				"patrol":
					if not (v as Array).is_empty():
						var pts := []
						for q in v:
							pts.append([q.x, q.y, q.z] if q is Vector3i else [q.x, q.y])
						o.patrol = pts
				"gate":
					pass                      # replaced by role
				"role":
					if String(v) != "":
						o[k] = v
				"stats":
					if v is Dictionary and not (v as Dictionary).is_empty():
						o[k] = v
				"seat":
					if v:
						o[k] = v
				_: o[k] = v
		crew.append(o)
	d.crew = crew
	var items := []
	for it: Dictionary in z.get("items", []):
		var o := {id = it.id, type = it.type, layer = it.get("layer", 0), pos = _vec(it.pos), yaw = snappedf(float(it.get("yaw", 0.0)), 0.01), seed = it.get("seed", 1)}
		for k in it:
			if not o.has(k) and k != "p":
				o[k] = it[k]
		if not (it.get("p", {}) as Dictionary).is_empty():
			o.p = _round_deep(it.p)
		items.append(o)
	d.items = items
	for key in ["tips", "tips_touch", "event_tips", "event_tips_touch"]:
		if not (z.get(key, {}) as Dictionary).is_empty():
			d[key] = z[key]
	return d


static func _round_deep(v: Variant) -> Variant:
	if v is float:
		return roundf(v * 1000.0) / 1000.0
	if v is Array:
		var a := []
		for e in v:
			a.append(_round_deep(e))
		return a
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _round_deep(v[k])
		return o
	return v


# ------------------------------------------------------------------ pretty printing

## JSON with small values on one line and long ones broken up; key order is kept.
static func stringify(v: Variant, indent := "") -> String:
	var flat := _flat(v)
	var limit := 160
	if v is Dictionary and ((v as Dictionary).has("id") or (v as Dictionary).has("type")):
		limit = 480                     # items, crew and fixtures: one per line
	if flat.length() + indent.length() <= limit and not _is_rows(v):
		return flat
	var inner := indent + "\t"
	if v is Dictionary:
		var parts := []
		for k in v:
			parts.append(inner + JSON.stringify(String(k)) + ": " + stringify(v[k], inner))
		return "{\n" + ",\n".join(parts) + "\n" + indent + "}"
	if v is Array:
		var parts2 := []
		for e in v:
			parts2.append(inner + stringify(e, inner))
		return "[\n" + ",\n".join(parts2) + "\n" + indent + "]"
	return flat


## A list of grid rows always goes one per line.
static func _is_rows(v: Variant) -> bool:
	return v is Array and (v as Array).size() > 1 and (v as Array)[0] is String and ((v as Array)[0] as String).length() >= 8


static func _flat(v: Variant) -> String:
	if v is Dictionary:
		var parts := []
		for k in v:
			parts.append(JSON.stringify(String(k)) + ": " + _flat(v[k]))
		return "{" + ", ".join(parts) + "}"
	if v is Array:
		var parts2 := []
		for e in v:
			parts2.append(_flat(e))
		return "[" + ", ".join(parts2) + "]"
	if v is float:
		var f: float = v
		if is_equal_approx(f, roundf(f)) and absf(f) < 1e9:
			return str(int(roundf(f)))
		return str(snappedf(f, 0.0001))
	if v == null:
		return "null"
	return JSON.stringify(v)
