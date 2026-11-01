@tool
class_name Furnisher
extends RefCounted
## Collects the items a RoomType (or another one-off dresser) lays out. Emitting only records them;
## they become ordinary zone items. Its own random generator keeps auto-furnishing repeatable.

const LIGHT := ShipBuilder.LIGHT_COL

var items: Array = []
var rng := RandomNumberGenerator.new()
var layer := 0
var room := ""            ## room key ("layer:letter") the items are filed under, if any
var id_prefix := "f"
var _n := 0


func rf(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func chance(p: float) -> bool:
	return rng.randf() < p


func emit(type: String, pos: Vector3, yaw := 0.0, p := {}) -> Dictionary:
	_n += 1
	var it := {id = "%s%d" % [id_prefix, _n], type = type, layer = layer, pos = pos, yaw = yaw, p = p,
		seed = rng.randi() & 0x7fffffff}
	if room != "":
		it.room = room
	items.append(it)
	return it


func model(file: String, pos: Vector3, yaw := 0.0, size := 1.0, axis := -1, collide := true, tilt := Vector3.ZERO, squash := 1.0) -> Dictionary:
	return emit("model", pos, yaw, {model = file, size = size, axis = axis, collide = collide, tilt = [tilt.x, tilt.z], squash = squash})


## Decal with the same arguments as ShipBuilder.decal(); wall decals face along their normal.
func decal(tex: String, pos: Vector3, size: Vector3, yaw := 0.0, normal := Vector3.UP, mod := Color.WHITE, orm := "") -> Dictionary:
	var p := {tex = tex, size = [size.x, size.y, size.z], color = [mod.r, mod.g, mod.b, mod.a], orm = orm}
	if normal.normalized().dot(Vector3.UP) > 0.9:
		return emit("decal", pos, yaw, p)
	p.wall = true
	p.spin = yaw
	var n := Vector3(normal.x, 0, normal.z).normalized()
	return emit("decal", pos, rad_to_deg(atan2(n.x, n.z)), p)


func puddle(pos: Vector3, size: float, yaw := 0.0) -> Dictionary:
	return emit("puddle", pos, yaw, {size = size})


## Caged lamp: n = DOWN for the deckhead, else the horizontal direction it shines into the room.
func cage(pos: Vector3, n: Vector3, energy := 1.6, range_m := 6.0, shadow := true, mode := "on") -> Dictionary:
	var p := {energy = energy, range = range_m, shadow = shadow, mode = mode, ceiling = n.y < -0.9}
	if p.ceiling:
		return emit("cage_lamp", pos, 0.0, p)
	var h := Vector3(n.x, 0, n.z).normalized()
	return emit("cage_lamp", pos, rad_to_deg(atan2(h.x, h.z)), p)


func fluoro(pos: Vector3, along_z := true, mode := "on", shadow := true, energy := 2.4, length := 1.25, fill := true) -> Dictionary:
	return emit("fluoro", pos, 0.0 if along_z else 90.0, {mode = mode, shadow = shadow, energy = energy, length = length, fill = fill})


func omni(pos: Vector3, energy: float, range_m: float, shadow := false, fog := 1.2) -> Dictionary:
	return emit("omni", pos, 0.0, {energy = energy, range = range_m, shadow = shadow, fog = fog})


## Pipe run along world points; stored relative to its first point.
func pipe_run(pts: PackedVector3Array, r: float, mat: StringName, ceiling_y := NAN, step := 1.6, flanges := true, tint := Color(0, 0, 0, 0)) -> Dictionary:
	var o := pts[0]
	var rel := []
	for q in pts:
		rel.append([q.x - o.x, q.y - o.y, q.z - o.z])
	return emit("pipe_run", o, 0.0, {pts = rel, r = r, mat = String(mat), ceil = ceiling_y - o.y if not is_nan(ceiling_y) else -1.0,
		step = step, flanges = flanges, tint = [tint.r, tint.g, tint.b] if tint.a > 0.0 else []})


## A beam given by its world box centre and size.
func beam(center: Vector3, size: Vector3, mat: StringName = &"frame_paint") -> Dictionary:
	return emit("beam", center - Vector3(0, size.y * 0.5, 0), 0.0, {w = size.x, h = size.y, d = size.z, mat = String(mat)})


# ------------------------------------------------------------------ room helpers

## Fluorescent tubes down the long axis: one in a small room, two in a big one.
func light(rb: RoomBox, mode := "on", energy := 2.0) -> void:
	var a := rb.a
	var n := 1 if rb.area() < 22.0 else 2
	var along_z := a.size.z > a.size.x
	for i in n:
		var t := (i + 0.5) / n
		var p := Vector3(a.position.x + a.size.x * (0.5 if along_z else t), rb.top - 0.02, a.position.z + a.size.z * (t if along_z else 0.5))
		fluoro(p, along_z, mode if i == 0 else "on", i == 0, energy)


func clutter_floor(rb: RoomBox, count: int) -> void:
	for i in count:
		var p := rb.center() + Vector3(rf(-0.35, 0.35) * rb.a.size.x, 0, rf(-0.35, 0.35) * rb.a.size.z)
		decal("decal_grime", p, Vector3(1.4, 0.3, 1.4), rf(0, 180), Vector3.UP, Color(1, 1, 1, 0.6))
