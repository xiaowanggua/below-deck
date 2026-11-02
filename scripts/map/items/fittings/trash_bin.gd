@tool
extends ItemType
## Pedal bin: tapered body, rim, lid with handle and a pedal bar; can overflow with bags.


func _init() -> void:
	id = "trash_bin"
	name = "垃圾桶"
	cat = "设施"
	params = {h = 0.6, lid = true, full = false}
	ui = [["h", "高", 0.35, 0.9, 0.05], ["lid", "有盖"], ["full", "满出来"]]
	box = [0.36, "h", 0.36]
	handles = [["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var h: float = p.h
	var top := h - (0.12 if p.lid else 0.0)
	# body
	k.cone(&"paint_grey", Vector3(0, 0.015, 0), Vector3(0, top, 0), 0.145, 0.175, 16, true)
	# rim and pedal linkage
	k.torus(&"galv", Vector3(0, top, 0), Vector3.UP, 0.175, 0.012, 24, 6)
	k.box(&"galv", Vector3(0, 0.05, 0.168), Vector3(0.16, 0.025, 0.05), Basis.IDENTITY, false)
	k.cyl(&"galv", Vector3(0.06, 0.055, 0.17), Vector3(0.06, 0.14, 0.185), 0.008, 6)
	if p.full:
		# dark bag bulging over the rim
		for i in 4:
			var a := TAU * i / 4.0 + b.rf(-0.15, 0.15)
			k.sphere(&"black_rubber", Vector3(cos(a) * 0.075, top + 0.025, sin(a) * 0.075), 0.105, 6, 10,
				Vector3(b.rf(0.9, 1.1), 0.75, b.rf(0.9, 1.1)))
		# tied neck of the bag
		k.torus(&"black_rubber", Vector3(0.04, top + 0.075, 0.01), Vector3.UP, 0.05, 0.014, 10, 5)
	if p.lid:
		var ly := top + (0.1 if p.full else 0.012)
		var tilt := Basis(Vector3.RIGHT, 0.16) if p.full else Basis.IDENTITY
		k.push(Transform3D(tilt, Vector3(0, ly, 0)))
		k.cyl(&"paint_grey", Vector3.ZERO, Vector3(0, 0.03, 0), 0.19, 20)
		k.torus(&"paint_grey", Vector3(0, 0.03, 0), Vector3.UP, 0.185, 0.012, 20, 6)
		# lid handle
		k.box(&"chrome", Vector3(0, 0.055, 0), Vector3(0.11, 0.014, 0.025), Basis.IDENTITY, false)
		k.pop()
	elif not p.full:
		k.box(&"paint_black", Vector3(0, top - 0.008, 0), Vector3(0.31, 0.012, 0.31), Basis.IDENTITY, false)
	k.pop()
