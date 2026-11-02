@tool
extends ItemType
## Galley pot rack: two steel rails on wall brackets, with pans hanging from S hooks.


func _init() -> void:
	id = "pot_rack"
	name = "锅架"
	cat = "设施"
	mount = "wall"
	params = {w = 1.0, pans = 3}
	ui = [["w", "宽", 0.4, 2.0, 0.05], ["pans", "锅数", 0, 6, 1]]
	box = ["w", 0.5, 0.35]
	handles = [["w", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w: float = p.w
	var rail_y := 1.66
	var rail_z := 0.08
	# wall brackets and arms
	for sx: float in [-1.0, 1.0]:
		var bx := sx * (w * 0.5 - 0.035)
		k.box(&"stainless", Vector3(bx, 1.55, -0.13), Vector3(0.035, 0.46, 0.025), Basis.IDENTITY, false)
		k.box(&"stainless", Vector3(bx, rail_y, 0.0), Vector3(0.025, 0.025, 0.23), Basis.IDENTITY, false)
		k.box(&"stainless", Vector3(bx, rail_y - 0.14, 0.0), Vector3(0.025, 0.025, 0.2), Basis.IDENTITY, false)
	# two rails
	k.cyl(&"stainless", Vector3(-w * 0.5 + 0.035, rail_y, rail_z), Vector3(w * 0.5 - 0.035, rail_y, rail_z), 0.013, 8)
	k.cyl(&"stainless", Vector3(-w * 0.5 + 0.035, rail_y - 0.14, rail_z), Vector3(w * 0.5 - 0.035, rail_y - 0.14, rail_z), 0.012, 8)
	# hanging pans
	var n := int(p.pans)
	var span := maxf(0.0, w - 0.36)
	for i in n:
		var px := 0.0 if n < 2 else -span * 0.5 + span * i / (n - 1.0)
		var py := 1.3 + b.rf(-0.02, 0.02)
		# S hook and its stem
		k.torus(&"chrome", Vector3(px, rail_y, rail_z), Vector3.RIGHT, 0.035, 0.007, 10, 5)
		k.cyl(&"chrome", Vector3(px, rail_y - 0.03, rail_z), Vector3(px, py + 0.22, rail_z + 0.03), 0.007, 5)
		# pan: disc facing the room, rim, handle up to the hook
		k.cyl(&"stainless", Vector3(px, py, 0.13), Vector3(px, py, 0.19), 0.095, 16)
		k.torus(&"stainless", Vector3(px, py, 0.19), Vector3.BACK, 0.09, 0.009, 18, 5)
		k.box(&"stainless", Vector3(px, py + 0.17, 0.12), Vector3(0.028, 0.22, 0.022),
			Basis(Vector3.RIGHT, -0.12), false)
		k.cyl(&"stainless", Vector3(px, py + 0.26, 0.11), Vector3(px, py + 0.3, 0.1), 0.018, 6)
	k.pop()
