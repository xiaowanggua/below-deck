@tool
extends MapCheck
## Two floor-standing items sharing the same space (seats tucked under tables are fine).


func _init() -> void:
	id = "item_overlap"
	name = "物件重叠"


func run(ctx: MapValidator) -> Array:
	var out := []
	var solid := []
	for it: Dictionary in ctx.z.get("items", []):
		var t := ItemTypes.get_type(it.get("type", ""))
		if t == null or t.mount in ["wall", "ceiling"] or t.cat in ["贴花", "灯光", "管线", "特效", "设施"] or t.id in ["rug", "floor_mat", "model"]:
			continue
		if t.id == "container" and ItemTypes.params_of(it).get("open", false):
			continue            # hollow: things stand inside it
		solid.append(it)
	for i in solid.size():
		var a: Dictionary = solid[i]
		var ab: AABB = ctx.boxes.get(a.id, AABB())
		for j in range(i + 1, solid.size()):
			var b: Dictionary = solid[j]
			if int(a.get("layer", 0)) != int(b.get("layer", 0)):
				continue
			var tucks := [ItemTypes.get_type(a.type).tuck, ItemTypes.get_type(b.type).tuck]
			if "seat" in tucks and "table" in tucks:
				continue            # chairs and benches pushed in under a table
			var bb: AABB = ctx.boxes.get(b.id, AABB())
			var inter := ab.intersection(bb)
			if inter.size.x > 0.06 and inter.size.z > 0.06 and inter.size.y > 0.06:
				out.append(issue("warn", "%s和%s重叠" % [ItemTypes.get_type(a.type).name, ItemTypes.get_type(b.type).name], inter.get_center(), {k = "item", id = b.id}, int(b.get("layer", 0))))
	return out
