@tool
extends ItemType
## 20 ft container; open = doors burst, hollow and walkable inside.


func _init() -> void:
	id = "container"
	name = "集装箱"
	cat = "货物"
	params = {color = "red", open = false}
	ui = [["color", "颜色", ["red", "blue", "grey", "green", "white"]], ["open", "开门（可进入）"]]
	box = [2.44, 2.59, 6.06]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.container(b, pos, yaw, StringName("container_" + str(p.color)), p.open)
