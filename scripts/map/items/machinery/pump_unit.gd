@tool
extends ItemType
## Pump on its bed with a riser to the header, valve wheel and gauge.


func _init() -> void:
	id = "pump_unit"
	name = "泵组（带立管）"
	cat = "机械"
	mount = "wall"
	params = {hy = 3.6, flip = false}
	ui = [["hy", "立管高", 1.5, 8.0, 0.1], ["flip", "镜像"]]
	box = [1.2, "hy", 0.62]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var ax := bs * Vector3.RIGHT * (-1.0 if p.flip else 1.0)
	var n_in := bs * Vector3.BACK
	var hy: float = p.hy
	k.box(&"paint_grey", pos + Vector3(0, 0.15, 0), Vector3(1.1, 0.3, 0.62), bs, true)
	k.cyl(&"paint_blue", pos - ax * 0.35 + Vector3(0, 0.55, 0), pos + ax * 0.25 + Vector3(0, 0.55, 0), 0.22, 16, true, true)
	k.cyl(&"paint_grey", pos - ax * 0.52 + Vector3(0, 0.55, 0), pos - ax * 0.35 + Vector3(0, 0.55, 0), 0.12, 12, true, true)
	var rs := pos + ax * 0.38
	k.pipe(&"paint_grey", PackedVector3Array([rs + Vector3(0, 0.55, 0) - ax * 0.12, rs + Vector3(0, 0.55, 0), rs + Vector3(0, hy, 0)]), 0.07, 10, 0.14)
	Props.valve_wheel(b, rs + Vector3(0, 1.25, 0) + n_in * 0.1, n_in, 0.13, &"paint_red")
	Props.gauge(b, rs + Vector3(0, 1.7, 0) + n_in * 0.08, n_in, 0.06)
