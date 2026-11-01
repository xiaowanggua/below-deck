@tool
extends MapCheck
## Crew stand on a floor and every patrol point is reachable floor.


func _init() -> void:
	id = "crew_placement"
	name = "船员位置"


func run(ctx: MapValidator) -> Array:
	var out := []
	for c: Dictionary in ctx.z.get("crew", []):
		var l := int(c.l)
		var p := ZoneDefs.cell_center(ctx.z, l, c.c) + Vector3(c.off.x, 0, c.off.y)
		var cell := ctx.cell_of(p)
		var t := ctx.ch(l, cell)
		var ref := {k = "crew", id = c.get("id", "")}
		if not ZoneDefs.walkable(t) or t == "O":
			out.append(issue("err", "船员站在%s" % ("挑空上" if t == "O" else "墙里"), p, ref, l))
		for i in (c.get("patrol", []) as Array).size():
			var q: Variant = c.patrol[i]
			var ql := int(q.z) if q is Vector3i else int(c.get("patrol_layer", l))
			var qc := Vector2i(q.x, q.y)
			if ql >= (ctx.z.layers as Array).size():
				continue
			var qt := ctx.ch(ql, qc)
			var on_chunk := qc.y >= 0 and qc.y < (ctx.z.layers[ql].map as Array).size()
			if on_chunk and (not ZoneDefs.walkable(qt) or qt == "O"):
				out.append(issue("err", "巡逻点 %d 不在地板上" % (i + 1), ZoneDefs.cell_center(ctx.z, ql, qc), ref, ql))
	return out
