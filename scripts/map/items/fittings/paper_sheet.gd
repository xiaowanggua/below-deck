@tool
extends ItemType
## Sheet of paper or a chart lying on a surface.


func _init() -> void:
	id = "paper_sheet"
	name = "纸张 / 海图"
	cat = "设施"
	mount = "surface"
	params = {w = 1.2, d = 0.8, color = [0.85, 0.82, 0.72]}
	ui = [["w", "宽", 0.1, 2.0, 0.02], ["d", "深", 0.1, 2.0, 0.02], ["color", "颜色", "color"]]
	box = ["w", 0.004, "d"]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.push_tint(col(p.color))
	k.box(&"plastic", Vector3(0, 0.0015, 0), Vector3(p.w, 0.003, p.d), Basis.IDENTITY, false)
	k.pop_tint()
	k.pop()
