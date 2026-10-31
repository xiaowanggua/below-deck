@tool
class_name ShipLayout
extends RefCounted
## Builds one zone of ZoneDefs: floors, ceilings, roofs, walls, stairs, railings, ducts, doors,
## consoles and the corridor services. Rules that keep the shell tight (no light leaks, no
## z-fighting):
##  - walls are segments between cell vertices with a square post at every vertex, so no two
##    boxes ever share a visible face; walls run from the underside of their floor slab up to the
##    underside of the next floor (or onto the roof slab);
##  - every floor / ceiling / roof slab spans whole cells, so slabs close under the walls;
##  - edges shared with another zone get a half-thick skin from each side.

const S := ZoneDefs.S
const T := ZoneDefs.T
const SLAB := 0.3
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DOOR_W := 1.0
const DOOR_H := 2.05
const DUCT_W := 0.8
const DUCT_H := 0.6
const LIGHT := ShipBuilder.LIGHT_COL

var b: ShipBuilder
var k: Kit
var zi := 0
var Z: Dictionary
var L: Array = []            ## per layer: {y, ceil, wall_top, top (bool), map}
var rooms := {}              ## "l:letter" -> room dict
var mouths: Array = []       ## [{l, c, dir, pos, n}]
var stairs: Array = []
var duct_net := {}           ## Vector3i(l, x, y) -> network id
var vents: Array = []        ## vent nodes built for this zone
var no_rail := {}            ## edge keys where a stair arrives
var door_edges := {}         ## edge key -> true
var hull_ports := {}         ## room key -> true once a porthole was cut
var lower := false           ## below-decks finish (hold, engine room, training deck)


func _init(builder: ShipBuilder, zone_index: int) -> void:
	b = builder
	k = b.k
	zi = zone_index
	Z = ZoneDefs.ZONES[zi]
	lower = zi < 2 or Z.get("style", "") == "lower"
	var layers: Array = Z.layers
	for i in layers.size():
		var ly: Dictionary = layers[i]
		var y: float = ly.y
		var e := {y = y, map = ly.map, top = i == layers.size() - 1}
		if e.top:
			e.ceil = y + float(ly.get("h", 2.8))
			e.wall_top = e.ceil + 0.06
		else:
			var ny: float = (layers[i + 1] as Dictionary).y
			e.ceil = ny - SLAB - 0.06
			e.wall_top = ny - SLAB
		L.append(e)


# ------------------------------------------------------------------ grid helpers

func ch(l: int, c: Vector2i) -> String:
	if l < 0 or l >= L.size():
		return "#"
	var m: Array = L[l].map
	if c.x < 0 or c.y < 0 or c.y >= m.size() or c.x >= 16:
		return "#"
	return (m[c.y] as String)[c.x]


static func is_room(t: String) -> bool:
	return t >= "a" and t <= "z" and t != "v"


static func is_duct(t: String) -> bool:
	return t == "v" or t == "@"


static func is_open_space(t: String) -> bool:
	return t == "C" or t == "X" or t == "K" or t == "."


func walk(l: int, c: Vector2i) -> bool:
	return ZoneDefs.walkable(ch(l, c))


func center(l: int, c: Vector2i) -> Vector3:
	return ZoneDefs.cell_center(Z, l, c)


func foreign(l: int, c: Vector2i) -> bool:
	return ZoneDefs.foreign(zi, float(L[l].y), c.x, int(Z.row0) + c.y)


func room_key(l: int, t: String) -> String:
	return "%d:%s" % [l, t]


func room_type(l: int, t: String) -> String:
	var lr: Dictionary = Z.get("layer_rooms", {})
	if lr.has(l) and (lr[l] as Dictionary).has(t):
		return lr[l][t]
	return (Z.rooms as Dictionary).get(t, "store")


static func edge_key(l: int, a: Vector2i, c: Vector2i) -> String:
	if a.x > c.x or (a.x == c.x and a.y > c.y):
		var tmp := a
		a = c
		c = tmp
	return "%d|%d,%d>%d,%d" % [l, a.x, a.y, c.x, c.y]


## Exterior faces only exist above the main deck.
func outside_edge(l: int, c: Vector2i, d: Vector2i) -> bool:
	var n := c + d
	return float(L[l].y) >= -0.1 and (n.x < 0 or n.x > 15 or int(Z.row0) + n.y < ZoneDefs.ZONES[2].row0) and not foreign(l, n)


# ------------------------------------------------------------------ build

func build() -> void:
	_collect_rooms()
	_collect_stairs()
	_register_openings()
	for l in L.size():
		_slabs(l)
		_walls(l)
		k.flush("Z%d_Shell%d" % [zi, l])
		await b.step()
	for st: Dictionary in stairs:
		b.stairs(st.bottom, st.dir3, st.rise, 1.2, 0.22, "both", &"diamond", st.run)
	k.flush("Z%d_Stairs" % zi)        # before nav collection pauses for the ducts: crew use stairs
	k.collect_nav = false
	_ducts()
	k.flush("Z%d_Ducts" % zi)
	k.collect_nav = true
	_services()
	k.flush("Z%d_Services" % zi)
	await b.step()
	var dresser := Rooms.new(b, self)
	for key in rooms:
		dresser.dress(rooms[key])
		k.flush("Z%d_Room_%s" % [zi, key.replace(":", "_")])
		await b.step()
	dresser.big_spaces()
	k.flush("Z%d_Spaces" % zi)
	await b.step()
	_doors()
	_console()
	k.flush("Z%d_Fittings" % zi)


func _collect_rooms() -> void:
	for l in L.size():
		var m: Array = L[l].map
		for j in m.size():
			for i in 16:
				var c := Vector2i(i, j)
				var t := ch(l, c)
				if not is_room(t):
					continue
				var key := room_key(l, t)
				if not rooms.has(key):
					rooms[key] = {cells = [], type = room_type(l, t), letter = t, layer = l, key = key, doors = [], zone = zi}
				(rooms[key].cells as Array).append(c)
	for key in rooms:
		var r: Dictionary = rooms[key]
		var l: int = r.layer
		var mn := Vector3(INF, 0, INF)
		var mx := Vector3(-INF, 0, -INF)
		for c: Vector2i in r.cells:
			var p := center(l, c)
			mn = Vector3(minf(mn.x, p.x - S * 0.5), 0, minf(mn.z, p.z - S * 0.5))
			mx = Vector3(maxf(mx.x, p.x + S * 0.5), 0, maxf(mx.z, p.z + S * 0.5))
		var y: float = L[l].y
		var top: float = L[l].ceil
		r.y = y
		r.ceil = top
		r.aabb = AABB(Vector3(mn.x + T * 0.5, y, mn.z + T * 0.5), Vector3(mx.x - mn.x - T, top - y, mx.z - mn.z - T))
		# explicit doors, else one door onto the middle candidate corridor edge
		var explicit: Array = (Z.get("doors", {}) as Dictionary).get(r.letter, [])
		var picks := []
		for e: Array in explicit:
			if int(e[0]) == l:
				picks.append([e[1], e[1] + e[2], e[3] if e.size() > 3 else ""])
		if picks.is_empty():
			var cands := []
			var best := []
			for c: Vector2i in r.cells:
				for d: Vector2i in DIRS:
					var u := ch(l, c + d)
					if is_open_space(u):
						cands.append([c, c + d])
						if u == "C":
							best.append([c, c + d])
			var pool := best if not best.is_empty() else cands
			if not pool.is_empty():
				picks.append((pool[pool.size() / 2] as Array) + [""])
		for pk: Array in picks:
			var rc: Vector2i = pk[0]
			var oc: Vector2i = pk[1]
			var pos := (center(l, rc) + center(l, oc)) * 0.5
			var n := (center(l, rc) - center(l, oc)).normalized()
			(r.doors as Array).append({pos = pos, n = n, cell = rc, kind = pk[2]})
			door_edges[edge_key(l, rc, oc)] = true


func _collect_stairs() -> void:
	for s: Array in Z.get("stairs", []):
		var l: int = s[0]
		var c: Vector2i = s[1]
		var d: Vector2i = s[2]
		var cells: int = s[3]
		var d3 := Vector3(d.x, 0, d.y)
		var rise: float = float(L[l + 1].y) - float(L[l].y)
		var bottom := center(l, c) - d3 * S * 0.5
		var top_cell := c + d * cells
		stairs.append({l = l, bottom = bottom, dir3 = d3, rise = rise, run = cells * S, cells = cells, cell = c, d = d})
		no_rail[edge_key(l + 1, top_cell, top_cell - d)] = true


func _register_openings() -> void:
	for key in rooms:
		for dr: Dictionary in rooms[key].doors:
			var dp: Vector3 = dr.pos
			var dn: Vector3 = dr.n
			b.door_hole("x" if absf(dn.x) > 0.5 else "z", dp, DOOR_W + 0.02, DOOR_H, 0.6)
	# zone bulkhead doors: ours and the next zone's (both sides cut the shared skin)
	for oz in [zi, zi + 1]:
		if oz >= ZoneDefs.ZONES.size():
			continue
		var e = (ZoneDefs.ZONES[oz] as Dictionary).get("entry")
		if e == null:
			continue
		var p := _entry_pos(oz)
		var dn: Vector2i = e[2]
		b.door_hole("x" if dn.x != 0 else "z", p, DOOR_W + 0.02, DOOR_H, 0.6)
	# duct mouths
	for l in L.size():
		var m: Array = L[l].map
		for j in m.size():
			for i in 16:
				var c := Vector2i(i, j)
				if ch(l, c) != "@":
					continue
				var d := _mouth_dir(l, c)
				if d == Vector2i.ZERO:
					push_warning("duct mouth without opening at zone %d %s" % [zi, c])
					continue
				var p := (center(l, c) + center(l, c + d)) * 0.5
				var d3 := Vector3(d.x, 0, d.y)
				mouths.append({l = l, c = c, dir = d, pos = p, n = d3})
				var size := Vector3(0.6, DUCT_H + 0.02, DUCT_W + 0.02) if d.x != 0 else Vector3(DUCT_W + 0.02, DUCT_H + 0.02, 0.6)
				b.opening(p + Vector3(0, (DUCT_H + 0.02) * 0.5 - 0.01, 0), size)
	# windows and portholes
	for w: Array in Z.get("windows", []):
		var l: int = w[0]
		var c: Vector2i = w[1]
		var d: Vector2i = w[2]
		var p := center(l, c) + Vector3(d.x, 0, d.y) * S * 0.5 + Vector3(0, 1.45, 0)
		var big := float(L[l].y) > 6.0
		b.window_rect(p, Vector3(d.x, 0, d.y), 1.5 if big else 1.2, 1.1 if big else 0.7, T + 0.1)
	for key in rooms:
		var r: Dictionary = rooms[key]
		if r.type in ["washroom", "coldstore", "provisions", "store", "gym"] or float(r.y) < -0.1:
			continue
		for c: Vector2i in r.cells:
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0)]:
				if hull_ports.has(key) or not outside_edge(int(r.layer), c, d):
					continue
				if (r.cells as Array).size() > 2 and c == (r.cells as Array)[0]:
					continue
				hull_ports[key] = true
				var p := center(int(r.layer), c) + Vector3(d.x, 0, 0) * S * 0.5 + Vector3(0, 1.5, 0)
				b.porthole(p, Vector3(d.x, 0, 0), 0.2, T + 0.1)


func _mouth_dir(l: int, c: Vector2i) -> Vector2i:
	var md: Dictionary = Z.get("mouths", {})
	var key := "%d,%d,%d" % [l, c.x, c.y]
	if md.has(key):
		return md[key]
	var found := Vector2i.ZERO
	var n := 0
	for d: Vector2i in DIRS:
		if walk(l, c + d) and ch(l, c + d) != "O":
			found = d
			n += 1
	return found if n == 1 else Vector2i.ZERO


func _entry_pos(oz: int) -> Vector3:
	var z: Dictionary = ZoneDefs.ZONES[oz]
	var e: Array = z.entry
	var c: Vector2i = e[1]
	var d: Vector2i = e[2]
	return ZoneDefs.cell_center(z, e[0], c) + Vector3(d.x, 0, d.y) * S * 0.5


# ------------------------------------------------------------------ slabs

func _floor_mat(l: int, t: String) -> StringName:
	match t:
		"C", "X": return &"diamond" if lower else &"floor_paint"
		"K": return &"plates_dark" if zi == 0 else &"diamond_dark"
		".": return &"grating"
	match room_type(l, t):
		"washroom", "sickbay", "laundry": return &"tiles_white"
		"cabin", "cabin_trashed", "cabin_officer", "captain", "conference", "lounge", "office": return &"floor_paint_dry"
		"galley", "mess": return &"tiles_checker"
		"coldstore", "provisions": return &"floor_frost"
		"gym", "changing": return &"rubber"
		"workshop", "store", "paintstore", "purifier", "steering", "pumproom": return &"diamond"
		"training": return &"diamond"
	return &"floor_paint"


func wall_mat(l: int, t: String) -> StringName:
	if t == "K" or t == ".":
		return &"wall_hold" if zi == 0 else &"wall_paint"
	match room_type(l, t):
		"training": return &"wall_paint"
		"washroom", "laundry": return &"tiles_white"
		"sickbay": return &"wall_mint"
		"coldstore", "provisions": return &"wall_frost"
		"cabin", "cabin_trashed", "galley", "mess", "cabin_officer", "captain", "conference", "lounge", "office", "chartroom", "radio":
			return &"wall_paint_clean"
	if not is_room(t) and not lower:
		return &"wall_paint_clean"
	return &"wall_paint"


func _slabs(l: int) -> void:
	var e: Dictionary = L[l]
	var y: float = e.y
	var m: Array = e.map
	for j in m.size():
		for i in 16:
			var c := Vector2i(i, j)
			var t := ch(l, c)
			if not ZoneDefs.walkable(t):
				continue
			var p := center(l, c)
			var x0 := p.x - S * 0.5
			var x1 := p.x + S * 0.5
			var z0 := p.z - S * 0.5
			var z1 := p.z + S * 0.5
			if t == ".":
				k.surface = Kit.SURF_GRATE
				k.aabb(&"grating", Vector3(x0, y - 0.05, z0), Vector3(x1, y, z1), true, 1.0, Kit.FACE_NY)
				# the deck's edge girder under the walkway
				k.surface = Kit.SURF_METAL
			elif t != "O":
				k.surface = _surface_of(l, t)
				k.aabb(_floor_mat(l, t), Vector3(x0, y - SLAB, z0), Vector3(x1, y, z1), true)
				k.surface = Kit.SURF_METAL
			# ceiling: only when the space doesn't continue upward
			var above := ch(l + 1, c) if not e.top else "#"
			if above == "O" or above == ".":
				continue
			var cy: float = e.ceil
			var cmat: StringName = &"ceiling_hold" if lower else &"ceiling_paint"
			k.aabb(cmat, Vector3(x0, cy, z0), Vector3(x1, cy + 0.06, z1), false)
			# roof slab where nothing (in any zone) is built on top
			var top_y: float = cy + 0.06
			var ny := top_y + 0.24 if e.top else float(L[l + 1].y)
			if e.top or not ZoneDefs.walkable(above):
				if not ZoneDefs.foreign(zi, ny if not e.top else top_y + 0.24, i, int(Z.row0) + j) and not _deck_above(top_y, i, j):
					k.aabb(&"roof", Vector3(x0, top_y, z0), Vector3(x1, top_y + 0.24, z1), true)


## The hold roof is the exterior main deck, which the exterior builds.
func _deck_above(top_y: float, _i: int, _j: int) -> bool:
	return zi == 0 and top_y > -1.0


func _surface_of(l: int, t: String) -> StringName:
	match room_type(l, t) if is_room(t) else "":
		"washroom", "sickbay", "galley", "mess", "laundry": return Kit.SURF_TILE
		"cabin", "cabin_officer", "captain": return Kit.SURF_WOOD
		"gym", "changing": return Kit.SURF_SOFT
	return Kit.SURF_METAL


# ------------------------------------------------------------------ walls

class WallSeg:
	var a: Vector3       # vertex start (floor of segment), along x or z
	var along_x: bool
	var y0: float
	var y1: float
	var mat_a: StringName   # material on the -normal side (lower index side)
	var mat_b: StringName
	var half := 0           # 0 full, -1 only skin on the a side, +1 only on the b side


func _walls(l: int) -> void:
	var e: Dictionary = L[l]
	var y: float = e.y
	var y0 := y - SLAB
	var y1: float = e.wall_top
	var m: Array = e.map
	var posts := {}       # Vector2i vertex -> material
	for j in m.size():
		for i in 16:
			var c := Vector2i(i, j)
			var t := ch(l, c)
			if not ZoneDefs.walkable(t):
				continue
			for d: Vector2i in DIRS:
				var n := c + d
				var u := ch(l, n)
				var both := ZoneDefs.walkable(u)
				if both and (n.x < c.x or n.y < c.y):
					continue                       # handled from the other cell
				var kind := _edge_kind(l, c, t, n, u)
				if kind == "":
					continue
				if kind == "rail":
					_rail(l, c, t, n, u)
					continue
				var mat_c := wall_mat(l, t)
				var mat_n := wall_mat(l, u) if both else mat_c
				var half := 0
				if kind == "half":
					half = 1
				elif kind == "outside":
					mat_n = &"wall_ext"
				_emit_wall(l, c, d, y0, y1, mat_c, mat_n, half)
				for v in _edge_vertices(c, d):
					if not posts.has(v):
						posts[v] = mat_c
	for v: Vector2i in posts:
		var px := ZoneDefs.X0 + v.x * S
		var pz := ZoneDefs.Z0 + (int(Z.row0) + v.y) * S
		k.aabb(posts[v], Vector3(px - T * 0.5, y0, pz - T * 0.5), Vector3(px + T * 0.5, y1, pz + T * 0.5), true)


## "" none, "wall", "half" (shared with another zone), "outside" (exterior skin), "rail".
func _edge_kind(l: int, c: Vector2i, t: String, n: Vector2i, u: String) -> String:
	if not ZoneDefs.walkable(u):
		if is_duct(u):
			return "wall"
		if foreign(l, n):
			return "half"
		if outside_edge(l, c, n - c):
			return "outside"
		return "wall"
	if t == u:
		return ""
	if t == "O" or u == "O":
		var other := u if t == "O" else t
		if other == "." or other == "C" or other == "X" or other == "K":
			return "" if no_rail.has(edge_key(l, c, n)) else "rail"
		return "wall"
	if is_open_space(t) and is_open_space(u):
		return ""
	return "wall"


func _edge_vertices(c: Vector2i, d: Vector2i) -> Array:
	match d:
		Vector2i(1, 0): return [Vector2i(c.x + 1, c.y), Vector2i(c.x + 1, c.y + 1)]
		Vector2i(-1, 0): return [Vector2i(c.x, c.y), Vector2i(c.x, c.y + 1)]
		Vector2i(0, 1): return [Vector2i(c.x, c.y + 1), Vector2i(c.x + 1, c.y + 1)]
	return [Vector2i(c.x, c.y), Vector2i(c.x + 1, c.y)]


## Wall between cell c and its neighbour in d, shortened to leave room for the corner posts.
## mat_c faces c, mat_n faces the neighbour. half = 1 builds only c's skin.
func _emit_wall(l: int, c: Vector2i, d: Vector2i, y0: float, y1: float, mat_c: StringName, mat_n: StringName, half: int) -> void:
	var p := center(l, c)
	var m := p + Vector3(d.x, 0, d.y) * S * 0.5
	var along_x := d.y != 0
	var len := S - T
	var nd := Vector3(d.x, 0, d.y)          # from c towards neighbour
	if half == 1 or mat_c != mat_n:
		var skins := [[mat_c, -1.0]] if half == 1 else [[mat_c, -1.0], [mat_n, 1.0]]
		for sk: Array in skins:
			var off := nd * (T * 0.25) * float(sk[1])
			_wall_box(m + off, along_x, y0, y1, sk[0], len, T * 0.5)
	else:
		_wall_box(m, along_x, y0, y1, mat_c, len, T)


func _wall_box(m: Vector3, along_x: bool, y0: float, y1: float, mat: StringName, len: float, thick: float) -> void:
	var half := Vector3(len * 0.5, 0, thick * 0.5) if along_x else Vector3(thick * 0.5, 0, len * 0.5)
	k.cut_aabb(mat, Vector3(m.x - half.x, y0, m.z - half.z), Vector3(m.x + half.x, y1, m.z + half.z), true)


func _rail(l: int, c: Vector2i, t: String, n: Vector2i, _u: String) -> void:
	# railing sits on the walkable side of the edge
	var walk_c := c if t != "O" else n
	var void_c := n if t != "O" else c
	var p := center(l, walk_c)
	var d := void_c - walk_c
	var d3 := Vector3(d.x, 0, d.y)
	var side := Vector3(-d3.z, 0, d3.x)
	var base := p + d3 * (S * 0.5 - 0.08)
	b.railing(PackedVector3Array([base - side * S * 0.5, base + side * S * 0.5]), 1.05, &"paint_yellow", 1.0, true)
	# edge girder below the walkway
	k.box(&"frame_paint", p + d3 * (S * 0.5 - 0.06) + Vector3(0, -0.2, 0), (Vector3(S, 0.36, 0.12) if d.y != 0 else Vector3(0.12, 0.36, S)), Basis.IDENTITY, true)


# ------------------------------------------------------------------ ducts

func _ducts() -> void:
	# flood-fill networks
	var nid := 0
	for l in L.size():
		var m: Array = L[l].map
		for j in m.size():
			for i in 16:
				var c := Vector2i(i, j)
				if not is_duct(ch(l, c)) or duct_net.has(Vector3i(l, i, j)):
					continue
				var stack := [c]
				while not stack.is_empty():
					var q: Vector2i = stack.pop_back()
					var key := Vector3i(l, q.x, q.y)
					if duct_net.has(key) or not is_duct(ch(l, q)):
						continue
					duct_net[key] = nid
					for d: Vector2i in DIRS:
						stack.append(q + d)
				nid += 1
	var mouth_at := {}
	for mo: Dictionary in mouths:
		mouth_at[Vector3i(mo.l, mo.c.x, mo.c.y)] = mo.dir
	for key: Vector3i in duct_net:
		var l := key.x
		var c := Vector2i(key.y, key.z)
		var p := center(l, c)
		var open := []
		for d: Vector2i in DIRS:
			if is_duct(ch(l, c + d)):
				open.append(d)
		if mouth_at.has(key):
			open.append(mouth_at[key])
		_duct_cell(p, open, mouth_at.get(key, Vector2i.ZERO))
		# volume the parasite can be detected in
		var area := Area3D.new()
		area.name = "Duct"
		area.add_to_group(&"duct")
		area.set_meta(&"net", "%d:%d" % [zi, duct_net[key]])
		area.collision_layer = 4
		area.collision_mask = 0
		area.monitoring = false
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(S, DUCT_H, S)
		cs.shape = bs
		area.add_child(cs)
		area.position = p + Vector3(0, DUCT_H * 0.5, 0)
		b.zone_root.add_child(area)
	for mo: Dictionary in mouths:
		var v: Node3D = b.vent(mo.pos, mo.n, "%d:%d" % [zi, duct_net.get(Vector3i(mo.l, mo.c.x, mo.c.y), -1)])
		vents.append(v)
		# room light bleeding in through the grille
		var lp: Vector3 = mo.pos - (mo.n as Vector3) * 0.45 + Vector3(0, 0.35, 0)
		var gl := b.omni(lp, LIGHT, 0.35, 3.2, false)
		gl.light_volumetric_fog_energy = 0.0


func _duct_cell(p: Vector3, open: Array, mouth: Vector2i) -> void:
	var w := DUCT_W
	var h := DUCT_H
	var th := 0.03
	k.surface = Kit.SURF_METAL
	k.push_tint(Color(0.55, 0.56, 0.55))
	# centre square
	k.aabb(&"galv", p + Vector3(-w * 0.5, -th, -w * 0.5), p + Vector3(w * 0.5, 0, w * 0.5), true)
	k.aabb(&"galv", p + Vector3(-w * 0.5, h, -w * 0.5), p + Vector3(w * 0.5, h + th, w * 0.5), true)
	for d: Vector2i in DIRS:
		var d3 := Vector3(d.x, 0, d.y)
		var side := Vector3(absf(d3.z), 0, absf(d3.x))
		if d in open:
			var reach := S * 0.5 + (T * 0.5 if d == mouth else 0.0)
			var a := p + d3 * w * 0.5
			var e := p + d3 * reach
			var lo := Vector3(minf(a.x, e.x), 0, minf(a.z, e.z)) - side * w * 0.5
			var hi := Vector3(maxf(a.x, e.x), 0, maxf(a.z, e.z)) + side * w * 0.5
			k.aabb(&"galv", Vector3(lo.x, p.y - th, lo.z), Vector3(hi.x, p.y, hi.z), true)
			k.aabb(&"galv", Vector3(lo.x, p.y + h, lo.z), Vector3(hi.x, p.y + h + th, hi.z), true)
			for s: float in [-1.0, 1.0]:
				var wc := p + d3 * (w * 0.5 + reach) * 0.5 + side * s * (w * 0.5 + th * 0.5)
				var sz := (d3.abs() * (reach - w * 0.5)) + side * th + Vector3(0, h, 0)
				k.box(&"galv", wc + Vector3(0, h * 0.5, 0), sz, Basis.IDENTITY, true)
		else:
			var wc2 := p + d3 * (w * 0.5 + th * 0.5)
			k.box(&"galv", wc2 + Vector3(0, h * 0.5, 0), d3.abs() * th + side * (w + th * 2.0) + Vector3(0, h, 0), Basis.IDENTITY, true)
	k.pop_tint()
	# a little grime and a dead moth's worth of dust
	if b.chance(0.15):
		b.decal("decal_grime", p, Vector3(w, 0.2, w), b.rf(0, 180), Vector3.UP, Color(1, 1, 1, 0.8))


# ------------------------------------------------------------------ doors / console

func _doors() -> void:
	for key in rooms:
		var r: Dictionary = rooms[key]
		for dr: Dictionary in r.doors:
			if dr.kind != "":
				_hatch(dr)
				continue
			var state := "closed"
			match r.type:
				"cabin_trashed": state = "ajar"
				"washroom", "galley", "mess", "workshop", "gym", "laundry", "store", "ecr", "control", "lounge", "conference":
					state = "open"
			var leaf: StringName = &"wall_frost" if r.type in ["coldstore", "provisions"] else &"wall_paint_clean"
			b.plain_door(dr.pos, dr.n, {state = state, leaf = leaf, w = DOOR_W})
	var e = Z.get("entry")
	if e != null:
		var d: Vector2i = e[2]
		var door := b.ship_door(_entry_pos(zi), -Vector3(d.x, 0, d.y), {w = DOOR_W, h = DOOR_H + 0.05, sill = 0.1, state = "locked", leaf = &"paint_grey", frame = &"frame_paint"})
		if door:
			door.add_to_group(&"bulkhead")
			door.set_meta(&"zone", zi)
	# the way on into a zone that isn't played: a bulkhead that stays sealed
	if zi + 1 >= ZoneDefs.PLAYABLE and zi + 1 < ZoneDefs.ZONES.size():
		var ne = (ZoneDefs.ZONES[zi + 1] as Dictionary).get("entry")
		if ne != null:
			var nd: Vector2i = ne[2]
			var sealed := b.ship_door(_entry_pos(zi + 1), -Vector3(nd.x, 0, nd.y), {w = DOOR_W, h = DOOR_H + 0.05, sill = 0.1, state = "locked", leaf = &"paint_grey", frame = &"frame_paint"})
			if sealed:
				sealed.add_to_group(&"sealed")
			var into := Vector3(nd.x, 0, nd.y)          # from the sealed side back towards us
			b.cage_lamp(_entry_pos(zi + 1) + into * 0.16 + Vector3(0, 2.35, 0), into, LIGHT, 1.4, 6.0, true, "dying")


## Watertight door named in the zone's `doors` list: hatch_open, hatch (needs hands), frame (no leaf),
## exit (locked until the Director opens it).
func _hatch(dr: Dictionary) -> void:
	var state: String = {"hatch_open": "open", "hatch": "closed", "frame": "", "exit": "locked"}.get(dr.kind, "closed")
	var o := {w = DOOR_W, h = DOOR_H + 0.05, sill = 0.1, state = state, leaf = &"paint_grey", frame = &"frame_paint", no_leaf = state == ""}
	var door := b.ship_door(dr.pos, dr.n, o)
	if door and dr.kind == "exit":
		door.add_to_group(&"zone_exit")
	if door and dr.kind == "hatch":
		door.add_to_group(&"hands_hatch")
	if dr.kind != "frame":
		# a caged lamp over the hatch on the room side
		b.cage_lamp((dr.pos as Vector3) + (dr.n as Vector3) * (T * 0.5 + 0.02) + Vector3(0, DOOR_H + 0.42, 0), dr.n, LIGHT, 1.0, 5.0, false, "dying" if dr.kind == "exit" else "on")


func _console() -> void:
	var cdef = Z.get("console")
	if cdef == null or (zi + 1 >= ZoneDefs.PLAYABLE and zi != ZoneDefs.TUTORIAL):
		return
	var l: int = cdef[0]
	var c: Vector2i = cdef[1]
	var d: Vector2i = cdef[2]
	var d3 := Vector3(d.x, 0, d.y)
	var p := center(l, c) + d3 * (S * 0.5 - T * 0.5 - 0.35)
	b.console(p, -d3, zi)


# ------------------------------------------------------------------ corridor services

## Maximal straight runs of corridor cells (>= 2) as [layer, start, end, axis].
func _runs() -> Array:
	var out := []
	for l in L.size():
		for axis in 2:
			var step := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
			var seen := {}
			var m: Array = L[l].map
			for j in m.size():
				for i in 16:
					var c := Vector2i(i, j)
					if ch(l, c) != "C" or seen.has(c) or ch(l, c - step) == "C":
						continue
					var e := c
					while ch(l, e + step) == "C":
						e += step
						seen[e] = true
					if e != c:
						out.append([l, c, e, axis])
	return out


func _services() -> void:
	for run: Array in _runs():
		var l: int = run[0]
		var a: Vector2i = run[1]
		var e: Vector2i = run[2]
		var axis: int = run[3]
		var y: float = L[l].y
		var top: float = L[l].ceil
		var dir := Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)
		var lat := Vector3(0, 0, 1) if axis == 0 else Vector3(1, 0, 0)
		var step := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
		var p0 := center(l, a) - dir * S * 0.5 + dir * T * 0.5
		var p1 := center(l, e) + dir * S * 0.5 - dir * T * 0.5
		# services ride tight under the deckhead: short hangers, nothing dangling into the corridor.
		# hy is an offset above the floor (p0 / p1 already sit at floor height y)
		var hy := top - y - 0.24 - (0.0 if axis == 1 else 0.12)
		k.push_tint(Color(0.88, 0.87, 0.82))
		Props.pipe_run(b, PackedVector3Array([p0 + lat * -0.35 + Vector3(0, hy, 0), p1 + lat * -0.35 + Vector3(0, hy, 0)]), 0.075, &"fabric", top, 1.5, false)
		k.pop_tint()
		Props.pipe_run(b, PackedVector3Array([p0 + lat * -0.05 + Vector3(0, hy + 0.04, 0), p1 + lat * -0.05 + Vector3(0, hy + 0.04, 0)]), 0.035, &"pipe_paint", top, 2.0)
		Props.pipe_run(b, PackedVector3Array([p0 + lat * 0.12 + Vector3(0, hy + 0.06, 0), p1 + lat * 0.12 + Vector3(0, hy + 0.06, 0)]), 0.028, &"galv", top, 2.0)
		Props.cable_tray(b, p0 + lat * 0.45 + Vector3(0, hy - 0.02, 0), p1 + lat * 0.45 + Vector3(0, hy - 0.02, 0), 0.28, 6)
		# tray straps up to the deckhead
		var nb_count := maxi(int(p0.distance_to(p1) / 1.8), 1)
		for bi in nb_count:
			var bp := p0.lerp(p1, (bi + 0.5) / nb_count) + lat * 0.45
			var ty := y + hy - 0.02
			k.box(&"galv", Vector3(bp.x, (top + ty) * 0.5, bp.z), Vector3(0.03, top - ty, 0.03), Basis.IDENTITY, false)
			k.box(&"galv", Vector3(bp.x, ty - 0.015, bp.z), (lat * 0.32 + dir * 0.03).abs() + Vector3(0, 0.02, 0), Basis.IDENTITY, false)
		var n_cells := (e - a).x + (e - a).y + 1
		var rail_from := {}           # side -> start / end of the open handrail stretch
		var rail_to := {}
		for ci in n_cells:
			var cell := a + step * ci
			var cc := center(l, cell)
			if ci % 2 == 1 or (n_cells <= 2 and ci == 0):
				var roll := hash(Vector3i(zi * 31 + cell.x * 7, l, cell.y * 13)) % 100
				var mode := "on"
				if roll < 22:
					mode = "dead"
				elif roll < 36:
					mode = "flicker"
				elif roll < 42:
					mode = "buzz"
				b.fluoro(Vector3(cc.x, top - 0.02, cc.z) + lat * -0.64, axis == 1, mode, roll % 3 == 0, 1.8, 1.25, roll % 4 == 0)
			for s: float in [-1.0, 1.0]:
				var nb := cell + Vector2i(int(lat.x * s), int(lat.z * s))
				var hp := cc + lat * s * (S * 0.5 - T * 0.5 - 0.07) + Vector3(0, 0.95, 0)
				var solid := ch(l, nb) == "#" and not foreign(l, nb) and ci > 0 and ci < n_cells - 1
				# one continuous handrail per unbroken stretch of wall
				if solid:
					if not rail_from.has(s):
						rail_from[s] = hp - dir * (S * 0.5 - 0.25)
					rail_to[s] = hp + dir * (S * 0.5 - 0.25)
				elif rail_from.has(s):
					_handrail(rail_from[s], rail_to[s], lat * s)
					rail_from.erase(s)
				if solid:
					var roll2 := hash(Vector3i(cell.x, cell.y, zi + l * 5)) % 23
					var wp := cc + lat * s * (S * 0.5 - T * 0.5)
					var yaw := rad_to_deg(atan2(-lat.x * s, -lat.z * s))
					match roll2:
						0, 1: Props.extinguisher(b, wp + dir * 0.4, yaw)
						2: Props.fire_point(b, wp - dir * 0.3, yaw)
						3: Props.notices(b, wp + Vector3(0, 1.5, 0), yaw, 4)
						4: Props.clock(b, wp + Vector3(0, 2.0, 0), yaw)
					if roll2 in [5, 6, 7]:
						b.decal("decal_rust_leak", wp + Vector3(0, 1.4, 0), Vector3(0.5, 0.2, 1.8), 0.0, -lat * s, Color(1, 1, 1, 0.6))
			var roll3 := hash(Vector2i(cell.x * 3 + zi, cell.y * 5 + l)) % 17
			if roll3 == 0:
				b.puddle(cc, b.rf(0.8, 1.3), b.rf(0, 180))
			elif roll3 < 3:
				b.decal("decal_grime", cc, Vector3(1.6, 0.3, 1.6), b.rf(0, 180), Vector3.UP, Color(1, 1, 1, 0.7))


## Wall handrail from a to e with brackets back to the wall (towards `out`).
func _handrail(a: Vector3, e: Vector3, out: Vector3) -> void:
	if a.distance_to(e) < 0.6:
		return
	k.pipe(&"galv", PackedVector3Array([a, e]), 0.02, 8)
	var n := maxi(int(a.distance_to(e) / 1.4), 1)
	for i in n + 1:
		var p := a.lerp(e, float(i) / n)
		k.box(&"galv", p + out * 0.045, (out * 0.07).abs() + Vector3(0.025, 0.025, 0.025) - (out * 0.025).abs(), Basis.IDENTITY, false)


## Floor point for a crew / spawn spec [layer, cell, ...] plus optional offset.
func spot(l: int, c: Vector2i, off := Vector2.ZERO) -> Vector3:
	return center(l, c) + Vector3(off.x, 0, off.y)
