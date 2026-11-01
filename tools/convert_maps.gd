extends Node
## One-off conversion of the old hand-written maps (tools/legacy/zones_v0.gd plus the room dressing,
## corridor services and big-space code) into map files under res://maps.
## godot --headless --path . res://tools/convert_maps.tscn

const NAMES := {hold = "货舱", engine = "机舱", accommodation = "生活区", bridge = "驾驶台", training = "训练甲板"}
const FLAGS := {hold = {open_floor = "plates_dark", open_wall = "wall_hold", deck_roof = true}}
const NO_PORTHOLE := ["washroom", "coldstore", "provisions", "store", "gym"]
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _ready() -> void:
	var zones: Array = []
	var ids: Array[String] = []
	for zi in LegacyZones.ZONES.size():
		var z := _structure(zi)
		zones.append(z)
		ids.append(z.id)
	ZoneDefs._zones = zones
	ZoneDefs._ids = ids
	ZoneDefs.campaign = [0, 1]
	ZoneDefs.tutorial = LegacyZones.TUTORIAL
	ZoneDefs.superstructure_row = int(LegacyZones.ZONES[2].row0)
	var sb := ShipBuilder.new()
	sb.build_in_editor = false
	add_child(sb)
	sb.begin()
	for zi in zones.size():
		var z: Dictionary = zones[zi]
		var lay := ShipLayout.new(sb, zi, z)
		lay.prepare()
		_portholes(lay, z)
		z.items = _items(lay, z, zi)
		var err := MapIO.save_json("res://maps/zones/%s.json" % z.id, MapIO.zone_to_json(z))
		print("%s: %d rooms, %d doors, %d windows, %d crew, %d items -> %s" % [z.id, z.rooms.size(), z.doors.size(), z.windows.size(), z.crew.size(), z.items.size(), error_string(err)])
	MapIO.save_json("res://maps/ship.json", {format = MapIO.FORMAT, zones = ids, campaign = ["hold", "engine"], tutorial = "training",
		superstructure_row = ZoneDefs.superstructure_row, grid = {cell = ZoneDefs.S, x0 = ZoneDefs.X0, z0 = ZoneDefs.Z0, wall = ZoneDefs.T}})
	get_tree().quit()


## Grid, rooms, doors (the old automatic choice made explicit), stairs, fixtures, crew and tips.
func _structure(zi: int) -> Dictionary:
	var L: Dictionary = LegacyZones.ZONES[zi]
	var id: String = L.name
	var z := {id = id, name = NAMES.get(id, id), row0 = int(L.row0),
		style = "lower" if zi < 2 or L.get("style", "") == "lower" else "upper",
		flags = FLAGS.get(id, {}).duplicate(), layers = [], rooms = {}, mouths = {}, doors = [], windows = [], stairs = [], crew = [], items = [],
		console = null, entry = null, exit = null, tips = L.get("tips", {}), tips_touch = L.get("tips_touch", {}),
		event_tips = L.get("event_tips", {}), event_tips_touch = L.get("event_tips_touch", {})}
	for ly: Dictionary in L.layers:
		z.layers.append({y = float(ly.y), h = float(ly.get("h", 0.0)), map = (ly.map as Array).duplicate()})
	var layer_rooms: Dictionary = L.get("layer_rooms", {})
	for l in z.layers.size():
		for row: String in z.layers[l].map:
			for t in row:
				if ShipLayout.is_room(t) and not z.rooms.has("%d:%s" % [l, t]):
					var tp: String = (L.rooms as Dictionary).get(t, "store")
					if layer_rooms.has(l) and (layer_rooms[l] as Dictionary).has(t):
						tp = layer_rooms[l][t]
					z.rooms["%d:%s" % [l, t]] = {type = tp}
	for k: String in L.get("mouths", {}):
		z.mouths[k] = L.mouths[k]
	var dn := 0
	for key: String in z.rooms:
		var l := int(key.get_slice(":", 0))
		var t := key.get_slice(":", 1)
		var picks := []
		for e: Array in (L.get("doors", {}) as Dictionary).get(t, []):
			if int(e[0]) == l:
				picks.append([e[1], e[2], e[3] if e.size() > 3 else ""])
		if picks.is_empty():
			picks = _auto_door(z, l, t)
		for pk: Array in picks:
			dn += 1
			z.doors.append({id = "d%d" % dn, l = l, cell = pk[0], dir = pk[1], kind = pk[2], w = 1.0})
	var wn := 0
	for w: Array in L.get("windows", []):
		wn += 1
		z.windows.append({id = "w%d" % wn, l = int(w[0]), cell = w[1], dir = w[2], kind = "rect"})
	var sn := 0
	for s: Array in L.get("stairs", []):
		sn += 1
		z.stairs.append({id = "s%d" % sn, l = int(s[0]), cell = s[1], dir = s[2], len = int(s[3]), w = 1.2})
	for key in ["console", "entry"]:
		var v: Variant = L.get(key)
		if v != null:
			z[key] = {l = int(v[0]), cell = v[1], dir = v[2]}
	if L.has("exit"):
		z.exit = {l = int(L.exit[0]), cell = L.exit[1]}
	var sp: Array = L.spawn
	z.spawn = {l = int(sp[0]), cell = sp[1], yaw = float(sp[2]), off = sp[3] if sp.size() > 3 else Vector2.ZERO}
	var cn := 0
	for c: Dictionary in L.crew:
		cn += 1
		var cr := {id = "c%d" % cn, l = int(c.get("l", 0)), c = c.c, off = c.get("off", Vector2.ZERO), yaw = float(c.get("yaw", 0.0)),
			model = c.get("model", "deckhand"), anim = c.get("anim", "Idle_Loop"), patrol = (c.get("patrol", []) as Array).duplicate()}
		if c.get("seat", false):
			cr.seat = true
		if c.get("gate", false):
			cr.gate = true
		z.crew.append(cr)
	return z


## The old rule: one door onto the middle corridor edge of the room, else the middle open edge.
func _auto_door(z: Dictionary, l: int, t: String) -> Array:
	var m: Array = z.layers[l].map
	var ch := func(c: Vector2i) -> String:
		if c.y < 0 or c.y >= m.size() or c.x < 0 or c.x >= 16:
			return "#"
		return (m[c.y] as String)[c.x]
	var cands := []
	var best := []
	for j in m.size():
		for i in 16:
			var c := Vector2i(i, j)
			if ch.call(c) != t:
				continue
			for d: Vector2i in DIRS:
				var u: String = ch.call(c + d)
				if ShipLayout.is_open_space(u):
					cands.append([c, d, ""])
					if u == "C":
						best.append([c, d, ""])
	var pool := best if not best.is_empty() else cands
	return [pool[pool.size() / 2]] if not pool.is_empty() else []


## One porthole per room that touches the hull above the main deck (the old automatic rule).
func _portholes(lay: ShipLayout, z: Dictionary) -> void:
	var n := (z.windows as Array).size()
	for key in lay.rooms:
		var r: Dictionary = lay.rooms[key]
		if r.type in NO_PORTHOLE or float(r.y) < -0.1:
			continue
		var done := false
		for c: Vector2i in r.cells:
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0)]:
				if done or not lay.outside_edge(int(r.layer), c, d):
					continue
				if (r.cells as Array).size() > 2 and c == (r.cells as Array)[0]:
					continue
				done = true
				n += 1
				z.windows.append({id = "w%d" % n, l = int(r.layer), cell = c, dir = d, kind = "porthole"})


func _items(lay: ShipLayout, z: Dictionary, zi: int) -> Array:
	var f := Furnisher.new()
	f.rng.seed = 7741 + zi * 101
	DresserTypes.get_type("corridor").dress(lay, f)
	for key in lay.rooms:
		var r: Dictionary = lay.rooms[key]
		var mo := []
		for m: Dictionary in lay.mouths:
			if (m.c + m.dir) in r.cells and int(m.l) == int(r.layer):
				mo.append(m)
		f.layer = r.layer
		RoomTypes.get_type(r.type).furnish(RoomBox.new(r, mo), f)
	LegacySpaces.dress(z.id, f)
	DresserTypes.get_type("walkway").dress(lay, f)
	var out := []
	for it: Dictionary in f.items:
		it.layer = _layer_of(z, it.pos)
		it.id = "i%d" % (out.size() + 1)
		it.erase("room")
		out.append(it)
	return out


## The deck an item belongs to: the highest one at or below it with floor (not the open well)
## under it, so containers stacked up through the hatch stay on the hold floor.
static func _layer_of(z: Dictionary, p: Vector3) -> int:
	var c := Vector2i(floori((p.x - ZoneDefs.X0) / ZoneDefs.S), floori((p.z - ZoneDefs.Z0) / ZoneDefs.S) - int(z.row0))
	var fallback := 0
	for l in range((z.layers as Array).size() - 1, -1, -1):
		if float(z.layers[l].y) > p.y + 0.05:
			continue
		if fallback == 0:
			fallback = l
		var m: Array = z.layers[l].map
		if c.y >= 0 and c.y < m.size() and c.x >= 0 and c.x < (m[c.y] as String).length():
			var t: String = (m[c.y] as String)[c.x]
			if ZoneDefs.walkable(t) and t != "O":
				return l
	return fallback
