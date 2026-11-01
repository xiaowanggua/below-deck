@tool
extends ItemType
## Imported model from assets/models, scaled so its largest side is `size`.


func _init() -> void:
	id = "model"
	name = "模型"
	cat = "模型"
	params = {model = "forklift", size = 1.0, axis = -1, collide = true, tilt = [0.0, 0.0], squash = 1.0}
	ui = [["model", "模型", "model"], ["size", "大小", 0.1, 8.0, 0.05], ["collide", "碰撞"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var t := vec(p.tilt + [0.0]) if (p.tilt as Array).size() == 2 else vec(p.tilt)
	b.model(Props.M % p.model, pos, yaw, p.size, int(p.axis), p.collide, Vector3(t.x, 0, t.y), p.squash)


func local_box(p: Dictionary) -> AABB:
	var s: float = p.size
	return AABB(Vector3(-s * 0.5, 0, -s * 0.5), Vector3(s, s * 0.6, s))
