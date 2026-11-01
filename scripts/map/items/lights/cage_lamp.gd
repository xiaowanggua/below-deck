@tool
extends ItemType
## Caged bulkhead lamp on a wall (facing local +Z) or under the deckhead.


func _init() -> void:
	id = "cage_lamp"
	name = "笼灯"
	cat = "灯光"
	mount = "wall"
	params = {ceiling = false, energy = 1.6, range = 6.0, shadow = true, mode = "on"}
	ui = [["ceiling", "装在天花板"], ["mode", "状态", ["on", "flicker", "dying", "dead"]], ["energy", "亮度", 0.0, 6.0, 0.1], ["range", "范围", 1.0, 20.0, 0.5], ["shadow", "投射阴影"]]
	box = [0.2, 0.25, 0.25]
	center = true


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var n := Vector3.DOWN if p.ceiling else Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.BACK
	b.cage_lamp(pos, n, ShipBuilder.LIGHT_COL, p.energy, p.range, p.shadow, p.mode)
