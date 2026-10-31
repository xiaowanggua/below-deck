@tool
extends Node
## Rotates its parent continuously (fans, shafts).

@export var axis := Vector3.UP
@export var speed := 1.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var p := get_parent() as Node3D
	if p:
		p.rotate_object_local(axis.normalized(), speed * delta)
