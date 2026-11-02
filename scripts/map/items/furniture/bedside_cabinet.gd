@tool
extends ItemType
## Small two-drawer bedside cabinet with a plate top and knobs.


func _init() -> void:
	id = "bedside_cabinet"
	name = "床头柜"
	cat = "家具"
	mount = "wall"
	params = {w = 0.45, h = 0.55, d = 0.4, open = false}
	ui = [["w", "宽", 0.3, 0.8, 0.05], ["h", "高", 0.35, 0.8, 0.05], ["d", "深", 0.25, 0.6, 0.05], ["open", "抽屉打开"]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w: float = p.w
	var h: float = p.h
	var d: float = p.d
	var front := d * 0.5
	var foot := 0.045
	# feet
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"paint_black", Vector3(sx * (w * 0.5 - 0.04), foot * 0.5, sz * (d * 0.5 - 0.04)),
				Vector3(0.045, foot, 0.045), Basis.IDENTITY, false)
	# carcass
	k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.1)))
	k.box(&"wood", Vector3(0, foot + (h - foot) * 0.5, 0), Vector3(w, h - foot, d), Basis.IDENTITY, true)
	k.pop_tint()
	# plate top
	k.box(&"wood", Vector3(0, h + 0.012, 0), Vector3(w + 0.025, 0.024, d + 0.025), Basis.IDENTITY, false)
	# two drawer fronts
	var drawer_h := (h - foot - 0.05) * 0.5
	for i in 2:
		var cy := foot + 0.025 + drawer_h * (i + 0.5)
		var pulled: bool = bool(p.open) and i == 0
		var zz := front + (0.15 if pulled else 0.012)
		k.box(&"paint_grey", Vector3(0, cy, zz), Vector3(w - 0.05, drawer_h - 0.025, 0.02), Basis.IDENTITY, false)
		# knob
		k.sphere(&"brass", Vector3(0, cy, zz + 0.028), 0.018, 6, 10)
		if pulled:
			# open drawer: sides, and a dark gap in the carcass behind it
			k.box(&"paint_black", Vector3(0, cy, front + 0.001), Vector3(w - 0.05, drawer_h - 0.02, 0.004), Basis.IDENTITY, false)
			for sx: float in [-1.0, 1.0]:
				k.box(&"paint_grey", Vector3(sx * (w * 0.5 - 0.035), cy, front + 0.08),
					Vector3(0.015, drawer_h - 0.03, 0.15), Basis.IDENTITY, false)
			k.box(&"paint_grey", Vector3(0, cy - drawer_h * 0.5 + 0.015, front + 0.08),
				Vector3(w - 0.06, 0.012, 0.15), Basis.IDENTITY, false)
	k.pop()
