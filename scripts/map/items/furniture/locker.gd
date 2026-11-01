@tool
extends ItemType
## Steel or wooden locker; the door can stand open.


func _init() -> void:
	id = "locker"
	name = "储物柜"
	cat = "家具"
	mount = "wall"
	params = {open = false, w = 0.5, h = 1.85, d = 0.5, mat = "paint_grey"}
	ui = [["open", "柜门打开"], ["w", "宽", 0.3, 1.2, 0.05], ["h", "高", 0.8, 2.2, 0.05], ["d", "深", 0.3, 0.8, 0.05], ["mat", "材质", ["paint_grey", "wood", "stainless"]]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.locker(b, pos, yaw, p.open, p.w, p.h, p.d, StringName(p.mat))
