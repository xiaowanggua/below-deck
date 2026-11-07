@tool
extends ItemType
## Console desk with a row of monitors.


func _init() -> void:
	id = "control_desk"
	name = "控制台桌"
	cat = "家具"
	tuck = "table"
	mount = "wall"
	params = {w = 1.8, d = 0.8, h = 0.84, monitors = 2}
	ui = [["w", "宽", 0.8, 4.0, 0.05], ["d", "深", 0.5, 1.2, 0.05], ["monitors", "显示器", 0, 4, 1]]
	box = ["w", 1.4, "d"]
	handles = [["w", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var w: float = p.w
	var h: float = p.h
	var d: float = p.d
	k.push_at(pos, yaw)
	# kick recess, carcass, black worktop with a metal edge
	k.box(&"paint_black", Vector3(0, 0.06, d * 0.5 - 0.04), Vector3(w - 0.14, 0.12, 0.04), Basis.IDENTITY, false)
	k.box(&"paint_grey", Vector3(0, h * 0.5, 0), Vector3(w, h, d), Basis.IDENTITY, true)
	k.box(&"paint_black", Vector3(0, h + 0.012, 0), Vector3(w - 0.04, 0.024, d - 0.04), Basis.IDENTITY, false)
	for sx: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(sx * (w * 0.5 - 0.013), h * 0.5, 0), Vector3(0.034, h + 0.006, d + 0.006), Basis.IDENTITY, false)   # stands proud of the carcass
	# front seams, handles and vent strip
	k.box(&"paint_black", Vector3(0, h * 0.42, d * 0.5 + 0.002), Vector3(0.012, h * 0.6, 0.006), Basis.IDENTITY, false)
	for sx2: float in [-0.28, 0.28]:
		k.box(&"galv", Vector3(sx2 * w * 0.5, h * 0.5, d * 0.5 + 0.004), Vector3(w * 0.12, 0.02, 0.006), Basis.IDENTITY, false)
	k.box(&"paint_black", Vector3(-w * 0.26, h * 0.22, d * 0.5 + 0.003), Vector3(w * 0.3, h * 0.12, 0.006), Basis.IDENTITY, false)
	for i in 4:
		k.box(&"galv", Vector3(-w * 0.26, h * 0.19 + i * h * 0.022, d * 0.5 + 0.006), Vector3(w * 0.26, 0.006, 0.004), Basis.IDENTITY, false)
	# keyboard on a slightly tilted tray, mouse pad, cable tray under the top
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0, h + 0.03, d * 0.27)))
	k.box(&"paint_black", Vector3.ZERO, Vector3(0.46, 0.014, 0.15), Basis.IDENTITY, false)
	for row in 3:
		for i in 8:
			k.box(&"paint_grey", Vector3(-0.19 + i * 0.054, 0.009, -0.045 + row * 0.045), Vector3(0.04, 0.006, 0.034), Basis.IDENTITY, false)
	k.pop()
	k.box(&"black_rubber", Vector3(w * 0.3, h + 0.026, d * 0.26), Vector3(0.18, 0.006, 0.12), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, h - 0.05, -d * 0.3), Vector3(w * 0.8, 0.04, 0.08), Basis.IDENTITY, false)
	k.pop()
	var n := int(p.monitors)
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	for i in n:
		var x: float = (i - (n - 1) * 0.5) * minf(0.9, w / maxf(n, 1))
		Props.monitor(b, pos + Vector3(0, h + 0.02, 0) + bs * Vector3(x, 0, -0.15), yaw)
