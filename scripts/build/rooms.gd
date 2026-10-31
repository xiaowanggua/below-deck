@tool
class_name Rooms
extends RefCounted
## Dresses every room of a zone by type, plus the zone's big spaces (cargo hold, engine room,
## wheelhouse). Furniture is laid along the walls through RoomBox, which keeps door swings and
## duct mouths clear. Every practical light uses the ship's single cold-white colour.

const LIGHT := ShipBuilder.LIGHT_COL
const M := Props.M

var b: ShipBuilder
var k: Kit
var lay: ShipLayout


func _init(builder: ShipBuilder, layout: ShipLayout) -> void:
	b = builder
	k = b.k
	lay = layout


## Room interior with four walls; hands out free stretches of wall for furniture.
class RoomBox:
	var a: AABB
	var y: float
	var top: float
	var r: Dictionary
	var walls := {}       # name -> {o, dir, n, len, used: [[t0, t1]]}
	var doors: Array

	func _init(room: Dictionary, mouths: Array) -> void:
		r = room
		a = room.aabb
		y = room.y
		top = room.ceil
		doors = room.doors
		var x0 := a.position.x
		var x1 := a.end.x
		var z0 := a.position.z
		var z1 := a.end.z
		walls = {
			"n": {o = Vector3(x0, y, z0), dir = Vector3.RIGHT, n = Vector3.BACK, len = x1 - x0, used = []},
			"s": {o = Vector3(x1, y, z1), dir = Vector3.LEFT, n = Vector3.FORWARD, len = x1 - x0, used = []},
			"w": {o = Vector3(x0, y, z1), dir = Vector3.FORWARD, n = Vector3.RIGHT, len = z1 - z0, used = []},
			"e": {o = Vector3(x1, y, z0), dir = Vector3.BACK, n = Vector3.LEFT, len = z1 - z0, used = []},
		}
		for d: Dictionary in doors:
			_block_point(d.pos, 0.75, 1.15)
		for mo: Dictionary in mouths:
			_block_point(mo.pos, 0.6, 0.6)

	func _block_point(p: Vector3, before: float, after: float) -> void:
		for wn in walls:
			var w: Dictionary = walls[wn]
			var rel: Vector3 = p - w.o
			var across := absf(rel.dot(w.n))
			if across > 0.4:
				continue
			var t: float = rel.dot(w.dir)
			if t < -0.5 or t > float(w.len) + 0.5:
				continue
			(w.used as Array).append([t - before, t + after])

	func cx() -> float:
		return a.get_center().x

	func cz() -> float:
		return a.get_center().z

	func center() -> Vector3:
		return Vector3(cx(), y, cz())

	## Longest wall first, etc.
	func walls_by_length() -> Array:
		var names := walls.keys()
		names.sort_custom(func(p, q): return float(walls[p].len) > float(walls[q].len))
		return names

	## Reserve `width` metres of wall `wn` (first free stretch from `from`); returns {pos, yaw, t} or {}.
	func slot(wn: String, width: float, depth: float, from := 0.05) -> Dictionary:
		var w: Dictionary = walls[wn]
		var t := from
		var length: float = w.len
		while t + width <= length - 0.05:
			var clash := false
			for u: Array in w.used:
				if t < float(u[1]) and t + width > float(u[0]):
					clash = true
					t = float(u[1]) + 0.02
					break
			if not clash:
				(w.used as Array).append([t, t + width])
				var n: Vector3 = w.n
				var pos: Vector3 = w.o + (w.dir as Vector3) * (t + width * 0.5) + n * (depth * 0.5)
				return {pos = pos, yaw = rad_to_deg(atan2(n.x, n.z)), t = t, n = n, dir = w.dir}
		return {}

	## Fill a wall with items of `width` spaced by `gap`; returns the slots.
	func fill(wn: String, width: float, depth: float, gap := 0.05, max_n := 99) -> Array:
		var out := []
		while out.size() < max_n:
			var s := slot(wn, width, depth)
			if s.is_empty():
				break
			out.append(s)
			if gap > 0.0:
				(walls[wn].used as Array).append([float(s.t) + width, float(s.t) + width + gap])
		return out

	func area() -> float:
		return a.size.x * a.size.z


# ------------------------------------------------------------------ entry

func dress(r: Dictionary) -> void:
	var mo := []
	for m: Dictionary in lay.mouths:
		var into: Vector2i = m.c + m.dir
		if into in r.cells and int(m.l) == int(r.layer):
			mo.append(m)
	var rb := RoomBox.new(r, mo)
	match r.type:
		"cabin": _cabin(rb, false)
		"cabin_trashed": _cabin(rb, true)
		"cabin_officer": _officer_cabin(rb, false)
		"captain": _officer_cabin(rb, true)
		"washroom": _washroom(rb)
		"sickbay": _sickbay(rb)
		"coldstore": _coldstore(rb)
		"provisions": _provisions(rb)
		"galley": _galley(rb)
		"mess": _mess(rb)
		"gym": _gym(rb)
		"laundry": _laundry(rb)
		"lounge": _lounge(rb)
		"office": _office(rb)
		"conference": _conference(rb)
		"radio", "radio_store": _radio(rb)
		"chartroom": _chartroom(rb)
		"workshop": _workshop(rb)
		"paintstore": _paintstore(rb)
		"control", "ecr": _control(rb, r.type == "ecr")
		"pumproom", "purifier", "steering": _machinery(rb, r.type)
		"changing": _changing(rb)
		"training": pass            # dressed by Spaces.training
		_: _store(rb)


func _light(rb: RoomBox, mode := "on", energy := 2.0) -> void:
	var a := rb.a
	var n := 1 if rb.area() < 22.0 else 2
	var along_z := a.size.z > a.size.x
	for i in n:
		var t := (i + 0.5) / n
		var p := Vector3(a.position.x + a.size.x * (0.5 if along_z else t), rb.top - 0.02, a.position.z + a.size.z * (t if along_z else 0.5))
		b.fluoro(p, along_z, mode if i == 0 else "on", i == 0, energy)


func _clutter_floor(rb: RoomBox, count: int) -> void:
	for i in count:
		var p := rb.center() + Vector3(b.rf(-0.35, 0.35) * rb.a.size.x, 0, b.rf(-0.35, 0.35) * rb.a.size.z)
		b.decal("decal_grime", p, Vector3(1.4, 0.3, 1.4), b.rf(0, 180), Vector3.UP, Color(1, 1, 1, 0.6))


# ------------------------------------------------------------------ cabins

func _cabin(rb: RoomBox, trashed: bool) -> void:
	var order := rb.walls_by_length()
	var s := rb.slot(order[0], 2.1, 1.0)
	if not s.is_empty():
		Props.bunk(b, s.pos, s.yaw, 2, {stripped = trashed})
	var s2 := rb.slot(order[1], 1.0, 0.55)
	if not s2.is_empty():
		Props.desk(b, s2.pos, s2.yaw, 1.0, 0.55, false)
		var cp: Vector3 = s2.pos + (s2.n as Vector3) * 0.55
		Props.chair(b, cp, s2.yaw + 180.0 + (130.0 if trashed else b.rf(-20, 20)), trashed)
		if not trashed:
			Props.desk_lamp(b, s2.pos + (s2.dir as Vector3) * 0.3 + Vector3(0, 0.757, 0), s2.yaw + 30.0)
	for ls: Dictionary in rb.fill(order[2], 0.52, 0.5, 0.0, 2):
		Props.locker(b, ls.pos, ls.yaw, trashed or b.chance(0.3))
	var s4 := rb.slot(order[3], 0.6, 0.3)
	if not s4.is_empty():
		Props.notices(b, s4.pos - (s4.n as Vector3) * 0.14 + Vector3(0, 1.45, 0), s4.yaw, 3, 0.6)
	k.push_tint(Color(0.3, 0.16, 0.11) if not trashed else Color(0.2, 0.2, 0.22))
	k.box(&"fabric", rb.center() + Vector3(0, 0.004, 0), Vector3(1.2, 0.008, 1.6), Basis(Vector3.UP, 0.1), false)
	k.pop_tint()
	b.model(M % "boots", rb.center() + Vector3(b.rf(-0.5, 0.5), 0, b.rf(-0.5, 0.5)), b.rf(0, 360), 0.42, 1, false)
	if b.chance(0.5):
		b.model(M % "duffel_bag", rb.center() + Vector3(b.rf(-0.8, 0.8), 0, b.rf(-0.8, 0.8)), b.rf(0, 360), 0.8, -1, false)
	if trashed:
		b.model(M % "bedding", rb.center() + Vector3(0.3, 0.02, -0.2), 15.0, 1.9, -1, false, Vector3(0, 0, 5))
		b.decal("decal_blood", rb.center(), Vector3(1.6, 0.4, 1.8), 140.0, Vector3.UP)
		var w: Dictionary = rb.walls[order[1]]
		b.decal("decal_scratches", (w.o as Vector3) + (w.dir as Vector3) * float(w.len) * 0.7 + Vector3(0, 1.3, 0) + (w.n as Vector3) * 0.01, Vector3(0.6, 0.2, 0.9), 0.0, w.n)
		b.cage_lamp(rb.center() + Vector3(0, rb.top - rb.y - 0.02, 0), Vector3.DOWN, LIGHT, 1.3, 5.0, true, "flicker")
	else:
		_light(rb, "on", 1.6)


func _officer_cabin(rb: RoomBox, captain: bool) -> void:
	var order := rb.walls_by_length()
	var s := rb.slot(order[0], 2.1, 1.0)
	if not s.is_empty():
		Props.bunk(b, s.pos, s.yaw, 1, {})
	var s2 := rb.slot(order[0], 1.4, 0.6)
	if not s2.is_empty():
		Props.desk(b, s2.pos, s2.yaw, 1.4, 0.6, false)
		Props.desk_lamp(b, s2.pos + Vector3(0, 0.757, 0) + (s2.dir as Vector3) * 0.45, s2.yaw)
		b.model(M % "office_chair", s2.pos + (s2.n as Vector3) * 0.6, s2.yaw + 180.0 + b.rf(-30, 30), 1.0, 1, true)
	var s3 := rb.slot(order[1], 1.9, 0.85)
	if not s3.is_empty():
		Props.sofa(b, s3.pos, s3.yaw, 1.9, Color(0.25, 0.22, 0.2) if captain else Color(0.3, 0.32, 0.3))
		Props.table(b, s3.pos + (s3.n as Vector3) * 0.9, s3.yaw, 1.0, 0.6, 0.45)
	for ls: Dictionary in rb.fill(order[2], 0.52, 0.5, 0.0, 2):
		Props.locker(b, ls.pos, ls.yaw, false, 0.5, 1.85, 0.5, &"wood")
	var s5 := rb.slot(order[3], 1.2, 0.35)
	if not s5.is_empty():
		Props.shelf(b, s5.pos, s5.yaw, 1.2, 1.8, 0.32, 5, "books", &"wood")
	if captain:
		k.push_tint(Color(0.32, 0.1, 0.08))
		k.box(&"fabric", rb.center() + Vector3(0, 0.004, 0), Vector3(2.2, 0.008, 1.6), Basis.IDENTITY, false)
		k.pop_tint()
	_light(rb, "on", 1.6)


# ------------------------------------------------------------------ wet rooms

func _washroom(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	var stalls := rb.fill(order[0], 1.1, 1.2, 0.0, 3)
	for st: Dictionary in stalls:
		Props.toilet(b, (st.pos as Vector3) - (st.n as Vector3) * 0.25, st.yaw)
		var edge: Vector3 = (st.pos as Vector3) + (st.dir as Vector3) * 0.55 - (st.n as Vector3) * 0.6
		Props.partition(b, edge, edge + (st.n as Vector3) * 1.2)
	for sk: Dictionary in rb.fill(order[1], 0.7, 0.5, 0.0, 3):
		Props.sink(b, (sk.pos as Vector3) - (sk.n as Vector3) * 0.02, sk.yaw, true, b.chance(0.3))
	var sh := rb.slot(order[2], 1.0, 1.0)
	if not sh.is_empty():
		var sp: Vector3 = sh.pos
		k.box(&"stainless", sp + Vector3(0, 0.04, 0), Vector3(1.0, 0.08, 1.0), Basis.IDENTITY, true)
		var wall_p: Vector3 = sp - (sh.n as Vector3) * 0.5
		k.pipe(&"chrome", PackedVector3Array([wall_p + Vector3(0, 2.2, 0), wall_p + Vector3(0, 2.2, 0) + (sh.n as Vector3) * 0.3, sp + Vector3(0, 2.05, 0) - (sh.n as Vector3) * 0.1]), 0.012, 6, 0.05)
		b.puddle(sp + (sh.n as Vector3) * 0.6, 1.0, 30.0)
	b.decal("decal_grime", rb.center(), Vector3(1.6, 0.3, 1.8), 0.0, Vector3.UP)
	_light(rb, "flicker", 1.8)


func _sickbay(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	var beds := rb.fill(order[0], 1.0, 2.0, 0.6, 2)
	for i in beds.size():
		var bd: Dictionary = beds[i]
		var bp: Vector3 = bd.pos
		var bb := Basis(Vector3.UP, deg_to_rad(bd.yaw))
		k.box(&"stainless", bp + Vector3(0, 0.75, 0), (bb * Vector3(0.8, 0.05, 1.95)).abs(), Basis.IDENTITY, true)
		k.box(&"stainless", bp + Vector3(0, 0.37, 0), (bb * Vector3(0.7, 0.7, 1.8)).abs(), Basis.IDENTITY, false)
		if i == 0:
			k.push_tint(Color(0.82, 0.83, 0.8))
			k.box(&"fabric", bp + Vector3(0, 0.86, 0), (bb * Vector3(0.55, 0.2, 1.6)).abs(), Basis.IDENTITY, false)
			k.sphere(&"fabric", bp + Vector3(0, 0.88, 0) + bb * Vector3(0, 0, -0.75), 0.14, 6, 12, Vector3(1.1, 0.8, 1.2))
			k.pop_tint()
			b.decal("decal_blood", bp + Vector3(0, 0.97, 0), Vector3(0.7, 0.4, 0.9), 90.0, Vector3.UP, Color(1, 1, 1, 0.8))
	var s := rb.slot(order[1], 1.3, 0.35)
	if not s.is_empty():
		Props.shelf(b, s.pos, s.yaw, 1.3, 1.9, 0.32, 5, "cans", &"stainless")
	var s2 := rb.slot(order[1], 0.6, 0.5)
	if not s2.is_empty():
		Props.sink(b, s2.pos, s2.yaw, true, false)
	b.decal("decal_blood", rb.center() + Vector3(0.4, 0, 0.3), Vector3(0.8, 0.3, 0.7), 20.0, Vector3.UP, Color(1, 1, 1, 0.7))
	_light(rb, "buzz", 2.0)


func _laundry(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for wm: Dictionary in rb.fill(order[0], 0.62, 0.62, 0.02, 4):
		Props.washing_machine(b, wm.pos, wm.yaw)
	var s := rb.slot(order[1], 1.6, 0.7)
	if not s.is_empty():
		Props.table(b, s.pos, s.yaw, 1.6, 0.7, 0.9, &"stainless", false)
		k.push_tint(Color(0.5, 0.52, 0.56))
		for i in 4:
			k.box(&"fabric", (s.pos as Vector3) + Vector3(b.rf(-0.6, 0.6), 0.93 + i * 0.03, b.rf(-0.2, 0.2)), Vector3(0.4, 0.03, 0.3), Basis(Vector3.UP, b.rf(-0.5, 0.5)), false)
		k.pop_tint()
	# washing line with hanging overalls
	var a := rb.a
	var y := rb.top - 0.35
	k.pipe(&"galv", PackedVector3Array([Vector3(a.position.x + 0.1, y, rb.cz()), Vector3(a.end.x - 0.1, y, rb.cz())]), 0.006, 4)
	k.push_tint(Color(0.85, 0.42, 0.12))
	for i in 4:
		k.box(&"fabric", Vector3(a.position.x + 0.6 + i * 0.7, y - 0.4, rb.cz()), Vector3(0.5, 0.8, 0.02), Basis(Vector3.UP, b.rf(-0.2, 0.2)), false)
	k.pop_tint()
	b.puddle(rb.center(), 1.0)
	_light(rb, "on", 1.8)


func _coldstore(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for i in 3:
		var s := rb.slot(order[i % 4], 1.2, 0.45)
		if not s.is_empty():
			Props.box_stack(b, s.pos, s.yaw, 2, 1, 6, &"cardboard_frost", Vector3(0.55, 0.25, 0.42), 0.3)
	var shark := b.model(M % "shark", Vector3.ZERO, 0.0, 2.0, 1, false)
	if shark:
		var hp := rb.center() + Vector3(0.6, rb.top - rb.y - 0.08, 0)
		k.box(&"steel_frost", hp + Vector3(0, 0.02, 0), Vector3(0.1, 0.12, 1.2), Basis.IDENTITY, false)
		b.swinging_lamp(hp, 0.25, {style = "hook", shadow = false, payload = shark})
	b.decal("decal_blood", rb.center() + Vector3(0.6, 0, 0), Vector3(1.2, 0.3, 1.2), 0.0, Vector3.UP, Color(1, 1, 1, 0.7))
	b.fluoro(rb.center() + Vector3(-0.5, rb.top - rb.y - 0.02, 0), true, "on", true, 1.5)
	var fog := FogVolume.new()
	fog.size = Vector3(rb.a.size.x, 1.0, rb.a.size.z)
	fog.position = rb.center() + Vector3(0, 0.45, 0)
	var fm := FogMaterial.new()
	fm.density = 0.3
	fm.albedo = Color(0.85, 0.9, 0.95)
	fm.height_falloff = 2.5
	fm.edge_fade = 0.5
	fog.material = fm
	b.dyn_root.add_child(fog)


func _provisions(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for sh: Dictionary in rb.fill(order[0], 1.4, 0.45, 0.1, 3):
		Props.shelf(b, sh.pos, sh.yaw, 1.4, 2.0, 0.42, 5, "cans", &"galv")
	var s := rb.slot(order[1], 1.2, 1.0)
	if not s.is_empty():
		b.model(M % "sack_pile", s.pos, s.yaw, 1.2, -1, true)
	var s2 := rb.slot(order[2], 1.0, 0.8)
	if not s2.is_empty():
		Props.pallet(b, s2.pos, s2.yaw)
		Props.box_stack(b, (s2.pos as Vector3) + Vector3(0, 0.15, 0), s2.yaw, 2, 2, 3, &"cardboard", Vector3(0.45, 0.3, 0.35), 0.2)
	_light(rb, "on", 1.4)


# ------------------------------------------------------------------ galley / mess / leisure

func _galley(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	var c := rb.slot(order[0], 3.0, 0.62)
	if not c.is_empty():
		Props.counter(b, c.pos, c.yaw, 3.0)
		Props.sink(b, (c.pos as Vector3) + (c.dir as Vector3) * 1.0 - (c.n as Vector3) * 0.05 + Vector3(0, 0.1, 0), c.yaw, false)
	var st := rb.slot(order[1], 1.2, 0.7)
	if not st.is_empty():
		Props.stove(b, st.pos, st.yaw)
		Props.hood(b, (st.pos as Vector3) + Vector3(0, 2.0, 0) - (st.n as Vector3) * 0.05, st.yaw, 1.2)
	var fr := rb.slot(order[1], 0.8, 0.75)
	if not fr.is_empty():
		Props.fridge(b, fr.pos, fr.yaw)
	var sh := rb.slot(order[2], 1.4, 0.35)
	if not sh.is_empty():
		Props.shelf(b, sh.pos, sh.yaw, 1.4, 1.9, 0.32, 5, "cans", &"stainless")
	# island with hanging pans
	var cc := rb.center()
	k.box(&"stainless", cc + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.8), Basis.IDENTITY, true)
	k.pipe(&"chrome", PackedVector3Array([cc + Vector3(-0.8, 2.15, 0), cc + Vector3(0.8, 2.15, 0)]), 0.016, 8)
	for i in 3:
		var pz := cc + Vector3(-0.6 + i * 0.6, 2.13, 0)
		k.cyl(&"chrome", pz, Vector3(pz.x, rb.top, pz.z), 0.008, 4)
		b.swinging_lamp(pz, b.rf(0.12, 0.3), {style = "pot", shadow = false})
	b.decal("decal_blood", cc + Vector3(0.9, 0.0, 0.6), Vector3(1.0, 0.3, 0.8), 10.0, Vector3.UP, Color(1, 1, 1, 0.6))
	_light(rb, "buzz", 2.2)


func _mess(rb: RoomBox) -> void:
	var a := rb.a
	var along_x := a.size.x >= a.size.z
	var len := (a.size.x if along_x else a.size.z) - 2.4
	for row in 2:
		var off := (row - 0.5) * minf(a.size.z if along_x else a.size.x, 5.0) * 0.5
		var p := rb.center() + (Vector3(0, 0, off) if along_x else Vector3(off, 0, 0))
		var yaw := 0.0 if along_x else 90.0
		Props.table(b, p, yaw, len, 0.8)
		Props.bench(b, p + (Vector3(0, 0, -0.7) if along_x else Vector3(-0.7, 0, 0)), yaw, len, false)
		Props.bench(b, p + (Vector3(0, 0, 0.7) if along_x else Vector3(0.7, 0, 0)), yaw + 180.0, len, false)
		k.push_tint(Color(0.8, 0.8, 0.78))
		for i in 4:
			var tp := p + Vector3(b.rf(-len * 0.4, len * 0.4), 0.76, b.rf(-0.25, 0.25)) if along_x else p + Vector3(b.rf(-0.25, 0.25), 0.76, b.rf(-len * 0.4, len * 0.4))
			k.box(&"plastic", tp, Vector3(0.35, 0.015, 0.25), Basis(Vector3.UP, b.rf(-0.3, 0.3)), false)
			k.cyl(&"plastic", tp + Vector3(0.12, 0, 0), tp + Vector3(0.12, 0.09, 0), 0.035, 10)
		k.pop_tint()
	var order := rb.walls_by_length()
	var tv := rb.slot(order[1], 0.6, 0.4)
	if not tv.is_empty():
		Props.crt_tv(b, (tv.pos as Vector3) + Vector3(0, 1.9, 0), tv.yaw, false)
	var sv := rb.slot(order[2], 2.0, 0.62)
	if not sv.is_empty():
		Props.counter(b, sv.pos, sv.yaw, 2.0)
	Props.chair(b, rb.center() + Vector3(b.rf(-2, 2), 0, b.rf(-1, 1)), b.rf(0, 360), true)
	b.decal("decal_blood", rb.center() + Vector3(-1.5, 0.01, 0.3), Vector3(1.4, 0.3, 1.0), 10.0, Vector3.UP, Color(1, 1, 1, 0.7))
	_light(rb, "on", 2.0)


func _gym(rb: RoomBox) -> void:
	var a := rb.a
	k.surface = Kit.SURF_SOFT
	k.push_tint(Color(0.22, 0.22, 0.22))
	k.box(&"rubber", rb.center() + Vector3(0, 0.01, 0), Vector3(a.size.x - 0.6, 0.02, a.size.z - 0.6), Basis.IDENTITY, true)
	k.pop_tint()
	k.surface = Kit.SURF_METAL
	# weight bench + rack
	var c := rb.center() + Vector3(-a.size.x * 0.2, 0, 0)
	k.box(&"leather", c + Vector3(0, 0.45, 0), Vector3(0.3, 0.08, 1.2), Basis.IDENTITY, true)
	k.box(&"paint_black", c + Vector3(0, 0.2, 0), Vector3(0.08, 0.4, 1.0), Basis.IDENTITY, false)
	for s: float in [-1.0, 1.0]:
		k.box(&"paint_black", c + Vector3(s * 0.55, 0.6, -0.6), Vector3(0.06, 1.2, 0.06), Basis.IDENTITY, true)
	k.cyl(&"chrome", c + Vector3(-0.9, 1.15, -0.6), c + Vector3(0.9, 1.15, -0.6), 0.015, 8)
	for s: float in [-1.0, 1.0]:
		k.cyl(&"paint_black", c + Vector3(s * 0.75, 1.15, -0.6), c + Vector3(s * 0.82, 1.15, -0.6), 0.2, 16)
	# punch bag on a chain, swinging
	var bag := Node3D.new()
	var bk := Kit.new(b.mats)
	bk.push_tint(Color(0.35, 0.12, 0.1))
	bk.cyl(&"leather", Vector3(0, -1.3, 0), Vector3(0, -0.4, 0), 0.17, 14)
	bk.pop_tint()
	var mi := MeshInstance3D.new()
	mi.mesh = bk.build_mesh()
	bag.add_child(mi)
	b.swinging_lamp(rb.center() + Vector3(a.size.x * 0.25, rb.top - rb.y - 0.05, 0), 0.4, {style = "hook", shadow = false, payload = bag})
	var order := rb.walls_by_length()
	var mr := rb.slot(order[0], 1.6, 0.05)
	if not mr.is_empty():
		k.box(&"mirror", (mr.pos as Vector3) + Vector3(0, 1.3, 0), (Basis(Vector3.UP, deg_to_rad(mr.yaw)) * Vector3(1.6, 1.2, 0.02)).abs(), Basis.IDENTITY, false)
	_light(rb, "on", 1.8)


func _lounge(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	var s := rb.slot(order[0], 2.0, 0.85)
	if not s.is_empty():
		Props.sofa(b, s.pos, s.yaw, 2.0, Color(0.3, 0.27, 0.24))
		Props.table(b, (s.pos as Vector3) + (s.n as Vector3) * 1.0, s.yaw, 1.1, 0.6, 0.45)
		var tv := rb.slot(order[1], 0.6, 0.4)
		if not tv.is_empty():
			Props.crt_tv(b, (tv.pos as Vector3) + Vector3(0, 1.6, 0), tv.yaw, true)
	var s2 := rb.slot(order[2], 1.6, 0.85)
	if not s2.is_empty():
		Props.sofa(b, s2.pos, s2.yaw, 1.6, Color(0.25, 0.27, 0.28))
	var s3 := rb.slot(order[3], 1.2, 0.35)
	if not s3.is_empty():
		Props.shelf(b, s3.pos, s3.yaw, 1.2, 1.8, 0.32, 5, "books", &"wood")
	k.push_tint(Color(0.28, 0.2, 0.14))
	k.box(&"fabric", rb.center() + Vector3(0, 0.004, 0), Vector3(2.0, 0.008, 1.5), Basis.IDENTITY, false)
	k.pop_tint()
	b.cage_lamp(rb.center() + Vector3(0, rb.top - rb.y - 0.02, 0), Vector3.DOWN, LIGHT, 1.2, 6.0, true, "dying")


func _office(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for d: Dictionary in rb.fill(order[0], 1.4, 0.7, 0.4, 2):
		Props.desk(b, d.pos, d.yaw, 1.4, 0.7, false)
		_monitor(d.pos + Vector3(0, 0.757, 0) - (d.n as Vector3) * 0.15, d.yaw)
		b.model(M % "office_chair", (d.pos as Vector3) + (d.n as Vector3) * 0.65, d.yaw + 180.0 + b.rf(-25, 25), 1.0, 1, true)
	for c: Dictionary in rb.fill(order[1], 0.5, 0.6, 0.0, 3):
		Props.locker(b, c.pos, c.yaw, false, 0.5, 1.3, 0.6, &"paint_grey")
	var s := rb.slot(order[2], 1.0, 0.3)
	if not s.is_empty():
		Props.notices(b, (s.pos as Vector3) - (s.n as Vector3) * 0.14 + Vector3(0, 1.5, 0), s.yaw, 6, 1.0)
	_light(rb, "on", 1.8)


func _conference(rb: RoomBox) -> void:
	var a := rb.a
	var along_x := a.size.x >= a.size.z
	var len := (a.size.x if along_x else a.size.z) - 2.0
	Props.table(b, rb.center(), 0.0 if along_x else 90.0, len, 1.2, 0.74, &"wood", false)
	var n := int(len / 0.8)
	for i in n:
		var t := -len * 0.5 + 0.4 + i * 0.8
		for s: float in [-1.0, 1.0]:
			var p := rb.center() + (Vector3(t, 0, s * 0.85) if along_x else Vector3(s * 0.85, 0, t))
			var yaw := (180.0 if s < 0 else 0.0) if along_x else (-90.0 if s < 0 else 90.0)
			if b.chance(0.7):
				b.model(M % "office_chair", p, yaw + b.rf(-25, 25), 1.0, 1, true)
	var order := rb.walls_by_length()
	var sc := rb.slot(order[2], 1.6, 0.1)
	if not sc.is_empty():
		k.box(&"screen", (sc.pos as Vector3) + Vector3(0, 1.5, 0), (Basis(Vector3.UP, deg_to_rad(sc.yaw)) * Vector3(1.6, 0.9, 0.04)).abs(), Basis.IDENTITY, false)
	_light(rb, "on", 1.8)


func _radio(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	var d := rb.slot(order[0], 2.4, 0.7)
	if not d.is_empty():
		Props.desk(b, d.pos, d.yaw, 2.4, 0.7, false)
		for i in 3:
			var p: Vector3 = (d.pos as Vector3) + (d.dir as Vector3) * (-0.8 + i * 0.8) - (d.n as Vector3) * 0.15 + Vector3(0, 0.757, 0)
			k.box(&"paint_grey", p + Vector3(0, 0.22, 0), (Basis(Vector3.UP, deg_to_rad(d.yaw)) * Vector3(0.6, 0.44, 0.35)).abs(), Basis.IDENTITY, false)
			_monitor(p + Vector3(0, 0.44, 0), d.yaw)
		b.model(M % "office_chair", (d.pos as Vector3) + (d.n as Vector3) * 0.7, d.yaw + 180.0, 1.0, 1, true)
	for c: Dictionary in rb.fill(order[1], 0.6, 0.6, 0.0, 3):
		k.box(&"paint_grey", (c.pos as Vector3) + Vector3(0, 0.95, 0), Vector3(0.58, 1.9, 0.58), Basis.IDENTITY, true)
	_light(rb, "on", 1.6)


func _chartroom(rb: RoomBox) -> void:
	Props.table(b, rb.center(), 0.0, 1.6, 1.0, 0.95, &"wood", true)
	k.push_tint(Color(0.85, 0.82, 0.72))
	k.box(&"plastic", rb.center() + Vector3(0, 0.97, 0), Vector3(1.2, 0.003, 0.8), Basis(Vector3.UP, 0.05), false)
	k.pop_tint()
	var order := rb.walls_by_length()
	for s: Dictionary in rb.fill(order[0], 1.2, 0.35, 0.1, 2):
		Props.shelf(b, s.pos, s.yaw, 1.2, 1.9, 0.32, 5, "books", &"wood")
	b.cage_lamp(rb.center() + Vector3(0, rb.top - rb.y - 0.02, 0), Vector3.DOWN, LIGHT, 1.4, 6.0, true)


# ------------------------------------------------------------------ technical rooms

func _monitor(p: Vector3, yaw: float) -> void:
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	k.box(&"paint_black", p + Vector3(0, 0.03, 0), (bs * Vector3(0.2, 0.02, 0.15)).abs(), Basis.IDENTITY, false)
	k.box(&"paint_black", p + Vector3(0, 0.2, 0), (bs * Vector3(0.04, 0.3, 0.04)).abs(), Basis.IDENTITY, false)
	k.box(&"paint_black", p + Vector3(0, 0.36, 0), (bs * Vector3(0.52, 0.32, 0.04)).abs(), Basis.IDENTITY, false)
	k.box(&"screen", p + Vector3(0, 0.36, 0) + bs * Vector3(0, 0, 0.022), (bs * Vector3(0.48, 0.28, 0.004)).abs(), Basis.IDENTITY, false)


func _control(rb: RoomBox, ecr: bool) -> void:
	var order := rb.walls_by_length()
	for d: Dictionary in rb.fill(order[0] if not ecr else order[1], 1.8, 0.8, 0.3, 2):
		k.box(&"paint_grey", (d.pos as Vector3) + Vector3(0, 0.42, 0), (Basis(Vector3.UP, deg_to_rad(d.yaw)) * Vector3(1.8, 0.84, 0.8)).abs(), Basis.IDENTITY, true)
		for i in 2:
			_monitor((d.pos as Vector3) + Vector3(0, 0.86, 0) + (d.dir as Vector3) * (-0.45 + i * 0.9) - (d.n as Vector3) * 0.15, d.yaw)
		b.model(M % "office_chair", (d.pos as Vector3) + (d.n as Vector3) * 0.75, d.yaw + 180.0 + b.rf(-30, 30), 1.0, 1, true)
	for c: Dictionary in rb.fill(order[2], 0.6, 0.5, 0.0, 4):
		k.box(&"paint_grey", (c.pos as Vector3) + Vector3(0, 1.0, 0), Vector3(0.58, 2.0, 0.5), Basis.IDENTITY, true)
		Props.gauge(b, (c.pos as Vector3) + Vector3(0, 1.5, 0) + (c.n as Vector3) * 0.26, c.n, 0.06)
	Props.clock(b, (rb.walls[order[3]].o as Vector3) + (rb.walls[order[3]].dir as Vector3) * float(rb.walls[order[3]].len) * 0.5 + Vector3(0, 2.0, 0) + (rb.walls[order[3]].n as Vector3) * 0.01, rad_to_deg(atan2(rb.walls[order[3]].n.x, rb.walls[order[3]].n.z)))
	_light(rb, "on", 1.8)


func _workshop(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	var wb := rb.slot(order[0], 2.4, 0.8)
	if not wb.is_empty():
		Props.table(b, wb.pos, wb.yaw, 2.4, 0.8, 0.9, &"wood", false)
		var vp: Vector3 = (wb.pos as Vector3) + (wb.dir as Vector3) * 0.9 + (wb.n as Vector3) * 0.3 + Vector3(0, 0.92, 0)
		k.box(&"paint_blue", vp + Vector3(0, 0.07, 0), Vector3(0.18, 0.14, 0.12), Basis.IDENTITY, false)
		b.model(M % "toolbox", (wb.pos as Vector3) + Vector3(0, 0.92, 0) - (wb.dir as Vector3) * 0.6, wb.yaw + 10.0, 0.55, -1, false)
		# pegboard with tools above the bench
		var pb: Vector3 = (wb.pos as Vector3) - (wb.n as Vector3) * 0.38 + Vector3(0, 1.55, 0)
		k.box(&"cardboard", pb, (Basis(Vector3.UP, deg_to_rad(wb.yaw)) * Vector3(2.0, 0.8, 0.02)).abs(), Basis.IDENTITY, false)
		for i in 8:
			var tp := pb + (wb.dir as Vector3) * (-0.85 + i * 0.24) + (wb.n as Vector3) * 0.02
			k.box(&"galv", tp + Vector3(0, b.rf(-0.15, 0.1), 0), Vector3(0.03, b.rf(0.18, 0.32), 0.03), Basis(wb.n, b.rf(-0.2, 0.2)), false)
	var lt := rb.slot(order[1], 1.6, 0.7)
	if not lt.is_empty():
		var lp: Vector3 = lt.pos
		k.box(&"paint_green", lp + Vector3(0, 0.45, 0), (Basis(Vector3.UP, deg_to_rad(lt.yaw)) * Vector3(1.6, 0.9, 0.6)).abs(), Basis.IDENTITY, true)
		k.box(&"paint_green", lp + Vector3(0, 1.05, 0) + (lt.dir as Vector3) * -0.55, (Basis(Vector3.UP, deg_to_rad(lt.yaw)) * Vector3(0.5, 0.35, 0.5)).abs(), Basis.IDENTITY, true)
		k.cyl(&"stainless", lp + Vector3(0, 1.0, 0) - (lt.dir as Vector3) * 0.3, lp + Vector3(0, 1.0, 0) + (lt.dir as Vector3) * 0.5, 0.05, 10)
	var gc := rb.slot(order[2], 0.8, 0.6)
	if not gc.is_empty():
		b.model(M % "gas_cart", gc.pos, gc.yaw, 1.4, 1, true)
	for i in 2:
		Props.barrel(b, rb.center() + Vector3(b.rf(-1, 1), 0, b.rf(-0.6, 0.6)), Color(0.18, 0.22, 0.26))
	_clutter_floor(rb, 2)
	_light(rb, "on", 2.0)


func _paintstore(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for s: Dictionary in rb.fill(order[0], 1.2, 0.45, 0.1, 3):
		Props.shelf(b, s.pos, s.yaw, 1.2, 2.0, 0.42, 4, "cans", &"galv")
	for i in 4:
		Props.barrel(b, rb.center() + Vector3((i % 2) * 0.62 - 0.3, 0, (i / 2) * 0.62 - 0.3), [Color(0.5, 0.15, 0.1), Color(0.2, 0.3, 0.4), Color(0.2, 0.2, 0.2)][i % 3])
	b.decal("decal_rust_leak", rb.center() + Vector3(0.6, 0, 0.5), Vector3(1.0, 0.3, 1.0), 0.0, Vector3.UP, Color(1, 1, 1, 0.8))
	_light(rb, "flicker", 1.4)


func _store(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for s: Dictionary in rb.fill(order[0], 1.4, 0.5, 0.1, 3):
		Props.shelf(b, s.pos, s.yaw, 1.4, 2.0, 0.48, 4, "boxes", &"galv")
	for s2: Dictionary in rb.fill(order[1], 1.4, 0.5, 0.1, 2):
		Props.shelf(b, s2.pos, s2.yaw, 1.4, 2.0, 0.48, 4, "boxes", &"galv")
	var hh := rb.slot(order[2], 0.5, 0.5)
	if not hh.is_empty():
		b.model(M % "hard_hat", (hh.pos as Vector3), b.rf(0, 360), 0.3, -1, false)
	if b.chance(0.6):
		b.model(M % "rope_coil", rb.center() + Vector3(b.rf(-0.5, 0.5), 0, b.rf(-0.5, 0.5)), b.rf(0, 360), 1.2, -1, true)
	_light(rb, "on", 1.4)


func _changing(rb: RoomBox) -> void:
	var order := rb.walls_by_length()
	for l: Dictionary in rb.fill(order[0], 0.5, 0.5, 0.0, 8):
		Props.locker(b, l.pos, l.yaw, b.chance(0.25))
	for g: Dictionary in rb.fill(order[1], 0.9, 0.3, 0.1, 3):
		Props.hanging_gear(b, (g.pos as Vector3) - (g.n as Vector3) * 0.15 + Vector3(0, 1.75, 0), g.yaw, "oilskin" if b.chance(0.6) else "survival_suit", 1.1)
	Props.bench(b, rb.center(), 0.0 if rb.a.size.x > rb.a.size.z else 90.0, minf(maxf(rb.a.size.x, rb.a.size.z) - 1.6, 2.4), false)
	for i in 3:
		b.model(M % "boots", rb.center() + Vector3(b.rf(-1, 1), 0, b.rf(-0.7, 0.7)), b.rf(0, 360), 0.42, 1, false)
	_light(rb, "on", 1.6)


func _machinery(rb: RoomBox, kind: String) -> void:
	var c := rb.center()
	var a := rb.a
	var h := rb.top - rb.y
	var along_x := a.size.x >= a.size.z
	match kind:
		"steering":
			k.cyl(&"paint_grey", c + Vector3(0, 0, 0), c + Vector3(0, h, 0), 0.35, 20, true, true)
			for s: float in [-1.0, 1.0]:
				k.box(&"paint_blue", c + Vector3(s * 1.2, 0.6, 0), Vector3(0.9, 1.2, 0.7), Basis.IDENTITY, true)
				k.cyl(&"chrome", c + Vector3(s * 0.75, 0.9, 0), c + Vector3(s * 0.35, 0.9, 0), 0.07, 10)
		"purifier":
			for i in 3:
				var p := Vector3(a.position.x + 1.0 + i * 1.5, rb.y, a.position.z + 1.2)
				k.box(&"paint_green", p + Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 1.0), Basis.IDENTITY, true)
				k.cyl(&"stainless", p + Vector3(0, 0.8, 0), p + Vector3(0, 1.6, 0), 0.32, 18, true, true)
				k.cone(&"stainless", p + Vector3(0, 1.6, 0), p + Vector3(0, 1.9, 0), 0.32, 0.1, 18)
				Props.gauge(b, p + Vector3(0, 1.2, 0.33), Vector3.BACK, 0.06)
				# outlet riser up into the header
				k.pipe(&"paint_green", PackedVector3Array([p + Vector3(0, 1.9, 0), p + Vector3(0, h - 0.35, 0), p + Vector3(0, h - 0.35, 1.0)]), 0.05, 10, 0.12)
			Props.pipe_run(b, PackedVector3Array([Vector3(a.position.x + 0.3, rb.top - 0.35, a.position.z + 2.2), Vector3(a.end.x - 0.3, rb.top - 0.35, a.position.z + 2.2)]), 0.06, &"paint_green", rb.top)
		_:
			# a row of pumps spread along the wall away from the door, each riser running up into a
			# header under the deckhead that leaves through the end wall
			var wall_z := a.end.z - 0.62 if along_x else 0.0
			var wall_x := a.end.x - 0.62 if not along_x else 0.0
			for d: Dictionary in rb.doors:
				if along_x and absf((d.pos as Vector3).z - a.end.z) < 0.5:
					wall_z = a.position.z + 0.62
				elif not along_x and absf((d.pos as Vector3).x - a.end.x) < 0.5:
					wall_x = a.position.x + 0.62
			var len := a.size.x if along_x else a.size.z
			var start := (a.position.x if along_x else a.position.z)
			var ax := Vector3.RIGHT if along_x else Vector3.BACK
			var n_in := (Vector3.FORWARD if wall_z > c.z else Vector3.BACK) if along_x else (Vector3.LEFT if wall_x > c.x else Vector3.RIGHT)
			var hy := h - 0.4
			var risers: Array[Vector3] = []
			for i in 3:
				var t := start + len * (i + 1) / 4.0
				var p2 := Vector3(t, rb.y, wall_z) if along_x else Vector3(wall_x, rb.y, t)
				k.box(&"paint_grey", p2 + Vector3(0, 0.15, 0), (ax * 1.1 + n_in * 0.62).abs() + Vector3(0, 0.3, 0), Basis.IDENTITY, true)
				k.cyl(&"paint_blue", p2 - ax * 0.35 + Vector3(0, 0.55, 0), p2 + ax * 0.25 + Vector3(0, 0.55, 0), 0.22, 16, true, true)
				k.cyl(&"paint_grey", p2 - ax * 0.52 + Vector3(0, 0.55, 0), p2 - ax * 0.35 + Vector3(0, 0.55, 0), 0.12, 12, true, true)
				var rs := p2 + ax * 0.38
				k.pipe(&"paint_grey", PackedVector3Array([rs + Vector3(0, 0.55, 0) - ax * 0.12, rs + Vector3(0, 0.55, 0), rs + Vector3(0, hy, 0)]), 0.07, 10, 0.14)
				Props.valve_wheel(b, rs + Vector3(0, 1.25, 0) + n_in * 0.1, n_in, 0.13, &"paint_red")
				Props.gauge(b, rs + Vector3(0, 1.7, 0) + n_in * 0.08, n_in, 0.06)
				risers.append(rs + Vector3(0, hy, 0))
			# header joining the risers, from the end wall to past the last pump
			var e0: Vector3 = risers[0]
			var e1: Vector3 = risers[risers.size() - 1]
			var dir := (e1 - e0).normalized()
			Props.pipe_run(b, PackedVector3Array([e0 - dir * (len * 0.25 + 0.3), e1 + dir * 0.6]), 0.09, &"paint_grey", rb.top, 1.4)
	b.puddle(c + Vector3(0.5, 0, 0.4), 1.2)
	# even light: two tubes and a soft fill, no hard cage shadows across the walls
	for i in 2:
		var t2 := (i + 1) / 3.0
		var lp := Vector3(lerpf(a.position.x, a.end.x, t2 if along_x else 0.5), rb.top - 0.02, lerpf(a.position.z, a.end.z, 0.5 if along_x else t2))
		b.fluoro(lp, not along_x, "on" if i == 0 else ("flicker" if kind == "pumproom" else "on"), i == 0, 2.2)
	b.omni(c + Vector3(0, h * 0.55, 0), LIGHT, 0.45, maxf(a.size.x, a.size.z) * 0.8, false)


# ------------------------------------------------------------------ big spaces

func big_spaces() -> void:
	match lay.zi:
		0: Spaces.hold(b, lay)
		1: Spaces.engine_room(b, lay)
		3: Spaces.wheelhouse(b, lay)
		ZoneDefs.TUTORIAL: Spaces.training(b, lay)
	Spaces.walkway_lights(b, lay)
