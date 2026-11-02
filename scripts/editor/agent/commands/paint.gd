extends AgentCommand
## Paints deck cells.


func _init() -> void:
	id = "paint"
	description = "改甲板格子（2 m 一格，一步撤销）。brush：C 走廊、X 大厅、K 大空间、. 格栅步道、O 挑空、v 爬行管道、@ 管道口、# 实心、room（配合 room_type，从已有房间开始画会扩展它）。给 cells 或 rect。"
	params = {
		layer = {type = "integer"},
		cells = {type = "array", description = "[[列, 行], ...]（行是层内行号，不含 row0）"},
		rect = {type = "array", items = {type = "integer"}, description = "[列0, 行0, 列1, 行1]"},
		brush = {type = "string"},
		room_type = {type = "string"},
	}
	required = ["layer", "brush"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	var cells: Array = p.get("cells", [])
	if p.has("rect"):
		var r: Array = p.rect
		for y in range(mini(int(r[1]), int(r[3])), maxi(int(r[1]), int(r[3])) + 1):
			for x in range(mini(int(r[0]), int(r[2])), maxi(int(r[0]), int(r[2])) + 1):
				cells.append([x, y])
	if cells.is_empty():
		return {error = "give cells or rect"}
	var key := api.paint(int(p.layer), cells, String(p.brush), String(p.get("room_type", "store")))
	return {cells = cells.size(), room = key, map = api.doc.zone().layers[int(p.layer)].map}
