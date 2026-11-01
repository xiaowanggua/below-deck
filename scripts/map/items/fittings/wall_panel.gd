@tool
extends ItemType
## Flat wall plate: mirror, screen, board; origin at its centre.


func _init() -> void:
	id = "wall_panel"
	name = "墙面板"
	cat = "设施"
	mount = "wall"
	params = {w = 1.6, h = 1.2, mat = "mirror"}
	ui = [["w", "宽", 0.2, 4.0, 0.05], ["h", "高", 0.2, 3.0, 0.05], ["mat", "材质", ["mirror", "screen", "paint_black", "cardboard"]]]
	box = ["w", "h", 0.04]
	center = true
	handles = [["w", "x"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(StringName(p.mat), Vector3.ZERO, Vector3(p.w, p.h, 0.03), Basis.IDENTITY, false)
	k.pop()
