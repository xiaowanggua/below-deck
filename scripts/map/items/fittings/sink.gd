@tool
extends ItemType
## Wash basin with an optional mirror.


func _init() -> void:
	id = "sink"
	name = "洗手池"
	cat = "设施"
	mount = "wall"
	params = {mirror = true, cracked = false}
	ui = [["mirror", "镜子"], ["cracked", "镜子裂了"]]
	box = [0.55, 1.9, 0.45]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.sink(b, pos, yaw, p.mirror, p.cracked)
