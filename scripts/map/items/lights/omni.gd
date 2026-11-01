@tool
extends ItemType
## Soft fill light with no fitting of its own.


func _init() -> void:
	id = "omni"
	name = "补光"
	cat = "灯光"
	mount = "ceiling"
	params = {energy = 0.5, range = 10.0, shadow = false, fog = 1.2, lightning = false}
	ui = [["energy", "亮度", 0.0, 4.0, 0.05], ["range", "范围", 1.0, 30.0, 0.5], ["shadow", "投射阴影"], ["fog", "体积雾", 0.0, 3.0, 0.1], ["lightning", "随闪电变亮"]]
	box = [0.3, 0.3, 0.3]
	center = true


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var l := b.omni(pos, ShipBuilder.LIGHT_COL, p.energy, p.range, p.shadow)
	l.light_volumetric_fog_energy = p.fog
	if p.lightning:
		l.add_to_group(&"lightning_light")
		l.set_meta(&"base_energy", p.energy)
