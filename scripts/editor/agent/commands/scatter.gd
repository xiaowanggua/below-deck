extends AgentCommand
## Throws a handful of items of one type around a point — by default around what the user is
## looking at ("here, a few barrels").


func _init() -> void:
	id = "scatter"
	description = "在某个点周围散布若干物件（默认围绕准星落点，即用户说的“这里”），随机朝外、互不重叠、放在地板或下方物件顶面。结果都是普通物件，一步撤销。"
	params = {
		type = {type = "string", description = "物件类型 id（catalog 可查）"},
		around = {description = "“view”（默认，用户正在看的地方）或 [x, y, z]", type = "array"},
		count = {type = "integer"}, radius = {type = "number"},
		spin = {type = "boolean", description = "随机朝向（默认 true）"},
		p = {type = "object", description = "物件参数"},
	}
	required = ["type"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	var around: Variant = p.get("around", "view")
	if around is String and String(around) == "view":
		around = (api.focus_point() as Dictionary).get("pos", Vector3.ZERO)
	return api.scatter(String(p.type), around, int(p.get("count", 4)), float(p.get("radius", 1.5)), bool(p.get("spin", true)), p.get("p", {}))
