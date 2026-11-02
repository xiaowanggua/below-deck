extends AgentCommand
## Starts the game from the map as it is in the editor; its output goes to `log source=playtest`.


func _init() -> void:
	id = "playtest"
	description = "用编辑器里当前的地图（含未保存修改）启动游戏试玩，独立窗口。at=[x,y,z,yaw] 指定出生位置，否则用出生点；from_camera=true 从镜头下方开始。游戏输出用 log source=playtest 查看。"
	params = {at = {type = "array", items = {type = "number"}}, from_camera = {type = "boolean"}}


func run(api: AgentApi, p: Dictionary) -> Variant:
	var at := Vector4.INF
	if p.has("at"):
		var a: Array = p.at
		at = Vector4(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() > 3 else 0.0)
	elif p.get("from_camera", false):
		var e := api.ed.rig.eye
		at = Vector4(e.x, api.ed.preview.grid.layer_y(api.ed.preview.cur_layer) + 0.1, e.z, api.ed.rig.yaw)
	var pid := Playtest.run(api.doc, at)
	return {pid = pid} if pid > 0 else {error = "could not start the game"}
