@tool
extends ItemType
## Wall intercom: steel box, speaker slats, handset on a cradle and a coiled cord; the host can
## talk into it with E (a squelch and the status light).


func _init() -> void:
	id = "intercom"
	name = "对讲机"
	cat = "交互"
	mount = "wall"
	box = [0.26, 0.36, 0.12]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	var y := 1.4
	k.push_at(pos, yaw)
	# body and recessed face
	k.box(&"stainless", Vector3(0, y, 0.03), Vector3(0.26, 0.36, 0.08), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, y, 0.072), Vector3(0.22, 0.3, 0.006), Basis.IDENTITY, false)
	# speaker slats, upper left
	for i in 7:
		k.box(&"galv", Vector3(-0.045, y + 0.125 - i * 0.02, 0.078), Vector3(0.13, 0.007, 0.006), Basis.IDENTITY, false)
	# two talk buttons
	for i in 2:
		k.box(&"paint_grey", Vector3(-0.07 + i * 0.045, y - 0.075, 0.078), Vector3(0.032, 0.022, 0.008), Basis.IDENTITY, false)
	# handset on the right, cradle tabs and cord
	k.box(&"black_rubber", Vector3(0.085, y + 0.01, 0.09), Vector3(0.05, 0.2, 0.04), Basis.IDENTITY, false)
	k.box(&"black_rubber", Vector3(0.085, y + 0.115, 0.095), Vector3(0.07, 0.055, 0.05), Basis.IDENTITY, false)
	k.box(&"black_rubber", Vector3(0.085, y - 0.095, 0.095), Vector3(0.07, 0.055, 0.05), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0.085, y + 0.15, 0.06), Vector3(0.08, 0.02, 0.04), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0.085, y - 0.13, 0.06), Vector3(0.08, 0.02, 0.04), Basis.IDENTITY, false)
	k.pipe(&"black_rubber", PackedVector3Array([
		Vector3(0.085, y - 0.13, 0.1), Vector3(0.13, y - 0.18, 0.12), Vector3(0.05, y - 0.22, 0.1),
		Vector3(0.12, y - 0.26, 0.11), Vector3(-0.02, y - 0.3, 0.08), Vector3(-0.09, y - 0.28, 0.06)]),
		0.007, 6, 0.012)
	k.pop()
	ItemType.interact(b, pos, yaw, "intercom", Vector3(0.26, 0.36, 0.12), Vector3(0, 1.4, 0.07),
		{led_at = Vector3(-0.09, y + 0.155, 0.082)})
