@tool
extends MapCheck
## Every room needs a way in.


func _init() -> void:
	id = "room_without_door"
	name = "房间没有门"


func run(ctx: MapValidator) -> Array:
	var out := []
	for key in ctx.lay.rooms:
		var r: Dictionary = ctx.lay.rooms[key]
		if (r.doors as Array).is_empty():
			var c: Vector2i = (r.cells as Array)[0]
			out.append(issue("warn", "%s没有门" % RoomTypes.get_type(r.type).name, ctx.lay.center(r.layer, c), {k = "room", id = key}, r.layer))
	return out
