@tool
extends ItemType
## Red fire-hose reel on a wall bracket, with a coiled hose, nozzle and sign; the host can run it
## with E (a metallic slam and the status light).


func _init() -> void:
	id = "hose_reel"
	name = "消防水带卷盘"
	cat = "交互"
	mount = "wall"
	box = [0.55, 0.55, 0.28]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	var y := 1.35
	k.push_at(pos, yaw)
	# red back plate and axle out to the drum
	k.box(&"paint_red", Vector3(0, y, 0.015), Vector3(0.5, 0.5, 0.03), Basis.IDENTITY, true)
	k.cyl(&"galv", Vector3(0, y, 0.02), Vector3(0, y, 0.2), 0.028, 10)
	# drum flanges and core
	for z: float in [0.07, 0.19]:
		k.cyl(&"paint_red", Vector3(0, y, z - 0.008), Vector3(0, y, z + 0.008), 0.165, 20)
	k.cyl(&"galv", Vector3(0, y, 0.078), Vector3(0, y, 0.182), 0.1, 16)
	# coiled hose
	k.push_tint(Color(0.48, 0.16, 0.12))
	for i in 4:
		var z := 0.088 + i * 0.026
		k.torus(&"rubber", Vector3(0, y, z), Vector3.BACK, 0.128, 0.021, 22, 6)
	k.pop_tint()
	# nozzle hanging at the side
	k.pipe(&"brass", PackedVector3Array([
		Vector3(0.15, y - 0.02, 0.15), Vector3(0.23, y - 0.11, 0.18), Vector3(0.25, y - 0.2, 0.2)]), 0.017, 8, 0.03)
	k.cone(&"brass", Vector3(0.25, y - 0.2, 0.2), Vector3(0.26, y - 0.28, 0.21), 0.03, 0.018, 10)
	# small yellow instruction sign
	k.box(&"paint_yellow", Vector3(-0.14, y + 0.19, 0.034), Vector3(0.16, 0.1, 0.006), Basis.IDENTITY, false)
	k.box(&"paint_red", Vector3(-0.14, y + 0.19, 0.038), Vector3(0.1, 0.055, 0.002), Basis.IDENTITY, false)
	k.pop()
	ItemType.interact(b, pos, yaw, "fire", Vector3(0.55, 0.55, 0.28), Vector3(0, 1.35, 0.16),
		{led_at = Vector3(-0.2, y + 0.13, 0.04)})
