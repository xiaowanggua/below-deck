extends AgentCommand
## Lists, opens or creates zones.


func _init() -> void:
	id = "zones"
	description = "区域：action=list（默认）列出所有区域；open 打开 id；new 新建空白区域（id、name，可选 layers [{y, h}]）。"
	params = {
		action = {"type": "string", "enum": ["list", "open", "new"]},
		id = {type = "string"}, name = {type = "string"},
		layers = {type = "array", description = "新区域的楼层 [{y, h}]，默认一层 y=-9"},
	}


func run(api: AgentApi, p: Dictionary) -> Variant:
	var doc := api.doc
	match String(p.get("action", "list")):
		"open":
			var i := doc.ids.find(String(p.get("id", "")))
			if i < 0:
				return {error = "no zone '%s'" % p.get("id", "")}
			api.ed.switch_zone(i)
			await api.ed.get_tree().process_frame
			return api.status()
		"new":
			var zid := String(p.get("id", ""))
			if zid == "" or doc.ids.has(zid):
				return {error = "need a new unique id"}
			doc.new_zone(zid, String(p.get("name", zid)), p.get("layers", []))
			await api.ed.get_tree().process_frame
			return api.status()
	var out := []
	for i in doc.zones.size():
		var z: Dictionary = doc.zones[i]
		out.append({id = doc.ids[i], name = z.get("name", ""), layers = (z.layers as Array).size(), items = (z.items as Array).size(),
			campaign = ZoneDefs.campaign.has(i), open = i == doc.zi, unsaved = doc.dirty.has(i)})
	return out
