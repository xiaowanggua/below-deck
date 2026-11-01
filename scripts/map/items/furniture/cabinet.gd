@tool
extends ItemType
## Electrical / instrument cabinet, optionally with a gauge.


func _init() -> void:
	id = "cabinet"
	name = "机柜"
	cat = "家具"
	mount = "wall"
	params = {w = 0.58, h = 2.0, d = 0.5, gauge = false}
	ui = [["w", "宽", 0.3, 1.5, 0.02], ["h", "高", 0.5, 2.4, 0.05], ["d", "深", 0.3, 1.0, 0.02], ["gauge", "仪表"]]
	box = ["w", "h", "d"]
	handles = [["w", "x"], ["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	k.box(&"paint_grey", Vector3(0, p.h * 0.5, 0), Vector3(p.w, p.h, p.d), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, 0.5, p.d * 0.5 + 0.003), Vector3(p.w * 0.6, 0.3, 0.01), Basis.IDENTITY, false)
	k.pop()
	if p.gauge:
		var n := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.BACK
		Props.gauge(b, pos + Vector3(0, minf(1.5, p.h - 0.2), 0) + n * (p.d * 0.5 + 0.01), n, 0.06)
