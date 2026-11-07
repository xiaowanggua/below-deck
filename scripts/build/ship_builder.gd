@tool
class_name ShipBuilder
extends Node3D
## Builds the whole vessel procedurally: static geometry is batched into per-area chunks through
## `Kit`, dynamic things (lights, doors, swinging lamps, water...) become regular nodes.
## Runs in the editor too (children are not saved with the scene).

@export var build_in_editor := true
@export var editor_zones := 4          ## zones built in the editor preview
@export var rebuild_now := false:
	set(v):
		if v and is_inside_tree():
			build()

signal zone_built(zi: int)

var mats: MatLib
var k: Kit
var rng := RandomNumberGenerator.new()
var static_root: Node3D
var dyn_root: Node3D
var light_root: Node3D
var zone_root: Node3D
var spawn := Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 10.0))
var shadow_budget := 0
var async_build := false               ## yield a frame between chunks (streaming)
var zones := {}                        ## zi -> {root, layout, nav, faces, extra}
var cur_zone := -1                     ## the zone being built (runtime props remember it)
var _nav_extra := {}                   ## owner -> nav faces of a movable blocker, while a zone builds
var _building := {}

const MODEL_FRONT_YAW := -90.0

const ShipDoorScript := preload("res://scripts/fx/ship_door.gd")
const SwingingLampScript := preload("res://scripts/fx/swinging_lamp.gd")
const FlickerScript := preload("res://scripts/fx/flicker_light.gd")
const LevelWaterScript := preload("res://scripts/fx/level_water.gd")
const SpinnerScript := preload("res://scripts/fx/spinner.gd")
const BeaconScript := preload("res://scripts/fx/beacon.gd")
const VentScript := preload("res://scripts/fx/vent.gd")
const ConsoleScript := preload("res://scripts/fx/console.gd")


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	if Engine.is_editor_hint():
		build()


## Full synchronous build (editor preview and tools): exterior + every zone.
func build() -> void:
	clear()
	begin()
	build_exterior()
	for i in mini(editor_zones, ZoneDefs.campaign.size()):
		build_zone(ZoneDefs.campaign[i])


func clear() -> void:
	for c in get_children():
		c.free()
	zones.clear()


func begin() -> void:
	rng.seed = 7741
	mats = MatLib.new()
	k = Kit.new(mats, null)
	k.cell_size = 9.0


func _set_roots(root: Node3D) -> void:
	zone_root = root
	static_root = _node("Static", root)
	dyn_root = _node("Dynamic", root)
	light_root = _node("Lights", root)
	k.root = static_root


func build_exterior() -> void:
	var root := _node("Exterior")
	_set_roots(root)
	Exterior.new(self).call(&"build")
	_flush_batches()


## Builds zone zi. With async_build the work is spread over frames (await it).
func build_zone(zi: int) -> void:
	if zones.has(zi) or _building.has(zi):
		return
	_building[zi] = true
	var t0 := Time.get_ticks_msec()
	var root := _node("Zone_%d" % zi)
	_set_roots(root)
	rng.seed = 7741 + zi * 101
	k.nav_faces = PackedVector3Array()
	_nav_extra = {}
	cur_zone = zi
	shadow_budget = 0
	var lay := ShipLayout.new(self, zi)
	await lay.build()
	_flush_batches()
	var guarded := LightGuard.guard_tree(root, zi)
	shadow_budget += int(guarded.shadowed)
	var nav := NavigationRegion3D.new()
	nav.name = "Nav"
	root.add_child(nav)
	zones[zi] = {root = root, layout = lay, nav = nav, faces = k.nav_faces, extra = _nav_extra}
	_nav_extra = {}
	_bake_nav(nav, _zone_faces(zi))
	_building.erase(zi)
	print("Zone %d (%s) built in %d ms: %d tris so far, %d lights (%d shadowed; walls: %d shadowed, %d shortened)" % [
		zi, ZoneDefs.zone(zi).get("id", ""), Time.get_ticks_msec() - t0, k.tri_count, root.get_node("Lights").get_child_count(), shadow_budget, guarded.shadowed, guarded.shortened])
	zone_built.emit(zi)


## Yield point used by the layout while streaming.
var _step_t := 0
func step() -> void:
	if OS.get_cmdline_user_args().has("--steptimes"):
		var now := Time.get_ticks_msec()
		print("step %d ms  %s" % [now - _step_t, get_stack()[1].get("function", "") + ":" + str(get_stack()[1].get("line", 0))])
		_step_t = now
	if async_build and is_inside_tree():
		await get_tree().process_frame


func unload_zone(zi: int) -> void:
	if not zones.has(zi):
		return
	(zones[zi].root as Node).queue_free()
	zones.erase(zi)


func zone_ready(zi: int) -> bool:
	return zones.has(zi) and (zones[zi].nav as NavigationRegion3D).navigation_mesh != null and bool((zones[zi].nav as NavigationRegion3D).get_meta(&"baked", false))


## A movable blocker (plank wall, push-over stack) registers its navmesh faces here while the zone
## builds; nav_set() swaps them at run time (broken = no faces) and re-bakes the zone in the
## background, so the crew can walk through a smashed wall and around a fallen stack.
func nav_extra(owner: Object, faces: PackedVector3Array) -> void:
	_nav_extra[owner] = faces


func nav_set(zi: int, owner: Object, faces: PackedVector3Array) -> void:
	if not zones.has(zi):
		return
	var ex: Dictionary = zones[zi].extra
	if faces.is_empty():
		ex.erase(owner)
	else:
		ex[owner] = faces
	_bake_nav(zones[zi].nav, _zone_faces(zi))


## Navmesh faces of a solid box (world space when nothing is pushed on the kit).
func nav_box_faces(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> PackedVector3Array:
	var n0 := k.nav_faces.size()
	k.nav_box(center, size, basis)
	var f := k.nav_faces.slice(n0)
	k.nav_faces.resize(n0)
	return f


func _zone_faces(zi: int) -> PackedVector3Array:
	var f: PackedVector3Array = (zones[zi].faces as PackedVector3Array).duplicate()
	var ex: Dictionary = zones[zi].extra
	for o in ex:
		f.append_array(ex[o])
	return f


func _bake_nav(region: NavigationRegion3D, faces: PackedVector3Array) -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.agent_radius = 0.3
	nm.agent_height = 1.7
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 42.0
	nm.region_min_size = 4.0
	nm.edge_max_error = 1.2
	nm.filter_walkable_low_height_spans = true     # the floor under a stair is not a walkway
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var src := NavigationMeshSourceGeometryData3D.new()
	src.add_faces(faces, Transform3D.IDENTITY)
	if Engine.is_editor_hint():
		return
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		if is_instance_valid(region):
			region.navigation_mesh = nm
			region.set_meta(&"baked", true))


func _node(n: String, parent: Node = self) -> Node3D:
	var nd := Node3D.new()
	nd.name = n
	parent.add_child(nd)
	return nd


func rf(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func chance(p: float) -> bool:
	return rng.randf() < p


# ============================================================ architecture

## Interior volume with floor, ceiling and four walls (cut by registered openings).
## o: wall, floor, ceil (materials), wall_t, floor_t, ceil_t, skip ("nsewfc"), surface, wall_n/s/e/w overrides
func room(mn: Vector3, mx: Vector3, o := {}) -> void:
	var t: float = o.get("wall_t", 0.2)
	var ft: float = o.get("floor_t", 0.3)
	var ct: float = o.get("ceil_t", 0.04)
	var wall: StringName = o.get("wall", &"wall_paint")
	var skip: String = o.get("skip", "")
	if not "f" in skip:
		k.surface = o.get("surface", Kit.SURF_METAL)
		k.cut_aabb(o.get("floor", &"floor_paint"), Vector3(mn.x - t, mn.y - ft, mn.z - t), Vector3(mx.x + t, mn.y, mx.z + t))
	k.surface = Kit.SURF_METAL
	if not "c" in skip:
		k.cut_aabb(o.get("ceil", &"ceiling_paint"), Vector3(mn.x - t, mx.y, mn.z - t), Vector3(mx.x + t, mx.y + ct, mx.z + t), true)
	if not "w" in skip:
		k.cut_aabb(o.get("wall_w", wall), Vector3(mn.x - t, mn.y, mn.z - t), Vector3(mn.x, mx.y, mx.z + t))
	if not "e" in skip:
		k.cut_aabb(o.get("wall_e", wall), Vector3(mx.x, mn.y, mn.z - t), Vector3(mx.x + t, mx.y, mx.z + t))
	if not "n" in skip:
		k.cut_aabb(o.get("wall_n", wall), Vector3(mn.x, mn.y, mn.z - t), Vector3(mx.x, mx.y, mn.z))
	if not "s" in skip:
		k.cut_aabb(o.get("wall_s", wall), Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z + t))


func opening(center: Vector3, size: Vector3) -> void:
	k.holes.append(AABB(center - size * 0.5, size))


## Door opening through a wall lying in the YZ plane at x (axis "x") or XY plane at z (axis "z").
func door_hole(axis: String, pos: Vector3, w := 0.8, h := 1.95, depth := 0.9) -> void:
	if axis == "x":
		opening(pos + Vector3(0, h * 0.5, 0), Vector3(depth, h, w))
	else:
		opening(pos + Vector3(0, h * 0.5, 0), Vector3(w, h, depth))


## Basis whose +Z points along `n` (horizontal) — used to orient wall-mounted things.
static func facing(n: Vector3) -> Basis:
	var z := n.normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Basis(x, Vector3.UP, z)


## Watertight door: rounded frame + coaming built statically, leaf is an animated body.
## pos = centre of the opening at floor level, n = direction the leaf swings into.
func ship_door(pos: Vector3, n: Vector3, o := {}) -> Node3D:
	var w: float = o.get("w", 0.8)
	var h: float = o.get("h", 1.95)
	var sill: float = o.get("sill", 0.12)
	var depth: float = o.get("depth", 0.46)
	var frame_mat: StringName = o.get("frame", &"frame_paint")
	var b := facing(n)
	k.push(Transform3D(b, pos))
	# frame ring: rectangular outside, rounded inside
	var ow := w + 0.32
	var oh := h + 0.3
	var outer := Kit.rounded_rect(ow, oh, 0.08, 3, Vector2(0, h * 0.5 + 0.02))
	var inner := Kit.rounded_rect(w - 0.04, h - sill - 0.04, 0.16, 3, Vector2(0, (h + sill) * 0.5))
	k.extrude_ring(frame_mat, outer, inner, Vector3(0, 0, -depth * 0.5), Vector3.RIGHT, Vector3.UP, depth, true)
	# coaming (sill) the player steps over
	k.surface = Kit.SURF_METAL
	k.box(frame_mat, Vector3(0, sill * 0.5, 0), Vector3(w, sill, depth), Basis.IDENTITY, true)
	k.col_box(Vector3(0, sill * 0.5, depth * 0.5 + 0.12), Vector3(w, sill * 0.7, 0.3), Basis(Vector3.RIGHT, 0.45))
	k.col_box(Vector3(0, sill * 0.5, -depth * 0.5 - 0.12), Vector3(w, sill * 0.7, 0.3), Basis(Vector3.RIGHT, -0.45))
	k.pop()
	if o.get("no_leaf", false):
		return null
	var db := b.rotated(Vector3.UP, PI) if String(o.get("hinge", "left")) == "right" else b
	var door: Node3D = ShipDoorScript.new()
	door.name = "Door_%d" % dyn_root.get_child_count()
	door.position = pos + db * Vector3(-w * 0.5, 0, depth * 0.5)
	door.basis = db
	door.set(&"width", w)
	door.set(&"height", h)
	door.set(&"sill", sill)
	door.set(&"state", o.get("state", "closed"))
	door.set(&"leaf_material", o.get("leaf", &"wall_paint_clean"))
	door.set(&"window", o.get("window", false))
	door.set(&"open_angle", o.get("open_angle", 100.0))
	door.set(&"auto_close", o.get("auto_close", false))
	door.set(&"mats", mats)
	dyn_root.add_child(door)
	return door


## Ordinary door between corridor and room: flat casing, plain leaf with lever handles.
## pos = centre of the opening at floor level, n = direction the leaf swings into.
func plain_door(pos: Vector3, n: Vector3, o := {}) -> Node3D:
	var w: float = o.get("w", 0.8)
	var h: float = o.get("h", 2.0)
	var depth := 0.34
	var frame_mat: StringName = o.get("frame", &"frame_paint")
	var hinge_right := String(o.get("hinge", "left")) == "right"
	var bs := facing(n)
	k.push(Transform3D(bs, pos))
	for sx: float in [-1.0, 1.0]:
		k.box(frame_mat, Vector3(sx * (w * 0.5 + 0.04), h * 0.5, 0), Vector3(0.08, h, depth), Basis.IDENTITY, true)
	k.box(frame_mat, Vector3(0, h + 0.04, 0), Vector3(w + 0.16, 0.08, depth), Basis.IDENTITY, false)
	k.box(&"stainless", Vector3(0, 0.006, 0), Vector3(w, 0.012, depth), Basis.IDENTITY, false)
	k.pop()
	var db := bs.rotated(Vector3.UP, PI) if hinge_right else bs
	var door: Node3D = ShipDoorScript.new()
	door.name = "Door_%d" % dyn_root.get_child_count()
	door.position = pos + db * Vector3(-w * 0.5, 0, depth * 0.5 - 0.01)
	door.basis = db
	door.set(&"width", w)
	door.set(&"height", h)
	door.set(&"sill", 0.0)
	door.set(&"style", "plain")
	door.set(&"state", o.get("state", "closed"))
	door.set(&"leaf_material", o.get("leaf", &"wall_paint_clean"))
	door.set(&"open_angle", o.get("open_angle", 95.0))
	door.set(&"window", o.get("window", false))
	door.set(&"auto_close", o.get("auto_close", false))
	door.set(&"mats", mats)
	dyn_root.add_child(door)
	return door


## A doorway boarded up with nailed planks: blocks the way (and the crew's navmesh) until the host
## smashes it (scripts/fx/plank_wall.gd).
func plank_wall(pos: Vector3, n: Vector3, o := {}) -> Node3D:
	var w: float = o.get("w", 1.2)
	var h: float = o.get("h", 2.0)
	var bs := facing(n)
	var pw: Node3D = preload("res://scripts/fx/plank_wall.gd").new()
	pw.name = "Planks_%d" % dyn_root.get_child_count()
	pw.position = pos
	pw.basis = bs
	pw.set(&"width", w)
	pw.set(&"height", h)
	pw.set(&"mats", mats)
	pw.set(&"zone", cur_zone)
	pw.set(&"seed_v", hash(Vector3i(roundi(pos.x * 10.0), roundi(pos.y * 10.0), roundi(pos.z * 10.0))))
	dyn_root.add_child(pw)
	nav_extra(pw, nav_box_faces(pos + Vector3(0, h * 0.5, 0), Vector3(w + 0.1, h, 0.5), bs))
	return pw


## Plain cabin doorway frame (no watertight ring) with a light wooden/steel leaf.
func cabin_door(pos: Vector3, n: Vector3, o := {}) -> Node3D:
	var oo := o.duplicate()
	oo["sill"] = o.get("sill", 0.06)
	oo["h"] = o.get("h", 1.95)
	oo["w"] = o.get("w", 0.75)
	oo["leaf"] = o.get("leaf", &"wall_paint_clean")
	return ship_door(pos, n, oo)


## Round porthole in a wall. n = direction looking outward. Builds the hole, frame, glass and deadlight.
func porthole(center: Vector3, n: Vector3, r := 0.2, wall_depth := 0.45) -> void:
	var b := facing(n)
	var hole_size := (b * Vector3(r * 2.0 + 0.04, r * 2.0 + 0.04, wall_depth + 0.1)).abs()
	opening(center, hole_size)
	k.push(Transform3D(b, center))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var seg := 24
	for i in seg:
		var a := TAU * i / seg + PI / seg
		var d := Vector2(cos(a), sin(a))
		# outer: square-ish plate that covers the cut
		var sq := d / maxf(absf(d.x), absf(d.y))
		outer.append(sq * (r + 0.09) * 1.0)
		inner.append(d * r)
	k.extrude_ring(&"frame_paint", outer, inner, Vector3(0, 0, -wall_depth * 0.5 - 0.03), Vector3.RIGHT, Vector3.UP, wall_depth + 0.06)
	# brass ring and bolts inside
	k.torus(&"brass", Vector3(0, 0, -wall_depth * 0.5 - 0.04), Vector3.BACK, r + 0.02, 0.025, 28, 6)
	for i in 8:
		var a := TAU * i / 8.0
		k.cyl(&"brass", Vector3(cos(a), sin(a), 0) * (r + 0.065) + Vector3(0, 0, -wall_depth * 0.5 - 0.03),
			Vector3(cos(a), sin(a), 0) * (r + 0.065) + Vector3(0, 0, -wall_depth * 0.5 - 0.06), 0.012, 6)
	# glass slightly recessed
	k.sweep(&"porthole_glass", PackedVector3Array([Vector3(0, 0, -0.02), Vector3(0, 0, 0.0)]), r, 24, true, false)
	# deadlight cover hinged open at the top, inside
	k.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-100)), Vector3(0, r + 0.05, -wall_depth * 0.5 - 0.06)))
	k.cyl(&"frame_paint", Vector3(0, -(r + 0.05), 0), Vector3(0, -(r + 0.05), -0.04), r + 0.04, 20, true)
	k.pop()
	k.pop()


## Rectangular window (bridge / mess front). n = outward direction.
func window_rect(center: Vector3, n: Vector3, w: float, h: float, wall_depth := 0.45) -> void:
	var bs := facing(n)
	opening(center, (bs * Vector3(w + 0.04, h + 0.04, wall_depth + 0.1)).abs())
	k.push(Transform3D(bs, center))
	var outer := Kit.rounded_rect(w + 0.2, h + 0.2, 0.06, 3)
	var inner := Kit.rounded_rect(w, h, 0.09, 3)
	k.extrude_ring(&"frame_paint", outer, inner, Vector3(0, 0, -wall_depth * 0.5 - 0.03), Vector3.RIGHT, Vector3.UP, wall_depth + 0.06)
	k.quad(&"window_glass", Vector3(-w * 0.5, -h * 0.5, 0), Vector3(w * 0.5, -h * 0.5, 0), Vector3(w * 0.5, h * 0.5, 0), Vector3(-w * 0.5, h * 0.5, 0),
		Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2(0, 0))
	# wiper / bolts strip
	k.box(&"paint_black", Vector3(0, -h * 0.5 - 0.05, -wall_depth * 0.5 - 0.05), Vector3(w, 0.03, 0.03), Basis.IDENTITY, false)
	k.pop()


## Straight run of steep ship stairs from `bottom` rising towards direction `dir` (horizontal).
func stairs(bottom: Vector3, dir: Vector3, rise: float, width := 0.8, step_h := 0.22, rails := "both", mat: StringName = &"diamond", run_total := -1.0) -> void:
	var n := int(round(rise / step_h))
	var sh := rise / n
	var run := sh * 1.05 if run_total <= 0.0 else run_total / n
	var b := facing(dir)
	k.push(Transform3D(b, bottom))
	k.surface = Kit.SURF_GRATE
	for i in n:
		var y := sh * (i + 1)
		var z := run * i + run * 0.5
		k.box(mat, Vector3(0, y - 0.02, z), Vector3(width, 0.04, run + 0.06), Basis.IDENTITY, false)
		k.box(&"paint_yellow", Vector3(0, y - 0.01, z - run * 0.5 + 0.03), Vector3(width, 0.025, 0.05), Basis.IDENTITY, false)
	# stringers
	var length := Vector2(run * n, rise).length()
	var ang := atan2(rise, run * n)
	for sx: float in [-1.0, 1.0]:
		k.box(&"paint_grey", Vector3(sx * (width * 0.5 + 0.03), rise * 0.5 + 0.02, run * n * 0.5),
			Vector3(0.05, 0.25, length + 0.1), Basis(Vector3.RIGHT, -ang), true)
	# invisible ramp for the character: top surface runs along the nosings and ends flush with the landing
	var run_t := run * n
	var d := Vector3(0, rise, run_t) / length
	var nrm := Vector3(0, run_t, -rise) / length
	var s0 := -d * 0.2
	var e0 := Vector3(0, rise, run_t)
	k.col_box((s0 + e0) * 0.5 - nrm * 0.05, Vector3(width, 0.1, length + 0.2), Basis(Vector3.RIGHT, -ang))
	# handrails
	for sx: float in [-1.0, 1.0]:
		if rails == "none" or (rails == "left" and sx > 0) or (rails == "right" and sx < 0):
			continue
		var x: float = sx * (width * 0.5 + 0.06)
		var p0 := Vector3(x, 0.9, 0.0)
		var p1 := Vector3(x, rise + 0.9, run * n)
		k.pipe(&"galv", PackedVector3Array([p0 + Vector3(0, -0.85, -0.02), p0, p1, p1 + Vector3(0, 0, 0.35), p1 + Vector3(0, -0.85, 0.35)]), 0.022, 8, 0.1)
		for t: float in [0.33, 0.66]:
			var q := p0.lerp(p1, t)
			k.cyl(&"galv", Vector3(x, q.y - 0.85, q.z), q, 0.015, 6)
	k.surface = Kit.SURF_METAL
	k.pop()


## Vertical ladder: rails, rungs and a climbable Area3D. base = floor point in front of the wall.
## n = direction from the ladder towards the climber.
func ladder(base: Vector3, n: Vector3, height: float, width := 0.45, top_exit := 1.0) -> void:
	var b := facing(n)
	k.push(Transform3D(b, base))
	for sx: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(sx * width * 0.5, (height + top_exit) * 0.5, 0), Vector3(0.05, height + top_exit, 0.05), Basis.IDENTITY, false)
		for y: float in [0.4, height * 0.5, height - 0.2]:
			k.box(&"galv", Vector3(sx * width * 0.5, y, -0.09), Vector3(0.04, 0.04, 0.16), Basis.IDENTITY, false)
	var rungs := int(height / 0.3)
	for i in rungs:
		var y := 0.3 * (i + 1)
		k.cyl(&"galv", Vector3(-width * 0.5, y, 0), Vector3(width * 0.5, y, 0), 0.016, 6)
	k.pop()
	var area := Area3D.new()
	area.name = "Ladder"
	area.add_to_group(&"ladder")
	area.set_meta(&"top", base.y + height)
	area.set_meta(&"normal", n.normalized())
	area.collision_layer = 4
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width + 0.3, height + 0.6, 0.9)
	cs.shape = bs
	area.add_child(cs)
	area.transform = Transform3D(b, base + b * Vector3(0, (height + 0.6) * 0.5 - 0.1, 0.4))
	dyn_root.add_child(area)


## Railing along a polyline (top rail, mid rail, posts).
func railing(pts: PackedVector3Array, h := 1.0, mat: StringName = &"galv", post_step := 1.1, kick := true) -> void:
	var top := PackedVector3Array()
	var mid := PackedVector3Array()
	for p in pts:
		top.append(p + Vector3(0, h, 0))
		mid.append(p + Vector3(0, h * 0.5, 0))
	k.pipe(mat, top, 0.022, 8, 0.12)
	k.pipe(mat, mid, 0.016, 6, 0.12)
	for i in pts.size() - 1:
		var a := pts[i]
		var bb := pts[i + 1]
		var segs := maxi(1, int(ceil(a.distance_to(bb) / post_step)))
		for s in segs + 1:
			if s == segs and i < pts.size() - 2:
				continue
			var p := a.lerp(bb, float(s) / segs)
			k.box(mat, p + Vector3(0, h * 0.5, 0), Vector3(0.04, h, 0.04), Basis.IDENTITY, false)
		if kick:
			var d := bb - a
			var c := (a + bb) * 0.5 + Vector3(0, 0.05, 0)
			k.box(mat, c, Vector3(0.01, 0.1, d.length()), facing(d), false)
		# collision wall for the rail
		var dd := bb - a
		k.col_box((a + bb) * 0.5 + Vector3(0, h * 0.5, 0), Vector3(0.08, h, dd.length()), facing(dd))


# ============================================================ lighting

func _light_common(l: Light3D, col: Color, energy: float, shadow: bool) -> void:
	l.light_color = col
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.light_volumetric_fog_energy = 1.2
	l.light_specular = 0.35        # matte ship: lamps leave soft highlights, not hot spots
	l.distance_fade_enabled = true
	l.distance_fade_begin = 24.0
	l.distance_fade_length = 6.0
	l.distance_fade_shadow = 12.0
	l.light_size = 0.0             # no PCSS: its penumbra search lets light seep through thin walls
	shadow_settings(l)
	if shadow:
		shadow_budget += 1


## Shadow parameters every ship light shares (also used when LightGuard turns a shadow on).
## The bias stays under the deckhead thickness (ShipLayout.CEIL) or the occluders erode; there is
## no light_size (PCSS): its blocker search reads past a 24 cm wall and the next room's lamp bleeds
## through in a soft wedge. Softness comes from shadow_blur instead.
static func shadow_settings(l: Light3D) -> void:
	l.light_size = 0.0
	l.shadow_bias = 0.015
	l.shadow_normal_bias = 1.2
	l.shadow_blur = 1.4
	if l is OmniLight3D:
		# dual paraboloid warps badly on big flat walls and lets light through the corners
		(l as OmniLight3D).omni_shadow_mode = OmniLight3D.SHADOW_CUBE


func omni(pos: Vector3, col: Color, energy: float, rng_m: float, shadow := false, parent: Node = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	_light_common(l, col, energy, shadow)
	l.omni_range = rng_m
	l.omni_attenuation = 1.4
	l.position = pos
	(parent if parent else light_root).add_child(l)
	return l


func spot(pos: Vector3, dir: Vector3, col: Color, energy: float, rng_m: float, angle := 60.0, shadow := true, parent: Node = null) -> SpotLight3D:
	var l := SpotLight3D.new()
	_light_common(l, col, energy, shadow)
	l.spot_range = rng_m
	l.spot_angle = angle
	l.spot_angle_attenuation = 0.8
	l.spot_attenuation = 1.2
	(parent if parent else light_root).add_child(l)
	l.global_transform = Transform3D(facing_any(-dir), pos)
	return l


## Basis whose -Z points along `dir` (any direction).
static func facing_any(z_dir: Vector3) -> Basis:
	var z := z_dir.normalized()
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x), z)


## One colour temperature for every practical light keeps the image calm and coherent.
const LIGHT_COL := Color(0.88, 0.94, 0.97)   ## cold white, the one light colour (no mint cast)
const FLUORO_COL := LIGHT_COL


## Ceiling fluorescent fixture. mode: on, flicker, dead, buzz, emergency
func fluoro(pos: Vector3, along_z := true, mode := "on", shadow := true, energy := 2.4, length := 1.25, fill := true) -> Node3D:
	var size := Vector3(0.24, 0.09, length) if along_z else Vector3(length, 0.09, 0.24)
	k.box(&"paint_grey", pos + Vector3(0, 0.045, 0), size, Basis.IDENTITY, false)
	var holder := _node("Fluoro", dyn_root)
	holder.position = pos
	var tube_mat: Material = mats.get_mat(&"fluoro_off" if mode == "dead" else &"fluoro")
	if mode == "flicker" or mode == "buzz":
		tube_mat = mats.unique(&"fluoro")
	for side: float in [-0.055, 0.055]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.016
		cm.bottom_radius = 0.016
		cm.height = length - 0.1
		cm.radial_segments = 8
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = tube_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(side, -0.02, 0) if along_z else Vector3(0, -0.02, side)
		mi.rotation = Vector3(PI * 0.5, 0, 0) if along_z else Vector3(0, 0, PI * 0.5)
		holder.add_child(mi)
	if mode == "dead":
		return holder
	holder.add_to_group(&"fluoro_hum")
	var l := spot(pos + Vector3(0, -0.06, 0), Vector3.DOWN, FLUORO_COL, energy, 9.0, 72.0, shadow, holder)
	var lights: Array = [l]
	if fill:
		var fl := omni(Vector3(0, -0.12, 0), FLUORO_COL, energy * 0.2, 4.5, false, holder)   # pools of light, not a lit box
		fl.set_meta(&"fill", true)          # LightGuard shortens it at walls instead of shadowing it
		lights.append(fl)
	else:
		l.spot_angle = 88.0
	if mode != "on":
		var f: Node = FlickerScript.new()
		f.set(&"mode", mode)
		f.set(&"lights", lights)
		f.set(&"material", tube_mat)
		holder.add_child(f)
	return holder


## Caged bulkhead lamp (wall or ceiling). n = mount normal (direction the lamp points).
## The cage is its own mesh and casts no shadow: bars a few centimetres from the bulb would throw a
## hard black cross over the whole wall.
func cage_lamp(pos: Vector3, n: Vector3, col := LIGHT_COL, energy := 1.6, rng_m := 6.0, shadow := true, mode := "on") -> Node3D:
	var b := facing_any(-n)
	var holder := _node("CageLamp", dyn_root)
	holder.position = pos
	var ck := Kit.new(mats)
	ck.push(Transform3D(b, Vector3.ZERO))
	ck.cyl(&"paint_grey", Vector3(0, 0, 0), Vector3(0, 0, -0.06), 0.09, 12)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		ck.pipe(&"paint_grey", PackedVector3Array([Vector3(cos(a), sin(a), 0) * 0.085 + Vector3(0, 0, -0.06),
			Vector3(cos(a), sin(a), 0) * 0.085 + Vector3(0, 0, -0.17), Vector3(0, 0, -0.24)]), 0.007, 4, 0.05)
	ck.torus(&"paint_grey", Vector3(0, 0, -0.13), Vector3.FORWARD, 0.085, 0.007, 16, 4)
	ck.pop()
	var cage := MeshInstance3D.new()
	cage.name = "Cage"
	cage.mesh = ck.build_mesh()
	cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(cage)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.16
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var bulb_mat: Material = mats.unique(&"bulb_warm") if mode != "on" else mats.get_mat(&"bulb_warm")
	if mode == "dead":
		bulb_mat = mats.get_mat(&"glass_dirty")
	mi.material_override = bulb_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = b * Vector3(0, 0, -0.13)
	holder.add_child(mi)
	if mode == "dead":
		return holder
	var l := omni(b * Vector3(0, 0, -0.2), col, energy, rng_m, shadow, holder)
	if mode != "on":
		var f: Node = FlickerScript.new()
		f.set(&"mode", mode)
		f.set(&"lights", [l])
		f.set(&"material", bulb_mat)
		holder.add_child(f)
	return holder


## Lamp hanging from the ceiling on a chain that swings with the roll of the ship.
func swinging_lamp(pivot: Vector3, length: float, o := {}) -> Node3D:
	var lamp: Node3D = SwingingLampScript.new()
	lamp.position = pivot
	lamp.set(&"length", length)
	lamp.set(&"style", o.get("style", "shade"))
	lamp.set(&"light_color", o.get("color", Color(1.0, 0.8, 0.55)))
	lamp.set(&"energy", o.get("energy", 2.2))
	lamp.set(&"light_range", o.get("range", 8.0))
	lamp.set(&"shadow", o.get("shadow", true))
	lamp.set(&"flicker", o.get("flicker", ""))
	lamp.set(&"mats", mats)
	lamp.set(&"payload", o.get("payload", null))
	if o.get("shadow", true):
		shadow_budget += 1
	dyn_root.add_child(lamp)
	return lamp


func beacon(pos: Vector3, col := Color(1.0, 0.1, 0.03), energy := 4.0) -> Node3D:
	var bc: Node3D = BeaconScript.new()
	bc.position = pos
	bc.set(&"color", col)
	bc.set(&"energy", energy)
	bc.set(&"mats", mats)
	shadow_budget += 1
	dyn_root.add_child(bc)
	return bc


# ============================================================ details

func decal(tex_name: String, pos: Vector3, size: Vector3, yaw_deg := 0.0, normal := Vector3.UP, mod := Color.WHITE, orm := "") -> Decal:
	var d := Decal.new()
	d.texture_albedo = load(MatLib.GEN % tex_name)
	if orm != "":
		d.texture_orm = load(MatLib.GEN % orm)
	d.size = size
	d.modulate = mod
	d.albedo_mix = 1.0
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = 1
	var up := normal.normalized()
	var ref := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(up).normalized()
	var bs := Basis(x, up, x.cross(up)).rotated(up, deg_to_rad(yaw_deg))
	d.transform = Transform3D(bs, pos)
	d.distance_fade_enabled = true
	d.distance_fade_begin = 20.0
	d.distance_fade_length = 6.0
	dyn_root.add_child(d)
	return d


func puddle(pos: Vector3, size: float, yaw := 0.0) -> void:
	decal("decal_puddle", pos, Vector3(size, 0.3, size * rf(0.6, 1.0)), yaw, Vector3.UP, Color.WHITE, "decal_puddle_orm")


func water_plane(center: Vector3, size: Vector2, mat: StringName = &"water") -> Node3D:
	var w: Node3D = LevelWaterScript.new()
	w.position = center
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 4
	pm.subdivide_depth = 4
	mi.mesh = pm
	mi.material_override = mats.get_mat(mat)
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	w.add_child(mi)
	dyn_root.add_child(w)
	return w


func spinner(node: Node3D, axis: Vector3, speed: float) -> void:
	var s: Node = SpinnerScript.new()
	s.set(&"axis", axis)
	s.set(&"speed", speed)
	node.add_child(s)


## Static model (tripo GLB) scaled so its largest extent equals `size`, placed on the floor at pos.
func model(path: String, pos: Vector3, yaw_deg := 0.0, size := 1.0, axis := -1, collide := true, tilt := Vector3.ZERO, squash := 1.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	if not collide and path.get_file().get_basename() in BATCHED:
		_batch_model(path, pos, yaw_deg, size, axis, tilt, squash)
		return null
	var scn: PackedScene = load(path)
	var inst := scn.instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = path.get_file().get_basename()
	holder.add_child(inst)
	# tripo exports face +X; our props face +Z
	var rot := Basis(Vector3.UP, deg_to_rad(MODEL_FRONT_YAW))
	inst.transform = Transform3D(rot, Vector3.ZERO)
	var bb := _aabb_of(holder)
	var ext := bb.size
	var big := ext.x
	if axis == -1:
		big = maxf(ext.x, maxf(ext.y, ext.z))
	else:
		big = ext[axis]
	var s := size / maxf(big, 0.001)
	inst.transform = Transform3D(rot.scaled(Vector3.ONE * s), -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * s)
	holder.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw_deg), deg_to_rad(tilt.z))), pos)
	dyn_root.add_child(holder)
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_STATIC
	if collide:
		var body := StaticBody3D.new()
		body.set_meta(&"surface", Kit.SURF_METAL)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = ext * s * 0.92
		cs.shape = box
		cs.position = Vector3(0, ext.y * s * 0.5, 0)
		body.add_child(cs)
		holder.add_child(body)
		k.nav_box(holder.transform * cs.position, box.size, holder.transform.basis)
	return holder


## Repeated small props (fish, boots, blankets) are drawn as one MultiMesh per mesh.
const BATCHED := ["cod", "boots", "blanket"]
var _mm := {}          # Mesh -> Array[Transform3D]
var _model_cache := {}  # path -> {meshes = [[Mesh, Transform3D]], bb = AABB}


func _model_info(path: String) -> Dictionary:
	if _model_cache.has(path):
		return _model_cache[path]
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.add_child(inst)
	inst.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(MODEL_FRONT_YAW)), Vector3.ZERO)
	var meshes := []
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		meshes.append([m.mesh, _rel_xf(m, holder)])
	var info := {meshes = meshes, bb = _aabb_of(holder)}
	holder.free()
	_model_cache[path] = info
	return info


func _batch_model(path: String, pos: Vector3, yaw_deg: float, size: float, axis: int, tilt: Vector3, squash := 1.0) -> void:
	var info := _model_info(path)
	var bb: AABB = info.bb
	var ext := bb.size
	var big := maxf(ext.x, maxf(ext.y, ext.z)) if axis == -1 else ext[axis]
	var s := size / maxf(big, 0.001)
	var norm := Transform3D(Basis.IDENTITY.scaled(Vector3(s, s * squash, s)), -Vector3(bb.get_center().x * s, bb.position.y * s * squash, bb.get_center().z * s))
	var place := Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw_deg), deg_to_rad(tilt.z))), pos)
	for entry: Array in info.meshes:
		var list: Array = _mm.get(entry[0], [])
		list.append(place * norm * (entry[1] as Transform3D))
		_mm[entry[0]] = list


func _flush_batches() -> void:
	for mesh: Mesh in _mm:
		var xfs: Array = _mm[mesh]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Batch_%s" % mesh.resource_name
		mmi.multimesh = mm
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		dyn_root.add_child(mmi)
	_mm.clear()


static func _aabb_of(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := _rel_xf(m, n)
		var b := xf * m.mesh.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


static func _rel_xf(child: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = child
	while cur and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


# ============================================================ gameplay fittings

## Duct grille at a duct mouth. pos = wall centre line at floor level, n = from the duct into the room.
func vent(pos: Vector3, n: Vector3, net: String) -> Node3D:
	var v: Node3D = VentScript.new()
	v.name = "Vent_%d" % dyn_root.get_child_count()
	v.position = pos + n * (ZoneDefs.T * 0.5 + 0.005)
	v.basis = facing(n)
	v.set_meta(&"net", net)
	v.set(&"mats", mats)
	dyn_root.add_child(v)
	return v


## Zone control console against a wall; `n` = the way it faces (into the room).
func console(pos: Vector3, n: Vector3, zi: int) -> Node3D:
	var bs := facing(n)
	k.push(Transform3D(bs, pos))
	k.surface = Kit.SURF_METAL
	# one solid wedge: vertical back, sloped desk on top, vertical front fascia
	var zf := 0.32
	var zb := -0.30
	var yf := 0.78
	var yb := 0.98
	var profile := PackedVector2Array([Vector2(zb, 0.0), Vector2(zf, 0.0), Vector2(zf, yf), Vector2(zb, yb)])
	k.extrude(&"paint_grey", profile, Vector3(0.75, 0, 0), Vector3.BACK, Vector3.UP, 1.5, true)
	# front: two recessed access doors, seam, handles, vent and labels
	k.box(&"paint_black", Vector3(0, 0.38, zf + 0.002), Vector3(1.12, 0.54, 0.012), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, 0.38, zf + 0.008), Vector3(0.012, 0.5, 0.006), Basis.IDENTITY, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"paint_grey", Vector3(sx * 0.28, 0.38, zf + 0.012), Vector3(0.46, 0.46, 0.004), Basis.IDENTITY, false)
		k.box(&"galv", Vector3(sx * 0.08, 0.42, zf + 0.018), Vector3(0.14, 0.022, 0.01), Basis.IDENTITY, false)
		k.box(&"galv", Vector3(sx * 0.72, 0.39, zf + 0.01), Vector3(0.02, 0.76, 0.012), Basis.IDENTITY, false)
	for i in 7:
		k.box(&"galv", Vector3(-0.36 + i * 0.12, 0.12, zf + 0.012), Vector3(0.08, 0.008, 0.006), Basis.IDENTITY, false)
	k.box(&"paint_yellow", Vector3(0.55, 0.62, zf + 0.022), Vector3(0.14, 0.07, 0.004), Basis.IDENTITY, false)
	# sloped desk: a recessed keyboard well with framed, bevelled keycaps, knobs and a wrist pad
	var slope := atan2(yb - yf, zf - zb)
	k.push(Transform3D(Basis(Vector3.RIGHT, slope), Vector3(0, 0.888, 0.01)))
	# well rim and dark floor
	k.box(&"paint_black", Vector3(0, 0.004, 0), Vector3(1.02, 0.008, 0.32), Basis.IDENTITY, false)
	for zz: float in [-0.166, 0.166]:
		k.box(&"galv", Vector3(0, 0.012, zz), Vector3(1.06, 0.014, 0.018), Basis.IDENTITY, false)
	for xx: float in [-0.516, 0.516]:
		k.box(&"galv", Vector3(xx, 0.012, 0), Vector3(0.018, 0.014, 0.34), Basis.IDENTITY, false)
	# three rows of keycaps: black skirt, lighter cap
	for row in 3:
		for i in 9:
			var kx := -0.36 + i * 0.09
			var kz := -0.095 + row * 0.09
			k.box(&"paint_black", Vector3(kx, 0.012, kz), Vector3(0.062, 0.012, 0.052), Basis.IDENTITY, false)
			k.box(&"paint_grey", Vector3(kx, 0.019, kz), Vector3(0.05, 0.008, 0.04), Basis.IDENTITY, false)
	k.box(&"paint_black", Vector3(0, 0.012, 0.128), Vector3(0.3, 0.014, 0.04), Basis.IDENTITY, false)
	k.box(&"paint_grey", Vector3(0, 0.02, 0.128), Vector3(0.28, 0.006, 0.03), Basis.IDENTITY, false)
	# side knobs and status LEDs on the metal margins
	for sx: float in [-1.0, 1.0]:
		k.cyl(&"paint_black", Vector3(sx * 0.58, 0.006, -0.06), Vector3(sx * 0.58, 0.026, -0.06), 0.034, 14)
		k.cyl(&"chrome", Vector3(sx * 0.58, 0.026, -0.06), Vector3(sx * 0.58, 0.03, -0.06), 0.02, 12)
		k.box(&"led_green" if sx < 0.0 else &"led_amber", Vector3(sx * 0.58, 0.012, 0.08), Vector3(0.014, 0.006, 0.014), Basis.IDENTITY, false)
	# front lip and a rubber wrist pad
	k.box(&"galv", Vector3(0, 0.016, 0.19), Vector3(1.34, 0.02, 0.028), Basis.IDENTITY, false)
	k.box(&"black_rubber", Vector3(0, 0.019, 0.158), Vector3(1.1, 0.012, 0.045), Basis.IDENTITY, false)
	k.pop()
	# monitor bridge standing on the back of the wedge
	for sx3: float in [-0.62, 0.62]:
		k.box(&"galv", Vector3(sx3, 1.13, zb + 0.01), Vector3(0.05, 0.32, 0.05), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, 1.28, zb + 0.01), Vector3(1.3, 0.05, 0.06), Basis.IDENTITY, false)
	k.box(&"black_rubber", Vector3(0.58, 0.86, zb - 0.01), Vector3(0.05, 0.24, 0.05), Basis.IDENTITY, false)
	for sx4: float in [-1.0, 1.0]:
		k.push(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(sx4 * 0.34, 1.47, zb + 0.08)))
		k.box(&"paint_black", Vector3.ZERO, Vector3(0.64, 0.48, 0.07), Basis.IDENTITY, false)
		for yy: float in [-0.245, 0.245]:
			k.box(&"galv", Vector3(0, yy, 0), Vector3(0.66, 0.02, 0.09), Basis.IDENTITY, false)
		for xx: float in [-0.325, 0.325]:
			k.box(&"galv", Vector3(xx, 0, 0), Vector3(0.02, 0.48, 0.09), Basis.IDENTITY, false)
		k.box(&"led_green", Vector3(0.24, -0.21, 0.045), Vector3(0.02, 0.012, 0.004), Basis.IDENTITY, false)
		k.pop()
	k.pop()
	var c: Node3D = ConsoleScript.new()
	c.name = "Console_%d" % zi
	c.transform = Transform3D(bs, pos)
	c.set(&"zone", zi)
	c.set(&"mats", mats)
	dyn_root.add_child(c)
	return c

