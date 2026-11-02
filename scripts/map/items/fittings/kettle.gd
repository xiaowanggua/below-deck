@tool
extends ItemType
## Stainless galley kettle standing on a counter or table.


func _init() -> void:
	id = "kettle"
	name = "水壶"
	cat = "设施"
	mount = "surface"
	params = {hot = false}
	ui = [["hot", "刚烧开"]]
	box = [0.28, 0.25, 0.22]


func build(b: ShipBuilder, pos: Vector3, yaw: float, _p: Dictionary) -> void:
	var k := b.k
	k.push_at(pos, yaw)
	# base and body
	k.cyl(&"stainless", Vector3(0, 0.004, 0), Vector3(0, 0.025, 0), 0.095, 20)
	k.sphere(&"stainless", Vector3(0, 0.105, 0), 0.11, 10, 20, Vector3(1.0, 0.95, 0.95))
	k.cyl(&"stainless", Vector3(0, 0.13, 0), Vector3(0, 0.185, 0), 0.072, 18)
	# lid and knob
	k.cyl(&"stainless", Vector3(0, 0.185, 0), Vector3(0, 0.2, 0), 0.068, 18)
	k.sphere(&"brass", Vector3(0, 0.218, 0), 0.022, 6, 10, Vector3(1.0, 0.8, 1.0))
	# spout
	k.pipe(&"stainless", PackedVector3Array([
		Vector3(0.085, 0.11, 0), Vector3(0.13, 0.155, 0), Vector3(0.14, 0.2, 0),
	]), 0.018, 8, 0.035)
	# overhead handle
	k.pipe(&"paint_black", PackedVector3Array([
		Vector3(-0.09, 0.12, 0), Vector3(-0.09, 0.225, 0),
		Vector3(0.02, 0.245, 0), Vector3(0.085, 0.2, 0),
	]), 0.012, 6, 0.05)
	# small rivets at the handle feet
	for sx: float in [-0.09, 0.085]:
		k.sphere(&"brass", Vector3(sx, 0.125, 0), 0.012, 5, 8)
	k.pop()
