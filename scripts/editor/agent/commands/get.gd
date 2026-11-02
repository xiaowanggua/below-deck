extends AgentCommand
## Full stored data of one object.


func _init() -> void:
	id = "get"
	description = "读取一个对象的完整数据（地图文件里存的字段 + 合并默认值后的参数 + 世界位置）。"
	params = {ref = {description = "对象 ref：\"item:i12\"、\"door:d3\"、\"room:1:a\"、\"console\" 或 {k, id}"}}
	required = ["ref"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	var d := api.get_full(p.ref)
	return d if not d.is_empty() else {error = "no such object"}
