@tool
extends ItemType
## Lumpy pile of gear under a draped tarpaulin, tied down to four floor eyes.


func _init() -> void:
	id = "tarp"
	name = "防水布"
	cat = "货物"
	params = {w = 2.0, d = 1.6, h = 0.5, blue = true}
	ui = [["w", "宽", 1.0, 4.0, 0.1], ["d", "深", 1.0, 4.0, 0.1], ["h", "高", 0.2, 1.2, 0.05],
		["blue", "蓝色"]]
	box = ["w", "h", "d"]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var w: float = p.w
	var d: float = p.d
	var h: float = p.h
	k.push_at(pos, yaw)
	# the lumpy pile underneath
	k.push_tint(Color(0.3, 0.3, 0.28))
	k.box(&"cardboard", Vector3(0, h * 0.22, 0), Vector3(w * 0.46, h * 0.44, d * 0.46), Basis.IDENTITY, false)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		k.sphere(&"plastic", Vector3(cos(a) * w * 0.12, h * 0.4, sin(a) * d * 0.12), h * 0.28, 6, 10,
			Vector3(1.0, 0.8, 1.0))
	k.pop_tint()
	# cloth grid, sagging over the pile
	var n := 6
	var m := 5
	var grid := []
	for i in n + 1:
		var row := []
		for j in m + 1:
			var x := lerpf(-w * 0.5, w * 0.5, float(i) / n)
			var z := lerpf(-d * 0.5, d * 0.5, float(j) / m)
			row.append(Vector3(x, _drape(x, z, w, d, h), z))
		grid.append(row)
	var cloth := Color(0.16, 0.27, 0.44) if p.blue else Color(0.42, 0.38, 0.27)
	k.push_tint(cloth)
	for i in n:
		for j in m:
			var a0: Vector3 = grid[i][j]
			var a1: Vector3 = grid[i][j + 1]
			var a2: Vector3 = grid[i + 1][j + 1]
			var a3: Vector3 = grid[i + 1][j]
			k.quad(&"fabric", a0, a1, a2, a3,
				Vector2(a0.x, a0.z), Vector2(a1.x, a1.z), Vector2(a2.x, a2.z), Vector2(a3.x, a3.z))
	# seam lines along a few creases, to break up the dome
	k.push_tint(cloth.darkened(0.35))
	for cx: float in [-0.26, 0.02, 0.3]:
		var pts := PackedVector3Array()
		for j in 9:
			var z := lerpf(-d * 0.45, d * 0.45, j / 8.0)
			var x := cx * w
			pts.append(Vector3(x, _drape(x, z, w, d, h) + 0.004, z))
		k.sweep(&"fabric", pts, 0.009, 5, true, true)
	# hem around the cloth edge
	k.push_tint(cloth.lightened(0.15))
	for i in n:
		k.sweep(&"fabric", PackedVector3Array([grid[i][0], grid[i + 1][0]]), 0.012, 5, true, true)
		k.sweep(&"fabric", PackedVector3Array([grid[i + 1][m], grid[i][m]]), 0.012, 5, true, true)
	for j in m:
		k.sweep(&"fabric", PackedVector3Array([grid[n][j + 1], grid[n][j]]), 0.012, 5, true, true)
		k.sweep(&"fabric", PackedVector3Array([grid[0][j], grid[0][j + 1]]), 0.012, 5, true, true)
	k.pop_tint()
	k.pop_tint()
	# skirt hanging from the cloth edge to the deck
	for i in n:
		_edge_skirt(k, grid[i][0], grid[i + 1][0])
		_edge_skirt(k, grid[i + 1][m], grid[i][m])
	for j in m:
		_edge_skirt(k, grid[n][j + 1], grid[n][j])
		_edge_skirt(k, grid[0][j], grid[0][j + 1])
	k.pop_tint()
	# tie-down eyes and short ropes at the four corners
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var eye := Vector3(sx * (w * 0.5 + 0.1), 0.015, sz * (d * 0.5 + 0.1))
			var hem := Vector3(sx * w * 0.5, _drape(sx * w * 0.5, sz * d * 0.5, w, d, h), sz * d * 0.5)
			k.torus(&"galv", eye, Vector3.UP, 0.045, 0.009, 12, 5)
			k.box(&"plates", eye - Vector3(0.055, 0.016, 0.055), eye + Vector3(0.055, 0.0, 0.055), Basis.IDENTITY, false)
			k.sweep(&"rubber", PackedVector3Array([hem, eye + Vector3(0, 0.01, 0)]), 0.01, 5, true, true)
	k.pop()


## Cloth height: a soft dome over the whole footprint, with lumps and fold noise.
func _drape(x: float, z: float, w: float, d: float, h: float) -> float:
	var u := clampf(x / (w * 0.5), -1.0, 1.0)
	var v := clampf(z / (d * 0.5), -1.0, 1.0)
	var dome := maxf(0.0, 1.0 - u * u) * maxf(0.0, 1.0 - v * v)
	var fold := 0.026 * sin(x * 7.0 + z * 2.5) + 0.014 * sin(z * 9.0 - x * 2.5)
	var lump := 0.06 * h * sin(x * 3.1 + 0.9) * sin(z * 3.4 + 0.4)
	return clampf(0.035 + h * pow(dome, 0.5) + fold * (0.3 + 0.7 * dome) + lump * dome, 0.03, h * 1.35)


## Vertical cloth strip from an edge point down to the deck.
func _edge_skirt(k: Kit, a: Vector3, c: Vector3) -> void:
	var b0 := Vector3(a.x, 0.015, a.z)
	var c0 := Vector3(c.x, 0.015, c.z)
	var bulge := Vector3((a.x + c.x) * 0.006, 0.0, (a.z + c.z) * 0.006)
	k.quad(&"fabric", b0, c0, c, a, Vector2.ZERO, Vector2(0.3, 0), Vector2(0.3, 0.4), Vector2(0, 0.4))
	k.quad(&"fabric", c0 + bulge, b0 + bulge, a, c, Vector2.ZERO, Vector2(0.3, 0), Vector2(0.3, 0.4), Vector2(0, 0.4))
