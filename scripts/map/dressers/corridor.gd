@tool
extends Dresser
## Corridor services along every straight corridor run: lagged and painted pipes and a cable tray
## tight under the deckhead, a fluorescent fitting every other cell (some dead, flickering or
## buzzing), handrails along unbroken wall, and the odd extinguisher, fire point, notice, clock,
## rust streak, puddle and patch of grime.

const S := ZoneDefs.S
const T := ZoneDefs.T


func _init() -> void:
	id = "corridor"
	name = "布置走廊设施"
	hint = "沿走廊铺管线、电缆桥架、灯管、扶手和墙面杂物"


func dress(lay: ShipLayout, f: Furnisher, only: Array = []) -> void:
	for run: Array in lay._runs():
		var l: int = run[0]
		var a: Vector2i = run[1]
		var e: Vector2i = run[2]
		var stp := Vector2i(1, 0) if int(run[3]) == 0 else Vector2i(0, 1)
		var hit := only.is_empty()
		for i in (e - a).x + (e - a).y + 1:
			if _wanted(only, l, a + stp * i):
				hit = true
		if not hit:
			continue
		f.layer = l
		var axis: int = run[3]
		var y: float = lay.L[l].y
		var top: float = lay.L[l].ceil
		var dir := Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)
		var lat := Vector3(0, 0, 1) if axis == 0 else Vector3(1, 0, 0)
		var step := Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
		var p0 := lay.center(l, a) - dir * S * 0.5 + dir * T * 0.5
		var p1 := lay.center(l, e) + dir * S * 0.5 - dir * T * 0.5
		# services ride tight under the deckhead: short hangers, nothing dangling into the corridor
		var hy := top - y - 0.24 - (0.0 if axis == 1 else 0.12)
		f.pipe_run(PackedVector3Array([p0 + lat * -0.35 + Vector3(0, hy, 0), p1 + lat * -0.35 + Vector3(0, hy, 0)]), 0.075, &"fabric", top, 1.5, false, Color(0.88, 0.87, 0.82))
		f.pipe_run(PackedVector3Array([p0 + lat * -0.05 + Vector3(0, hy + 0.04, 0), p1 + lat * -0.05 + Vector3(0, hy + 0.04, 0)]), 0.035, &"pipe_paint", top, 2.0)
		f.pipe_run(PackedVector3Array([p0 + lat * 0.12 + Vector3(0, hy + 0.06, 0), p1 + lat * 0.12 + Vector3(0, hy + 0.06, 0)]), 0.028, &"galv", top, 2.0)
		var ta := p0 + lat * 0.45 + Vector3(0, hy - 0.02, 0)
		var tc := p1 + lat * 0.45 + Vector3(0, hy - 0.02, 0)
		f.emit("cable_tray", ta, 0.0, {c = [tc.x - ta.x, tc.y - ta.y, tc.z - ta.z], w = 0.28, cables = 6, straps = top - ta.y})
		var n_cells := (e - a).x + (e - a).y + 1
		var rail_from := {}           # side -> start / end of the open handrail stretch
		var rail_to := {}
		for ci in n_cells:
			var cell := a + step * ci
			var cc := lay.center(l, cell)
			if ci % 2 == 1 or (n_cells <= 2 and ci == 0):
				var roll := hash(Vector3i(lay.zi * 31 + cell.x * 7, l, cell.y * 13)) % 100
				var mode := "on"
				if roll < 22:
					mode = "dead"
				elif roll < 36:
					mode = "flicker"
				elif roll < 42:
					mode = "buzz"
				f.fluoro(Vector3(cc.x, top - 0.02, cc.z) + lat * -0.64, axis == 1, mode, roll % 3 == 0, 1.8, 1.25, roll % 4 == 0)
			for s: float in [-1.0, 1.0]:
				var nb := cell + Vector2i(int(lat.x * s), int(lat.z * s))
				var hp := cc + lat * s * (S * 0.5 - T * 0.5 - 0.07) + Vector3(0, 0.95, 0)
				var solid := lay.ch(l, nb) == "#" and not lay.foreign(l, nb) and ci > 0 and ci < n_cells - 1
				# one continuous handrail per unbroken stretch of wall
				if solid:
					if not rail_from.has(s):
						rail_from[s] = hp - dir * (S * 0.5 - 0.25)
					rail_to[s] = hp + dir * (S * 0.5 - 0.25)
				elif rail_from.has(s):
					_handrail(f, rail_from[s], rail_to[s], lat * s)
					rail_from.erase(s)
				if solid:
					var roll2 := hash(Vector3i(cell.x, cell.y, lay.zi + l * 5)) % 23
					var wp := cc + lat * s * (S * 0.5 - T * 0.5)
					var yaw := rad_to_deg(atan2(-lat.x * s, -lat.z * s))
					match roll2:
						0, 1: f.emit("extinguisher", wp + dir * 0.4, yaw)
						2: f.emit("fire_point", wp - dir * 0.3, yaw)
						3: f.emit("notices", wp + Vector3(0, 1.5, 0) - lat * s * 0.01, yaw, {count = 4, w = 0.9})
						4: f.emit("clock", wp + Vector3(0, 2.0, 0) - lat * s * 0.03, yaw)
					if roll2 in [5, 6, 7]:
						f.decal("decal_rust_leak", wp + Vector3(0, 1.4, 0), Vector3(0.5, 0.2, 1.8), 0.0, -lat * s, Color(1, 1, 1, 0.6))
			var roll3 := hash(Vector2i(cell.x * 3 + lay.zi, cell.y * 5 + l)) % 17
			if roll3 == 0:
				f.puddle(cc, f.rf(0.8, 1.3), f.rf(0, 180))
			elif roll3 < 3:
				f.decal("decal_grime", cc, Vector3(1.6, 0.3, 1.6), f.rf(0, 180), Vector3.UP, Color(1, 1, 1, 0.7))
		for s2 in rail_from:
			_handrail(f, rail_from[s2], rail_to[s2], lat * float(s2))


func _handrail(f: Furnisher, a: Vector3, e: Vector3, out: Vector3) -> void:
	if a.distance_to(e) < 0.6:
		return
	f.emit("handrail", a, 0.0, {e = [e.x - a.x, e.y - a.y, e.z - a.z], out = [out.x, out.y, out.z]})
