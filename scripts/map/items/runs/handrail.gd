@tool
extends ItemType
## Wall handrail from the origin to `e` (relative); brackets go back towards `out`.


func _init() -> void:
	id = "handrail"
	name = "扶手"
	cat = "管线"
	mount = "wall"
	params = {e = [2.0, 0.0, 0.0], out = [0.0, 0.0, -1.0]}


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var k := b.k
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var a := pos
	var e := pos + bs * vec(p.e)
	var out := bs * vec(p.out)
	if a.distance_to(e) < 0.6:
		return
	k.pipe(&"galv", PackedVector3Array([a, e]), 0.02, 8)
	var n := maxi(int(a.distance_to(e) / 1.4), 1)
	for i in n + 1:
		var q := a.lerp(e, float(i) / n)
		k.box(&"galv", q + out * 0.045, (out * 0.07).abs() + Vector3(0.025, 0.025, 0.025) - (out * 0.025).abs(), Basis.IDENTITY, false)


func local_box(p: Dictionary) -> AABB:
	return AABB(Vector3.ZERO, Vector3.ZERO).expand(vec(p.e)).grow(0.05)
