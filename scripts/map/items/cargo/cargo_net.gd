@tool
extends ItemType
## Cargo boxes under a dark rope net, with edge ropes tied to four corner eyes.


func _init() -> void:
	id = "cargo_net"
	name = "货网"
	cat = "货物"
	params = {w = 2.4, d = 2.4, h = 0.6}
	ui = [["w", "宽", 1.0, 5.0, 0.1], ["d", "深", 1.0, 5.0, 0.1], ["h", "高", 0.3, 1.6, 0.05]]
	box = ["w", 0.8, "d"]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var w: float = p.w
	var d: float = p.d
	var h: float = p.h
	var cols := maxi(2, int(w / 0.8))
	var rows := maxi(2, int(d / 0.8))
	var layers := 2
	var bs := Vector3((w - 0.1) / cols, (h - 0.04) / layers, (d - 0.1) / rows)
	Props.box_stack(b, pos, yaw, cols, rows, layers, &"cardboard", bs, 0.18)
	var top := h - 0.02
	k.push_at(pos, yaw)
	# net lines across X, draped down both sides
	for j in 6:
		var z := lerpf(-d * 0.5, d * 0.5, (j + 0.5) / 6.0)
		var pts := PackedVector3Array([Vector3(-w * 0.5 - 0.08, 0.02, z), Vector3(-w * 0.5, top * 0.55, z)])
		for i in 9:
			var x := lerpf(-w * 0.5, w * 0.5, i / 8.0)
			pts.append(Vector3(x, top + 0.035 - sin(PI * i / 8.0) * 0.035, z + sin(x * 4.0) * 0.008))
		pts.append(Vector3(w * 0.5, top * 0.55, z))
		pts.append(Vector3(w * 0.5 + 0.08, 0.02, z))
		k.sweep(&"rubber", pts, 0.012, 5, true, true)
	# net lines across Z
	for i in 5:
		var x := lerpf(-w * 0.5, w * 0.5, i / 4.0)
		var pts := PackedVector3Array([Vector3(x, 0.02, -d * 0.5 - 0.08), Vector3(x, top * 0.55, -d * 0.5)])
		for j in 7:
			var z := lerpf(-d * 0.5, d * 0.5, j / 6.0)
			pts.append(Vector3(x + sin(z * 4.0) * 0.008, top + 0.03 - sin(PI * j / 6.0) * 0.03, z))
		pts.append(Vector3(x, top * 0.55, d * 0.5))
		pts.append(Vector3(x, 0.02, d * 0.5 + 0.08))
		k.sweep(&"rubber", pts, 0.012, 5, true, true)
	# tie ropes to the four corner eyes
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var corner := Vector3(sx * (w * 0.5 + 0.2), 0.02, sz * (d * 0.5 + 0.2))
			k.sweep(&"rubber", PackedVector3Array([
				Vector3(sx * w * 0.5, top * 0.55, sz * d * 0.5), corner + Vector3(0, 0.01, 0)]), 0.011, 5, true, true)
			k.torus(&"galv", corner + Vector3(0, 0.012, 0), Vector3.UP, 0.045, 0.009, 12, 5)
			k.box(&"plates", corner - Vector3(0.05, 0.015, 0.05), corner + Vector3(0.05, 0.005, 0.05), Basis.IDENTITY, false)
	k.pop()
