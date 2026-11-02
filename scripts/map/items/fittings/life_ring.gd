@tool
extends ItemType
## Orange life ring with white bands and rope, on a wall plate at chest height.


func _init() -> void:
	id = "life_ring"
	name = "救生圈"
	cat = "设施"
	mount = "wall"
	box = [0.7, 0.7, 0.2]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var cy := 1.5
	var ring_z := 0.03
	var big := 0.27
	# wall plate and hanger pegs
	k.box(&"paint_grey", Vector3(0, cy, -0.075), Vector3(0.42, 0.42, 0.03), Basis.IDENTITY, false)
	for sy: float in [-1.0, 1.0]:
		k.cyl(&"chrome", Vector3(0, cy + sy * 0.15, -0.07), Vector3(0, cy + sy * 0.15, 0.0), 0.014, 8)
	# body
	k.push_tint(Color(1.0, 0.55, 0.2))
	k.torus(&"paint_yellow", Vector3(0, cy, ring_z), Vector3.BACK, big, 0.055, 32, 10)
	k.pop_tint()
	# four white bands wrapped over the tube
	k.push_tint(Color(0.95, 0.94, 0.88))
	for i in 4:
		var pts := PackedVector3Array()
		for j in 7:
			var a := TAU * i / 4.0 + 0.2 + 0.42 * j / 6.0
			pts.append(Vector3(cos(a) * big, cy + sin(a) * big, ring_z))
		k.sweep(&"plastic", pts, 0.06, 8, true, true)
	k.pop_tint()
	# rope around the outside
	k.push_tint(Color(0.62, 0.58, 0.44))
	k.torus(&"fabric", Vector3(0, cy, ring_z), Vector3.BACK, big + 0.062, 0.013, 28, 6)
	k.pop_tint()
	# grab line hanging below
	k.push_tint(Color(0.62, 0.58, 0.44))
	k.pipe(&"fabric", PackedVector3Array([
		Vector3(-0.16, cy - 0.24, ring_z), Vector3(-0.12, cy - 0.38, ring_z + 0.01),
		Vector3(0.12, cy - 0.38, ring_z + 0.01), Vector3(0.16, cy - 0.24, ring_z),
	]), 0.011, 6, 0.08)
	k.pop_tint()
	k.pop()
