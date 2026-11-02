extends AgentCommand
## Saves every changed zone to maps/.


func _init() -> void:
	id = "save"
	description = "保存所有改动过的区域到 maps/（和 Ctrl+S 一样）。"


func run(api: AgentApi, _p: Dictionary) -> Variant:
	var names := api.doc.dirty.keys().map(func(i: int) -> String: return api.doc.ids[i])
	var err := api.doc.save_all()
	api.ed.title.refresh()
	return {saved = names} if err == OK else {error = error_string(err)}
