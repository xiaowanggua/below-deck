@tool
extends ItemType
## A red steel fuel drum the host coils its tentacles round (primary / E) and throws: it bursts, burns and explodes
## (scripts/fx/gas_can.gd). A physics prop, so it's built as a runtime node, not static geometry.


func _init() -> void:
	id = "gas_can"
	name = "油桶（可投掷）"
	cat = "玩法"
	box = [0.6, 0.9, 0.6]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	if b.dyn_root == null:
		return
	var g: RigidBody3D = preload("res://scripts/fx/gas_can.gd").new()
	g.name = "GasCan_%d" % b.dyn_root.get_child_count()
	g.set(&"mats", b.mats)
	g.position = pos + Vector3(0, 0.01, 0)
	g.rotation.y = deg_to_rad(yaw)
	b.dyn_root.add_child(g)
