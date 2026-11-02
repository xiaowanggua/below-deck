@tool
extends ItemType
## Heap of tied burlap sacks in a loose pyramid; count sets how many are used.


func _init() -> void:
	id = "sack_stack"
	name = "麻袋堆"
	cat = "货物"
	params = {count = 4}
	ui = [["count", "数量", 1, 6, 1]]
	box = [1.2, 1.0, 1.0]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var n := clampi(int(p.count), 1, 6)
	var spots: Array[Vector3] = []
	# bottom row: one to three sacks
	var base := mini(n, 3)
	for i in base:
		spots.append(Vector3((i - (base - 1) * 0.5) * 0.36, 0.21, 0.02))
	# second row
	if n > 3:
		if n == 4:
			spots.append(Vector3(0, 0.55, 0.0))
		else:
			spots.append(Vector3(-0.18, 0.55, 0.0))
			spots.append(Vector3(0.18, 0.55, 0.0))
	if n > 5:
		spots.append(Vector3(0, 0.86, 0.0))
	k.push_at(pos, yaw)
	for i in spots.size():
		var s := spots[i]
		var rot_y := b.rf(-0.35, 0.35)
		var body := Color(0.46, 0.37, 0.25).darkened(b.rf(0.0, 0.28))
		k.push_tint(body)
		k.sphere(&"fabric", s, 0.25, 8, 14, Vector3(1.15, 0.78, 0.92))
		# tied neck: a short tapered cone with a dark band
		var neck := s + Vector3(cos(rot_y) * 0.15, 0.12, sin(rot_y) * 0.15)
		k.cone(&"fabric", neck, neck + Vector3(cos(rot_y) * 0.05, 0.14, sin(rot_y) * 0.05), 0.062, 0.026, 8)
		k.cyl(&"rubber", neck + Vector3(0, 0.075, 0), neck + Vector3(0, 0.09, 0), 0.03, 8)
		k.pop_tint()
		# creases across the belly
		k.push_tint(body.darkened(0.3))
		k.torus(&"fabric", s + Vector3(0, 0.03, 0), Vector3.UP, 0.2, 0.006, 14, 4)
		k.pop_tint()
	k.pop()
