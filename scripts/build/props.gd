@tool
class_name Props
extends RefCounted
## Procedural furniture & equipment. Every function places one object at `pos` rotated by `yaw`
## (degrees, about Y). Local frame: +X = width, +Z = depth towards the user/front, origin on the floor.

const M := "res://assets/models/%s.glb"
const CW := 2.44               ## 20 ft container: width, height, length
const CH := 2.59
const CL := 6.06


static func _at(b: ShipBuilder, pos: Vector3, yaw: float) -> Kit:
	b.k.push_at(pos, yaw)
	return b.k


# ------------------------------------------------------------------ cabins

## Steel bunk with 1-2 berths, curtain rail and ladder. Footprint 0.95 x 2.05, long side along X.
static func bunk(b: ShipBuilder, pos: Vector3, yaw: float, tiers := 2, o := {}) -> void:
	var k := _at(b, pos, yaw)
	var w := 2.05
	var d := 0.95
	var frame: StringName = o.get("frame", &"wood")
	var levels := [0.38, 1.38] if tiers == 2 else [0.45]
	k.surface = Kit.SURF_WOOD
	for li in levels.size():
		var y: float = levels[li]
		k.box(frame, Vector3(0, y - 0.1, 0), Vector3(w, 0.06, d), Basis.IDENTITY, true)
		# lee board on the open side
		k.box(frame, Vector3(0, y + 0.08, d * 0.5 - 0.02), Vector3(w, 0.26 if li > 0 else 0.18, 0.035), Basis.IDENTITY, true)
		# drawers under lower bunk
		if li == 0:
			k.box(frame, Vector3(0, y * 0.5 - 0.06, 0), Vector3(w, y - 0.15, d - 0.04), Basis.IDENTITY, true)
			for dx: float in [-0.5, 0.5]:
				k.box(&"paint_grey", Vector3(dx, 0.17, d * 0.5 - 0.01), Vector3(0.18, 0.025, 0.02), Basis.IDENTITY, false)
		if not o.get("stripped", false) or li > 0:
			var mattress_mat: StringName = &"fabric"
			k.push_tint(Color(0.62, 0.64, 0.66))
			k.box(mattress_mat, Vector3(0, y + 0.03, -0.02), Vector3(w - 0.08, 0.14, d - 0.12), Basis.IDENTITY, false)
			k.pop_tint()
	# end panels
	var top: float = levels[-1] + 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(frame, Vector3(sx * (w * 0.5 + 0.02), top * 0.5, 0), Vector3(0.04, top, d), Basis.IDENTITY, true)
	if tiers == 2:
		# top panel / ceiling of upper berth + curtain rail
		k.pipe(&"chrome", PackedVector3Array([Vector3(-w * 0.5, top - 0.05, d * 0.5 + 0.03), Vector3(w * 0.5, top - 0.05, d * 0.5 + 0.03)]), 0.008, 6)
		# ladder at foot
		for i in 3:
			var yy := 0.55 + i * 0.32
			k.cyl(&"chrome", Vector3(w * 0.5 - 0.35, yy, d * 0.5 + 0.06), Vector3(w * 0.5 - 0.05, yy, d * 0.5 + 0.06), 0.012, 6)
		# half-drawn curtain on the upper berth
		k.push_tint(Color(0.35, 0.42, 0.48))
		for i in 7:
			var x := -w * 0.5 + 0.08 + i * 0.075
			var z := d * 0.5 + 0.03 + (0.02 if i % 2 == 0 else -0.02)
			k.box(&"fabric", Vector3(x, levels[1] + 0.25, z), Vector3(0.08, 0.6, 0.012), Basis(Vector3.UP, 0.5 if i % 2 == 0 else -0.5), false)
		k.pop_tint()
	k.surface = Kit.SURF_METAL
	k.pop()
	# blanket + pillow (tripo) or a crumpled procedural fallback
	if not o.get("stripped", false):
		var has_blanket := ResourceLoader.exists(M % "blanket")
		for li in levels.size():
			var top_y: float = levels[li] + 0.1
			var bp := pos + Vector3(b.rf(-0.1, 0.1), top_y, -0.03).rotated(Vector3.UP, deg_to_rad(yaw))
			if has_blanket:
				b.model(M % "blanket", bp, yaw + b.rf(-4, 4) + (180.0 if b.chance(0.5) else 0.0), 1.85, 0, false, Vector3.ZERO, 0.45)
			else:
				k = _at(b, pos, yaw)
				k.push_tint(Color(0.42, 0.44, 0.46).darkened(b.rf(0, 0.3)))
				for i in 5:
					k.box(&"fabric", Vector3(b.rf(-0.7, 0.5), top_y + 0.03 + i * 0.012, b.rf(-0.12, 0.08)), Vector3(b.rf(0.4, 0.8), 0.05, b.rf(0.5, 0.75)),
						Basis(Vector3.UP, b.rf(-0.3, 0.3)) * Basis(Vector3.RIGHT, b.rf(-0.08, 0.08)), false)
				k.pop_tint()
				k.push_tint(Color(0.85, 0.84, 0.8))
				k.box(&"fabric", Vector3(-0.8, top_y + 0.06, -0.05), Vector3(0.3, 0.1, 0.5), Basis(Vector3.UP, b.rf(-0.2, 0.2)), false)
				k.pop_tint()
				k.pop()


static func locker(b: ShipBuilder, pos: Vector3, yaw: float, open := false, w := 0.5, h := 1.85, d := 0.5, mat: StringName = &"paint_grey") -> void:
	var k := _at(b, pos, yaw)
	k.box(mat, Vector3(0, h * 0.5, -0.01), Vector3(w, h, d - 0.02), Basis.IDENTITY, true, 1.0, Kit.FACE_PZ)
	if open:
		# open carcass: back + interior shelf, door swung out
		k.box(&"paint_black", Vector3(0, h * 0.5, d * 0.5 - 0.03), Vector3(w - 0.04, h - 0.04, 0.01), Basis.IDENTITY, false)
		k.box(mat, Vector3(0, h - 0.35, 0), Vector3(w - 0.04, 0.02, d - 0.06), Basis.IDENTITY, false)
		k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(-110)), Vector3(w * 0.5, 0, d * 0.5)))
		k.box(mat, Vector3(-w * 0.5, h * 0.5, 0.01), Vector3(w - 0.01, h - 0.02, 0.02), Basis.IDENTITY, true)
		k.pop()
		# hanging clothes inside
		k.push_tint(Color(0.2, 0.22, 0.3))
		k.box(&"fabric", Vector3(0.05, h - 0.75, 0.0), Vector3(0.36, 0.7, 0.12), Basis(Vector3.UP, 0.2), false)
		k.pop_tint()
	else:
		k.box(mat, Vector3(0, h * 0.5, d * 0.5 - 0.01), Vector3(w - 0.01, h - 0.02, 0.02), Basis.IDENTITY, false)
		for i in 5:
			k.box(&"paint_black", Vector3(0, h - 0.18 - i * 0.03, d * 0.5 + 0.001), Vector3(w * 0.5, 0.012, 0.004), Basis.IDENTITY, false)
		k.box(&"chrome", Vector3(w * 0.32, h * 0.52, d * 0.5 + 0.02), Vector3(0.03, 0.14, 0.03), Basis.IDENTITY, false)
	k.pop()


static func desk(b: ShipBuilder, pos: Vector3, yaw: float, w := 1.0, d := 0.55, lamp := true) -> void:
	var k := _at(b, pos, yaw)
	k.surface = Kit.SURF_WOOD
	k.box(&"wood", Vector3(0, 0.74, 0), Vector3(w, 0.035, d), Basis.IDENTITY, true)
	k.box(&"wood", Vector3(w * 0.5 - 0.22, 0.36, 0), Vector3(0.42, 0.72, d - 0.04), Basis.IDENTITY, true)
	k.box(&"wood", Vector3(-w * 0.5 + 0.02, 0.36, 0), Vector3(0.03, 0.72, d - 0.04), Basis.IDENTITY, true)
	for i in 3:
		k.box(&"chrome", Vector3(w * 0.5 - 0.22, 0.6 - i * 0.22, d * 0.5 - 0.005), Vector3(0.1, 0.015, 0.02), Basis.IDENTITY, false)
	# clutter: papers, mug, book
	k.push_tint(Color(0.85, 0.83, 0.76))
	for i in 4:
		k.box(&"plastic", Vector3(b.rf(-0.3, 0.2), 0.76 + i * 0.002, b.rf(-0.12, 0.1)), Vector3(0.21, 0.002, 0.297), Basis(Vector3.UP, b.rf(-0.6, 0.6)), false)
	k.pop_tint()
	k.push_tint(Color(0.55, 0.12, 0.1))
	k.cyl(&"plastic", Vector3(0.3, 0.757, 0.12), Vector3(0.3, 0.86, 0.12), 0.04, 10)
	k.pop_tint()
	k.push_tint(Color(0.15, 0.2, 0.3))
	k.box(&"fabric", Vector3(-0.35, 0.79, -0.15), Vector3(0.17, 0.05, 0.24), Basis(Vector3.UP, 0.3), false)
	k.pop_tint()
	k.surface = Kit.SURF_METAL
	k.pop()
	if lamp:
		var lp := pos + Vector3(-w * 0.35, 0.757, -d * 0.3).rotated(Vector3.UP, deg_to_rad(yaw))
		desk_lamp(b, lp, yaw + 30.0)


static func desk_lamp(b: ShipBuilder, pos: Vector3, yaw: float, on := true) -> void:
	var k := _at(b, pos, yaw)
	k.cyl(&"paint_black", Vector3.ZERO, Vector3(0, 0.02, 0), 0.07, 12)
	k.pipe(&"paint_black", PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, 0.3, -0.05), Vector3(0, 0.38, 0.12)]), 0.008, 6, 0.04)
	k.cone(&"paint_green", Vector3(0, 0.4, 0.12), Vector3(0, 0.3, 0.2), 0.03, 0.08, 12, false)
	k.pop()
	if on:
		var lp := pos + Vector3(0, 0.3, 0.19).rotated(Vector3.UP, deg_to_rad(yaw))
		var l := b.spot(lp, Vector3(0, -1, 0.5).rotated(Vector3.UP, deg_to_rad(yaw)), Color(1.0, 0.7, 0.42), 1.6, 4.0, 65.0, true)
		l.light_size = 0.04
		b.omni(lp + Vector3(0, 0.1, 0), Color(1.0, 0.7, 0.42), 0.25, 2.5, false)


static func chair(b: ShipBuilder, pos: Vector3, yaw: float, tipped := false) -> void:
	var k := b.k
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	if tipped:
		xf = xf * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-88)), Vector3(0, 0.22, 0.05))
	k.push(xf)
	k.surface = Kit.SURF_METAL
	for sx: float in [-0.2, 0.2]:
		for sz: float in [-0.2, 0.2]:
			k.cyl(&"chrome", Vector3(sx, 0, sz), Vector3(sx, 0.45, sz), 0.013, 6, true, true)
	k.box(&"leather", Vector3(0, 0.47, 0), Vector3(0.44, 0.06, 0.44), Basis.IDENTITY, true)
	for sx: float in [-0.2, 0.2]:
		k.cyl(&"chrome", Vector3(sx, 0.45, -0.2), Vector3(sx, 0.9, -0.22), 0.012, 6)
	k.box(&"leather", Vector3(0, 0.78, -0.22), Vector3(0.42, 0.22, 0.04), Basis.IDENTITY, false)
	k.pop()


static func table(b: ShipBuilder, pos: Vector3, yaw: float, w: float, d: float, h := 0.74, top: StringName = &"wood", fiddle := true) -> void:
	var k := _at(b, pos, yaw)
	k.surface = Kit.SURF_WOOD
	k.box(top, Vector3(0, h, 0), Vector3(w, 0.04, d), Basis.IDENTITY, true)
	k.cyl(&"stainless", Vector3(0, 0, 0), Vector3(0, h - 0.02, 0), 0.05, 10, true, true)
	k.box(&"stainless", Vector3(0, 0.01, 0), Vector3(w * 0.5, 0.02, d * 0.5), Basis.IDENTITY, false)
	if fiddle:
		# raised edge so plates don't slide off in a seaway
		for s: float in [-1.0, 1.0]:
			k.box(&"stainless", Vector3(0, h + 0.035, s * d * 0.5), Vector3(w, 0.035, 0.015), Basis.IDENTITY, false)
			k.box(&"stainless", Vector3(s * w * 0.5, h + 0.035, 0), Vector3(0.015, 0.035, d), Basis.IDENTITY, false)
	k.surface = Kit.SURF_METAL
	k.pop()


static func bench(b: ShipBuilder, pos: Vector3, yaw: float, length: float, back := true) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.2, 0), Vector3(length, 0.4, 0.42), Basis.IDENTITY, true)
	k.box(&"leather", Vector3(0, 0.45, 0.02), Vector3(length, 0.1, 0.46), Basis.IDENTITY, true)
	if back:
		k.box(&"leather", Vector3(0, 0.78, -0.21), Vector3(length, 0.5, 0.1), Basis(Vector3.RIGHT, -0.12), true)
	k.pop()


## Shelf unit with random contents. fill: boxes, cans, books, linen, none
static func shelf(b: ShipBuilder, pos: Vector3, yaw: float, w: float, h: float, d: float, levels: int, fill := "boxes", mat: StringName = &"galv") -> void:
	var k := _at(b, pos, yaw)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(mat, Vector3(sx * (w * 0.5 - 0.02), h * 0.5, sz * (d * 0.5 - 0.02)), Vector3(0.035, h, 0.035), Basis.IDENTITY, false)
	k.col_box(Vector3(0, h * 0.5, 0), Vector3(w, h, d))
	for i in levels:
		var y := 0.12 + (h - 0.2) * i / maxf(levels - 1, 1)
		k.box(mat, Vector3(0, y, 0), Vector3(w, 0.02, d), Basis.IDENTITY, false)
		# sea rail
		k.cyl(mat, Vector3(-w * 0.5, y + 0.08, d * 0.5 - 0.01), Vector3(w * 0.5, y + 0.08, d * 0.5 - 0.01), 0.006, 4)
		if i == levels - 1 and levels > 1:
			continue
		var x := -w * 0.5 + 0.05
		var gap := (h - 0.2) / maxf(levels - 1, 1) - 0.08
		while x < w * 0.5 - 0.1:
			match fill:
				"boxes":
					var bw := b.rf(0.18, 0.4)
					var bh := minf(b.rf(0.12, 0.3), gap)
					k.push_tint(Color(0.55, 0.43, 0.3).lerp(Color(0.8, 0.78, 0.7), b.rf(0, 0.6)))
					k.box(&"cardboard", Vector3(x + bw * 0.5, y + 0.01 + bh * 0.5, b.rf(-0.04, 0.04)), Vector3(bw - 0.02, bh, d - 0.1), Basis(Vector3.UP, b.rf(-0.08, 0.08)), false)
					k.pop_tint()
					x += bw + b.rf(0.0, 0.1)
				"cans":
					var cr := 0.04
					k.push_tint(Color.from_hsv(b.rf(0, 1), b.rf(0.3, 0.7), b.rf(0.4, 0.8)))
					for row in 2:
						k.cyl(&"chrome" if b.chance(0.3) else &"plastic", Vector3(x + cr, y + 0.01, -0.06 + row * 0.12), Vector3(x + cr, y + 0.13, -0.06 + row * 0.12), cr, 10)
					k.pop_tint()
					x += cr * 2.0 + 0.01
				"books":
					var bt := b.rf(0.025, 0.06)
					var bh2 := minf(b.rf(0.18, 0.28), gap)
					k.push_tint(Color.from_hsv(b.rf(0, 1), b.rf(0.2, 0.6), b.rf(0.15, 0.5)))
					var lean := b.rf(-0.1, 0.1) if b.chance(0.2) else 0.0
					k.box(&"fabric", Vector3(x + bt * 0.5, y + 0.01 + bh2 * 0.5, 0), Vector3(bt, bh2, d * 0.7), Basis(Vector3.BACK, lean), false)
					k.pop_tint()
					x += bt + 0.003
				"linen":
					var lw := b.rf(0.3, 0.45)
					k.push_tint(Color(0.85, 0.85, 0.82).darkened(b.rf(0, 0.3)))
					for s in int(b.rf(2, 6)):
						k.box(&"fabric", Vector3(x + lw * 0.5, y + 0.03 + s * 0.05, 0), Vector3(lw, 0.05, d - 0.1), Basis(Vector3.UP, b.rf(-0.05, 0.05)), false)
					k.pop_tint()
					x += lw + 0.04
				_:
					x = w
	k.pop()


static func sink(b: ShipBuilder, pos: Vector3, yaw: float, mirror := true, cracked := false) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"stainless", Vector3(0, 0.82, 0), Vector3(0.55, 0.06, 0.45), Basis.IDENTITY, true)
	k.box(&"plastic", Vector3(0, 0.79, 0.0), Vector3(0.42, 0.04, 0.32), Basis.IDENTITY, false)
	k.cyl(&"chrome", Vector3(0, 0.85, -0.17), Vector3(0, 1.0, -0.17), 0.015, 8)
	k.pipe(&"chrome", PackedVector3Array([Vector3(0, 1.0, -0.17), Vector3(0, 1.02, -0.08), Vector3(0, 0.95, -0.06)]), 0.01, 6, 0.04)
	k.pipe(&"chrome", PackedVector3Array([Vector3(0, 0.76, 0), Vector3(0, 0.5, 0), Vector3(0, 0.45, -0.22)]), 0.02, 8, 0.06)
	if mirror:
		k.box(&"stainless", Vector3(0, 1.55, -0.215), Vector3(0.52, 0.72, 0.02), Basis.IDENTITY, false)
		k.box(&"mirror", Vector3(0, 1.55, -0.2), Vector3(0.46, 0.66, 0.01), Basis.IDENTITY, false)
	k.pop()
	if mirror and cracked:
		b.decal("decal_scratches", pos + Vector3(0.05, 1.6, -0.19).rotated(Vector3.UP, deg_to_rad(yaw)), Vector3(0.4, 0.1, 0.5), 20.0,
			Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(yaw)), Color(0.4, 0.4, 0.4))


static func toilet(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.surface = Kit.SURF_TILE
	k.cyl(&"plastic", Vector3(0, 0, 0.0), Vector3(0, 0.38, 0.05), 0.17, 14, true, true)
	k.sphere(&"plastic", Vector3(0, 0.38, 0.12), 0.2, 6, 12, Vector3(0.95, 0.25, 1.15))
	k.box(&"plastic", Vector3(0, 0.6, -0.17), Vector3(0.38, 0.4, 0.16), Basis.IDENTITY, true)
	k.box(&"stainless", Vector3(0.12, 0.83, -0.17), Vector3(0.05, 0.02, 0.05), Basis.IDENTITY, false)
	k.surface = Kit.SURF_METAL
	k.pop()


static func partition(b: ShipBuilder, a: Vector3, c: Vector3, h := 1.9, gap := 0.15, mat: StringName = &"stainless") -> void:
	var d := c - a
	var mid := (a + c) * 0.5
	b.k.box(mat, mid + Vector3(0, gap + (h - gap) * 0.5, 0), Vector3(0.03, h - gap, d.length()), ShipBuilder.facing(d), true)


## Galley counter run (base cabinets + top) along a line. Front faces +Z locally.
static func counter(b: ShipBuilder, pos: Vector3, yaw: float, length: float, d := 0.62, h := 0.9) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"stainless", Vector3(0, h * 0.5 - 0.02, 0), Vector3(length, h - 0.1, d - 0.04), Basis.IDENTITY, true)
	k.box(&"stainless", Vector3(0, h - 0.015, 0.01), Vector3(length + 0.02, 0.03, d), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 0.05, -0.02), Vector3(length, 0.1, d - 0.1), Basis.IDENTITY, false)
	var n := int(length / 0.6)
	for i in n:
		var x := -length * 0.5 + 0.3 + i * 0.6
		k.box(&"chrome", Vector3(x, h - 0.12, d * 0.5 - 0.01), Vector3(0.14, 0.02, 0.03), Basis.IDENTITY, false)
		k.box(&"stainless", Vector3(x + 0.3, h * 0.45, d * 0.5 - 0.019), Vector3(0.004, h - 0.3, 0.004), Basis.IDENTITY, false)
	k.pop()


static func stove(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"stainless", Vector3(0, 0.44, 0), Vector3(0.9, 0.88, 0.7), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 0.89, 0), Vector3(0.86, 0.02, 0.66), Basis.IDENTITY, false)
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.15, 0.15]:
			k.torus(&"paint_black", Vector3(x, 0.91, z), Vector3.UP, 0.09, 0.012, 14, 4)
	# sea rails / pot fiddles
	k.pipe(&"chrome", PackedVector3Array([Vector3(-0.45, 0.95, 0.35), Vector3(0.45, 0.95, 0.35), Vector3(0.45, 0.95, -0.33), Vector3(-0.45, 0.95, -0.33), Vector3(-0.45, 0.95, 0.35)]), 0.008, 6, 0.04)
	k.box(&"paint_black", Vector3(0, 0.45, 0.351), Vector3(0.7, 0.4, 0.01), Basis.IDENTITY, false)
	for i in 5:
		k.cyl(&"paint_black", Vector3(-0.3 + i * 0.15, 0.78, 0.35), Vector3(-0.3 + i * 0.15, 0.78, 0.39), 0.022, 8)
	# pot left on the hob
	k.cyl(&"stainless", Vector3(0.22, 0.92, 0.15), Vector3(0.22, 1.08, 0.15), 0.12, 16, true)
	k.pop()


static func fridge(b: ShipBuilder, pos: Vector3, yaw: float, w := 0.75, h := 1.9) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"stainless", Vector3(0, h * 0.5, 0), Vector3(w, h, 0.7), Basis.IDENTITY, true)
	k.box(&"stainless", Vector3(0, h * 0.62, 0.352), Vector3(w - 0.02, 0.01, 0.01), Basis.IDENTITY, false)
	k.box(&"chrome", Vector3(w * 0.38, h * 0.75, 0.37), Vector3(0.03, 0.3, 0.03), Basis.IDENTITY, false)
	k.box(&"chrome", Vector3(w * 0.38, h * 0.4, 0.37), Vector3(0.03, 0.3, 0.03), Basis.IDENTITY, false)
	k.pop()


static func hood(b: ShipBuilder, pos: Vector3, yaw: float, w := 1.6) -> void:
	var k := _at(b, pos, yaw)
	var pts := PackedVector2Array([Vector2(-0.35, 0.0), Vector2(0.35, 0.0), Vector2(0.15, 0.45), Vector2(-0.15, 0.45)])
	k.extrude(&"stainless", pts, Vector3(-w * 0.5, 0, 0), Vector3(0, 0, 1), Vector3.UP, w)
	k.pop()


static func sofa(b: ShipBuilder, pos: Vector3, yaw: float, length := 1.9, col := Color(0.32, 0.3, 0.27)) -> void:
	var k := _at(b, pos, yaw)
	k.surface = Kit.SURF_SOFT
	k.push_tint(col)
	k.box(&"fabric", Vector3(0, 0.22, 0), Vector3(length, 0.3, 0.85), Basis.IDENTITY, true)
	for i in 3:
		var cw := (length - 0.3) / 3.0
		k.box(&"fabric", Vector3(-length * 0.5 + 0.15 + cw * (i + 0.5), 0.44, 0.05), Vector3(cw - 0.02, 0.14, 0.7), Basis(Vector3.RIGHT, b.rf(-0.05, 0.05)), false)
		k.box(&"fabric", Vector3(-length * 0.5 + 0.15 + cw * (i + 0.5), 0.72, -0.3), Vector3(cw - 0.03, 0.42, 0.18), Basis(Vector3.RIGHT, -0.18 + b.rf(-0.05, 0.05)), false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"fabric", Vector3(sx * (length * 0.5 - 0.075), 0.4, 0), Vector3(0.15, 0.55, 0.85), Basis.IDENTITY, true)
	k.box(&"fabric", Vector3(0, 0.6, -0.36), Vector3(length, 0.75, 0.14), Basis.IDENTITY, true)
	k.pop_tint()
	k.surface = Kit.SURF_METAL
	k.pop()


## Small CRT on a bracket showing static, glowing into the room.
static func crt_tv(b: ShipBuilder, pos: Vector3, yaw: float, light := true) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"paint_black", Vector3(0, 0.0, 0), Vector3(0.52, 0.42, 0.42), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, -0.02, -0.28), Vector3(0.36, 0.3, 0.2), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, -0.24, -0.1), Vector3(0.4, 0.03, 0.5), Basis.IDENTITY, false)
	k.pop()
	var screen := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.32)
	screen.mesh = qm
	screen.material_override = b.mats.get_mat(&"screen_static")
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = pos + Vector3(0, 0.01, 0.212).rotated(Vector3.UP, deg_to_rad(yaw))
	screen.rotation = Vector3(0, deg_to_rad(yaw), 0)
	b.dyn_root.add_child(screen)
	if light:
		var l := b.spot(screen.position + Vector3(0, 0, 0.05).rotated(Vector3.UP, deg_to_rad(yaw)), Vector3(0, -0.15, 1).rotated(Vector3.UP, deg_to_rad(yaw)),
			Color(0.65, 0.75, 1.0), 1.4, 6.0, 70.0, true)
		l.light_size = 0.3
		var f: Node = ShipBuilder.FlickerScript.new()
		f.set(&"mode", "tv")
		f.set(&"lights", [l])
		screen.add_child(f)


static func washing_machine(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"plastic", Vector3(0, 0.43, 0), Vector3(0.6, 0.86, 0.6), Basis.IDENTITY, true)
	k.torus(&"chrome", Vector3(0, 0.45, 0.305), Vector3.BACK, 0.17, 0.02, 20, 6)
	k.cyl(&"glass_dirty", Vector3(0, 0.45, 0.3), Vector3(0, 0.45, 0.31), 0.16, 20)
	k.box(&"paint_grey", Vector3(0, 0.8, 0.3), Vector3(0.56, 0.08, 0.01), Basis.IDENTITY, false)
	k.cyl(&"chrome", Vector3(0.18, 0.8, 0.3), Vector3(0.18, 0.8, 0.32), 0.025, 10)
	k.pop()


static func radiator(b: ShipBuilder, pos: Vector3, yaw: float, length := 1.0, glow := false) -> void:
	var k := _at(b, pos, yaw)
	var fins := int(length / 0.06)
	for i in fins:
		var x := -length * 0.5 + i * 0.06
		k.box(&"paint_grey", Vector3(x, 0.45, 0), Vector3(0.025, 0.55, 0.1), Basis.IDENTITY, false)
	k.cyl(&"paint_grey", Vector3(-length * 0.5, 0.2, 0), Vector3(length * 0.5, 0.2, 0), 0.025, 8)
	k.cyl(&"paint_grey", Vector3(-length * 0.5, 0.7, 0), Vector3(length * 0.5, 0.7, 0), 0.025, 8)
	k.col_box(Vector3(0, 0.45, 0), Vector3(length, 0.6, 0.12))
	if glow:
		k.box(&"heater_glow", Vector3(0, 0.45, -0.02), Vector3(length - 0.1, 0.4, 0.02), Basis.IDENTITY, false)
	k.pop()


## Valve hand wheel facing direction n.
static func valve_wheel(b: ShipBuilder, pos: Vector3, n: Vector3, r := 0.12, mat: StringName = &"paint_red") -> void:
	var k := b.k
	k.push(Transform3D(ShipBuilder.facing_any(-n), pos))
	k.torus(mat, Vector3.ZERO, Vector3.FORWARD, r, r * 0.12, 18, 6)
	for i in 5:
		var a := TAU * i / 5.0
		k.cyl(mat, Vector3.ZERO, Vector3(cos(a), sin(a), 0) * r, r * 0.07, 5, false)
	k.cyl(&"galv", Vector3(0, 0, 0.02), Vector3(0, 0, 0.18), 0.02, 8)
	k.cyl(mat, Vector3(0, 0, -0.01), Vector3(0, 0, 0.03), r * 0.18, 8)
	k.pop()


static func gauge(b: ShipBuilder, pos: Vector3, n: Vector3, r := 0.07) -> void:
	var k := b.k
	k.push(Transform3D(ShipBuilder.facing_any(-n), pos))
	k.cyl(&"chrome", Vector3(0, 0, 0.03), Vector3(0, 0, -0.01), r + 0.01, 16)
	k.cyl(&"galv", Vector3(0, 0, 0.03), Vector3(0, 0, 0.12), 0.012, 6)
	k.pop()
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(r * 2.0, r * 2.0)
	face.mesh = qm
	face.material_override = b.mats.get_mat(&"gauge")
	b.dyn_root.add_child(face)
	face.global_transform = Transform3D(ShipBuilder.facing_any(-n), pos + n * 0.012)
	# needle
	var needle := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.006, r * 0.8, 0.003)
	needle.mesh = bm
	needle.material_override = b.mats.get_mat(&"black")
	face.add_child(needle)
	needle.position = Vector3(0, 0, 0.004)
	needle.rotation = Vector3(0, 0, b.rf(-2.0, 1.2))
	var piv := Node3D.new()
	face.add_child(piv)
	needle.reparent(piv)
	needle.position = Vector3(0, r * 0.35, 0.004)
	piv.rotation = Vector3(0, 0, b.rf(-2.2, 1.6))


## Pipe run with hanger straps up to `ceiling_y`. Returns nothing; corners get elbows.
static func pipe_run(b: ShipBuilder, pts: PackedVector3Array, r: float, mat: StringName, ceiling_y := NAN, hanger_step := 1.6, flanges := true) -> void:
	var k := b.k
	var path := k.pipe(mat, pts, r, 12 if r > 0.04 else 8)
	var dist := 0.0
	var next_hanger := hanger_step * 0.5
	var next_flange := 3.0 + b.rf(0, 2)
	for i in path.size() - 1:
		var a := path[i]
		var c := path[i + 1]
		var seg := a.distance_to(c)
		var dir := (c - a) / maxf(seg, 0.0001)
		while next_hanger < dist + seg:
			var p := a + dir * (next_hanger - dist)
			if not is_nan(ceiling_y) and absf(dir.y) < 0.3:
				k.box(&"galv", Vector3(p.x, (ceiling_y + p.y) * 0.5, p.z), Vector3(0.03, ceiling_y - p.y, 0.03), Basis.IDENTITY, false)
				k.torus(&"galv", p, dir, r + 0.012, 0.007, 12, 4, PI)
			next_hanger += hanger_step
		while flanges and next_flange < dist + seg:
			var p2 := a + dir * (next_flange - dist)
			k.cyl(mat, p2 - dir * 0.02, p2 + dir * 0.02, r * 1.45, 12)
			next_flange += b.rf(2.5, 5.0)
		dist += seg


static func cable_tray(b: ShipBuilder, a: Vector3, c: Vector3, w := 0.3, cables := 7) -> void:
	var k := b.k
	var d := c - a
	var bs := ShipBuilder.facing(d)
	k.push(Transform3D(bs, (a + c) * 0.5))
	var len := d.length()
	k.box(&"galv", Vector3(0, 0, 0), Vector3(w, 0.01, len), Basis.IDENTITY, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(sx * w * 0.5, 0.03, 0), Vector3(0.01, 0.06, len), Basis.IDENTITY, false)
	for i in cables:
		var x := -w * 0.4 + w * 0.8 * i / maxf(cables - 1, 1)
		var rr := b.rf(0.008, 0.018)
		var sag := PackedVector3Array()
		for s in 9:
			var z := -len * 0.5 + len * s / 8.0
			sag.append(Vector3(x + b.rf(-0.01, 0.01), 0.005 + rr + (0.012 if i % 3 == 0 else 0.0), z))
		k.push_tint(Color(0.15, 0.15, 0.15) if i % 4 != 2 else Color(0.5, 0.42, 0.1))
		k.sweep(&"rubber", sag, rr, 5, false, false)
		k.pop_tint()
	k.pop()


static func vent_duct(b: ShipBuilder, a: Vector3, c: Vector3, w := 0.4, h := 0.25) -> void:
	var d := c - a
	var bs := ShipBuilder.facing(d)
	b.k.box(&"galv", (a + c) * 0.5, Vector3(w, h, d.length()), bs, false)
	var n := int(d.length() / 1.2)
	for i in n + 1:
		var p := a + d * (float(i) / maxf(n, 1))
		b.k.box(&"galv", p, Vector3(w + 0.03, h + 0.03, 0.03), bs, false)


static func fish_tote(b: ShipBuilder, pos: Vector3, yaw: float, col := Color(0.18, 0.32, 0.55), fish := 0) -> void:
	var k := _at(b, pos, yaw)
	k.push_tint(col)
	var w := 0.8
	var d := 0.5
	var h := 0.35
	k.box(&"plastic", Vector3(0, 0.02, 0), Vector3(w - 0.06, 0.04, d - 0.06), Basis.IDENTITY, true)
	for s: float in [-1.0, 1.0]:
		k.box(&"plastic", Vector3(s * (w * 0.5 - 0.02), h * 0.5, 0), Vector3(0.03, h, d), Basis(Vector3.BACK, s * 0.06), true)
		k.box(&"plastic", Vector3(0, h * 0.5, s * (d * 0.5 - 0.02)), Vector3(w, h, 0.03), Basis(Vector3.RIGHT, -s * 0.06), true)
		k.box(&"plastic", Vector3(s * (w * 0.5 - 0.02), h * 0.65, 0), Vector3(0.04, 0.05, 0.16), Basis.IDENTITY, false)
	k.pop_tint()
	k.pop()
	for i in fish:
		var fp := pos + Vector3(b.rf(-0.25, 0.25), 0.08 + i * 0.03, b.rf(-0.12, 0.12)).rotated(Vector3.UP, deg_to_rad(yaw))
		b.model(M % "cod", fp, b.rf(0, 360), b.rf(0.55, 0.75), -1, false, Vector3(b.rf(-15, 15), 0, b.rf(-20, 20)))


static func barrel(b: ShipBuilder, pos: Vector3, col := Color(0.25, 0.32, 0.4), lying := false) -> void:
	var k := b.k
	var xf := Transform3D(Basis.IDENTITY, pos)
	if lying:
		xf = Transform3D(Basis(Vector3.BACK, PI * 0.5), pos + Vector3(0, 0.29, 0))
	k.push(xf)
	k.push_tint(col)
	var h := 0.88
	var y0 := 0.0 if not lying else -h * 0.5
	k.cyl(&"paint_blue", Vector3(0, y0, 0), Vector3(0, y0 + h, 0), 0.29, 18, true, true)
	for yy: float in [0.3, 0.58]:
		k.torus(&"paint_blue", Vector3(0, y0 + yy, 0), Vector3.UP, 0.293, 0.012, 20, 4)
	k.pop_tint()
	k.pop()


static func extinguisher(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"paint_black", Vector3(0, 0.9, -0.03), Vector3(0.2, 0.06, 0.06), Basis.IDENTITY, false)
	k.pop()
	var m := b.model(M % "extinguisher", pos + Vector3(0, 0.38, 0.05).rotated(Vector3.UP, deg_to_rad(yaw)), yaw, 0.62, 1, false)
	if m == null:
		var k2 := _at(b, pos, yaw)
		k2.cyl(&"paint_red", Vector3(0, 0.38, 0.07), Vector3(0, 0.9, 0.07), 0.08, 14, true)
		k2.pop()


## Red fire-alarm call point and hose cabinet, mounted on a wall facing +Z locally.
static func fire_point(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"paint_red", Vector3(0, 1.45, 0.04), Vector3(0.12, 0.12, 0.06), Basis.IDENTITY, false)
	k.box(&"glass", Vector3(0, 1.45, 0.072), Vector3(0.08, 0.08, 0.005), Basis.IDENTITY, false)
	k.box(&"paint_red", Vector3(0, 0.9, 0.12), Vector3(0.7, 0.75, 0.24), Basis.IDENTITY, true)
	k.box(&"glass_dirty", Vector3(0, 0.92, 0.245), Vector3(0.6, 0.6, 0.01), Basis.IDENTITY, false)
	k.push_tint(Color(0.85, 0.15, 0.1))
	k.torus(&"rubber", Vector3(0, 0.92, 0.13), Vector3.BACK, 0.2, 0.035, 18, 6)
	k.torus(&"rubber", Vector3(0, 0.92, 0.13), Vector3.BACK, 0.13, 0.035, 18, 6)
	k.pop_tint()
	k.pop()


## Small framed paper notices / photos on a wall facing +Z locally.
static func notices(b: ShipBuilder, pos: Vector3, yaw: float, count := 4, w := 0.9) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"wood", Vector3(0, 0, 0.01), Vector3(w, 0.6, 0.02), Basis.IDENTITY, false)
	k.push_tint(Color(0.86, 0.84, 0.76))
	for i in count:
		k.box(&"plastic", Vector3(b.rf(-w * 0.35, w * 0.35), b.rf(-0.15, 0.15), 0.022 + i * 0.001), Vector3(0.21, 0.297, 0.002), Basis(Vector3.BACK, b.rf(-0.15, 0.15)), false)
	k.pop_tint()
	k.pop()


## Wall clock with hands frozen at a random time.
static func clock(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.cyl(&"chrome", Vector3(0, 0, 0), Vector3(0, 0, 0.05), 0.15, 24, true)
	k.push_tint(Color(0.9, 0.88, 0.8))
	k.cyl(&"plastic", Vector3(0, 0, 0.05), Vector3(0, 0, 0.052), 0.135, 24, true)
	k.pop_tint()
	for i in 12:
		var a := TAU * i / 12.0
		k.box(&"paint_black", Vector3(sin(a) * 0.115, cos(a) * 0.115, 0.054), Vector3(0.008, 0.025 if i % 3 == 0 else 0.012, 0.002), Basis(Vector3.BACK, -a), false)
	var hr := b.rf(0, TAU)
	var mn := b.rf(0, TAU)
	k.box(&"paint_black", Vector3(sin(hr) * 0.03, cos(hr) * 0.03, 0.056), Vector3(0.012, 0.07, 0.002), Basis(Vector3.BACK, -hr), false)
	k.box(&"paint_black", Vector3(sin(mn) * 0.045, cos(mn) * 0.045, 0.057), Vector3(0.008, 0.1, 0.002), Basis(Vector3.BACK, -mn), false)
	k.pop()


## Coat hooks with tripo oilskins/suits hanging.
static func hanging_gear(b: ShipBuilder, pos: Vector3, yaw: float, kind: String, size := 1.3) -> void:
	var k := _at(b, pos, yaw)
	k.cyl(&"galv", Vector3(0, 0, 0), Vector3(0, 0.03, 0.12), 0.012, 6)
	k.pop()
	var path := M % kind
	b.model(path, pos + Vector3(0, -size + 0.08, 0.12).rotated(Vector3.UP, deg_to_rad(yaw)), yaw + b.rf(-8, 8), size, 1, false)


## Box stack (frozen fish blocks / cargo). Returns the top height.
static func box_stack(b: ShipBuilder, pos: Vector3, yaw: float, cols: int, rows: int, layers: int, mat: StringName = &"cardboard_frost", bs := Vector3(0.6, 0.25, 0.4), messy := 0.0) -> float:
	var k := _at(b, pos, yaw)
	for l in layers:
		for c in cols:
			for r in rows:
				if messy > 0.0 and l == layers - 1 and b.chance(messy * 0.5):
					continue
				var p := Vector3((c - (cols - 1) * 0.5) * (bs.x + 0.01), bs.y * (l + 0.5), (r - (rows - 1) * 0.5) * (bs.z + 0.01))
				var jitter := Vector3(b.rf(-0.03, 0.03), 0, b.rf(-0.03, 0.03)) * messy * 3.0
				k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.35)))
				k.box(mat, p + jitter, bs - Vector3(0.035, 0.02, 0.035), Basis(Vector3.UP, b.rf(-0.04, 0.04) * messy * 3.0), true)
				k.pop_tint()
	k.pop()
	return bs.y * layers


## Wooden pallet.
static func pallet(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	for i in 5:
		k.box(&"wood", Vector3(-0.5 + i * 0.25, 0.13, 0), Vector3(0.1, 0.025, 1.2), Basis.IDENTITY, true)
	for z: float in [-0.55, 0.0, 0.55]:
		k.box(&"wood", Vector3(0, 0.06, z), Vector3(1.0, 0.11, 0.1), Basis.IDENTITY, true)
	k.pop()


## Flat screen on a stand, front towards +Z locally: swivel foot, neck, bezelled panel
## tilted slightly down towards the operator.
static func monitor(b: ShipBuilder, pos: Vector3, yaw: float) -> void:
	var k := _at(b, pos, yaw)
	k.box(&"paint_black", Vector3(0, 0.008, 0), Vector3(0.22, 0.016, 0.16), Basis.IDENTITY, false)
	k.cyl(&"galv", Vector3(0, 0.016, 0), Vector3(0, 0.036, 0), 0.045, 12)
	k.box(&"paint_black", Vector3(0, 0.19, 0), Vector3(0.045, 0.31, 0.045), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, 0.21, -0.035), Vector3(0.06, 0.05, 0.02), Basis.IDENTITY, false)
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0, 0.37, 0)))
	k.box(&"paint_black", Vector3.ZERO, Vector3(0.54, 0.34, 0.045), Basis.IDENTITY, false)
	k.box(&"screen", Vector3(0, 0, 0.024), Vector3(0.49, 0.29, 0.004), Basis.IDENTITY, false)
	k.box(&"paint_grey", Vector3(0, 0.157, 0.02), Vector3(0.22, 0.01, 0.006), Basis.IDENTITY, false)
	k.box(&"led_green", Vector3(0.23, -0.15, 0.024), Vector3(0.012, 0.008, 0.003), Basis.IDENTITY, false)
	k.pop()
	k.pop()


## 20 ft container standing on `pos` (floor centre), long side along local Z.
## open: doors swung, hollow and walkable inside (the parasite's crate).
static func container(b: ShipBuilder, pos: Vector3, yaw: float, mat: StringName, open := false) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.surface = Kit.SURF_METAL
	if not open:
		k.box(mat, Vector3(0, CH * 0.5 + 0.003, 0), Vector3(CW, CH - 0.006, CL), Basis.IDENTITY, true, 1.0)   # clear of the deck
	else:
		var t := 0.05
		k.box(mat, Vector3(0, t * 0.5 + 0.1, 0), Vector3(CW, t, CL), Basis.IDENTITY, true)
		k.box(&"wood", Vector3(0, 0.1 + t + 0.01, 0), Vector3(CW - 0.1, 0.02, CL - 0.1), Basis.IDENTITY, true)
		k.box(mat, Vector3(0, CH - t * 0.5, 0), Vector3(CW, t, CL), Basis.IDENTITY, true)
		for s: float in [-1.0, 1.0]:
			k.box(mat, Vector3(s * (CW * 0.5 - t * 0.5), CH * 0.5, 0), Vector3(t, CH, CL), Basis.IDENTITY, true)
		k.box(mat, Vector3(0, CH * 0.5, -CL * 0.5 + t * 0.5), Vector3(CW, CH, t), Basis.IDENTITY, true)
		# the doors, one wrenched open, one hanging
		k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(-160)), Vector3(CW * 0.5, 0, CL * 0.5)))
		k.box(mat, Vector3(-CW * 0.25, CH * 0.5, 0.02), Vector3(CW * 0.5, CH - 0.1, 0.04), Basis.IDENTITY, true)
		k.pop()
		k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(95)), Vector3(-CW * 0.5, 0, CL * 0.5)))
		k.box(mat, Vector3(CW * 0.25, CH * 0.5, 0.02), Vector3(CW * 0.5, CH - 0.1, 0.04), Basis(Vector3.BACK, 0.04), true)
		k.pop()
	# frame: corner posts, rails, castings, door bars
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"paint_grey", Vector3(sx * (CW * 0.5 - 0.06), CH * 0.5, sz * (CL * 0.5 - 0.06)), Vector3(0.14, CH + 0.01, 0.14), Basis.IDENTITY, false)
			# castings stand 1 cm proud of the posts on every side: shared faces flickered
			for yy: float in [0.075, CH - 0.075]:
				k.box(&"paint_black", Vector3(sx * (CW * 0.5 - 0.075), yy, sz * (CL * 0.5 - 0.085)), Vector3(0.19, 0.13, 0.21), Basis.IDENTITY, false)
	if not open:
		for i in 4:
			var x := -CW * 0.5 + 0.35 + i * 0.58
			k.cyl(&"galv", Vector3(x, 0.15, CL * 0.5 + 0.03), Vector3(x, CH - 0.15, CL * 0.5 + 0.03), 0.018, 6)
			k.box(&"galv", Vector3(x + 0.08, 1.2, CL * 0.5 + 0.05), Vector3(0.18, 0.04, 0.03), Basis.IDENTITY, false)
	k.pop()
