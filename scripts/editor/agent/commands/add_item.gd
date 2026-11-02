extends AgentCommand
## Places one item.


func _init() -> void:
	id = "add_item"
	description = "放一个物件（一步撤销）。type 见 catalog；pos 是物件原点（落地物件放在地板高度）；layer 省略时按高度推断。"
	params = {
		type = {type = "string"},
		pos = {type = "array", items = {type = "number"}, description = "[x, y, z]"},
		yaw = {type = "number", description = "度；物件本地 +Z 是正面"},
		layer = {type = "integer"},
		p = {type = "object", description = "参数（只写和默认值不同的）"},
	}
	required = ["type", "pos"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	var nid := api.add_item(String(p.type), p.pos, float(p.get("yaw", 0.0)), int(p.get("layer", -1)), p.get("p", {}))
	if nid == "":
		return {error = "could not place '%s'" % p.type}
	return api.get_full("item:" + nid)
