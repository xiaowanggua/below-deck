@tool
extends ItemType
## Wall keypad with a 4x3 button pad and a small screen; the host can press it with E.


func _init() -> void:
	id = "keypad"
	name = "密码锁"
	cat = "交互"
	mount = "wall"
	box = [0.18, 0.26, 0.08]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	var y := 1.45
	k.push_at(pos, yaw)
	# dark backing and mirror face plate
	k.box(&"paint_black", Vector3(0, y, 0.012), Vector3(0.17, 0.25, 0.03), Basis.IDENTITY, true)
	k.box(&"mirror", Vector3(0, y, 0.03), Vector3(0.15, 0.23, 0.008), Basis.IDENTITY, false)
	# green screen strip at the top
	k.box(&"paint_black", Vector3(0, y + 0.088, 0.035), Vector3(0.11, 0.036, 0.006), Basis.IDENTITY, false)
	k.box(&"led_green", Vector3(0, y + 0.088, 0.039), Vector3(0.09, 0.018, 0.003), Basis.IDENTITY, false)
	# 4 x 3 buttons
	for row in 4:
		for col in 3:
			var bx := (col - 1) * 0.038
			var by := y + 0.038 - row * 0.031
			k.box(&"galv", Vector3(bx, by, 0.038), Vector3(0.03, 0.021, 0.01), Basis.IDENTITY, false)
			k.push_tint(Color(0.75, 0.74, 0.68))
			k.box(&"plastic", Vector3(bx, by, 0.044), Vector3(0.022, 0.014, 0.004), Basis.IDENTITY, false)
			k.pop_tint()
	# corner screws
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			k.cyl(&"chrome", Vector3(sx * 0.065, y + sy * 0.1, 0.034), Vector3(sx * 0.065, y + sy * 0.1, 0.04), 0.004, 6)
	k.pop()
	ItemType.interact(b, pos, yaw, "keypad", Vector3(0.18, 0.26, 0.08), Vector3(0, 1.45, 0.05),
		{led_at = Vector3(0.06, y + 0.12, 0.045)})
