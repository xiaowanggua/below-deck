@tool
extends MapCheck
## Every item and room type in the file must have a script.


func _init() -> void:
	id = "unknown_types"
	name = "未知类型"


func run(ctx: MapValidator) -> Array:
	var out := []
	for it: Dictionary in ctx.z.get("items", []):
		if ItemTypes.get_type(it.get("type", "")) == null:
			out.append(issue("err", "未知物件类型 %s" % it.get("type", ""), it.pos, {k = "item", id = it.id}, int(it.get("layer", 0))))
	for key: String in ctx.z.get("rooms", {}):
		var tp: String = ctx.z.rooms[key].get("type", "")
		if not RoomTypes.all().has(tp):
			out.append(issue("warn", "未知房间类型 %s（按储物间处理）" % tp, Vector3.ZERO, {k = "room", id = key}, int(key.get_slice(":", 0))))
	return out
