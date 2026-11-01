class_name ZoneGrid
extends RefCounted
## Grid facts the editor needs about the open zone: which cell edges carry a wall, the faces of
## those walls (for snapping things flush), and conversions between world points and cells.
## Built from a prepared ShipLayout, so it follows exactly the same wall rules as the builder.

const S := ZoneDefs.S
const T := ZoneDefs.T
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var lay: ShipLayout
var z: Dictionary
var edges: Array = []          ## per layer: [{c, d, mid: Vector3, along_x, kind}]
var faces: Array = []          ## per layer: [{n: Vector3, at: float, along_x, a0, a1, y}]


func _init(layout: ShipLayout) -> void:
	lay = layout
	z = lay.Z
	for l in lay.L.size():
		var el: Array = []
		var fl: Array = []
		var m: Array = lay.L[l].map
		var y: float = lay.L[l].y
		for j in m.size():
			for i in (m[j] as String).length():
				var c := Vector2i(i, j)
				var t := lay.ch(l, c)
				if not ZoneDefs.walkable(t):
					continue
				for d: Vector2i in DIRS:
					var n := c + d
					var u := lay.ch(l, n)
					var both := ZoneDefs.walkable(u)
					if both and (n.x < c.x or n.y < c.y):
						continue
					var kind := lay._edge_kind(l, c, t, n, u)
					if kind == "" or kind == "rail":
						continue
					var mid := lay.center(l, c) + Vector3(d.x, 0, d.y) * S * 0.5
					var along_x := d.y != 0
					el.append({c = c, d = d, mid = mid, along_x = along_x, kind = kind, l = l})
					var at := mid.z if along_x else mid.x
					var a0 := (mid.x if along_x else mid.z) - S * 0.5
					if t != "O":
						fl.append({n = -Vector3(d.x, 0, d.y), at = at - (d.y if along_x else d.x) * T * 0.5, along_x = along_x, a0 = a0, a1 = a0 + S, y = y})
					if both and u != "O":
						fl.append({n = Vector3(d.x, 0, d.y), at = at + (d.y if along_x else d.x) * T * 0.5, along_x = along_x, a0 = a0, a1 = a0 + S, y = y})
		edges.append(el)
		faces.append(fl)


func layer_y(l: int) -> float:
	return float(lay.L[l].y) if l < lay.L.size() else 0.0


func layer_top(l: int) -> float:
	return float(lay.L[l].ceil) if l < lay.L.size() else 3.0


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - ZoneDefs.X0) / S), floori((p.z - ZoneDefs.Z0) / S) - int(z.row0))


func center(l: int, c: Vector2i) -> Vector3:
	return lay.center(l, c)


func ch(l: int, c: Vector2i) -> String:
	return lay.ch(l, c)


## The layer whose floor is the highest one at or below y.
func layer_at_y(y: float) -> int:
	var best := 0
	for l in lay.L.size():
		if float(lay.L[l].y) <= y + 0.05:
			best = l
	return best


## The wall edge nearest to p on layer l within max_d, or {}.
func nearest_edge(l: int, p: Vector3, max_d := 1.5) -> Dictionary:
	var best := {}
	var bd := max_d
	if l >= edges.size():
		return best
	for e: Dictionary in edges[l]:
		var m: Vector3 = e.mid
		var along := Vector3(1, 0, 0) if e.along_x else Vector3(0, 0, 1)
		var rel := Vector3(p.x - m.x, 0, p.z - m.z)
		var t := clampf(rel.dot(along), -S * 0.5, S * 0.5)
		var dist := (rel - along * t).length()
		if dist < bd:
			bd = dist
			best = e
	return best


## The wall face nearest to p on layer l, whose span covers p, within max_d: {n, at, along_x, ...}.
func nearest_face(l: int, p: Vector3, max_d := 0.8) -> Dictionary:
	var best := {}
	var bd := max_d
	if l >= faces.size():
		return best
	for f: Dictionary in faces[l]:
		var along := p.x if f.along_x else p.z
		if along < float(f.a0) - 0.3 or along > float(f.a1) + 0.3:
			continue
		var across := (p.z if f.along_x else p.x) - float(f.at)
		var n: Vector3 = f.n
		var signed := across * (n.z if f.along_x else n.x)
		if signed < -0.15:
			continue
		if absf(across) < bd:
			bd = absf(across)
			best = f
	return best


## Edge key for a door / window / console defined by cell + dir.
func has_wall(l: int, c: Vector2i, d: Vector2i) -> bool:
	for e: Dictionary in (edges[l] if l < edges.size() else []):
		if (e.c == c and e.d == d) or (e.c == c + d and e.d == -d):
			return true
	return false
