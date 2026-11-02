@tool
extends ItemType
## Blue mop bucket on castors with a wringer plate and a leaning mop.


func _init() -> void:
	id = "mop_bucket"
	name = "拖把桶"
	cat = "设施"
	params = {mop = true}
	ui = [["mop", "带拖把"]]
	box = [0.45, 0.9, 0.45]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	# castors
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(-0.03 + sx * 0.14, 0.035, sz * 0.14)
			k.cyl(&"black_rubber", c - Vector3(0.022, 0, 0), c + Vector3(0.022, 0, 0), 0.04, 10)
	# bucket
	k.cone(&"paint_blue", Vector3(-0.03, 0.055, 0), Vector3(-0.03, 0.34, 0), 0.165, 0.195, 18, true)
	k.torus(&"paint_blue", Vector3(-0.03, 0.34, 0), Vector3.UP, 0.192, 0.014, 24, 6)
	# wringer plate at the back
	k.box(&"galv", Vector3(-0.03, 0.375, -0.075), Vector3(0.3, 0.045, 0.17), Basis.IDENTITY, false)
	for i in 3:
		k.box(&"paint_black", Vector3(-0.13 + i * 0.1, 0.399, -0.075), Vector3(0.045, 0.004, 0.11), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(-0.03, 0.36, -0.17), Vector3(0.3, 0.06, 0.02), Basis.IDENTITY, false)
	if p.mop:
		var tip := Vector3(0.22, 0.02, 0.18)
		var grip := Vector3(-0.02, 0.88, -0.02)
		k.cyl(&"wood", tip, grip, 0.016, 8)
		k.cyl(&"paint_black", grip, grip + Vector3(0.0, 0.06, 0.0), 0.02, 8)
		# mop head: string strands hanging from the binding, resting on the floor
		var bind := tip + (grip - tip).normalized() * 0.2
		k.cone(&"galv", bind - Vector3(0, 0.02, 0), bind + Vector3(0, 0.05, 0), 0.04, 0.025, 10, true)
		k.push_tint(Color(0.78, 0.74, 0.62).darkened(b.rf(0.0, 0.18)))
		for i in 8:
			var a := TAU * i / 8.0
			var off := Vector3(cos(a) * b.rf(0.01, 0.045), 0, sin(a) * b.rf(0.01, 0.045))
			k.box(&"fabric", bind + off + Vector3(0, -0.095, 0), Vector3(0.022, b.rf(0.15, 0.21), 0.022),
				Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, b.rf(-0.1, 0.1)), false)
		k.pop_tint()
	k.pop()
