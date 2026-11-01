@tool
extends ItemType
## Washing line along local X with overalls hanging; origin at the line.


func _init() -> void:
	id = "washing_line"
	name = "晾衣绳"
	cat = "设施"
	mount = "ceiling"
	params = {length = 3.5, count = 4}
	ui = [["length", "长", 1.0, 8.0, 0.1], ["count", "衣物", 0, 8, 1]]
	box = ["length", 0.85, 0.1]
	hang = 0.85
	handles = [["length", "x"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var len: float = p.length
	k.push_at(pos, yaw)
	k.pipe(&"galv", PackedVector3Array([Vector3(-len * 0.5, 0, 0), Vector3(len * 0.5, 0, 0)]), 0.006, 4)
	k.push_tint(Color(0.85, 0.42, 0.12))
	for i in mini(int(p.count), int((len - 0.5) / 0.7) + 1):
		k.box(&"fabric", Vector3(-len * 0.5 + 0.5 + i * 0.7, -0.4, 0), Vector3(0.5, 0.8, 0.02), Basis(Vector3.UP, b.rf(-0.2, 0.2)), false)
	k.pop_tint()
	k.pop()
