@tool
extends ItemType
## Engine exhaust run along the deckhead: lagged pipe, branch stubs and flanges.


func _init() -> void:
	id = "exhaust_manifold"
	name = "排气歧管"
	cat = "机械"
	mount = "ceiling"
	hang = 0.55
	params = {len = 1.8, branches = 3, wrapped = true}
	ui = [["len", "长", 0.6, 8.0, 0.1], ["branches", "支管数", 0, 8, 1], ["wrapped", "隔热层"]]
	box = ["len", 0.55, 0.4]
	handles = [["len", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var y := -0.28
	var half: float = p.len * 0.5
	k.cyl(&"metal_rusty", Vector3(-half, y, 0), Vector3(half, y, 0), 0.13, 14)
	if p.wrapped:
		k.cyl(&"fabric", Vector3(-half + 0.12, y, 0), Vector3(half - 0.12, y, 0), 0.155, 14, false)
		for i in int(p.len / 0.35):
			var x := -half + 0.25 + i * 0.35
			if x < half - 0.2:
				k.torus(&"metal_rusty", Vector3(x, y, 0), Vector3.RIGHT, 0.158, 0.012, 14, 4)
	for i in int(p.branches):
		var x: float = -half * 0.7 + i * (p.len * 0.7 / maxi(int(p.branches) - 1, 1))
		k.cyl(&"metal_rusty", Vector3(x, y, 0), Vector3(x, y + 0.3, 0), 0.07, 10)
		k.torus(&"galv", Vector3(x, y + 0.12, 0), Vector3.UP, 0.085, 0.012, 12, 4)
	for sx: float in [-1.0, 1.0]:
		k.torus(&"galv", Vector3(sx * (half - 0.06), y, 0), Vector3.RIGHT, 0.17, 0.02, 14, 4)
		for i in 6:
			var a := TAU * i / 6.0
			k.cyl(&"paint_black", Vector3(sx * (half - 0.06), y + sin(a) * 0.16, cos(a) * 0.16),
				Vector3(sx * (half - 0.06), y + sin(a) * 0.16, cos(a) * 0.16), 0.012, 6)
	# hangers to the deckhead
	for sx2: float in [-half * 0.6, half * 0.6]:
		k.cyl(&"galv", Vector3(sx2, y, 0), Vector3(sx2, 0, 0), 0.012, 6)
		k.box(&"galv", Vector3(sx2, 0, 0), Vector3(0.14, 0.03, 0.14), Basis.IDENTITY, false)
	k.pop()
