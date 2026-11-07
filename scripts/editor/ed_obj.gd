class_name EdObj
extends RefCounted
## Where every kind of editable object sits and how big it is. A ref is {k = kind, id = ...}:
## item, crew, door, window, stairs, console, entry, spawn, exit (single objects use id = kind),
## room (id "layer:letter") and cell (id "layer,c,r").

const S := ZoneDefs.S
const T := ZoneDefs.T
const KIND_NAMES := {item = "物件", crew = "船员", door = "门", window = "窗", stairs = "楼梯", console = "控制台",
	entry = "区域入口", spawn = "出生点", exit = "出口", room = "房间", cell = "格子"}
const DOOR_STYLES := {plain = "普通门", watertight = "水密门", frame = "门框", planks = "木板墙（可打破）"}
## Chinese labels for the crew models and animations the game ships with; any other model file in
## assets/characters/crew_*.glb or animation in the library shows up under its own name.
const MODEL_NAMES := {deckhand = "水手", engineer = "轮机员", bosun = "水手长", officer = "大副", sailor_f = "女水手", cook = "厨师"}
const ANIM_NAMES := {Idle_Loop = "站立", Interact = "操作设备", Idle_FoldArms_Loop = "抱臂", Idle_TalkingPhone_Loop = "打电话",
	Fixing_Kneeling = "跪地维修", Idle_Rail_Loop = "倚栏杆", Sitting_Idle_Loop = "坐着", Sitting_Talking_Loop = "坐着聊天"}

static var _models := {}
static var _anims := {}


## id -> label for every crew model the project has (from the glb files).
static func crew_models() -> Dictionary:
	if _models.is_empty():
		for f in DirAccess.get_files_at("res://assets/characters"):
			if f.begins_with("crew_") and f.ends_with(".glb"):
				var id := f.get_basename().trim_prefix("crew_")
				_models[id] = MODEL_NAMES.get(id, id)
		for id in MODEL_NAMES:
			if not _models.has(id):
				_models[id] = MODEL_NAMES[id]
	return _models


## id -> label for every animation in the crew library (loaded once, cached).
static func crew_anims() -> Dictionary:
	if _anims.is_empty():
		var lib := CrewBody.library()
		for a: StringName in lib.get_animation_list():
			_anims[String(a)] = ANIM_NAMES.get(String(a), String(a))
	return _anims


static func ref(k: String, id: String) -> Dictionary:
	return {k = k, id = id}


static func same(a: Dictionary, b: Dictionary) -> bool:
	return a.get("k", "") == b.get("k", "") and a.get("id", "") == b.get("id", "")


static func _yaw_of(d: Vector2i) -> float:
	return rad_to_deg(atan2(float(d.x), float(d.y)))


## World transform of the object (origin on its floor, -Z/+Z as the builder uses them).
static func xform(doc: MapDoc, r: Dictionary) -> Transform3D:
	var z := doc.zone()
	var o := doc.get_obj(r)
	match r.k:
		"item":
			if o.is_empty():
				return Transform3D()
			return Transform3D(Basis(Vector3.UP, deg_to_rad(float(o.get("yaw", 0.0)))), o.pos)
		"crew":
			if o.is_empty():
				return Transform3D()
			var p := ZoneDefs.cell_center(z, o.l, o.c) + Vector3(o.off.x, 0, o.off.y)
			return Transform3D(Basis(Vector3.UP, deg_to_rad(o.yaw)), p)
		"spawn":
			if o.is_empty():
				return Transform3D()
			return Transform3D(Basis(Vector3.UP, deg_to_rad(o.yaw)), ZoneDefs.cell_center(z, o.l, o.cell) + Vector3(o.off.x, 0, o.off.y))
		"exit":
			if o.is_empty():
				return Transform3D()
			return Transform3D(Basis(), ZoneDefs.cell_center(z, o.l, o.cell))
		"door", "window", "entry":
			if o.is_empty():
				return Transform3D()
			var d: Vector2i = o.dir
			var p2 := ZoneDefs.cell_center(z, o.l, o.cell) + Vector3(d.x, 0, d.y) * S * 0.5
			return Transform3D(Basis(Vector3.UP, deg_to_rad(_yaw_of(d))), p2)
		"console":
			if o.is_empty():
				return Transform3D()
			var d2: Vector2i = o.dir
			var d3 := Vector3(d2.x, 0, d2.y)
			var p3 := ZoneDefs.cell_center(z, o.l, o.cell) + d3 * (S * 0.5 - T * 0.5 - 0.35)
			return Transform3D(Basis(Vector3.UP, deg_to_rad(_yaw_of(-d2))), p3)
		"stairs":
			if o.is_empty():
				return Transform3D()
			var d4: Vector2i = o.dir
			var p4 := ZoneDefs.cell_center(z, o.l, o.cell) - Vector3(d4.x, 0, d4.y) * S * 0.5
			return Transform3D(Basis(Vector3.UP, deg_to_rad(_yaw_of(d4))), p4)
		"room":
			var bb := room_bounds(doc, r.id)
			return Transform3D(Basis(), Vector3(bb.get_center().x, bb.position.y, bb.get_center().z))
		"cell":
			var parts: PackedStringArray = (r.id as String).split(",")
			return Transform3D(Basis(), ZoneDefs.cell_center(z, int(parts[0]), Vector2i(int(parts[1]), int(parts[2]))))
	return Transform3D()


## Local bounds in the object's own frame.
static func local_box(doc: MapDoc, r: Dictionary, node_box := AABB()) -> AABB:
	var o := doc.get_obj(r)
	match r.k:
		"item":
			var t := ItemTypes.get_type(o.get("type", ""))
			if t:
				var bb := t.local_box(ItemTypes.params_of(o))
				if bb.size != Vector3.ZERO:
					return bb
			if node_box.size != Vector3.ZERO:
				return node_box
			return AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.5, 0.5))
		"crew":
			return AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.8, 0.6))
		"spawn":
			return AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 0.4, 0.6))
		"exit":
			return AABB(Vector3(-0.8, 0, -0.8), Vector3(1.6, 0.2, 1.6))
		"door":
			var w := float(o.get("w", 1.0))
			return AABB(Vector3(-w * 0.5 - 0.1, 0, -0.25), Vector3(w + 0.2, 2.2, 0.5))
		"entry":
			return AABB(Vector3(-0.7, 0, -0.3), Vector3(1.4, 2.4, 0.6))
		"window":
			if o.get("kind", "rect") == "porthole":
				return AABB(Vector3(-0.3, 1.2, -0.25), Vector3(0.6, 0.6, 0.5))
			return AABB(Vector3(-0.7, 1.05, -0.25), Vector3(1.4, 0.9, 0.5))
		"console":
			return AABB(Vector3(-0.72, 0, -0.32), Vector3(1.44, 1.95, 0.64))
		"stairs":
			var z := doc.zone()
			var l: int = o.get("l", 0)
			var rise := 3.0
			if l + 1 < (z.layers as Array).size():
				rise = float(z.layers[l + 1].y) - float(z.layers[l].y)
			var w2 := float(o.get("w", 1.2))
			return AABB(Vector3(-w2 * 0.5 - 0.1, 0, 0), Vector3(w2 + 0.2, rise + 1.0, int(o.get("len", 3)) * S))
		"room":
			var bb := room_bounds(doc, r.id)
			return AABB(Vector3(-bb.size.x * 0.5, 0, -bb.size.z * 0.5), bb.size)
		"cell":
			return AABB(Vector3(-S * 0.5, 0, -S * 0.5), Vector3(S, 0.1, S))
	return AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.5, 0.5))


static func layer_of(doc: MapDoc, r: Dictionary) -> int:
	var o := doc.get_obj(r)
	match r.k:
		"item": return int(o.get("layer", 0))
		"room", "cell": return int((r.id as String).get_slice(":" if r.k == "room" else ",", 0))
	return int(o.get("l", 0))


## World bounds of a room's cells (inside the walls), from floor to its ceiling.
static func room_bounds(doc: MapDoc, key: String) -> AABB:
	var z := doc.zone()
	var l := int(key.get_slice(":", 0))
	var t := key.get_slice(":", 1)
	if l >= (z.layers as Array).size():
		return AABB()
	var m: Array = z.layers[l].map
	var mn := Vector2i(999, 999)
	var mx := Vector2i(-1, -1)
	for j in m.size():
		var row: String = m[j]
		for i in row.length():
			if row[i] == t:
				mn = Vector2i(mini(mn.x, i), mini(mn.y, j))
				mx = Vector2i(maxi(mx.x, i), maxi(mx.y, j))
	if mx.x < 0:
		return AABB()
	var y: float = z.layers[l].y
	var h := 2.8
	if l + 1 < (z.layers as Array).size():
		h = float(z.layers[l + 1].y) - y - 0.36
	elif float(z.layers[l].get("h", 0.0)) > 0.0:
		h = float(z.layers[l].h)
	var x0 := ZoneDefs.X0 + mn.x * S + T * 0.5
	var z0 := ZoneDefs.Z0 + (int(z.row0) + mn.y) * S + T * 0.5
	return AABB(Vector3(x0, y, z0), Vector3((mx.x - mn.x + 1) * S - T, h, (mx.y - mn.y + 1) * S - T))


static func room_cells(doc: MapDoc, key: String) -> Array:
	var z := doc.zone()
	var l := int(key.get_slice(":", 0))
	var t := key.get_slice(":", 1)
	var out := []
	if l >= (z.layers as Array).size():
		return out
	var m: Array = z.layers[l].map
	for j in m.size():
		var row: String = m[j]
		for i in row.length():
			if row[i] == t:
				out.append(Vector2i(i, j))
	return out


## "水密门（锁着）" and the like, from the door's style and state.
static func door_label(o: Dictionary) -> String:
	var base: String = DOOR_STYLES.get(String(o.get("style", "plain")), "门")
	match String(o.get("state", "")):
		"locked": return base + "（锁着）"
		"open": return base + "（开着）"
		"ajar": return base + "（半开）"
	return base


static func label(doc: MapDoc, r: Dictionary) -> String:
	var o := doc.get_obj(r)
	match r.k:
		"item":
			var t := ItemTypes.get_type(o.get("type", ""))
			if t == null:
				return "未知物件 %s" % o.get("type", "")
			if o.get("type", "") == "model":
				return "%s · %s" % [t.name, ItemTypes.params_of(o).get("model", "")]
			return t.name
		"crew": return "%s · %s" % [MODEL_NAMES.get(o.get("model", ""), o.get("model", "")), ANIM_NAMES.get(o.get("anim", ""), o.get("anim", ""))]
		"door": return door_label(o)
		"window": return "舷窗" if o.get("kind", "") == "porthole" else "窗"
		"stairs": return "楼梯 · %d 格" % int(o.get("len", 3))
		"room":
			var rt := RoomTypes.get_type(o.get("type", ""))
			return "%s %s" % [rt.name, (r.id as String).get_slice(":", 1)]
		"cell":
			var parts: PackedStringArray = (r.id as String).split(",")
			return "%s (%s, %s)" % [space_name(doc.zone(), int(parts[0]), Vector2i(int(parts[1]), int(parts[2]))), parts[1], int(parts[2]) + int(doc.zone().row0)]
	return KIND_NAMES.get(r.k, r.k)


const SPACE_NAMES := {"C": "走廊", "X": "大厅", "K": "大空间", ".": "格栅步道", "O": "挑空", "v": "爬行管道", "@": "管道口", "#": "实心"}


static func space_name(z: Dictionary, l: int, c: Vector2i) -> String:
	if l >= (z.layers as Array).size():
		return ""
	var m: Array = z.layers[l].map
	if c.y < 0 or c.y >= m.size() or c.x < 0 or c.x >= (m[c.y] as String).length():
		return "船外"
	var t: String = (m[c.y] as String)[c.x]
	if ShipLayout.is_room(t):
		var r: Dictionary = (z.rooms as Dictionary).get("%d:%s" % [l, t], {})
		return RoomTypes.get_type(r.get("type", "")).name
	return SPACE_NAMES.get(t, t)
