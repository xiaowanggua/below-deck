@tool
extends "res://scripts/map/rooms/radio.gd"
## Radio store below the bridge: laid out like the radio room.


func _init() -> void:
	super()
	id = "radio_store"
	name = "无线电储藏室"
	wall = &"wall_paint"
