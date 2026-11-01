@tool
class_name RoomBox
extends RefCounted
## Room interior with four walls; hands out free stretches of wall for furniture while keeping
## door swings, duct mouths and anything already placed clear.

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
		block_point(d.pos, 0.75, 1.15)
	for mo: Dictionary in mouths:
		block_point(mo.pos, 0.6, 0.6)


func block_point(p: Vector3, before: float, after: float, across_max := 0.4) -> void:
	for wn in walls:
		var w: Dictionary = walls[wn]
		var rel: Vector3 = p - w.o
		var across := absf(rel.dot(w.n))
		if across > across_max:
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


## Keeps the wall stretch behind an existing item free (auto-furnishing a room that has things in it).
func block_box(world: AABB) -> void:
	var c := world.get_center()
	var half := maxf(world.size.x, world.size.z) * 0.5 + 0.05
	block_point(Vector3(c.x, y, c.z), half, half, half + 0.45)
