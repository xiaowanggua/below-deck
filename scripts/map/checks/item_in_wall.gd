@tool
extends MapCheck
## Floor-standing items must not reach into solid cells, ducts or the open well.

const SKIP_CATS := ["贴花", "灯光", "管线", "特效"]


func _init() -> void:
	id = "item_in_wall"
	name = "物件伸进墙体"


func run(ctx: MapValidator) -> Array:
	var out := []
	for it: Dictionary in ctx.z.get("items", []):
		var t := ItemTypes.get_type(it.get("type", ""))
		if t == null or t.mount in ["wall", "ceiling"] or t.cat in SKIP_CATS:
			continue
		var wb: AABB = ctx.boxes.get(it.id, AABB())
		if wb.size == Vector3.ZERO:
			continue
		var l := int(it.get("layer", 0))
		var sh := 0.13
		var c0 := ctx.cell_of(Vector3(wb.position.x + sh, 0, wb.position.z + sh))
		var c1 := ctx.cell_of(Vector3(wb.end.x - sh, 0, wb.end.z - sh))
		var worst := 0.0
		var what := ""
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				var c := Vector2i(x, y)
				var ch := ctx.ch(l, c)
				if ZoneDefs.walkable(ch) and ch != "O":
					continue
				var cr := ctx.cell_rect(c)
				var ox := minf(wb.end.x, cr.end.x) - maxf(wb.position.x, cr.position.x)
				var oz := minf(wb.end.z, cr.end.y) - maxf(wb.position.z, cr.position.y)
				var cc := cr.get_center()
				var ctr := wb.get_center()
				var hw := maxf(wb.size.x * 0.5, 0.01)
				var hd := maxf(wb.size.z * 0.5, 0.01)
				var depth := oz if absf(cc.y - ctr.z) / hd > absf(cc.x - ctr.x) / hw else ox
				if depth > worst:
					worst = depth
					what = "挑空" if ch == "O" else ("管道" if ch == "v" or ch == "@" else "墙体")
		if worst > 0.03:
			out.append(issue("err", "%s伸进%s %.2f m" % [t.name, what, worst], it.pos, {k = "item", id = it.id}, l))
	return out
