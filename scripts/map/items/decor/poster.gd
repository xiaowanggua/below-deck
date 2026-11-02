@tool
extends ItemType
## Printed posters and notices taped to a wall: tinted paper, tape strips, optional torn edge.


func _init() -> void:
	id = "poster"
	name = "海报"
	cat = "装饰"
	mount = "wall"
	params = {w = 0.5, h = 0.7, count = 1, torn = false}
	ui = [["w", "宽", 0.2, 1.2, 0.05], ["h", "高", 0.2, 1.2, 0.05], ["count", "张数", 1, 4, 1], ["torn", "撕破"]]
	box = ["w", "h", 0.04]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var w: float = p.w
	var h: float = p.h
	var n := int(p.count)
	var tints := [Color(0.82, 0.78, 0.66), Color(0.7, 0.74, 0.76), Color(0.8, 0.66, 0.55), Color(0.75, 0.8, 0.7)]
	for i in n:
		var x := (i - (n - 1) * 0.5) * (w + 0.1)
		var tilt := b.rf(-0.03, 0.03)
		var hh := h * (b.rf(0.75, 1.0) if p.torn else 1.0)
		k.push(Transform3D(Basis(Vector3.BACK, tilt), Vector3(x, 1.55, 0.012 + i * 0.002)))
		k.push_tint(tints[b.rng.randi() % tints.size()])
		k.box(&"plastic", Vector3(0, 0, 0), Vector3(w, hh, 0.004), Basis.IDENTITY, false)
		k.pop_tint()
		# printed blocks: a title bar, a picture and lines of text
		k.box(&"paint_black", Vector3(0, hh * 0.36, 0.004), Vector3(w * 0.7, hh * 0.06, 0.002), Basis.IDENTITY, false)
		k.box(&"paint_grey", Vector3(0, hh * 0.08, 0.004), Vector3(w * 0.72, hh * 0.34, 0.002), Basis.IDENTITY, false)
		for j in 4:
			k.box(&"paint_black", Vector3(-w * 0.05, -hh * 0.16 - j * hh * 0.07, 0.004), Vector3(w * 0.55 - j * w * 0.04, hh * 0.02, 0.002), Basis.IDENTITY, false)
		# tape at the top corners
		for sx: float in [-1.0, 1.0]:
			k.box(&"glass", Vector3(sx * w * 0.42, hh * 0.5, 0.006), Vector3(w * 0.14, hh * 0.06, 0.002), Basis(Vector3.BACK, tilt * 2.0), false)
		k.pop()
	k.pop()
