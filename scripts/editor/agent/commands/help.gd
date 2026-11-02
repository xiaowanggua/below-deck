extends AgentCommand
## The commands and the exec API in one place.


func _init() -> void:
	id = "help"
	description = "列出所有命令和 exec 脚本可用的 api 函数。"


func run(api: AgentApi, _p: Dictionary) -> Variant:
	return {
		commands = api.bridge.get("commands").values().map(func(c: AgentCommand) -> Dictionary: return {name = c.id, description = c.description}),
		exec_api = [
			"api.status() -> Dictionary", "api.find({kind, type, layer, room, near, radius, text, limit}) -> Array",
			"api.get_full(ref) -> Dictionary", "api.add_item(type, pos, yaw = 0, layer = -1, p = {}) -> id",
			"api.set_fields(ref, {pos, yaw, layer, seed, p, ...})", "api.delete([refs])",
			"api.paint(layer, [[x, y], ...], brush, room_type = \"store\") -> room key",
			"api.camera({eye, yaw, pitch, focus, view, render, brightness, layer, cut})",
			"await api.screenshot({...}) -> {path, width, height}", "api.issues() -> Array",
			"api.log(value)", "api.refresh()  # rebuild the preview inside an exec step",
			"api.doc  # MapDoc: zone() is the open zone's dictionary (the map file's data)",
			"ed  # the MapEditor: preview, rig, ops (EdOps), select(), set_layer(), ...",
			"ItemTypes / RoomTypes / DresserTypes / MapValidator / ZoneDefs / MapIO  # registries and map helpers",
		],
		refs = "item:i12, crew:c3, door:d2, window:w1, stairs:s1, room:1:a, cell:1,4,20, console, entry, exit, spawn",
	}
