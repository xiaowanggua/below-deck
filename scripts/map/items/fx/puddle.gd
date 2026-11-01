@tool
extends ItemType
## Wet patch on the floor.


func _init() -> void:
	id = "puddle"
	name = "水洼"
	cat = "贴花"
	params = {size = 1.2}
	ui = [["size", "大小", 0.3, 4.0, 0.05]]
	box = ["size", 0.02, "size"]
	handles = [["size", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	b.puddle(pos, p.size, yaw)
