@tool
extends ItemType
## Rug on the floor.


func _init() -> void:
	id = "rug"
	name = "地毯"
	cat = "设施"
	params = {w = 1.2, d = 1.6, color = [0.3, 0.16, 0.11]}
	ui = [["w", "宽", 0.4, 5.0, 0.05], ["d", "深", 0.4, 5.0, 0.05], ["color", "颜色", "color"]]
	box = ["w", 0.01, "d"]
	handles = [["w", "x"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.push_tint(col(p.color))
	k.box(&"fabric", Vector3(0, 0.004, 0), Vector3(p.w, 0.008, p.d), Basis.IDENTITY, false)
	k.pop_tint()
	k.pop()
