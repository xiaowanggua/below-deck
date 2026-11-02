extends AgentCommand
## Closes the editor (refuses while zones are unsaved unless force).


func _init() -> void:
	id = "quit"
	description = "关闭编辑器。有未保存的区域时拒绝，除非 force=true（会丢掉未保存的修改）。"
	params = {force = {type = "boolean"}}


func run(api: AgentApi, p: Dictionary) -> Variant:
	if not api.doc.dirty.is_empty() and not p.get("force", false):
		return {error = "unsaved zones: %s (save first, or force)" % ", ".join(api.doc.dirty.keys().map(func(i: int) -> String: return api.doc.ids[i]))}
	api.ed.get_tree().create_timer(0.3).timeout.connect(func() -> void: api.ed.get_tree().quit())
	return {quitting = true}
