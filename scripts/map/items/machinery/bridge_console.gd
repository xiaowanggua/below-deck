@tool
extends ItemType
## Wheelhouse console along the windows with a row of screens.


func _init() -> void:
	id = "bridge_console"
	name = "驾驶台控制台"
	cat = "机械"
	mount = "wall"
	params = {length = 22.0, screens = 9}
	ui = [["length", "长", 2.0, 30.0, 0.5], ["screens", "屏幕", 0, 16, 1]]
	box = ["length", 1.6, 0.95]
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var len: float = p.length
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, 0.5, 0), Vector3(len, 1.0, 0.9), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 1.03, 0.07), Vector3(len, 0.06, 0.95), Basis(Vector3.RIGHT, 0.2), false)
	var n := int(p.screens)
	for i in n:
		var x := -len * 0.5 + len * (i + 0.5) / maxf(n, 1)
		k.box(&"paint_black", Vector3(x, 1.32, -0.2), Vector3(0.62, 0.48, 0.08), Basis(Vector3.RIGHT, -0.25), false)
		k.box(&"screen", Vector3(x, 1.32, -0.15), Vector3(0.56, 0.42, 0.01), Basis(Vector3.RIGHT, -0.25), false)
	k.pop()
