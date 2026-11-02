extends AgentCommand
## What can be placed and used: item types with their parameters, room types, dressers, checks.


func _init() -> void:
	id = "catalog"
	description = "列出可用的东西：items（物件类型及参数默认值/字段/尺寸/挂载方式）、rooms（房间类型）、dressers（一次性布置）、checks（地图检查）、materials（材质名）。"
	params = {
		what = {"type": "string", "enum": ["items", "rooms", "dressers", "checks", "materials"], "description": "默认 items"},
		cat = {type = "string", description = "只看某个物件分类"},
		text = {type = "string", description = "id 或名称里包含的文字"},
	}


func run(_api: AgentApi, p: Dictionary) -> Variant:
	var what := String(p.get("what", "items"))
	var text := String(p.get("text", ""))
	var out := []
	match what:
		"items":
			for tid in ItemTypes.ids():
				var t := ItemTypes.get_type(tid)
				if p.has("cat") and t.cat != String(p.cat):
					continue
				if text != "" and not (t.id.contains(text) or t.name.contains(text)):
					continue
				out.append({id = t.id, name = t.name, cat = t.cat, mount = t.mount, params = t.params, ui = t.ui, box = t.box, handles = t.handles})
		"rooms":
			for rid in RoomTypes.ids():
				var r := RoomTypes.get_type(rid)
				out.append({id = r.id, name = r.name, floor = r.floor, wall = r.wall, door = r.door, portholes = r.portholes, furnish = r.has_method("furnish")})
		"dressers":
			for d: Dresser in DresserTypes.all().values():
				out.append({id = d.id, name = d.name})
		"checks":
			for c: MapCheck in MapValidator.checks():
				out.append({id = c.id, name = c.name})
		"materials":
			out = MatLib.DEFS.keys().map(func(k: StringName) -> String: return String(k))
	return out
