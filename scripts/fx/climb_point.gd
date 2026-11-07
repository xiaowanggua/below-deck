extends Node3D
## Where the parasite can climb: a fixed path (local points, bottom first) from the deck up the face
## of a container / machine and over its edge onto the top. The parasite presses E at either end and
## is carried along it (Player._start_climb). The visible strap / pipe / rungs are static geometry
## built by the item (scripts/map/items/cargo/climb_point.gd); this node only holds the path.

var path_local := PackedVector3Array()


func _ready() -> void:
	add_to_group(&"climb")


func path_world() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in path_local:
		out.append(global_transform * p)
	return out


## The standard path up a face of height h: stand 0.5 m out, crawl up the face, over the edge,
## and 0.5 m in onto the top.
static func face_path(h: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0, 0.55), Vector3(0, 0.2, 0.2), Vector3(0, h - 0.18, 0.17),
		Vector3(0, h + 0.18, 0.02), Vector3(0, h + 0.03, -0.5)])
