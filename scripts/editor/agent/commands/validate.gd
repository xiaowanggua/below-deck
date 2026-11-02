extends AgentCommand
## Runs the map checks.


func _init() -> void:
	id = "validate"
	description = "运行地图检查（scripts/map/checks/）。默认当前区域；all=true 检查所有区域。"
	params = {all = {type = "boolean"}}


func run(api: AgentApi, p: Dictionary) -> Variant:
	if not p.get("all", false):
		return api.issues()
	var out := {}
	for zi in api.doc.zones.size():
		var issues := MapValidator.new().run(zi, api.doc.zones[zi])
		out[api.doc.ids[zi]] = issues.map(func(i: Dictionary) -> Dictionary: return {sev = i.sev, msg = i.msg, at = AgentApi.js(i.at), layer = i.get("layer", 0), ref = i.get("ref", {})})
	return out
