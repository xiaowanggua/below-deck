extends AgentCommand
## What the user is looking at: camera pose, the point under the view centre, the selection, the
## zone, and a screenshot. Read this first when the user says "here" / "this corner" / "this room".


func _init() -> void:
	id = "context"
	description = "当前视角上下文：相机位置/朝向、准星落点（focus.pos，桌上/地上/物件上）、镜框里的选中物件、所在区域与楼层，以及一张视口截图（shot=false 可关）。用户说“这里/这个房间/这一角”时先调用它，再结合 focus 和截图操作。"
	params = {
		shot = {type = "boolean", description = "附带视口截图（默认 true，MCP 里会直接作为图片返回）"},
		max_width = {type = "integer"},
		settle = {type = "integer", description = "截图前等待的帧数"},
	}


func run(api: AgentApi, p: Dictionary) -> Variant:
	return await api.context(p)
