@tool
extends ItemType
## Vertical hot-water calorifier: insulated cylinder, control box, pipes and a gauge.


func _init() -> void:
	id = "water_heater"
	name = "热水柜"
	cat = "机械"
	mount = "floor"
	params = {r = 0.32, h = 1.35, jacket = "fabric"}
	ui = [["r", "半径", 0.18, 0.6, 0.01], ["h", "高", 0.6, 2.2, 0.05], ["jacket", "外保温层", ["fabric", "plastic", "stainless"]]]
	box = ["r", "h", "r"]
	handles = [["h", "y"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	var r: float = p.r
	var h: float = p.h
	k.cyl(&"galv", Vector3(0, 0, 0), Vector3(0, 0.06, 0), r * 1.05, 18)
	k.cyl(StringName(p.jacket), Vector3(0, 0.06, 0), Vector3(0, h - 0.08, 0), r, 20)
	k.sphere(StringName(p.jacket), Vector3(0, h - 0.08, 0), r, 6, 20, Vector3(1, 0.45, 1))
	k.cyl(&"stainless", Vector3(0, h + 0.02, 0), Vector3(0, h + 0.12, 0), r * 0.35, 12)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		k.box(&"galv", Vector3(cos(a) * r * 1.02, h * 0.55, sin(a) * r * 1.02), Vector3(0.03, h * 0.7, 0.03), Basis.IDENTITY, false)
	# control box and gauge on the front
	k.box(&"paint_grey", Vector3(0, h * 0.62, r + 0.04), Vector3(0.26, 0.22, 0.08), Basis.IDENTITY, false)
	k.box(&"paint_black", Vector3(0, h * 0.64, r + 0.085), Vector3(0.16, 0.09, 0.006), Basis.IDENTITY, false)
	k.box(&"led_green", Vector3(0.08, h * 0.56, r + 0.086), Vector3(0.02, 0.02, 0.006), Basis.IDENTITY, false)
	# pipes: cold in at the bottom, hot out at the top
	k.pipe(&"pipe_paint", PackedVector3Array([Vector3(-r - 0.18, 0.18, 0), Vector3(-r, 0.18, 0), Vector3(-r, 0.35, 0)]), 0.03, 8)
	k.pipe(&"pipe_paint", PackedVector3Array([Vector3(r + 0.2, h + 0.35, 0), Vector3(r, h + 0.35, 0), Vector3(r, h - 0.1, 0)]), 0.026, 8)
	k.torus(&"galv", Vector3(r, h + 0.05, 0), Vector3.UP, 0.05, 0.012, 10, 4)
	k.pop()
	Props.gauge(b, pos + Vector3(-r - 0.02, 0.92, r * 0.7).rotated(Vector3.UP, deg_to_rad(yaw)),
		Vector3(0.4, 0, 1).normalized().rotated(Vector3.UP, deg_to_rad(yaw)), 0.06)
