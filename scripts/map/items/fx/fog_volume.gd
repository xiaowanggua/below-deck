@tool
extends ItemType
## Local fog volume (box), origin at its centre.


func _init() -> void:
	id = "fog_volume"
	name = "雾体积"
	cat = "特效"
	mount = "floor"
	params = {size = [4.0, 2.0, 4.0], density = 0.05, albedo = [0.85, 0.88, 0.88], falloff = 0.0, edge = 0.1}
	ui = [["density", "浓度", 0.0, 1.0, 0.005], ["falloff", "高度衰减", 0.0, 4.0, 0.1], ["edge", "边缘柔化", 0.0, 1.0, 0.05], ["albedo", "颜色", "color"]]
	center = true
	handles = [["size", "x"], ["size", "y"], ["size", "z"]]


func build(b: ShipBuilder, pos: Vector3, yaw: float, p: Dictionary) -> void:
	var fog := FogVolume.new()
	fog.size = vec(p.size)
	fog.position = pos
	fog.rotation = Vector3(0, deg_to_rad(yaw), 0)
	var fm := FogMaterial.new()
	fm.density = p.density
	fm.albedo = col(p.albedo)
	fm.height_falloff = p.falloff
	fm.edge_fade = p.edge
	fog.material = fm
	b.dyn_root.add_child(fog)


func local_box(p: Dictionary) -> AABB:
	var s := vec(p.size)
	return AABB(-s * 0.5, s)


func set_from_handle(p: Dictionary, axis: String, length: float) -> bool:
	var s := vec(p.size)
	var v := clampf(snappedf(length, 0.1), 0.2, 60.0)
	match axis:
		"x": s.x = v
		"y": s.y = v
		"z": s.z = v
	p.size = [s.x, s.y, s.z]
	return true
