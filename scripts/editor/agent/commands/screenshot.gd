extends AgentCommand
## Renders the view and saves a PNG (optionally moving the camera first).


func _init() -> void:
	id = "screenshot"
	description = "截图（默认只截 3D/2D 视口，ui=true 截整个窗口）。可以先设相机：eye/yaw/pitch、focus、view、render、brightness、layer、cut。返回文件路径；inline=true 时附带 base64 PNG。"
	params = {
		eye = {type = "array", items = {type = "number"}, description = "相机位置 [x, y, z]（米）"},
		yaw = {type = "number", description = "朝向（度）：0 = 船首 -Z，180 = 船尾 +Z，90 = 左舷 -X"},
		pitch = {type = "number", description = "俯仰（度），负数向下看"},
		focus = {description = "要框住的对象 ref，如 \"item:i12\" 或 {k, id}，或它们的数组"},
		view = {"type": "string", "enum": ["3d", "2d"]},
		render = {"type": "string", "enum": ["game", "edit"], "description": "game = 游戏渲染，edit = 编辑光照"},
		brightness = {type = "number", description = "游戏渲染亮度 1..5"},
		layer = {type = "integer"},
		cut = {"type": "string", "enum": ["full", "half", "low"]},
		ui = {type = "boolean", description = "截整个编辑器窗口"},
		settle = {type = "integer", description = "截图前等待的帧数（默认 8）"},
		max_width = {type = "integer"},
		path = {type = "string", description = "保存路径（默认 .godot/agent_shots/）"},
		inline = {type = "boolean", description = "同时返回 base64 PNG"},
	}


func run(api: AgentApi, p: Dictionary) -> Variant:
	return await api.screenshot(p)
