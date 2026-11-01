@tool
extends ItemType
## Ceiling fluorescent fitting; the tube runs along local Z. Modes: on, flicker, buzz, dead.


func _init() -> void:
	id = "fluoro"
	name = "日光灯"
	cat = "灯光"
	mount = "ceiling"
	params = {mode = "on", shadow = true, energy = 2.4, length = 1.25, fill = true}
	ui = [["mode", "状态", ["on", "flicker", "buzz", "dead"]], ["energy", "亮度", 0.0, 6.0, 0.1], ["shadow", "投射阴影"], ["fill", "补光"]]
	box = [0.24, 0.1, "length"]
	hang = 0.1


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var along_z := absf(wrapf(yaw, -90.0, 90.0)) < 45.0
	b.fluoro(pos, along_z, p.mode, p.shadow, p.energy, p.length, p.fill)
