@tool
extends ItemType
## Pole coat rack on a cross base, with four hooks and an optional heavy coat.


func _init() -> void:
	id = "coat_rack"
	name = "衣帽架"
	cat = "家具"
	mount = "floor"
	params = {h = 1.8, coat = true}
	ui = [["h", "高", 0.9, 2.2, 0.05], ["coat", "挂着大衣"]]
	box = [0.6, "h", 0.6]
	handles = [["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var h: float = p.h
	# cross base
	k.box(&"paint_black", Vector3(0, 0.035, 0), Vector3(0.6, 0.07, 0.09), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 0.035, 0), Vector3(0.09, 0.07, 0.6), Basis.IDENTITY, true)
	k.sphere(&"paint_black", Vector3(0, 0.07, 0), 0.055, 5, 10, Vector3(1.0, 0.45, 1.0))
	# pole + finial
	k.cyl(&"wood", Vector3(0, 0.06, 0), Vector3(0, h - 0.05, 0), 0.028, 10)
	k.sphere(&"brass", Vector3(0, h - 0.03, 0), 0.045, 6, 10, Vector3(1.0, 0.9, 1.0))
	# four hooks: out from the pole, then down
	for i in 4:
		var a := TAU * i / 4.0
		var dir := Vector3(sin(a), 0, cos(a))
		k.pipe(&"brass", PackedVector3Array([
			Vector3(0, h - 0.26, 0),
			dir * 0.1 + Vector3(0, h - 0.2, 0),
			dir * 0.15 + Vector3(0, h - 0.25, 0),
			dir * 0.13 + Vector3(0, h - 0.32, 0),
		]), 0.011, 6, 0.035)
		k.sphere(&"brass", dir * 0.13 + Vector3(0, h - 0.32, 0), 0.018, 5, 8)
	if p.coat:
		# heavy coat on the +Z hook
		var tint := Color(0.18, 0.21, 0.27) if b.chance(0.6) else Color(0.28, 0.22, 0.17)
		# wire hanger above the shoulders
		for sx: float in [-1.0, 1.0]:
			k.cyl(&"chrome", Vector3(0, h - 0.35, 0.11), Vector3(sx * 0.17, h - 0.44, 0.11), 0.006, 5)
		k.push_tint(tint)
		# shoulders and collar
		for sx: float in [-1.0, 1.0]:
			k.box(&"fabric", Vector3(sx * 0.12, h - 0.43, 0.11), Vector3(0.24, 0.09, 0.16),
				Basis(Vector3.BACK, sx * 0.22), false)
			k.box(&"fabric", Vector3(sx * 0.06, h - 0.47, 0.115), Vector3(0.13, 0.09, 0.17),
				Basis(Vector3.BACK, sx * 0.45), false)
		# upper body and flared skirt
		k.box(&"fabric", Vector3(0, h - 0.64, 0.12), Vector3(0.36, 0.4, 0.14),
			Basis(Vector3.UP, b.rf(-0.08, 0.08)), false)
		k.push_tint(tint.darkened(0.12))
		k.box(&"fabric", Vector3(0.01, h - 0.97, 0.125), Vector3(0.39, 0.36, 0.13),
			Basis(Vector3.BACK, 0.04) * Basis(Vector3.UP, b.rf(-0.1, 0.1)), false)
		k.pop_tint()
		# sleeves
		for sx: float in [-1.0, 1.0]:
			k.box(&"fabric", Vector3(sx * 0.21, h - 0.7, 0.125), Vector3(0.1, 0.46, 0.12),
				Basis(Vector3.UP, sx * 0.2) * Basis(Vector3.RIGHT, sx * 0.08), false)
		k.pop_tint()
		# a scarf / hat on the opposite hook
		k.push_tint(Color(0.55, 0.2, 0.16))
		k.torus(&"fabric", Vector3(0, h - 0.31, -0.13), Vector3.UP, 0.06, 0.018, 12, 6)
		k.pop_tint()
	k.pop()
