@tool
extends ItemType
## Strip of floor hazard tape: alternating yellow and black bands.


func _init() -> void:
	id = "hazard_stripes"
	name = "警示胶带"
	cat = "装饰"
	mount = "floor"
	params = {len = 2.0, w = 0.4, mat = "paint_yellow"}
	ui = [["len", "长", 0.4, 8.0, 0.1], ["w", "宽", 0.1, 1.0, 0.05], ["mat", "底色", ["paint_yellow", "paint_red", "paint_white"]]]
	box = ["len", 0.02, "w"]
	handles = [["len", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var l: float = p.len
	var w: float = p.w
	var band := 0.18
	var n := maxi(int(l / band), 1)
	for i in n:
		var x := -l * 0.5 + (i + 0.5) * (l / n)
		var mat := StringName(p.mat) if i % 2 == 0 else &"paint_black"
		k.box(mat, Vector3(x, 0.004, 0), Vector3(l / n, 0.008, w), Basis.IDENTITY, false, 1.0, 2)
	k.pop()
