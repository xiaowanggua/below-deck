@tool
class_name LegacySpaces
extends RefCounted
## One-off conversion of the big spaces that used to be built by hand-written code (the cargo hold,
## the engine room, the wheelhouse, the training deck) into map items. Used only by
## tools/convert_maps.gd; after conversion these spaces live in the zone files like everything else.

const LIGHT := ShipBuilder.LIGHT_COL
const CW := Props.CW
const CH := Props.CH
const CL := Props.CL
const COLOURS := ["red", "blue", "grey", "green", "white"]


static func dress(zone_id: String, f: Furnisher) -> void:
	match zone_id:
		"hold": hold(f)
		"engine": engine_room(f)
		"bridge": wheelhouse(f)
		"training": training(f)


## A stack of h containers; stacks that reach above the hold floor must stand wholly under the open
## hatch (x -12..12, z -96..-60) or they would push through the walkways.
static func _stack(f: Furnisher, x: float, zc: float, y: float, h: int) -> void:
	var inside := x - CW * 0.5 > -11.9 and x + CW * 0.5 < 11.9 and zc - CL * 0.5 > -95.9 and zc + CL * 0.5 < -60.1
	if not inside:
		h = 1
	for i in h:
		f.emit("container", Vector3(x + f.rf(-0.03, 0.03), y + i * (CH + 0.01), zc), f.rf(-0.4, 0.4), {color = COLOURS[f.rng.randi() % COLOURS.size()]})


static func hold(f: Furnisher) -> void:
	var y := -9.0
	var columns := [
		[-10.9, [-87.5, -81.2, -74.9, -68.6, -62.3]],
		[-6.0, [-97.4, -82.0, -75.7, -66.1]],
		[-3.4, [-97.4, -91.1, -82.0, -75.7, -66.1]],
		[3.6, [-97.4, -91.1, -84.8, -73.0, -66.7]],
		[6.2, [-97.4, -91.1, -84.8, -73.0, -66.7]],
		[10.9, [-97.4, -91.1, -84.8, -78.5]],          # the aft slot stays clear: the stair foot is there
	]
	for col: Array in columns:
		for z0: float in col[1]:
			if is_equal_approx(col[0], -6.0) and is_equal_approx(z0, -97.4):
				continue                                    # the broken container stands here
			_stack(f, col[0], z0 + CL * 0.5, y, 1 + (f.rng.randi() % 3))
	# the parasite's container: doors burst open towards the aft lane
	f.emit("container", Vector3(-6.0, y, -94.37), 0.0, {color = "white", open = true})
	f.decal("decal_blood", Vector3(-6.0, y + 0.16, -93.2), Vector3(1.6, 0.4, 2.2), 20.0, Vector3.UP, Color(1, 1, 1, 0.95))
	f.decal("decal_blood", Vector3(-6.0, y, -90.6), Vector3(1.2, 0.4, 1.6), 200.0, Vector3.UP, Color(1, 1, 1, 0.7))
	f.decal("decal_scratches", Vector3(-4.79, y + 1.0, -94.0), Vector3(0.7, 0.2, 1.4), 0.0, Vector3.LEFT)
	f.emit("box_stack", Vector3(-6.4, y + 0.17, -96.6), 0.0, {cols = 1, rows = 2, layers = 2, mat = "cardboard", bs = [0.5, 0.35, 0.4], messy = 0.6})
	# lashing gear, pallets, rope and chain in the lanes
	f.model("forklift", Vector3(0.4, y, -71.0), 15.0, 3.2, -1, true)
	for p: Vector3 in [Vector3(-0.8, y, -88.0), Vector3(1.4, y, -63.0), Vector3(-8.4, y, -77.0)]:
		var yaw := f.rf(-10, 10)
		f.emit("pallet", p, yaw)
		f.emit("box_stack", p + Vector3(0, 0.15, 0), yaw + f.rf(-5, 5), {cols = 2, rows = 2, layers = 2 + f.rng.randi() % 2, mat = "cardboard", bs = [0.5, 0.4, 0.4], messy = 0.3})
	f.model("chain_pile", Vector3(1.0, y, -94.0), 40.0, 1.8, -1, true)
	f.model("rope_coil", Vector3(9.0, y, -63.0), 0.0, 1.4, -1, true)
	f.model("trash_bags", Vector3(12.6, y, -96.5), 0.0, 1.4, -1, false)
	for i in 7:
		var bx := Vector3(f.rf(-1.0, 1.0), y + 0.02, -80.0 + i * 0.12)
		f.emit("rod", bx, rad_to_deg(atan2(-0.05, 3.2)), {length = 3.2, r = 0.02, mat = "galv"})
	for p2: Vector3 in [Vector3(-12.9, y, -60.0), Vector3(12.9, y, -90.0), Vector3(-1.0, y, -78.0)]:
		f.emit("barrel", p2, 0.0, {color = [0.2, 0.24, 0.27]})
	for p3: Vector3 in [Vector3(0.6, y, -84.0), Vector3(-9.0, y, -70.0), Vector3(8.4, y, -79.0), Vector3(-1.5, y, -60.0)]:
		f.puddle(p3, f.rf(1.4, 2.4), f.rf(0, 180))
	# hatch-cover underside: deep web frames across the hold, and side frames down its walls
	for i in 7:
		f.beam(Vector3(0, -0.5 - 0.35, -96.0 + i * 6.0), Vector3(24.0, 0.7, 0.18))
	for x: float in [-6.0, 6.0]:
		f.beam(Vector3(x, -0.5 - 0.25, -77.0), Vector3(0.18, 0.5, 36.0))
	for i in 15:
		for sx: float in [-1.0, 1.0]:
			var bz := -97.0 + i * 3.0
			if (sx < 0.0 and is_equal_approx(bz, -91.0)) or (sx > 0.0 and is_equal_approx(bz, -67.0)):
				continue                                    # duct grilles open here
			f.beam(Vector3(sx * 13.8, -6.75, bz), Vector3(0.14, 4.4, 0.12))
	# high-bay lights hanging from the hatch covers; one dead, one flickering
	var bays := [Vector3(-6, 0, -88), Vector3(6, 0, -88), Vector3(-6, 0, -74), Vector3(6, 0, -74), Vector3(0, 0, -64)]
	for i in bays.size():
		var p4: Vector3 = bays[i] + Vector3(0, -1.2, 0)
		f.emit("highbay_lamp", p4, 0.0, {cable = 0.6, bulb = true, energy = 10.0, range = 16.0, angle = 75.0, shadow = i % 2 == 0,
			mode = "dead" if i == 1 else ("flicker" if i == 3 else "on"), fog = 1.6})
	# low lamps along the hold walls under the walkway overhang
	for i in 6:
		var zl := -94.0 + i * 7.0
		for sx: float in [-1.0, 1.0]:
			f.cage(Vector3(sx * 13.86, y + 2.6, zl + (1.5 if sx > 0 else 0.0)), Vector3(-sx, 0, 0), 1.3, 7.0, false, "dead" if (i + int(sx)) % 4 == 0 else "on")
	# soft bounce so the hold floor between stacks never goes fully black
	for p5: Vector3 in [Vector3(-7, -5.5, -86), Vector3(7, -5.5, -70), Vector3(0, -5.5, -60)]:
		f.omni(p5, 0.5, 13.0)
	f.emit("fog_volume", Vector3(0, y + 1.2, -77), 0.0, {size = [28, 3.0, 42], density = 0.035, albedo = [0.85, 0.88, 0.88], falloff = 1.2, edge = 0.1})


static func engine_room(f: Furnisher) -> void:
	var y := -9.0
	var zc := -29.0
	f.emit("main_engine", Vector3(0, y, zc), 0.0, {cylinders = 6, uptake = -0.5 - y})
	f.decal("decal_rust_leak", Vector3(0, y, zc + 2.8), Vector3(10.0, 0.3, 1.0), 0.0, Vector3.UP, Color(1, 1, 1, 0.9))
	f.puddle(Vector3(-3.0, y, zc + 3.2), 2.0)
	f.puddle(Vector3(4.0, y, zc - 3.4), 1.6)
	# generator sets on their beds along the starboard side, exhausts up into the deckhead
	for gz: float in [-41.0, -36.4]:
		f.emit("generator_set", Vector3(9.4, y, gz), 0.0)
		f.pipe_run(PackedVector3Array([Vector3(9.4, y + 2.2, gz), Vector3(9.4, -1.2, gz), Vector3(13.6, -1.2, gz)]), 0.14, &"metal_rusty", -0.5)
	# pumps, tanks and the lower flat's pipework
	for i in 4:
		f.emit("pump_skid", Vector3(-12.2, y, -44.0 + i * 3.4), 0.0)
	f.pipe_run(PackedVector3Array([Vector3(-13.2, y + 2.4, -45.0), Vector3(-13.2, y + 2.4, -23.0)]), 0.12, &"paint_green")
	f.pipe_run(PackedVector3Array([Vector3(-13.5, y + 1.6, -45.0), Vector3(-13.5, y + 1.6, -23.0)]), 0.07, &"pipe_paint")
	f.emit("tank", Vector3(-9.5, y, -21.5), 0.0, {r = 1.0, h = 3.2})
	f.emit("tank", Vector3(-6.5, y, -21.5), 0.0, {r = 1.0, h = 3.2})
	# work table and drums against the aft bulkhead (they used to stand inside the duct casing)
	f.emit("table", Vector3(-3.0, y, -16.6), 0.0, {w = 2.2, d = 0.8, h = 0.9, top = "wood", fiddle = false})
	f.model("toolbox", Vector3(-2.6, y + 0.92, -16.6), 10.0, 0.55, -1, false)
	f.emit("barrel", Vector3(-5.2, y, -16.55), 0.0, {color = [0.15, 0.17, 0.18]})
	f.emit("barrel", Vector3(-5.85, y, -16.75), 0.0, {color = [0.15, 0.17, 0.18]})
	# lights over the engine and along the lower flat
	for p2: Vector3 in [Vector3(-7, -1.2, -37), Vector3(7, -1.2, -37), Vector3(-4, -1.2, -24), Vector3(4, -1.2, -34)]:
		f.emit("highbay_lamp", p2, 0.0, {cable = 0.7, bulb = false, energy = 9.0, range = 14.0, angle = 75.0, shadow = p2.x < 0.0, mode = "on", fog = 1.4})
	for z: float in [-44.0, -36.0, -28.0]:
		f.cage(Vector3(-13.86, y + 2.8, z), Vector3.RIGHT, 1.4, 7.0, false)
		f.cage(Vector3(13.86, y + 2.8, z + 3.0), Vector3.LEFT, 1.2, 7.0, false, "flicker" if z > -30 else "on")
	for p6: Vector3 in [Vector3(-9, -6.5, -40), Vector3(9, -6.5, -26), Vector3(-2, -6.5, -21.5)]:
		f.omni(p6, 0.6, 12.0)
	for x7: float in [-6.0, 6.0]:
		f.cage(Vector3(x7, -4.86 - 0.02, -42.0), Vector3.DOWN, 1.6, 7.0, x7 < 0.0)
	f.emit("fog_volume", Vector3(0, -5.0, -33), 0.0, {size = [28, 8.0, 26], density = 0.022, albedo = [0.9, 0.9, 0.88], falloff = 0.0, edge = 0.1})


static func wheelhouse(f: Furnisher) -> void:
	var y := 6.8
	var zf := -50.0 + ZoneDefs.T * 0.5
	f.emit("bridge_console", Vector3(0, y, zf + 0.55), 0.0, {length = 22.0, screens = 9})
	f.emit("helm", Vector3(0, y, zf + 2.4), 0.0)
	for x2: float in [-5.0, 5.0]:
		f.emit("radar", Vector3(x2, y, zf + 3.6), 0.0)
	f.emit("table", Vector3(-8.0, y, zf + 6.0), 0.0, {w = 1.8, d = 1.0, h = 0.95, top = "wood", fiddle = true})
	f.emit("locker", Vector3(11.0, y, zf + 7.3), 180.0, {open = false, w = 0.6, h = 1.9, d = 0.6})
	f.emit("extinguisher", Vector3(14.0, y, zf + 7.5), 180.0)
	f.beam(Vector3(0, y + 2.6, zf + 0.6), Vector3(12.0, 0.3, 0.8), &"paint_grey")
	for x3: float in [-9.0, 0.0, 9.0]:
		f.cage(Vector3(x3, y + 2.88, zf + 4.5), Vector3.DOWN, 0.7, 6.0, x3 == 0.0, "on" if x3 != 9.0 else "dying")
	var l := f.omni(Vector3(0, y + 1.4, zf + 1.2), 0.5, 9.0)
	l.p.lightning = true


static func training(f: Furnisher) -> void:
	var y := -30.0
	var ca := -26.38              # ceiling of rooms a and b
	# ---- room a: where the parasite crawls out of a duct stub
	for fp: Vector3 in [Vector3(-4.6, ca, -95.0), Vector3(2.6, ca, -95.0), Vector3(-4.6, ca, -90.6), Vector3(2.6, ca, -90.6)]:
		f.fluoro(fp, true, "flicker" if fp.x > 0.0 and fp.z > -92.0 else "on", fp.x < 0.0 and fp.z < -92.0, 2.6)
	f.omni(Vector3(-1.0, y + 2.6, -93.0), 1.0, 12.0)
	f.decal("decal_blood", Vector3(-1.0, y, -97.2), Vector3(1.0, 0.3, 1.6), 0.0, Vector3.UP, Color(1, 1, 1, 0.85))
	f.decal("decal_blood", Vector3(-0.7, y, -95.4), Vector3(0.6, 0.3, 1.1), 15.0, Vector3.UP, Color(1, 1, 1, 0.6))
	f.decal("decal_scratches", Vector3(-1.0, y + 0.4, -97.85), Vector3(1.2, 0.2, 0.6), 0.0, Vector3.BACK)
	for p: Vector3 in [Vector3(-6.6, y, -96.4), Vector3(4.4, y, -96.6)]:
		var yaw := f.rf(-8, 8)
		f.emit("pallet", p, yaw)
		f.emit("box_stack", p + Vector3(0, 0.15, 0), yaw + f.rf(-4, 4), {cols = 2, rows = 2, layers = 2, mat = "cardboard", bs = [0.5, 0.4, 0.45], messy = 0.4})
	f.emit("barrel", Vector3(-7.2, y, -89.0), 0.0, {color = [0.2, 0.24, 0.27]})
	f.emit("barrel", Vector3(-6.55, y, -88.75), 0.0, {color = [0.2, 0.24, 0.27], lying = true})
	f.model("rope_coil", Vector3(4.6, y, -90.0), 30.0, 1.3, -1, true)
	f.pipe_run(PackedVector3Array([Vector3(-7.8, y + 3.3, -97.8), Vector3(-7.8, y + 3.3, -88.2)]), 0.09, &"paint_green", ca)
	f.pipe_run(PackedVector3Array([Vector3(5.8, y + 3.35, -97.8), Vector3(5.8, y + 3.35, -88.2)]), 0.05, &"pipe_paint", ca)
	# ---- room b: low stacks to break the sightline, shelves on the walls
	f.fluoro(Vector3(-4.0, ca, -83.0), true, "on", true, 2.6)
	f.fluoro(Vector3(2.5, ca, -83.0), true, "on", false, 2.2)
	f.fluoro(Vector3(2.5, ca, -78.0), true, "on", false, 2.2)
	f.omni(Vector3(-1.0, y + 2.6, -80.0), 0.85, 12.0)
	f.fluoro(Vector3(-1.0, ca, -75.6), false, "buzz", false, 1.3)
	for z: float in [-84.0, -82.4]:
		f.emit("shelf", Vector3(-7.55, y, z), 90.0, {w = 1.4, h = 2.0, d = 0.48, levels = 4, fill = "boxes", mat = "galv"})
	for p2: Vector3 in [Vector3(-3.4, y, -81.4), Vector3(2.4, y, -82.6), Vector3(-4.6, y, -79.0)]:
		var yaw2 := f.rf(-10, 10)
		f.emit("pallet", p2, yaw2)
		f.emit("box_stack", p2 + Vector3(0, 0.15, 0), yaw2 + f.rf(-5, 5), {cols = 2, rows = 3, layers = 2 + f.rng.randi() % 2, mat = "cardboard", bs = [0.5, 0.4, 0.4], messy = 0.3})
	f.emit("barrel", Vector3(4.6, y, -74.8), 0.0, {color = [0.45, 0.14, 0.08]})
	f.emit("barrel", Vector3(5.2, y, -75.3), 0.0, {color = [0.2, 0.24, 0.27]})
	f.model("chain_pile", Vector3(1.6, y, -85.0), 70.0, 1.4, -1, true)
	f.puddle(Vector3(0.5, y, -79.0), 1.6, 30.0)
	f.pipe_run(PackedVector3Array([Vector3(5.8, y + 3.3, -85.8), Vector3(5.8, y + 3.3, -74.2)]), 0.09, &"paint_green", ca)
	# ---- room c: open to 6.8 m with a catwalk along x -8..-6
	for p3: Vector3 in [Vector3(1.0, -23.25, -67.5), Vector3(1.0, -23.25, -58.5)]:
		f.emit("highbay_lamp", p3 + Vector3(0, -0.1, 0), 0.0, {cable = 0.15, bulb = true, energy = 12.0, range = 13.0, angle = 80.0, shadow = p3.z < -60.0, mode = "on", fog = 1.4})
	f.cage(Vector3(-7.86, y + 2.6, -66.0), Vector3.RIGHT, 1.2, 6.0, false)
	f.cage(Vector3(5.86, y + 2.6, -66.0), Vector3.LEFT, 1.1, 6.0, false, "flicker")
	f.omni(Vector3(-1.0, y + 3.2, -66.0), 0.9, 12.0)
	f.omni(Vector3(-1.0, y + 3.2, -58.0), 0.8, 12.0)
	f.cage(Vector3(-7.86, y + 2.6, -58.0), Vector3.RIGHT, 1.2, 6.0, false)
	f.emit("pallet", Vector3(-6.8, y, -69.6), 0.0)
	f.emit("box_stack", Vector3(-6.8, y + 0.15, -69.6), 0.0, {cols = 2, rows = 3, layers = 3, mat = "cardboard", bs = [0.5, 0.4, 0.4], messy = 0.3})
	f.emit("pallet", Vector3(-6.7, y, -67.9), 90.0)
	f.emit("box_stack", Vector3(-6.7, y + 0.15, -67.9), 90.0, {cols = 2, rows = 2, layers = 2, mat = "cardboard", bs = [0.55, 0.45, 0.45], messy = 0.4})
	f.emit("barrel", Vector3(-5.4, y, -70.9), 0.0, {color = [0.2, 0.24, 0.27]})
	for p4: Vector3 in [Vector3(4.6, y, -57.6), Vector3(4.6, y, -55.4), Vector3(2.9, y, -55.3)]:
		var yaw4 := f.rf(-6, 6)
		f.emit("pallet", p4, yaw4)
		f.emit("box_stack", p4 + Vector3(0, 0.15, 0), yaw4 + f.rf(-4, 4), {cols = 2, rows = 3, layers = 2 + f.rng.randi() % 3, mat = "cardboard", bs = [0.5, 0.4, 0.4], messy = 0.35})
	f.model("forklift", Vector3(3.6, y, -69.0), 200.0, 3.2, -1, true)
	f.emit("barrel", Vector3(-7.2, y, -57.2), 0.0, {color = [0.45, 0.14, 0.08]})
	f.emit("barrel", Vector3(-6.6, y, -56.7), 0.0, {color = [0.2, 0.24, 0.27]})
	f.puddle(Vector3(-2.0, y, -60.0), 2.0, 70.0)
	f.pipe_run(PackedVector3Array([Vector3(5.8, y + 6.5, -71.8), Vector3(5.8, y + 6.5, -54.2)]), 0.12, &"paint_green", -23.2)
	f.pipe_run(PackedVector3Array([Vector3(5.62, y + 6.45, -71.8), Vector3(5.62, y + 6.45, -54.2)]), 0.06, &"pipe_paint", -23.2)
	f.emit("fog_volume", Vector3(-1.0, y + 1.3, -63.0), 0.0, {size = [14, 3.0, 18], density = 0.018, albedo = [0.85, 0.88, 0.88], falloff = 1.0, edge = 0.1})
