extends AgentCommand
## Selects objects in the editor (what the user sees highlighted).


func _init() -> void:
	id = "select"
	description = "在编辑器里选中对象（用户能看到高亮和属性面板），frame=true 时镜头框住它们。"
	params = {refs = {type = "array"}, frame = {type = "boolean"}}
	required = ["refs"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	api.ed.select((p.refs as Array).map(func(t: Variant) -> Dictionary: return AgentApi.ref_of(t)))
	if p.get("frame", false):
		api.ed.focus_selection()
	return api.ed.selection.map(func(r: Dictionary) -> String: return EdObj.label(api.doc, r))
