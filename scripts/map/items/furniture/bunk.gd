@tool
extends ItemType
## Steel bunk with one or two berths, curtain and ladder; long side along X.


func _init() -> void:
	id = "bunk"
	name = "铺位"
	cat = "家具"
	mount = "wall"
	params = {tiers = 2, stripped = false}
	ui = [["tiers", "层数", 1, 2, 1], ["stripped", "无床垫"]]
	box = [2.1, 1.9, 0.95]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.bunk(b, pos, yaw, int(p.tiers), {stripped = p.stripped})
