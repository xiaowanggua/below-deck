extends AgentCommand
## Recent output of the editor or of the last playtest.


func _init() -> void:
	id = "log"
	description = "最近的输出：source=editor（默认，编辑器的打印/警告/错误）或 playtest（最近一次试玩游戏的输出）。since 只要比这个序号新的行；problems=true 只要警告和错误。"
	params = {source = {"type": "string", "enum": ["editor", "playtest"]}, since = {type = "integer"}, problems = {type = "boolean"}, limit = {type = "integer"}}


func run(api: AgentApi, p: Dictionary) -> Variant:
	var lines: Array
	if String(p.get("source", "editor")) == "playtest":
		lines = Playtest.output(int(p.get("since", 0)))
		if bool(p.get("problems", false)):
			lines = lines.filter(func(l: Dictionary) -> bool: return l.kind != "out")
	else:
		lines = api.logger.since(int(p.get("since", 0)), bool(p.get("problems", false)))
	var lim := int(p.get("limit", 200))
	return lines.slice(maxi(0, lines.size() - lim))
