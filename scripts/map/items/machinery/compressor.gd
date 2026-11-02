@tool
extends ItemType
## Air compressor: receiver tank on legs, motor and belt guard on top, gauge and outlet valves.


func _init() -> void:
	id = "compressor"
	name = "空压机"
	cat = "机械"
	mount = "floor"
	params = {tank = [0.2, 0.3, 0.36], running = true}
	ui = [["tank", "罐体颜色", "color"], ["running", "运转中"]]
	box = [1.1, 1.25, 0.72]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var tank := ItemType.col(p.tank)
	# receiver: horizontal cylinder with dished ends
	k.push_tint(tank)
	k.cyl(&"paint_blue", Vector3(-0.42, 0.42, 0), Vector3(0.42, 0.42, 0), 0.25, 20, true, true)
	for sx: float in [-0.42, 0.42]:
		k.sphere(&"paint_blue", Vector3(sx, 0.42, 0), 0.25, 6, 20, Vector3(0.35, 1, 1))
	k.pop_tint()
	# legs and cradle
	for sx2: float in [-0.3, 0.3]:
		k.box(&"paint_black", Vector3(sx2, 0.12, 0), Vector3(0.08, 0.24, 0.4), Basis.IDENTITY, true)
		k.box(&"galv", Vector3(sx2, 0.62, 0.18), Vector3(0.05, 0.16, 0.05), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, 0.665, 0), Vector3(0.72, 0.04, 0.3), Basis.IDENTITY, true)
	# motor + belt guard
	k.box(&"paint_black", Vector3(-0.18, 0.86, 0), Vector3(0.42, 0.32, 0.3), Basis.IDENTITY, true)
	k.cyl(&"galv", Vector3(-0.38, 0.86, 0), Vector3(0.02, 0.86, 0), 0.11, 14)
	k.box(&"paint_grey", Vector3(0.28, 0.86, 0), Vector3(0.36, 0.34, 0.24), Basis.IDENTITY, true)
	k.box(&"mesh_fence", Vector3(0.28, 0.86, 0.123), Vector3(0.3, 0.28, 0.008), Basis.IDENTITY, false)
	for i in 4:
		k.cyl(&"paint_black", Vector3(0.1 + i * 0.1, 0.86, 0), Vector3(0.1 + i * 0.1, 1.03, 0), 0.012, 6)
	# outlet and pipework
	k.push(Transform3D(Basis.IDENTITY, Vector3(0.3, 1.0, 0)))
	k.cyl(&"galv", Vector3(0, 0, 0), Vector3(0, 0.12, 0), 0.02, 8)
	k.pop()
	k.pipe(&"pipe_paint", PackedVector3Array([Vector3(0.42, 0.42, 0.1), Vector3(0.58, 0.42, 0.1), Vector3(0.58, 1.15, 0.1)]), 0.025, 8)
	k.push(Transform3D(Basis.IDENTITY, Vector3(0.58, 1.15, 0.1)))
	Props.valve_wheel(b, Vector3.ZERO, Vector3.UP, 0.09, "paint_red")
	k.pop()
	# nameplate
	k.box(&"paint_yellow", Vector3(-0.3, 0.4, 0.245), Vector3(0.18, 0.08, 0.006), Basis.IDENTITY, false)
	k.pop()
	# gauge faces the room, mounted on the motor's end
	Props.gauge(b, pos + Vector3(0.3, 1.02, 0).rotated(Vector3.UP, deg_to_rad(yaw)), Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(yaw)), 0.07)
