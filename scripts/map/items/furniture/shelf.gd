@tool
extends ItemType
## Shelf unit; the contents are generated from the item seed.


func _init() -> void:
	id = "shelf"
	name = "货架"
	cat = "家具"
	mount = "wall"
	params = {w = 1.2, h = 2.0, d = 0.45, levels = 4, fill = "boxes", mat = "galv"}
	ui = [["w", "宽", 0.3, 4.0, 0.05], ["h", "高", 0.5, 3.0, 0.05], ["d", "深", 0.2, 1.0, 0.05], ["levels", "层数", 1, 8, 1], ["fill", "内容", ["boxes", "cans", "books", "linen", "none"]], ["mat", "材质", ["galv", "wood", "stainless"]]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"], ["d", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	Props.shelf(b, pos, yaw, p.w, p.h, p.d, int(p.levels), p.fill, StringName(p.mat))
