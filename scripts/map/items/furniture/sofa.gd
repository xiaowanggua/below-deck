@tool
extends ItemType
## Three-seat sofa.


func _init() -> void:
	id = "sofa"
	name = "沙发"
	cat = "家具"
	mount = "wall"
	params = {length = 1.9, color = [0.32, 0.3, 0.27]}
	ui = [["length", "长", 0.9, 3.5, 0.05], ["color", "颜色", "color"]]
	box = ["length", 0.95, 0.85]
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.sofa(b, pos, yaw, p.length, col(p.color))
