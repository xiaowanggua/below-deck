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
## Deckhead thickness. It has to stay thicker than a light's shadow bias: a 6 cm plate with a 4 cm
## bias let the lights of the next room show along the wall top (the bias erodes the occluder).
## The plate grows upward into the floor slab above, so nothing moves in the room.
const CEIL := 0.15
const CEIL_GAP := 0.06          ## air between the deckhead underside and the floor above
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
var lower := false           ## below-decks finish (hold, engine room, training deck)

# editor options
var editor := false          ## build fittings the game would leave out (the console of the last zone)
var cut_layer := -1          ## this layer's walls stop at cut_h and its deckhead is left off
var cut_h := -1.0
var max_layer := 99          ## layers above this one are not built
var skip_layer := Callable() ## func(l: int) -> bool: layers left out (editor deck visibility; game: none)
var with_items := true       ## build the zone's placed items (the editor builds them one by one)
var layer_root := Callable() ## func(l) -> Node3D: where a layer's shell chunks go (else k.root)


func _init(builder: ShipBuilder, zone_index: int, zone_data := {}) -> void:
	b = builder
	k = b.k if b else null
	zi = zone_index
	Z = zone_data if not zone_data.is_empty() else ZoneDefs.zone(zi)
	lower = Z.get("style", "upper") == "lower"
	var layers: Array = Z.layers
	for i in layers.size():
		var ly: Dictionary = layers[i]
		var y: float = ly.y
		var e := {y = y, map = ly.map, top = i == layers.size() - 1}
		if e.top:
			e.ceil = y + (float(ly.h) if float(ly.get("h", 0.0)) > 0.0 else 2.8)
			e.wall_top = e.ceil + CEIL
		else:
			var ny: float = (layers[i + 1] as Dictionary).y
			e.ceil = ny - SLAB - CEIL_GAP       # underside of the deckhead, where it always was
			e.wall_top = ny - SLAB
		L.append(e)


# ------------------------------------------------------------------ grid helpers

func ch(l: int, c: Vector2i) -> String:
	if l < 0 or l >= L.size():
		return "#"
	var m: Array = L[l].map
	if c.x < 0 or c.y < 0 or c.y >= m.size() or c.x >= (m[c.y] as String).length():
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
	var r: Dictionary = (Z.get("rooms", {}) as Dictionary).get(room_key(l, t), {})
	return r.get("type", RoomTypes.FALLBACK)


func room_def(l: int, t: String) -> RoomType:
	return RoomTypes.get_type(room_type(l, t))


## The room's own data (may override the type's finishes).
func room_data(l: int, t: String) -> Dictionary:
	return (Z.get("rooms", {}) as Dictionary).get(room_key(l, t), {})


## Floor finish: the room's override, else its type's.
func room_floor(l: int, t: String) -> StringName:
	var o := String(room_data(l, t).get("floor", ""))
	return StringName(o) if o != "" else room_def(l, t).floor


## Wall finish: the room's override, else its type's.
func room_wall(l: int, t: String) -> StringName:
	var o := String(room_data(l, t).get("wall", ""))
	return StringName(o) if o != "" else room_def(l, t).wall


static func edge_key(l: int, a: Vector2i, c: Vector2i) -> String:
	if a.x > c.x or (a.x == c.x and a.y > c.y):
		var tmp := a
		a = c
		c = tmp
	return "%d|%d,%d>%d,%d" % [l, a.x, a.y, c.x, c.y]


## Exterior faces only exist above the main deck.
func outside_edge(l: int, c: Vector2i, d: Vector2i) -> bool:
	var n := c + d
	return float(L[l].y) >= -0.1 and (n.x < 0 or n.x > 15 or int(Z.row0) + n.y < ZoneDefs.superstructure_row) and not foreign(l, n)


# ------------------------------------------------------------------ build

func layer_on(l: int) -> bool:
	return not (skip_layer.is_valid() and bool(skip_layer.call(l)))


func build() -> void:
	prepare()
	for l in L.size():
		if l > max_layer or not layer_on(l):
			continue
		_slabs(l)
		_flush_layer(l, "Z%d_Floor%d" % [zi, l])
		await b.step()
		_walls(l)
		_flush_layer(l, "Z%d_Shell%d" % [zi, l])
		await b.step()
	for st: Dictionary in stairs:
		if int(st.l) > max_layer or not layer_on(int(st.l)):
			continue
		b.stairs(st.bottom, st.dir3, st.rise, st.w, float(st.get("step", 0.22)), String(st.get("rails", "both")), &"diamond", st.run)
	k.flush("Z%d_Stairs" % zi)        # before nav collection pauses for the ducts: crew use stairs
	k.collect_nav = false
	_ducts()
	k.flush("Z%d_Ducts" % zi)
	k.collect_nav = true
	await b.step()
	if with_items:
		await build_items()
	_doors()
	_console()
	k.flush("Z%d_Fittings" % zi)


## Rooms, stairs, openings and duct mouths: everything the builders and the editor need to know
## about the zone before any geometry exists.
func prepare() -> void:
	if not rooms.is_empty() or not mouths.is_empty():
		return
	_collect_rooms()
	_collect_stairs()
	_register_openings()


## Every placed item, a chunk at a time so streaming zones stay smooth.
func build_items() -> void:
	var n := 0
	for it: Dictionary in Z.get("items", []):
		if int(it.get("layer", 0)) > max_layer:
			continue
		ItemTypes.build(b, it)
		n += 1
		if n % 24 == 0:
			k.flush("Z%d_Items%d" % [zi, n / 24])
			b._flush_batches()
			await b.step()
	k.flush("Z%d_Items" % zi)


func _flush_layer(l: int, chunk: String) -> void:
	if layer_root.is_valid():
		var old := k.root
		k.root = layer_root.call(l)
		k.flush(chunk)
		k.root = old
	else:
		k.flush(chunk)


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
		for dd: Dictionary in Z.get("doors", []):
			if int(dd.l) != l:
				continue
			var rc: Vector2i = dd.cell
			var oc: Vector2i = rc + (dd.dir as Vector2i)
			if not rc in (r.cells as Array):
				if oc in (r.cells as Array):
					var tmp := rc
					rc = oc
					oc = tmp
				else:
					continue
			var pos := (center(l, rc) + center(l, oc)) * 0.5
			var n := (center(l, rc) - center(l, oc)).normalized()
			var def := {pos = pos, n = n, cell = rc, w = float(dd.get("w", DOOR_W)), id = dd.get("id", "")}
			for k: Variant in dd:               # style, state, leaf, needs_hands, lamp, h, sill...
				def[k] = dd[k]
			(r.doors as Array).append(def)
			door_edges[edge_key(l, rc, oc)] = true


func _collect_stairs() -> void:
	for s: Dictionary in Z.get("stairs", []):
		var l: int = s.l
		if l + 1 >= L.size():
			continue
		var c: Vector2i = s.cell
		var d: Vector2i = s.dir
		var cells: int = int(s.get("len", 3))
		var d3 := Vector3(d.x, 0, d.y)
		var rise: float = float(L[l + 1].y) - float(L[l].y)
		var bottom := center(l, c) - d3 * S * 0.5
		var top_cell := c + d * cells
		stairs.append({l = l, bottom = bottom, dir3 = d3, rise = rise, run = cells * S, cells = cells, cell = c, d = d,
			w = float(s.get("w", 1.2)), id = s.get("id", ""), step = float(s.get("step", 0.22)), rails = String(s.get("rails", "both"))})
		no_rail[edge_key(l + 1, top_cell, top_cell - d)] = true


func _register_openings() -> void:
	for key in rooms:
		for dr: Dictionary in rooms[key].doors:
			var dp: Vector3 = dr.pos
			var dn: Vector3 = dr.n
			if b:
				b.door_hole("x" if absf(dn.x) > 0.5 else "z", dp, float(dr.w) + 0.02, DOOR_H, 0.6)
	# zone bulkhead doors: ours and the next zone's (both sides cut the shared skin)
	for oz in [zi, ZoneDefs.next_physical(zi)]:
		if oz < 0:
			continue
		var e = (Z if oz == zi else ZoneDefs.zone(oz)).get("entry")
		if e == null:
			continue
		var p := _entry_pos(oz)
		var dn: Vector2i = e.dir
		if b:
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
				if b:
					b.opening(p + Vector3(0, (DUCT_H + 0.02) * 0.5 - 0.01, 0), size)
	# windows and portholes
	for w: Dictionary in (Z.get("windows", []) if b else []):
		var l: int = w.l
		if l >= L.size():
			continue
		var c: Vector2i = w.cell
		var d: Vector2i = w.dir
		var d3 := Vector3(d.x, 0, d.y)
		var sill := float(w.get("sill", 1.45))
		if w.get("kind", "rect") == "porthole":
			b.porthole(center(l, c) + d3 * S * 0.5 + Vector3(0, float(w.get("sill", 1.5)), 0), d3, float(w.get("r", 0.2)), T + 0.1)
		else:
			var big := float(L[l].y) > 6.0
			b.window_rect(center(l, c) + d3 * S * 0.5 + Vector3(0, sill, 0), d3,
				float(w.get("w", 1.5 if big else 1.2)), float(w.get("h", 1.1 if big else 0.7)), T + 0.1)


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
	var z: Dictionary = Z if oz == zi else ZoneDefs.zone(oz)
	var e: Dictionary = z.entry
	var c: Vector2i = e.cell
	var d: Vector2i = e.dir
	return ZoneDefs.cell_center(z, e.l, c) + Vector3(d.x, 0, d.y) * S * 0.5


# ------------------------------------------------------------------ slabs

func _floor_mat(l: int, t: String) -> StringName:
	match t:
		"C", "X": return &"diamond" if lower else &"floor_paint"
		"K": return StringName((Z.get("flags", {}) as Dictionary).get("open_floor", "diamond_dark"))
		".": return &"grating"
	return room_floor(l, t)


func wall_mat(l: int, t: String) -> StringName:
	if t == "K" or t == ".":
		return StringName((Z.get("flags", {}) as Dictionary).get("open_wall", "wall_paint"))
	if is_room(t):
		return room_wall(l, t)
	if not lower:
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
			# ceiling: only when the space doesn't continue upward (and not on the editor's cut layer)
			if l == cut_layer and cut_h > 0.0:
				continue
			var above := ch(l + 1, c) if not e.top else "#"
			if above == "O" or above == ".":
				continue
			var cy: float = e.ceil
			var cmat: StringName = &"ceiling_hold" if lower else &"ceiling_paint"
			# the plate's top sits inside the slab above; where the next cell has no plate (a void, a
			# walkway, a wall) pull that side in 4 mm, or its edge face z-fights the slab's edge face
			# Between two plates the edge faces are buried: leave them out (they'd only z-fight).
			var g := 0.004
			var nx0 := _has_ceil(l, c + Vector2i(-1, 0))
			var nx1 := _has_ceil(l, c + Vector2i(1, 0))
			var nz0 := _has_ceil(l, c + Vector2i(0, -1))
			var nz1 := _has_ceil(l, c + Vector2i(0, 1))
			var skip := (Kit.FACE_NX if nx0 else 0) | (Kit.FACE_PX if nx1 else 0) | (Kit.FACE_NZ if nz0 else 0) | (Kit.FACE_PZ if nz1 else 0)
			k.aabb(cmat, Vector3(x0 + (0.0 if nx0 else g), cy, z0 + (0.0 if nz0 else g)), Vector3(x1 - (0.0 if nx1 else g), cy + CEIL, z1 - (0.0 if nz1 else g)), false, 1.0, skip)
			# roof slab where nothing (in any zone) is built on top
			var top_y: float = cy + CEIL
			var ny := top_y + 0.24 if e.top else float(L[l + 1].y)
			if e.top or not ZoneDefs.walkable(above):
				if not ZoneDefs.foreign(zi, ny if not e.top else top_y + 0.24, i, int(Z.row0) + j) and not _deck_above(top_y, i, j):
					k.aabb(&"roof", Vector3(x0, top_y, z0), Vector3(x1, top_y + 0.24, z1), true)


## Does cell c on layer l get a deckhead plate (see _slabs)?
func _has_ceil(l: int, c: Vector2i) -> bool:
	if not ZoneDefs.walkable(ch(l, c)):
		return false
	var above := ch(l + 1, c) if not L[l].top else "#"
	return above != "O" and above != "."


## The hold roof is the exterior main deck, which the exterior builds.
func _deck_above(top_y: float, _i: int, _j: int) -> bool:
	return bool((Z.get("flags", {}) as Dictionary).get("deck_roof", false)) and top_y > -1.0


func _surface_of(l: int, t: String) -> StringName:
	return room_def(l, t).surface if is_room(t) else Kit.SURF_METAL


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
	if l == cut_layer and cut_h > 0.0:
		y1 = minf(y1, y + cut_h)
	var m: Array = e.map
	var posts := {}       # Vector2i vertex -> true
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
				var mat_c := face_mat(l, t, u)
				var mat_n := face_mat(l, u, t) if both else mat_c
				var half := 0
				if kind == "half":
					half = 1
				elif kind == "outside":
					mat_n = &"wall_ext"
				_emit_wall(l, c, d, y0, y1, mat_c, mat_n, half)
				for v in _edge_vertices(c, d):
					posts[v] = true
	for v: Vector2i in posts:
		_post(l, v, y0, y1)


## Material of the wall face that faces cell t, with u on the other side. A room or corridor seen
## from a walkway or big space is painted like a corridor, so its paint (and the band along the
## foot) runs round the whole block instead of changing at the corners; the open-space paint is
## kept for bulkheads and the hull.
func face_mat(l: int, t: String, u: String) -> StringName:
	if (t == "K" or t == ".") and ZoneDefs.walkable(u) and u != "K" and u != "." and u != "O":
		return wall_mat(l, "C")
	return wall_mat(l, t)


## Corner post at grid vertex v. Each quarter takes the paint of the cell it stands in, so corners
## carry the same paint and band as the walls meeting there (one box when all four agree).
func _post(l: int, v: Vector2i, y0: float, y1: float) -> void:
	var px := ZoneDefs.X0 + v.x * S
	var pz := ZoneDefs.Z0 + (int(Z.row0) + v.y) * S
	var quads := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
	var mats := []
	for q: Vector2i in quads:
		var c := v + q
		var t := ch(l, c)
		mats.append(_post_quarter_mat(l, c, t, q) if ZoneDefs.walkable(t) else &"")
	# solid quarters are hidden inside walls: borrow a neighbour's paint (exterior skin on the hull)
	for i in 4:
		if mats[i] != &"":
			continue
		var c2 := v + (quads[i] as Vector2i)
		for jn: int in [i ^ 1, i ^ 2]:
			if mats[jn] != &"":
				var w := v + (quads[jn] as Vector2i)
				mats[i] = &"wall_ext" if outside_edge(l, w, c2 - w) else mats[jn]
				break
		if mats[i] == &"":
			mats[i] = mats[3 - i] if mats[3 - i] != &"" else &"wall_paint"
	var same := true
	for i in 4:
		same = same and mats[i] == mats[0]
	if same:
		k.aabb(mats[0], Vector3(px - T * 0.5 - 0.004, y0, pz - T * 0.5 - 0.004), Vector3(px + T * 0.5 + 0.004, y1, pz + T * 0.5 + 0.004), true)
		return
	for i in 4:
		var q2: Vector2i = quads[i]
		var x0 := px - T * 0.5 - 0.004 if q2.x < 0 else px
		var z0 := pz - T * 0.5 - 0.004 if q2.y < 0 else pz
		var x1 := px if q2.x < 0 else px + T * 0.5 + 0.004
		var z1 := pz if q2.y < 0 else pz + T * 0.5 + 0.004
		k.aabb(mats[i], Vector3(x0, y0, z0), Vector3(x1, y1, z1), true)


## The paint a post quarter standing in cell c shows: what the two walls of c meeting at the post
## show towards c (q: which quarter of the post, i.e. which corner of c it is).
func _post_quarter_mat(l: int, c: Vector2i, t: String, q: Vector2i) -> StringName:
	if t == "K" or t == ".":
		for d: Vector2i in [Vector2i(1 if q.x < 0 else -1, 0), Vector2i(0, 1 if q.y < 0 else -1)]:
			var u := ch(l, c + d)
			if ZoneDefs.walkable(u) and u != "K" and u != "." and u != "O" and _edge_kind(l, c, t, c + d, u) == "wall":
				return wall_mat(l, "C")
	return wall_mat(l, t)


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
	# ends run into the corner posts and the top into the slab above, so no hairline seams
	var len := S - T + 0.024
	y0 -= 0.008
	y1 += 0.014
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
	# set 6 mm back from the slab edge: flush, the two faces would z-fight
	k.box(&"frame_paint", p + d3 * (S * 0.5 - 0.066) + Vector3(0, -0.2, 0), (Vector3(S, 0.36, 0.12) if d.y != 0 else Vector3(0.12, 0.36, S)), Basis.IDENTITY, true)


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
		if l > max_layer or not layer_on(l):
			continue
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
		if int(mo.l) > max_layer or not layer_on(int(mo.l)):
			continue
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
	var roll := hash(Vector3i(roundi(p.x * 2.0), roundi(p.y * 2.0), roundi(p.z * 2.0)))
	if roll % 100 < 15:
		b.decal("decal_grime", p, Vector3(w, 0.2, w), float(roll % 180), Vector3.UP, Color(1, 1, 1, 0.8))


# ------------------------------------------------------------------ doors / console

func _doors() -> void:
	for key in rooms:
		var r: Dictionary = rooms[key]
		if int(r.layer) > max_layer or not layer_on(int(r.layer)):
			continue
		var rt := RoomTypes.get_type(r.type)
		for dr: Dictionary in r.doors:
			var style := String(dr.get("style", "plain"))
			if style == "":
				style = "plain"
			var type_door: String = String(room_data(int(r.layer), String(r.letter)).get("door", ""))
			var type_leaf := StringName(String(room_data(int(r.layer), String(r.letter)).get("leaf", ""))) if String(room_data(int(r.layer), String(r.letter)).get("leaf", "")) != "" else rt.leaf
			var state: String = String(dr.get("state", "")) if String(dr.get("state", "")) != "" else ("closed" if style != "plain" else (type_door if type_door != "" else rt.door))
			var leaf := StringName(dr.get("leaf", "")) if String(dr.get("leaf", "")) != "" else (type_leaf if style == "plain" else &"paint_grey")
			var frame_mat := StringName(dr.get("frame", "")) if String(dr.get("frame", "")) != "" else &"frame_paint"
			var h := float(dr.get("h", 2.0 if style == "plain" else DOOR_H + 0.05))
			var o := {w = float(dr.get("w", DOOR_W)), h = h, state = state, leaf = leaf, frame = frame_mat,
				sill = float(dr.get("sill", 0.0 if style == "plain" else 0.1)),
				window = bool(dr.get("window", false)),
				open_angle = float(dr.get("open_angle", 95.0 if style == "plain" else 100.0)),
				hinge = String(dr.get("hinge", "left")), auto_close = bool(dr.get("auto_close", false))}
			var door: Node3D
			if style == "frame":
				o.no_leaf = true
				b.ship_door(dr.pos, dr.n, o)
			elif style == "planks":
				o.w = float(dr.get("w", 1.4))
				o.h = float(dr.get("h", 2.0))
				door = b.plank_wall(dr.pos, dr.n, o)
			elif style == "watertight":
				door = b.ship_door(dr.pos, dr.n, o)
			else:
				door = b.plain_door(dr.pos, dr.n, o)
			_tag_door(door, dr)
			if door and bool(dr.get("needs_hands", false)):
				door.add_to_group(&"hands_hatch")
			# a caged lamp over a watertight door on the room side
			if style == "watertight":
				var lamp := String(dr.get("lamp", "on"))
				if lamp != "":
					b.cage_lamp((dr.pos as Vector3) + (dr.n as Vector3) * (T * 0.5 + 0.02) + Vector3(0, h + 0.42, 0), dr.n, LIGHT, 1.0, 5.0, false, lamp)
	var e = Z.get("entry")
	if e != null:
		var d: Vector2i = e.dir
		var door2 := b.ship_door(_entry_pos(zi), -Vector3(d.x, 0, d.y), {w = DOOR_W, h = DOOR_H + 0.05, sill = 0.1, state = "locked", leaf = &"paint_grey", frame = &"frame_paint"})
		if door2:
			door2.add_to_group(&"bulkhead")
			door2.set_meta(&"zone", zi)
	# the way on into a zone that isn't played: a bulkhead that stays sealed
	var nz := ZoneDefs.next_physical(zi)
	if nz >= 0 and not ZoneDefs.is_playable(nz):
		var ne = ZoneDefs.zone(nz).get("entry")
		if ne != null:
			var nd: Vector2i = ne.dir
			var sealed := b.ship_door(_entry_pos(nz), -Vector3(nd.x, 0, nd.y), {w = DOOR_W, h = DOOR_H + 0.05, sill = 0.1, state = "locked", leaf = &"paint_grey", frame = &"frame_paint"})
			if sealed:
				sealed.add_to_group(&"sealed")
			var into := Vector3(nd.x, 0, nd.y)          # from the sealed side back towards us
			b.cage_lamp(_entry_pos(nz) + into * 0.16 + Vector3(0, 2.35, 0), into, LIGHT, 1.4, 6.0, true, "dying")


## Built doors carry their map id so a console can find the ones it opens.
func _tag_door(door: Node3D, dr: Dictionary) -> void:
	if door == null:
		return
	door.add_to_group(&"zone_door")
	door.set_meta(&"zone", zi)
	door.set_meta(&"door_id", String(dr.get("id", "")))


func _console() -> void:
	var cdef = Z.get("console")
	if cdef == null or int(cdef.l) > max_layer or not layer_on(int(cdef.l)):
		return
	if not editor and zi != ZoneDefs.tutorial and ZoneDefs.next_zone(zi) < 0:
		return
	var l: int = cdef.l
	var c: Vector2i = cdef.cell
	var d: Vector2i = cdef.dir
	var d3 := Vector3(d.x, 0, d.y)
	var p := center(l, c) + d3 * (S * 0.5 - T * 0.5 - 0.35)
	b.console(p, -d3, zi)


# ------------------------------------------------------------------ corridor runs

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


## Floor point for a crew / spawn spec [layer, cell, ...] plus optional offset.
func spot(l: int, c: Vector2i, off := Vector2.ZERO) -> Vector3:
	return center(l, c) + Vector3(off.x, 0, off.y)
