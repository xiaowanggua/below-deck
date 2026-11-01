@tool
extends ItemType
## High-bay lamp hanging on a cable, throwing a wide cone down.


func _init() -> void:
	id = "highbay_lamp"
	name = "高棚灯"
	cat = "灯光"
	mount = "ceiling"
	params = {cable = 0.6, bulb = true, energy = 10.0, range = 16.0, angle = 75.0, shadow = true, mode = "on", fog = 1.6}
	ui = [["mode", "状态", ["on", "flicker", "dead"]], ["energy", "亮度", 0.0, 20.0, 0.5], ["range", "范围", 2.0, 30.0, 0.5], ["angle", "角度", 20.0, 89.0, 1.0], ["cable", "吊线长", 0.0, 4.0, 0.05], ["shadow", "投射阴影"], ["bulb", "灯泡"]]
	box = [0.64, 0.4, 0.64]
	center = true


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.cyl(&"galv", pos, pos + Vector3(0, p.cable, 0), 0.01, 4)
	k.cone(&"paint_grey", pos + Vector3(0, 0.1, 0), pos + Vector3(0, -0.15, 0), 0.12, 0.32, 16)
	if p.bulb:
		k.sphere(&"bulb_warm", pos + Vector3(0, -0.12, 0), 0.09, 6, 10)
	if p.mode == "dead":
		return
	var l := b.spot(pos + Vector3(0, -0.2, 0), Vector3.DOWN, ShipBuilder.LIGHT_COL, p.energy, p.range, p.angle, p.shadow)
	l.light_volumetric_fog_energy = p.fog
	if p.mode != "on":
		var f: Node = ShipBuilder.FlickerScript.new()
		f.set(&"mode", p.mode)
		f.set(&"lights", [l])
		l.add_child(f)
