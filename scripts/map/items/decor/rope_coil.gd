@tool
extends ItemType
## Coil of mooring rope lying flat on the deck, with the end running off.


func _init() -> void:
	id = "rope_coil"
	name = "缆绳盘"
	cat = "装饰"
	mount = "floor"
	params = {r = 0.36, loose = true}
	ui = [["r", "半径", 0.15, 0.7, 0.01], ["loose", "散开绳头"]]
	box = ["r", 0.22, "r"]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var r: float = p.r
	k.push_tint(Color(0.56, 0.48, 0.35))
	var rings := 4
	for i in rings:
		var rr := r * (1.0 - i * 0.18)
		var y := 0.03 + i * 0.032
		k.torus(&"fabric", Vector3(b.rf(-0.01, 0.01), y, b.rf(-0.01, 0.01)), Vector3.UP, rr, 0.026, 28, 6)
	k.cyl(&"fabric", Vector3(0, 0.02, 0), Vector3(0, 0.17, 0), r * 0.45, 12)
	if p.loose:
		k.pipe(&"fabric", PackedVector3Array([Vector3(r * 0.9, 0.05, 0.1), Vector3(r * 1.2, 0.02, 0.4), Vector3(r * 1.05, 0.02, 0.8)]), 0.024, 8, 0.15)
	k.pop_tint()
	k.pop()
