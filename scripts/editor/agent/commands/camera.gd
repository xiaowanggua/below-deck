extends AgentCommand
## Moves the camera / changes the view without taking a picture.


func _init() -> void:
	id = "camera"
	description = "设置视图和相机：eye [x,y,z]、yaw、pitch、focus（框住对象）、view 3d/2d、render game/edit、brightness、layer、cut、target/ortho（2D）。"
	params = {
		eye = {type = "array", items = {type = "number"}}, yaw = {type = "number"}, pitch = {type = "number"},
		focus = {description = "ref 或 ref 数组"}, view = {"type": "string", "enum": ["3d", "2d"]},
		render = {"type": "string", "enum": ["game", "edit"]}, brightness = {type = "number"}, layer = {type = "integer"},
		cut = {"type": "string", "enum": ["full", "half", "low"]}, target = {type = "array", items = {type = "number"}}, ortho = {type = "number"},
	}


func run(api: AgentApi, p: Dictionary) -> Variant:
	api.camera(p)
	return api.status().camera
