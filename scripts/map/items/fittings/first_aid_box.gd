@tool
extends ItemType
## Green first-aid cabinet with a white cross, latch and carrying handle.


func _init() -> void:
	id = "first_aid_box"
	name = "急救箱"
	cat = "设施"
	mount = "wall"
	params = {open = false}
	ui = [["open", "箱门打开"]]
	box = [0.35, 0.35, 0.12]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var cy := 1.45
	var w := 0.34
	var bh := 0.3
	var d := 0.1
	if p.open:
		# open shell: back, sides, floor and top of the box
		k.box(&"paint_green", Vector3(0, cy, -d * 0.5 + 0.01), Vector3(w, bh, 0.02), Basis.IDENTITY, false)
		for sx: float in [-1.0, 1.0]:
			k.box(&"paint_green", Vector3(sx * (w * 0.5 - 0.01), cy, 0), Vector3(0.02, bh, d), Basis.IDENTITY, false)
		k.box(&"paint_green", Vector3(0, cy + bh * 0.5 - 0.01, 0), Vector3(w, 0.02, d), Basis.IDENTITY, false)
		k.box(&"paint_green", Vector3(0, cy - bh * 0.5 + 0.01, 0), Vector3(w, 0.02, d), Basis.IDENTITY, false)
		# contents: bandages and a red cross packet
		k.box(&"paint_black", Vector3(0, cy, -d * 0.5 + 0.021), Vector3(w - 0.05, bh - 0.05, 0.004), Basis.IDENTITY, false)
		for i in 3:
			k.push_tint(Color(0.86, 0.85, 0.8))
			k.box(&"plastic", Vector3(-0.1 + i * 0.1, cy + 0.05, -0.005), Vector3(0.08, 0.06, 0.07),
				Basis(Vector3.UP, b.rf(-0.2, 0.2)), false)
			k.pop_tint()
		k.box(&"paint_red", Vector3(0.07, cy - 0.08, 0.0), Vector3(0.09, 0.06, 0.06), Basis(Vector3.UP, 0.2), false)
		# door swung open on the right hinge
		k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(105.0)), Vector3(w * 0.5, cy, d * 0.5)))
		_door(k, w, bh, true)
		k.pop()
	else:
		k.box(&"paint_green", Vector3(0, cy, 0), Vector3(w, bh, d), Basis.IDENTITY, true)
		k.push(Transform3D(Basis.IDENTITY, Vector3(w * 0.5, cy, d * 0.5 + 0.012)))
		_door(k, w, bh, false)
		k.pop()
	# carrying handle on top
	for sx: float in [-1.0, 1.0]:
		k.cyl(&"chrome", Vector3(sx * 0.07, cy + bh * 0.5, 0), Vector3(sx * 0.07, cy + bh * 0.5 + 0.035, 0), 0.009, 6)
	k.cyl(&"chrome", Vector3(-0.07, cy + bh * 0.5 + 0.035, 0), Vector3(0.07, cy + bh * 0.5 + 0.035, 0), 0.009, 6)
	k.pop()


## White cross and a chrome latch on the door face (local +Z). The door hangs left of the
## local origin, which is its hinge.
func _door(k: Kit, w: float, h: float, swung: bool) -> void:
	k.box(&"paint_green", Vector3(-w * 0.5, 0, 0), Vector3(w, h, 0.02), Basis.IDENTITY, false)
	k.push_tint(Color(0.94, 0.93, 0.88))
	k.box(&"plastic", Vector3(-w * 0.5, 0, 0.011), Vector3(0.15, 0.05, 0.004), Basis.IDENTITY, false)
	k.box(&"plastic", Vector3(-w * 0.5, 0, 0.011), Vector3(0.05, 0.15, 0.004), Basis.IDENTITY, false)
	k.pop_tint()
	k.box(&"chrome", Vector3(-w * 0.5, -h * 0.5 + 0.035, 0.024), Vector3(0.045, 0.025, 0.02), Basis.IDENTITY, false)
	if swung:
		k.box(&"paint_black", Vector3(-w * 0.5, 0, -0.011), Vector3(w - 0.04, h - 0.04, 0.004), Basis.IDENTITY, false)
