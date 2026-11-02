@tool
extends ItemType
## Round wooden stool: round seat, four splayed legs and a foot ring.


func _init() -> void:
	id = "stool"
	name = "圆凳"
	cat = "家具"
	mount = "floor"
	params = {h = 0.45}
	ui = [["h", "高", 0.3, 0.75, 0.05]]
	box = [0.4, "h", 0.4]
	handles = [["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var h: float = p.h
	var seat_t := 0.045
	var base := h - seat_t
	# seat
	k.push_tint(Color(1, 1, 1).darkened(b.rf(0.0, 0.12)))
	k.cyl(&"wood", Vector3(0, base, 0), Vector3(0, h, 0), 0.2, 20)
	k.torus(&"wood", Vector3(0, h - 0.006, 0), Vector3.UP, 0.195, 0.014, 24, 6)
	k.pop_tint()
	# legs, splayed outwards
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a := Vector3(sx * 0.125, h - 0.06, sz * 0.125)
			var c := Vector3(sx * 0.175, 0.012, sz * 0.175)
			k.cyl(&"wood", a, c, 0.021, 8)
			k.cyl(&"paint_black", c, Vector3(c.x, 0, c.z), 0.024, 8)
	# foot ring
	k.torus(&"wood", Vector3(0, h * 0.36, 0), Vector3.UP, 0.208, 0.012, 24, 6)
	k.pop()
