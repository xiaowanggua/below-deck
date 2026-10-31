@tool
class_name Spaces
extends RefCounted
## The zones' big open spaces: the cargo hold (container stacks with lanes, squeeze gaps and the
## parasite's broken container), the engine room (two-stroke main engine through both flats,
## generators, pumps) and the wheelhouse. Plus lamps along every walkway.

const LIGHT := ShipBuilder.LIGHT_COL
const M := Props.M
const CW := 2.44
const CH := 2.59
const CL := 6.06


## 20 ft container standing on `pos` (floor centre), long side along local Z.
## open: doors swung, hollow and walkable inside (the parasite's crate).
static func container(b: ShipBuilder, pos: Vector3, yaw: float, mat: StringName, open := false) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.surface = Kit.SURF_METAL
	if not open:
		k.box(mat, Vector3(0, CH * 0.5, 0), Vector3(CW, CH, CL), Basis.IDENTITY, true, 1.0)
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
			for yy: float in [0.08, CH - 0.08]:
				k.box(&"paint_black", Vector3(sx * (CW * 0.5 - 0.08), yy, sz * (CL * 0.5 - 0.09)), Vector3(0.18, 0.12, 0.2), Basis.IDENTITY, false)
	if not open:
		for i in 4:
			var x := -CW * 0.5 + 0.35 + i * 0.58
			k.cyl(&"galv", Vector3(x, 0.15, CL * 0.5 + 0.03), Vector3(x, CH - 0.15, CL * 0.5 + 0.03), 0.018, 6)
			k.box(&"galv", Vector3(x + 0.08, 1.2, CL * 0.5 + 0.05), Vector3(0.18, 0.04, 0.03), Basis.IDENTITY, false)
	k.pop()


static func _stack(b: ShipBuilder, x: float, z: float, y: float, h: int, yaw := 0.0) -> void:
	var mats := [&"container_red", &"container_blue", &"container_grey", &"container_green", &"container_white"]
	for i in h:
		container(b, Vector3(x + b.rf(-0.03, 0.03), y + i * (CH + 0.01), z), yaw + b.rf(-0.4, 0.4), mats[b.rng.randi() % mats.size()])


# ------------------------------------------------------------------ cargo hold

static func hold(b: ShipBuilder, lay: ShipLayout) -> void:
	var k := b.k
	var y := -9.0
	# columns (x) and container slots (z start) — lanes between them, squeeze gaps at the ends
	var columns := [
		[-11.0, [-87.5, -81.2, -74.9, -68.6, -62.3]],
		[-6.0, [-97.4, -82.0, -75.7, -66.0]],
		[-3.4, [-97.4, -91.1, -82.0, -75.7, -66.0]],
		[3.6, [-97.4, -91.1, -84.8, -73.0, -66.7]],
		[6.2, [-97.4, -91.1, -84.8, -73.0, -66.7, -60.4]],
		[11.0, [-97.4, -91.1, -84.8, -78.5]],          # the aft slot stays clear: the stair foot is there
	]
	for col: Array in columns:
		for z0: float in col[1]:
			var zc: float = z0 + CL * 0.5
			if is_equal_approx(col[0], -6.0) and is_equal_approx(z0, -97.4):
				continue                                    # the broken container stands here
			var h := 1 + (b.rng.randi() % 3)
			_stack(b, col[0], zc, y, h)
	# the parasite's container: doors burst open towards the aft lane
	container(b, Vector3(-6.0, y, -94.37), 0.0, &"container_white", true)
	b.decal("decal_blood", Vector3(-6.0, y + 0.16, -93.2), Vector3(1.6, 0.4, 2.2), 20.0, Vector3.UP, Color(1, 1, 1, 0.95))
	b.decal("decal_blood", Vector3(-6.0, y, -90.6), Vector3(1.2, 0.4, 1.6), 200.0, Vector3.UP, Color(1, 1, 1, 0.7))
	b.decal("decal_scratches", Vector3(-4.79, y + 1.0, -94.0), Vector3(0.7, 0.2, 1.4), 0.0, Vector3.LEFT)
	Props.box_stack(b, Vector3(-6.4, y + 0.17, -96.6), 0.0, 1, 2, 2, &"cardboard", Vector3(0.5, 0.35, 0.4), 0.6)
	# lashing gear, pallets, rope and chain in the lanes
	b.model(M % "forklift", Vector3(0.4, y, -71.0), 15.0, 3.2, -1, true)
	for p: Vector3 in [Vector3(-0.8, y, -88.0), Vector3(1.4, y, -63.0), Vector3(-8.6, y, -77.0)]:
		Props.pallet(b, p, b.rf(-10, 10))
		Props.box_stack(b, p + Vector3(0, 0.15, 0), b.rf(-5, 5), 2, 2, 2 + b.rng.randi() % 2, &"cardboard", Vector3(0.5, 0.4, 0.4), 0.3)
	b.model(M % "chain_pile", Vector3(1.0, y, -94.0), 40.0, 1.8, -1, true)
	b.model(M % "rope_coil", Vector3(9.0, y, -63.0), 0.0, 1.4, -1, true)
	b.model(M % "trash_bags", Vector3(12.6, y, -96.5), 0.0, 1.4, -1, false)
	for i in 7:
		var bx := Vector3(b.rf(-1.0, 1.0), y + 0.02, -80.0 + i * 0.12)
		k.cyl(&"galv", bx, bx + Vector3(3.2, 0.0, 0.05), 0.02, 6)
	for p2: Vector3 in [Vector3(-12.9, y, -60.0), Vector3(12.9, y, -90.0), Vector3(-1.0, y, -78.0)]:
		Props.barrel(b, p2, Color(0.2, 0.24, 0.27))
	for p3: Vector3 in [Vector3(0.6, y, -84.0), Vector3(-9.0, y, -70.0), Vector3(8.4, y, -79.0), Vector3(-1.5, y, -60.0)]:
		b.puddle(p3, b.rf(1.4, 2.4), b.rf(0, 180))
	# hatch-cover underside: deep web frames across the hold
	for i in 7:
		var zf := -96.0 + i * 6.0
		k.box(&"frame_paint", Vector3(0, -0.5 - 0.35, zf), Vector3(24.0, 0.7, 0.18), Basis.IDENTITY, false)
	for x: float in [-6.0, 6.0]:
		k.box(&"frame_paint", Vector3(x, -0.5 - 0.25, -77.0), Vector3(0.18, 0.5, 36.0), Basis.IDENTITY, false)
	# side frames down the hold walls
	for i in 15:
		var zs := -97.0 + i * 3.0
		for sx: float in [-1.0, 1.0]:
			k.box(&"frame_paint", Vector3(sx * 13.8, -6.75, zs), Vector3(0.14, 4.4, 0.12), Basis.IDENTITY, false)
	# high-bay lights hanging from the hatch covers; one shadowed per bay
	var bays := [Vector3(-6, 0, -88), Vector3(6, 0, -88), Vector3(-6, 0, -74), Vector3(6, 0, -74), Vector3(0, 0, -64)]
	for i in bays.size():
		var p4: Vector3 = bays[i] + Vector3(0, -1.2, 0)
		k.cyl(&"galv", p4 + Vector3(0, 0.0, 0), Vector3(p4.x, -0.6, p4.z), 0.01, 4)
		k.cone(&"paint_grey", p4 + Vector3(0, 0.1, 0), p4 + Vector3(0, -0.15, 0), 0.12, 0.32, 16)
		k.sphere(&"bulb_warm", p4 + Vector3(0, -0.12, 0), 0.09, 6, 10)
		var mode := "dead" if i == 1 else ("flicker" if i == 3 else "on")
		if mode == "dead":
			continue
		var l := b.spot(p4 + Vector3(0, -0.2, 0), Vector3.DOWN, LIGHT, 10.0, 16.0, 75.0, i % 2 == 0)
		l.light_volumetric_fog_energy = 1.6
		if mode == "flicker":
			var f: Node = ShipBuilder.FlickerScript.new()
			f.set(&"mode", "flicker")
			f.set(&"lights", [l])
			l.add_child(f)
	# low lamps along the hold walls under the walkway overhang
	for i in 6:
		var zl := -94.0 + i * 7.0
		for sx: float in [-1.0, 1.0]:
			b.cage_lamp(Vector3(sx * 13.86, y + 2.6, zl + (1.5 if sx > 0 else 0.0)), Vector3(-sx, 0, 0), LIGHT, 1.3, 7.0, false, "dead" if (i + int(sx)) % 4 == 0 else "on")
	# soft bounce so the hold floor between stacks never goes fully black
	for p5: Vector3 in [Vector3(-7, -5.5, -86), Vector3(7, -5.5, -70), Vector3(0, -5.5, -60)]:
		b.omni(p5, LIGHT, 0.5, 13.0, false)
	var fog := FogVolume.new()
	fog.size = Vector3(28, 3.0, 42)
	fog.position = Vector3(0, y + 1.2, -77)
	var fm := FogMaterial.new()
	fm.density = 0.06
	fm.albedo = Color(0.85, 0.88, 0.88)
	fm.height_falloff = 1.2
	fog.material = fm
	b.dyn_root.add_child(fog)


# ------------------------------------------------------------------ engine room

static func engine_room(b: ShipBuilder, lay: ShipLayout) -> void:
	var k := b.k
	var y := -9.0
	var zc := -29.0
	var x0 := -6.0
	var x1 := 6.0
	# bedplate, crankcase with doors, cylinder frame
	k.box(&"paint_green", Vector3(0, y + 0.4, zc), Vector3(12.6, 0.8, 5.4), Basis.IDENTITY, true)
	k.box(&"paint_green", Vector3(0, y + 2.1, zc), Vector3(12.0, 2.6, 4.2), Basis.IDENTITY, true)
	for i in 6:
		var x := x0 + 1.0 + i * 2.0
		for s: float in [-1.0, 1.0]:
			k.box(&"paint_green", Vector3(x, y + 2.0, zc + s * 2.12), Vector3(0.9, 1.1, 0.06), Basis.IDENTITY, false)
			for q in 4:
				var a := TAU * q / 4.0 + 0.6
				k.cyl(&"galv", Vector3(x + cos(a) * 0.38, y + 2.0 + sin(a) * 0.45, zc + s * 2.15), Vector3(x + cos(a) * 0.38, y + 2.0 + sin(a) * 0.45, zc + s * 2.19), 0.025, 6)
	k.box(&"paint_green", Vector3(0, y + 4.2, zc), Vector3(11.6, 1.6, 3.6), Basis.IDENTITY, true)
	# six cylinder units with covers, rocker housings and fuel lines
	for i in 6:
		var x := x0 + 1.0 + i * 2.0
		k.box(&"paint_green", Vector3(x, y + 5.7, zc), Vector3(1.7, 1.4, 2.8), Basis.IDENTITY, true)
		k.cyl(&"paint_grey", Vector3(x, y + 6.4, zc - 0.5), Vector3(x, y + 6.9, zc - 0.5), 0.45, 16, true, true)
		k.cyl(&"stainless", Vector3(x, y + 6.9, zc - 0.5), Vector3(x, y + 7.2, zc - 0.5), 0.12, 8)
		k.pipe(&"stainless", PackedVector3Array([Vector3(x + 0.4, y + 6.4, zc + 0.8), Vector3(x + 0.4, y + 6.8, zc + 0.8), Vector3(x + 0.4, y + 6.8, zc + 1.6), Vector3(x + 0.4, y + 5.2, zc + 1.9)]), 0.02, 6, 0.1)
		# exhaust branch to the receiver
		k.pipe(&"metal_rusty", PackedVector3Array([Vector3(x, y + 6.3, zc - 1.2), Vector3(x, y + 6.7, zc - 1.8), Vector3(x, y + 6.95, zc - 2.0)]), 0.18, 12, 0.3)
	k.cyl(&"metal_rusty", Vector3(x0 - 0.3, y + 7.0, zc - 2.0), Vector3(x1 + 0.8, y + 7.0, zc - 2.0), 0.55, 20, true, true)
	k.cyl(&"paint_green", Vector3(x0, y + 3.5, zc + 2.25), Vector3(x1, y + 3.5, zc + 2.25), 0.5, 18, true, true)
	# turbocharger and the exhaust uptake to the deckhead
	k.cyl(&"paint_grey", Vector3(x1 + 1.4, y + 6.4, zc - 2.2), Vector3(x1 + 1.4, y + 6.4, zc + 0.4), 0.85, 22, true, true)
	k.pipe(&"metal_rusty", PackedVector3Array([Vector3(x1 + 1.4, y + 7.2, zc - 1.0), Vector3(x1 + 1.4, y + 8.2, zc - 1.0), Vector3(x1 + 1.4, -0.5, zc - 1.0)]), 0.6, 18, 0.6)
	k.box(&"paint_green", Vector3(x1 + 1.4, y + 2.6, zc - 0.9), Vector3(1.6, 5.2, 2.0), Basis.IDENTITY, true)
	# flywheel and turning gear at the aft (west) end
	k.cyl(&"paint_grey", Vector3(x0 - 0.5, y + 2.0, zc), Vector3(x0 - 0.9, y + 2.0, zc), 1.5, 28, true, true)
	k.box(&"paint_yellow", Vector3(x0 - 0.7, y + 0.4, zc + 1.9), Vector3(0.7, 0.8, 0.8), Basis.IDENTITY, true)
	b.decal("decal_rust_leak", Vector3(0, y, zc + 2.8), Vector3(10.0, 0.3, 1.0), 0.0, Vector3.UP, Color(1, 1, 1, 0.9))
	b.puddle(Vector3(-3.0, y, zc + 3.2), 2.0)
	b.puddle(Vector3(4.0, y, zc - 3.4), 1.6)
	# generator sets on their beds along the starboard side
	for gz: float in [-41.0, -36.4]:
		k.box(&"paint_grey", Vector3(9.4, y + 0.2, gz), Vector3(4.4, 0.4, 1.6), Basis.IDENTITY, true)
		b.model(M % "engine", Vector3(9.4, y + 0.4, gz), 90.0, 3.8)
		Props.pipe_run(b, PackedVector3Array([Vector3(9.4, y + 2.2, gz), Vector3(9.4, -1.2, gz), Vector3(13.6, -1.2, gz)]), 0.14, &"metal_rusty", -0.5)
	# pumps, tanks and the lower flat's pipework
	for i in 4:
		var p := Vector3(-12.2, y, -44.0 + i * 3.4)
		k.box(&"paint_grey", p + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.6), Basis.IDENTITY, true)
		k.cyl(&"paint_blue", p + Vector3(-0.3, 0.55, 0), p + Vector3(0.35, 0.55, 0), 0.22, 16, true, true)
		Props.valve_wheel(b, p + Vector3(0.35, 1.25, 0.1), Vector3.BACK, 0.12, &"paint_red")
		k.cyl(&"paint_grey", p + Vector3(0.35, 0.55, 0), p + Vector3(0.35, 2.4, 0), 0.07, 10)
	Props.pipe_run(b, PackedVector3Array([Vector3(-13.2, y + 2.4, -45.0), Vector3(-13.2, y + 2.4, -23.0)]), 0.12, &"paint_green", NAN)
	Props.pipe_run(b, PackedVector3Array([Vector3(-13.5, y + 1.6, -45.0), Vector3(-13.5, y + 1.6, -23.0)]), 0.07, &"pipe_paint", NAN)
	k.cyl(&"paint_grey", Vector3(-9.5, y, -21.5), Vector3(-9.5, y + 3.2, -21.5), 1.0, 20, true, true)
	k.cyl(&"paint_grey", Vector3(-6.5, y, -21.5), Vector3(-6.5, y + 3.2, -21.5), 1.0, 20, true, true)
	Props.table(b, Vector3(1.0, y, -20.6), 0.0, 2.2, 0.8, 0.9, &"wood", false)
	b.model(M % "toolbox", Vector3(1.4, y + 0.92, -20.6), 10.0, 0.55, -1, false)
	Props.barrel(b, Vector3(4.0, y, -21.0), Color(0.15, 0.17, 0.18))
	Props.barrel(b, Vector3(4.65, y, -21.2), Color(0.15, 0.17, 0.18))
	# lights over the engine and along the lower flat
	for p2: Vector3 in [Vector3(-7, -1.2, -37), Vector3(7, -1.2, -37), Vector3(-4, -1.2, -24), Vector3(4, -1.2, -34)]:
		k.cone(&"paint_grey", p2 + Vector3(0, 0.1, 0), p2 + Vector3(0, -0.15, 0), 0.12, 0.32, 16)
		k.cyl(&"galv", p2, Vector3(p2.x, -0.5, p2.z), 0.01, 4)
		var l := b.spot(p2 + Vector3(0, -0.2, 0), Vector3.DOWN, LIGHT, 9.0, 14.0, 75.0, p2.x < 0.0)
		l.light_volumetric_fog_energy = 1.4
	for z: float in [-44.0, -36.0, -28.0]:
		b.cage_lamp(Vector3(-13.86, y + 2.8, z), Vector3.RIGHT, LIGHT, 1.4, 7.0, false)
		b.cage_lamp(Vector3(13.86, y + 2.8, z + 3.0), Vector3.LEFT, LIGHT, 1.2, 7.0, false, "flicker" if z > -30 else "on")
	for p6: Vector3 in [Vector3(-9, -6.5, -40), Vector3(9, -6.5, -26), Vector3(-2, -6.5, -21.5)]:
		b.omni(p6, LIGHT, 0.6, 12.0, false)
	for x7: float in [-6.0, 6.0]:
		b.cage_lamp(Vector3(x7, -4.86 - 0.02, -42.0), Vector3.DOWN, LIGHT, 1.6, 7.0, x7 < 0.0)
	var fog := FogVolume.new()
	fog.size = Vector3(28, 8.0, 26)
	fog.position = Vector3(0, -5.0, -33)
	var fm := FogMaterial.new()
	fm.density = 0.035
	fm.albedo = Color(0.9, 0.9, 0.88)
	fog.material = fm
	b.dyn_root.add_child(fog)


# ------------------------------------------------------------------ wheelhouse

static func wheelhouse(b: ShipBuilder, lay: ShipLayout) -> void:
	var k := b.k
	var y := 6.8
	var zf := -50.0 + ZoneDefs.T * 0.5
	# forward console along the windows
	k.box(&"paint_grey", Vector3(0, y + 0.5, zf + 0.55), Vector3(22.0, 1.0, 0.9), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, y + 1.03, zf + 0.62), Vector3(22.0, 0.06, 0.95), Basis(Vector3.RIGHT, 0.2), false)
	for i in 9:
		var x := -10.0 + i * 2.5
		k.box(&"paint_black", Vector3(x, y + 1.32, zf + 0.35), Vector3(0.62, 0.48, 0.08), Basis(Vector3.RIGHT, -0.25), false)
		k.box(&"screen", Vector3(x, y + 1.32, zf + 0.4), Vector3(0.56, 0.42, 0.01), Basis(Vector3.RIGHT, -0.25), false)
	# steering stand, wheel and two chairs
	var sp := Vector3(0, y, zf + 2.4)
	k.box(&"paint_grey", sp + Vector3(0, 0.55, 0), Vector3(0.7, 1.1, 0.6), Basis.IDENTITY, true)
	k.torus(&"paint_black", sp + Vector3(0, 1.25, -0.32), Vector3.BACK, 0.22, 0.02, 20, 6)
	for s: float in [-1.0, 1.0]:
		var cp := sp + Vector3(s * 2.2, 0, 0.3)
		k.cyl(&"chrome", cp, cp + Vector3(0, 0.6, 0), 0.05, 8)
		k.box(&"leather", cp + Vector3(0, 0.68, 0), Vector3(0.6, 0.14, 0.6), Basis.IDENTITY, true)
		k.box(&"leather", cp + Vector3(0, 1.05, 0.28), Vector3(0.6, 0.65, 0.12), Basis.IDENTITY, false)
	# radar display cabinets and the chart desk aft
	for x2: float in [-5.0, 5.0]:
		k.box(&"paint_grey", Vector3(x2, y + 0.6, zf + 3.6), Vector3(0.9, 1.2, 0.8), Basis.IDENTITY, true)
		k.box(&"screen", Vector3(x2, y + 1.21, zf + 3.6), Vector3(0.6, 0.01, 0.5), Basis(Vector3.RIGHT, -0.4), false)
	Props.table(b, Vector3(-8.0, y, zf + 6.0), 0.0, 1.8, 1.0, 0.95, &"wood", true)
	Props.locker(b, Vector3(11.0, y, zf + 7.3), 180.0, false, 0.6, 1.9, 0.6)
	Props.extinguisher(b, Vector3(14.0, y, zf + 7.5), 180.0)
	# overhead panel and a few dim lamps (night bridge: the screens do most of the lighting)
	k.box(&"paint_grey", Vector3(0, y + 2.6, zf + 0.6), Vector3(12.0, 0.3, 0.8), Basis.IDENTITY, false)
	for x3: float in [-9.0, 0.0, 9.0]:
		b.cage_lamp(Vector3(x3, y + 2.88, zf + 4.5), Vector3.DOWN, LIGHT, 0.7, 6.0, x3 == 0.0, "on" if x3 != 9.0 else "dying")
	var l := b.omni(Vector3(0, y + 1.4, zf + 1.2), LIGHT, 0.5, 9.0, false)
	l.add_to_group(&"lightning_light")
	l.set_meta(&"base_energy", 0.5)


# ------------------------------------------------------------------ walkway lamps

static func walkway_lights(b: ShipBuilder, lay: ShipLayout) -> void:
	for l in lay.L.size():
		var m: Array = lay.L[l].map
		var n := 0
		for j in m.size():
			for i in 16:
				var c := Vector2i(i, j)
				if lay.ch(l, c) != ".":
					continue
				for d: Vector2i in ShipLayout.DIRS:
					if lay.ch(l, c + d) != "#":
						continue
					n += 1
					if n % 4 != 0:
						continue
					var p := lay.center(l, c) + Vector3(d.x, 0, d.y) * (ZoneDefs.S * 0.5 - ZoneDefs.T * 0.5)
					var mode := "on" if n % 12 != 0 else "dead"
					b.cage_lamp(p + Vector3(0, 2.3, 0), -Vector3(d.x, 0, d.y), LIGHT, 1.1, 6.0, n % 8 == 0, mode)
					break


# ------------------------------------------------------------------ training deck

## Three store rooms far below the hull. (a) where the parasite crawls out of a duct stub,
## (b) cover between low cargo stacks for slipping behind the patrol, (c) a tall hall with a
## catwalk and a stair, clutter at both ends. One cold light colour, the hold's materials.
static func training(b: ShipBuilder, lay: ShipLayout) -> void:
	var k := b.k
	var y := -30.0
	var ca := -26.38              # ceiling of rooms a and b
	# ---- room a (x -8..6, z -98..-88)
	for fp: Vector3 in [Vector3(-4.6, ca, -95.0), Vector3(2.6, ca, -95.0), Vector3(-4.6, ca, -90.6), Vector3(2.6, ca, -90.6)]:
		b.fluoro(fp, true, "flicker" if fp.x > 0.0 and fp.z > -92.0 else "on", fp.x < 0.0 and fp.z < -92.0, 2.6)
	b.omni(Vector3(-1.0, y + 2.6, -93.0), LIGHT, 1.0, 12.0, false)
	b.decal("decal_blood", Vector3(-1.0, y, -97.2), Vector3(1.0, 0.3, 1.6), 0.0, Vector3.UP, Color(1, 1, 1, 0.85))
	b.decal("decal_blood", Vector3(-0.7, y, -95.4), Vector3(0.6, 0.3, 1.1), 15.0, Vector3.UP, Color(1, 1, 1, 0.6))
	b.decal("decal_scratches", Vector3(-1.0, y + 0.4, -97.85), Vector3(1.2, 0.2, 0.6), 0.0, Vector3.BACK)
	for p: Vector3 in [Vector3(-6.6, y, -96.4), Vector3(4.4, y, -96.6)]:
		Props.pallet(b, p, b.rf(-8, 8))
		Props.box_stack(b, p + Vector3(0, 0.15, 0), b.rf(-4, 4), 2, 2, 2, &"cardboard", Vector3(0.5, 0.4, 0.45), 0.4)
	Props.barrel(b, Vector3(-7.2, y, -89.0), Color(0.2, 0.24, 0.27))
	Props.barrel(b, Vector3(-6.55, y, -88.75), Color(0.2, 0.24, 0.27), true)
	b.model(M % "rope_coil", Vector3(4.6, y, -90.0), 30.0, 1.3, -1, true)
	Props.pipe_run(b, PackedVector3Array([Vector3(-7.8, y + 3.3, -97.8), Vector3(-7.8, y + 3.3, -88.2)]), 0.09, &"paint_green", ca)
	Props.pipe_run(b, PackedVector3Array([Vector3(5.8, y + 3.35, -97.8), Vector3(5.8, y + 3.35, -88.2)]), 0.05, &"pipe_paint", ca)
	# ---- room b (z -86..-74): low stacks to break the sightline, shelves on the walls
	b.fluoro(Vector3(-4.0, ca, -83.0), true, "on", true, 2.6)
	b.fluoro(Vector3(2.5, ca, -83.0), true, "on", false, 2.2)
	b.fluoro(Vector3(2.5, ca, -78.0), true, "on", false, 2.2)
	b.omni(Vector3(-1.0, y + 2.6, -80.0), LIGHT, 0.85, 12.0, false)
	b.fluoro(Vector3(-1.0, ca, -75.6), false, "buzz", false, 1.3)
	for s: Dictionary in [{p = Vector3(-7.55, y, -84.0), yaw = 90.0}, {p = Vector3(-7.55, y, -82.4), yaw = 90.0}]:
		Props.shelf(b, s.p, s.yaw, 1.4, 2.0, 0.48, 4, "boxes", &"galv")
	for p2: Vector3 in [Vector3(-3.4, y, -81.4), Vector3(2.4, y, -82.6), Vector3(-4.6, y, -79.0)]:
		Props.pallet(b, p2, b.rf(-10, 10))
		Props.box_stack(b, p2 + Vector3(0, 0.15, 0), b.rf(-5, 5), 2, 3, 2 + b.rng.randi() % 2, &"cardboard", Vector3(0.5, 0.4, 0.4), 0.3)
	Props.barrel(b, Vector3(4.6, y, -74.8), Color(0.45, 0.14, 0.08))
	Props.barrel(b, Vector3(5.2, y, -75.3), Color(0.2, 0.24, 0.27))
	b.model(M % "chain_pile", Vector3(1.6, y, -85.0), 70.0, 1.4, -1, true)
	b.puddle(Vector3(0.5, y, -79.0), 1.6, 30.0)
	Props.pipe_run(b, PackedVector3Array([Vector3(5.8, y + 3.3, -85.8), Vector3(5.8, y + 3.3, -74.2)]), 0.09, &"paint_green", ca)
	# ---- room c (z -72..-54, x -8..6), open to 6.8 m with a catwalk along x -8..-6
	for p3: Vector3 in [Vector3(1.0, -23.25, -67.5), Vector3(1.0, -23.25, -58.5)]:
		k.cyl(&"galv", p3, p3 + Vector3(0, 0.05, 0), 0.01, 4)
		k.cone(&"paint_grey", p3 + Vector3(0, 0.02, 0), p3 + Vector3(0, -0.24, 0), 0.12, 0.32, 16)
		k.sphere(&"bulb_warm", p3 + Vector3(0, -0.22, 0), 0.09, 6, 10)
		var l := b.spot(p3 + Vector3(0, -0.3, 0), Vector3.DOWN, LIGHT, 12.0, 13.0, 80.0, p3.z < -60.0)
		l.light_volumetric_fog_energy = 1.4
	b.cage_lamp(Vector3(-7.86, y + 2.6, -66.0), Vector3.RIGHT, LIGHT, 1.2, 6.0, false)
	b.cage_lamp(Vector3(5.86, y + 2.6, -66.0), Vector3.LEFT, LIGHT, 1.1, 6.0, false, "flicker")
	b.omni(Vector3(-1.0, y + 3.2, -66.0), LIGHT, 0.9, 12.0, false)
	b.omni(Vector3(-1.0, y + 3.2, -58.0), LIGHT, 0.8, 12.0, false)
	b.cage_lamp(Vector3(-7.86, y + 2.6, -58.0), Vector3.RIGHT, LIGHT, 1.2, 6.0, false)
	# clutter under the catwalk near the way in
	Props.pallet(b, Vector3(-6.8, y, -69.6), 0.0)
	Props.box_stack(b, Vector3(-6.8, y + 0.15, -69.6), 0.0, 2, 3, 3, &"cardboard", Vector3(0.5, 0.4, 0.4), 0.3)
	Props.pallet(b, Vector3(-6.7, y, -67.9), 90.0)
	Props.box_stack(b, Vector3(-6.7, y + 0.15, -67.9), 90.0, 2, 2, 2, &"cardboard", Vector3(0.55, 0.45, 0.45), 0.4)
	Props.barrel(b, Vector3(-5.4, y, -70.9), Color(0.2, 0.24, 0.27))
	# and at the far end, beside the duct
	for p4: Vector3 in [Vector3(4.6, y, -57.6), Vector3(4.6, y, -55.4), Vector3(2.9, y, -55.3)]:
		Props.pallet(b, p4, b.rf(-6, 6))
		Props.box_stack(b, p4 + Vector3(0, 0.15, 0), b.rf(-4, 4), 2, 3, 2 + b.rng.randi() % 3, &"cardboard", Vector3(0.5, 0.4, 0.4), 0.35)
	b.model(M % "forklift", Vector3(3.6, y, -69.0), 200.0, 3.2, -1, true)
	Props.barrel(b, Vector3(-7.2, y, -57.2), Color(0.45, 0.14, 0.08))
	Props.barrel(b, Vector3(-6.6, y, -56.7), Color(0.2, 0.24, 0.27))
	b.puddle(Vector3(-2.0, y, -60.0), 2.0, 70.0)
	Props.pipe_run(b, PackedVector3Array([Vector3(5.8, y + 6.5, -71.8), Vector3(5.8, y + 6.5, -54.2)]), 0.12, &"paint_green", -23.2)
	Props.pipe_run(b, PackedVector3Array([Vector3(5.62, y + 6.45, -71.8), Vector3(5.62, y + 6.45, -54.2)]), 0.06, &"pipe_paint", -23.2)
	var fog := FogVolume.new()
	fog.size = Vector3(14, 3.0, 18)
	fog.position = Vector3(-1.0, y + 1.3, -63.0)
	var fm := FogMaterial.new()
	fm.density = 0.04
	fm.albedo = Color(0.85, 0.88, 0.88)
	fm.height_falloff = 1.0
	fog.material = fm
	b.dyn_root.add_child(fog)

