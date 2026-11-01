@tool
extends "res://scripts/map/rooms/pumproom.gd"
## Purifier room: three purifiers with risers into a green header.


func _init() -> void:
	super()
	id = "purifier"
	name = "分油机间"
	color = Color(0.34, 0.46, 0.38)
	kind = "purifier"
