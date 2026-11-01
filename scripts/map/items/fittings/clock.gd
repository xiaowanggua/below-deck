@tool
extends ItemType
## Wall clock stopped at a random time; origin at its centre.


func _init() -> void:
	id = "clock"
	name = "挂钟"
	cat = "设施"
	mount = "wall"
	box = [0.3, 0.3, 0.06]
	center = true


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.clock(b, pos, yaw)
