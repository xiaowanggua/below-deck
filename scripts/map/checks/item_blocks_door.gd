@tool
extends MapCheck
## Nothing standing on the floor within a metre either side of a door (flat mats are fine).


func _init() -> void:
	id = "item_blocks_door"
	name = "物件挡门"


func run(ctx: MapValidator) -> Array:
	var out := []
	var S := ZoneDefs.S
	for d: Dictionary in ctx.z.get("doors", []):
		var l := int(d.l)
		var dir: Vector2i = d.dir
		var mid := ZoneDefs.cell_center(ctx.z, l, d.cell) + Vector3(dir.x, 0, dir.y) * S * 0.5
		var w := float(d.get("w", 1.0)) * 0.5 + 0.1
		var clear := AABB(mid - Vector3(w if dir.y != 0 else 1.0, 0, 1.0 if dir.y != 0 else w), Vector3((w if dir.y != 0 else 1.0) * 2.0, 2.0, (1.0 if dir.y != 0 else w) * 2.0))
		for it: Dictionary in ctx.z.get("items", []):
			if int(it.get("layer", 0)) != l:
				continue
			var t := ItemTypes.get_type(it.get("type", ""))
			if t == null or t.mount in ["wall", "ceiling"] or t.cat in ["贴花", "灯光", "管线", "特效"]:
				continue
			var wb: AABB = ctx.boxes.get(it.id, AABB())
			if wb.position.y > mid.y + 0.5 or wb.size.y < 0.08:
				continue            # overhead, or flat enough to walk over (mats, rugs)
			if wb.intersects(clear):
				out.append(issue("warn", "%s挡住了门" % t.name, it.pos, {k = "item", id = it.id}, l))
	return out
