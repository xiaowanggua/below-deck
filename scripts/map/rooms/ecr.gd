@tool
extends "res://scripts/map/rooms/control.gd"
## Engine control room: the control room layout on the other long wall.


func _init() -> void:
	super()
	id = "ecr"
	name = "集控室"
	color = Color(0.28, 0.46, 0.56)
	ecr = true
