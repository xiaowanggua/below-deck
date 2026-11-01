@tool
extends RoomType
## Training deck hall: left empty, dressed by hand.


func _init() -> void:
	id = "training"
	name = "训练舱"
	color = Color(0.4, 0.4, 0.38)
	floor = &"diamond"
	wall = &"wall_paint"
	portholes = false
