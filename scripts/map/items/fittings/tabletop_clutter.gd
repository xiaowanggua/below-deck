@tool
extends ItemType
## Trays and mugs scattered along a table top (local X).


func _init() -> void:
	id = "tabletop_clutter"
	name = "桌面餐具"
	cat = "设施"
	mount = "surface"
	params = {length = 3.0}
	ui = [["length", "桌长", 0.6, 8.0, 0.1]]
	box = ["length", 0.1, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var tl: float = p.length
	k.push_at(pos, yaw)
	k.push_tint(Color(0.8, 0.8, 0.78))
	for i in maxi(1, int(tl / 0.8)):
		var tp := Vector3(b.rf(-tl * 0.4, tl * 0.4), 0, b.rf(-0.25, 0.25))
		k.box(&"plastic", tp, Vector3(0.35, 0.015, 0.25), Basis(Vector3.UP, b.rf(-0.3, 0.3)), false)
		k.cyl(&"plastic", tp + Vector3(0.12, 0, 0), tp + Vector3(0.12, 0.09, 0), 0.035, 10)
	k.pop_tint()
	k.pop()
