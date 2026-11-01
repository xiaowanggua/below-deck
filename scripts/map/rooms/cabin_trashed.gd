@tool
extends "res://scripts/map/rooms/cabin.gd"
## A cabin that was fought in: stripped bunk, lockers open, blood and a flickering lamp.


func _init() -> void:
	super()
	id = "cabin_trashed"
	name = "凌乱船员舱"
	color = Color(0.45, 0.3, 0.32)
	door = "ajar"
	trashed = true
