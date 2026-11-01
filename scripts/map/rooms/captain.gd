@tool
extends "res://scripts/map/rooms/cabin_officer.gd"
## Captain's cabin: the officer's layout with a darker sofa and a red rug.


func _init() -> void:
	super()
	id = "captain"
	name = "船长室"
	color = Color(0.5, 0.36, 0.3)
	captain = true
