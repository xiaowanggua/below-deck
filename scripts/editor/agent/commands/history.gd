extends AgentCommand
## Undo / redo and the history list.


func _init() -> void:
	id = "history"
	description = "撤销 / 重做若干步，并返回历史列表。"
	params = {undo = {type = "integer"}, redo = {type = "integer"}}


func run(api: AgentApi, p: Dictionary) -> Variant:
	for i in int(p.get("undo", 0)):
		api.doc.undo()
	for i in int(p.get("redo", 0)):
		api.doc.redo()
	return {undo = api.doc.undo_stack.map(func(u: Dictionary) -> String: return "%s %s" % [u.time, u.label]),
		redo = api.doc.redo_stack.map(func(u: Dictionary) -> String: return u.label)}
