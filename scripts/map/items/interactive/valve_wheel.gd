@tool
extends ItemType
## Wall pipe stub with flanges, a red hand wheel and a pressure gauge; the host can turn it with E.


func _init() -> void:
	id = "valve_wheel"
	name = "阀门"
	cat = "交互"
	mount = "wall"
	box = [0.42, 0.6, 0.3]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	var y := 1.15
	k.push_at(pos, yaw)
	# stub out of the bulkhead, with flanges
	k.cyl(&"pipe_paint", Vector3(0, y, -0.01), Vector3(0, y, 0.2), 0.055, 14)
	k.cyl(&"galv", Vector3(0, y, -0.012), Vector3(0, y, 0.03), 0.095, 14)
	k.cyl(&"galv", Vector3(0, y, 0.165), Vector3(0, y, 0.19), 0.085, 14)
	for i in 6:
		var a := TAU * i / 6.0
		k.cyl(&"galv", Vector3(cos(a) * 0.075, y + sin(a) * 0.075, 0.02), Vector3(cos(a) * 0.075, y + sin(a) * 0.075, 0.04), 0.009, 6)
	# valve body and red hand wheel facing +Z
	k.box(&"paint_red", Vector3(0, y, 0.2), Vector3(0.16, 0.16, 0.07), Basis.IDENTITY, false)
	var wheel := Vector3(0, y, 0.255)
	k.push_tint(Color(0.9, 0.18, 0.13))
	k.torus(&"paint_red", wheel, Vector3.BACK, 0.17, 0.022, 24, 8)
	for i in 3:
		var a := TAU * i / 3.0
		var dir := Vector3(cos(a), sin(a), 0)
		k.box(&"paint_red", wheel + dir * 0.085, Vector3(0.17, 0.028, 0.02), Basis(Vector3.BACK, a), false)
	k.pop_tint()
	k.cyl(&"galv", Vector3(0, y, 0.225), Vector3(0, y, 0.275), 0.035, 10)
	k.cyl(&"chrome", Vector3(0, y, 0.275), Vector3(0, y, 0.29), 0.018, 8)
	# small gauge on a stem above the pipe
	k.cyl(&"galv", Vector3(0.09, y + 0.03, 0.12), Vector3(0.09, y + 0.13, 0.12), 0.014, 8)
	k.cyl(&"galv", Vector3(0.09, y + 0.13, 0.1), Vector3(0.09, y + 0.13, 0.15), 0.055, 14)
	k.cyl(&"glass", Vector3(0.09, y + 0.13, 0.15), Vector3(0.09, y + 0.13, 0.155), 0.047, 14)
	k.box(&"paint_red", Vector3(0.09, y + 0.155, 0.157), Vector3(0.008, 0.02, 0.003), Basis(Vector3.BACK, 0.6), false)
	k.pop()
	ItemType.interact(b, pos, yaw, "valve", Vector3(0.42, 0.6, 0.3), Vector3(0, 1.15, 0.16),
		{led_at = Vector3(-0.15, y + 0.27, 0.045)})
