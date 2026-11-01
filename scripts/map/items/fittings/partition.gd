@tool
extends ItemType
## Stall partition along local Z.


func _init() -> void:
	id = "partition"
	name = "隔板"
	cat = "设施"
	params = {length = 1.2, h = 1.9, gap = 0.15, mat = "stainless"}
	ui = [["length", "长", 0.4, 4.0, 0.05], ["h", "高", 0.6, 2.4, 0.05], ["gap", "离地", 0.0, 0.5, 0.01]]
	box = [0.03, "h", "length"]
	handles = [["length", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var d := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.BACK * float(p.length)
	Props.partition(b, pos - d * 0.5, pos + d * 0.5, p.h, p.gap, StringName(p.mat))
