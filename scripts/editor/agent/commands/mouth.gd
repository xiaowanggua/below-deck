extends AgentCommand
## Sets a duct mouth's opening direction (or back to automatic).


func _init() -> void:
	id = "mouth"
	description = "设置管道口朝哪边开：dir [x, y]，或「auto」让它自动判断（四周正好一格地板时）。"
	params = {
		layer = {type = "integer"},
		cell = {type = "array", items = {type = "integer"}, description = "[列, 行]"},
		dir = {description = "[x, y] 或「auto」", type = "array"},
	}
	required = ["layer", "cell"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	return api.set_mouth(int(p.layer), Vector2i(int(p.cell[0]), int(p.cell[1])), p.get("dir", "auto"))
