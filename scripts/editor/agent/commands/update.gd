extends AgentCommand
## Changes fields of one object.


func _init() -> void:
	id = "update"
	description = "修改一个对象（一步撤销）：pos、yaw、layer、seed、p（合并进参数），门的 kind/state/w，船员的 model/anim/patrol 等。"
	params = {
		ref = {description = "对象 ref"},
		set = {type = "object", description = "要改的字段"},
	}
	required = ["ref", "set"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	api.set_fields(p.ref, p.set)
	return api.get_full(p.ref)
