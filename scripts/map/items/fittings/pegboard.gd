@tool
extends ItemType
## Pegboard with hand tools; origin at its centre.


func _init() -> void:
	id = "pegboard"
	name = "洞洞板"
	cat = "设施"
	mount = "wall"
	params = {w = 2.0, h = 0.8}
	ui = [["w", "宽", 0.5, 4.0, 0.05], ["h", "高", 0.3, 1.5, 0.05]]
	box = ["w", "h", 0.06]
	center = true
	handles = [["w", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var w: float = p.w
	k.push_at(pos, yaw)
	k.box(&"cardboard", Vector3.ZERO, Vector3(w, p.h, 0.02), Basis.IDENTITY, false)
	var n := maxi(2, int(w / 0.25))
	for i in n:
		var x := -w * 0.5 + 0.15 + i * (w - 0.3) / (n - 1)
		k.box(&"galv", Vector3(x, b.rf(-0.15, 0.1), 0.02), Vector3(0.03, b.rf(0.18, 0.32), 0.03), Basis(Vector3.BACK, b.rf(-0.2, 0.2)), false)
	k.pop()
