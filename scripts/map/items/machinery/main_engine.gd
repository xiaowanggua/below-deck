@tool
extends ItemType
## Two-stroke main engine through both flats: bedplate, crankcase with doors, cylinder units with
## covers and fuel lines, exhaust receiver, scavenge trunk, turbocharger and uptake, flywheel.
## Origin = centre of the bedplate on the floor; the crankshaft runs along local X.


func _init() -> void:
	id = "main_engine"
	name = "主机"
	cat = "机械"
	params = {cylinders = 6, uptake = 8.5}
	ui = [["cylinders", "缸数", 3, 9, 1], ["uptake", "排烟管到", 4.0, 12.0, 0.1]]


func local_box(p: Dictionary) -> AABB:
	var n: float = p.cylinders
	return AABB(Vector3(-n - 1.9, 0, -2.75), Vector3(2.0 * n + 4.2, 7.8, 5.5))


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var n := int(p.cylinders)
	var uptake: float = p.uptake
	var x0 := -float(n)
	var x1 := float(n)
	k.push_at(pos, yaw)
	k.box(&"paint_green", Vector3(0, 0.4, 0), Vector3(2.0 * n + 0.6, 0.8, 5.4), Basis.IDENTITY, true)
	k.box(&"paint_green", Vector3(0, 2.1, 0), Vector3(2.0 * n, 2.6, 4.2), Basis.IDENTITY, true)
	for i in n:
		var x := x0 + 1.0 + i * 2.0
		for s: float in [-1.0, 1.0]:
			k.box(&"paint_green", Vector3(x, 2.0, s * 2.12), Vector3(0.9, 1.1, 0.06), Basis.IDENTITY, false)
			for q in 4:
				var a := TAU * q / 4.0 + 0.6
				k.cyl(&"galv", Vector3(x + cos(a) * 0.38, 2.0 + sin(a) * 0.45, s * 2.15), Vector3(x + cos(a) * 0.38, 2.0 + sin(a) * 0.45, s * 2.19), 0.025, 6)
	k.box(&"paint_green", Vector3(0, 4.2, 0), Vector3(2.0 * n - 0.4, 1.6, 3.6), Basis.IDENTITY, true)
	for i in n:
		var x := x0 + 1.0 + i * 2.0
		k.box(&"paint_green", Vector3(x, 5.7, 0), Vector3(1.7, 1.4, 2.8), Basis.IDENTITY, true)
		k.cyl(&"paint_grey", Vector3(x, 6.4, -0.5), Vector3(x, 6.9, -0.5), 0.45, 16, true, true)
		k.cyl(&"stainless", Vector3(x, 6.9, -0.5), Vector3(x, 7.2, -0.5), 0.12, 8)
		k.pipe(&"stainless", PackedVector3Array([Vector3(x + 0.4, 6.4, 0.8), Vector3(x + 0.4, 6.8, 0.8), Vector3(x + 0.4, 6.8, 1.6), Vector3(x + 0.4, 5.2, 1.9)]), 0.02, 6, 0.1)
		k.pipe(&"metal_rusty", PackedVector3Array([Vector3(x, 6.3, -1.2), Vector3(x, 6.7, -1.8), Vector3(x, 6.95, -2.0)]), 0.18, 12, 0.3)
	k.cyl(&"metal_rusty", Vector3(x0 - 0.3, 7.0, -2.0), Vector3(x1 + 0.8, 7.0, -2.0), 0.55, 20, true, true)
	k.cyl(&"paint_green", Vector3(x0, 3.5, 2.25), Vector3(x1, 3.5, 2.25), 0.5, 18, true, true)
	k.cyl(&"paint_grey", Vector3(x1 + 1.4, 6.4, -2.2), Vector3(x1 + 1.4, 6.4, 0.4), 0.85, 22, true, true)
	k.pipe(&"metal_rusty", PackedVector3Array([Vector3(x1 + 1.4, 7.2, -1.0), Vector3(x1 + 1.4, minf(8.2, uptake - 0.4), -1.0), Vector3(x1 + 1.4, uptake, -1.0)]), 0.6, 18, 0.6)
	k.box(&"paint_green", Vector3(x1 + 1.4, 2.6, -0.9), Vector3(1.6, 5.2, 2.0), Basis.IDENTITY, true)
	k.cyl(&"paint_grey", Vector3(x0 - 0.5, 2.0, 0), Vector3(x0 - 0.9, 2.0, 0), 1.5, 28, true, true)
	k.box(&"paint_yellow", Vector3(x0 - 0.7, 0.4, 1.9), Vector3(0.7, 0.8, 0.8), Basis.IDENTITY, true)
	k.pop()
