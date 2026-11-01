@tool
extends "res://scripts/map/rooms/pumproom.gd"
## Steering gear room: rudder stock and rams in the middle of the room.


func _init() -> void:
	super()
	id = "steering"
	name = "舵机间"
	color = Color(0.36, 0.42, 0.5)
	kind = "steering"
