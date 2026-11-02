extends AgentCommand
## Deletes objects (items resting on them go too).


func _init() -> void:
	id = "delete"
	description = "删除对象（放在它上面的物件一起删；删门会从控制台联动里去掉）。一步撤销。"
	params = {refs = {type = "array", description = "ref 数组"}}
	required = ["refs"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	api.delete(p.refs)
	return {deleted = (p.refs as Array).size()}
