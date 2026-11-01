@tool
extends ItemType
## Punch bag swinging on a chain; origin at the hook.


func _init() -> void:
	id = "punch_bag"
	name = "沙袋"
	cat = "设施"
	mount = "ceiling"
	box = [0.4, 1.4, 0.4]
	hang = 1.4


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var bag := Node3D.new()
	var bk := Kit.new(b.mats)
	bk.push_tint(Color(0.35, 0.12, 0.1))
	bk.cyl(&"leather", Vector3(0, -1.3, 0), Vector3(0, -0.4, 0), 0.17, 14)
	bk.pop_tint()
	var mi := MeshInstance3D.new()
	mi.mesh = bk.build_mesh()
	bag.add_child(mi)
	b.swinging_lamp(pos, 0.4, {style = "hook", shadow = false, payload = bag})
