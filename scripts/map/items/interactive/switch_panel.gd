@tool
extends ItemType
## Steel switch panel with three toggle levers and small labels; the host can flip it with E.


func _init() -> void:
	id = "switch_panel"
	name = "开关面板"
	cat = "交互"
	mount = "wall"
	box = [0.26, 0.36, 0.07]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	var y := 1.4
	k.push_at(pos, yaw)
	# plate, slightly proud face
	k.box(&"galv", Vector3(0, y, 0.015), Vector3(0.26, 0.36, 0.03), Basis.IDENTITY, true)
	k.box(&"stainless", Vector3(0, y, 0.032), Vector3(0.24, 0.34, 0.006), Basis.IDENTITY, false)
	# three toggle levers in a column, each with a label
	for i in 3:
		var ly := y + 0.1 - i * 0.1
		k.cyl(&"chrome", Vector3(0, ly, 0.034), Vector3(0, ly, 0.044), 0.018, 10)
		var tilt := 0.7 if i != 1 else -0.7
		var lever_center := Vector3(0, ly + cos(tilt) * 0.03, 0.044 + sin(tilt) * 0.03)
		k.box(&"paint_black", lever_center, Vector3(0.016, 0.065, 0.016), Basis(Vector3.RIGHT, tilt), false)
		k.box(&"paint_yellow", Vector3(0.078, ly, 0.037), Vector3(0.07, 0.014, 0.003), Basis.IDENTITY, false)
	# four corner screws
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			k.cyl(&"chrome", Vector3(sx * 0.11, y + sy * 0.16, 0.034), Vector3(sx * 0.11, y + sy * 0.16, 0.04), 0.004, 6)
	k.pop()
	ItemType.interact(b, pos, yaw, "switch", Vector3(0.26, 0.36, 0.07), Vector3(0, 1.4, 0.04),
		{led_at = Vector3(0.09, y + 0.15, 0.042)})
