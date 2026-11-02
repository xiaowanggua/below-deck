extends AgentCommand
## Lists objects of the open zone with a filter.


func _init() -> void:
	id = "find"
	description = "查找当前区域的对象（物件、船员、门窗楼梯、房间、控制台等），返回 ref、名称、位置、类型、参数。"
	params = {
		kind = {"type": "string", "enum": ["item", "crew", "door", "window", "stairs", "room", "console", "entry", "exit", "spawn"]},
		type = {type = "string", description = "物件类型 id（见 catalog）、房间类型或船员模型"},
		layer = {type = "integer"},
		room = {type = "string", description = "房间 key，如 \"1:a\"（只筛物件）"},
		near = {type = "array", items = {type = "number"}, description = "[x, y, z]"},
		radius = {type = "number", description = "配合 near，默认 3 m"},
		text = {type = "string", description = "名称里包含的文字"},
		limit = {type = "integer"},
	}


func run(api: AgentApi, p: Dictionary) -> Variant:
	return api.find(p)
