@tool
extends ItemType
## A narrow steel beam or pipe bridge laid between container tops / machinery at height: a parasite
## walkway (the crew can't get up there). Length along X; its underside sits at `h`.


func _init() -> void:
	id = "walk_beam"
	name = "窄梁（本体高处通道）"
	cat = "玩法"
	params = {len = 4.0, h = 2.6, style = "ibeam"}
	ui = [["len", "长度", 1.0, 16.0, 0.1], ["h", "底面高度", 0.5, 6.0, 0.05], ["style", "样式", ["ibeam", "pipes"]]]
	box = ["len", 0.3, 0.3]
	handles = [["len", "x"]]


func local_box(p: Dictionary) -> AABB:
	var l := float(p.get("len", 4.0))
	var h := float(p.get("h", 2.6))
	# the ends rest on whatever carries it; only the free span counts for overlaps
	var span := maxf(l - 0.9, 0.2)
	return AABB(Vector3(-span * 0.5, h, -0.15), Vector3(span, 0.26, 0.3))


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var l := float(p.len)
	var h := float(p.h)
	var k := b.k
	k.push_at(pos, yaw)
	if String(p.style) == "pipes":
		for z: float in [-0.08, 0.08]:
			k.cyl(&"pipe_paint", Vector3(-l * 0.5, h + 0.09, z), Vector3(l * 0.5, h + 0.09, z), 0.075, 12)
		var n := maxi(2, int(l / 1.5) + 1)
		for i in n:
			var x := lerpf(-l * 0.5 + 0.15, l * 0.5 - 0.15, float(i) / (n - 1))
			k.box(&"galv", Vector3(x, h + 0.02, 0), Vector3(0.06, 0.05, 0.34), Basis.IDENTITY, false)
	else:
		k.box(&"paint_grey", Vector3(0, h + 0.015, 0), Vector3(l, 0.03, 0.2), Basis.IDENTITY, false)
		k.box(&"paint_grey", Vector3(0, h + 0.12, 0), Vector3(l, 0.18, 0.02), Basis.IDENTITY, false)
		k.box(&"paint_grey", Vector3(0, h + 0.225, 0), Vector3(l, 0.03, 0.22), Basis.IDENTITY, false)
	# one collision slab the parasite walks on
	k.col_box(Vector3(0, h + 0.12, 0), Vector3(l, 0.24, 0.26))
	k.pop()
