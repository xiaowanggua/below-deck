@tool
extends MapCheck
## Keep the floor in front of every duct mouth clear: the parasite crawls in and out there, and a
## grille hidden behind furniture is a way out the player can't find. Furniture covering the grille
## itself is an error (a table only warns: there is room to crawl under it); anything else within a
## metre in front of it is a warning.

const SKIP_CATS := ["贴花", "灯光", "特效"]   # pipes and beams count: a frame in front of a grille blocks it
const REACH := 0.9          ## how far in front of the grille must stay free
const TIGHT := 0.4          ## closer than this the grille is covered


func _init() -> void:
	id = "item_blocks_duct"
	name = "物件挡住管道口"


func run(ctx: MapValidator) -> Array:
	var out := []
	var w := ShipLayout.DUCT_W * 0.5 + 0.05
	var h := ShipLayout.DUCT_H + 0.05
	var face := ZoneDefs.T * 0.5
	for mo: Dictionary in ctx.lay.mouths:
		var l := int(mo.l)
		var n: Vector3 = mo.n
		var side := Vector3(absf(n.z), 0, absf(n.x))
		var wall: Vector3 = (mo.pos as Vector3) + n * face
		var near := AABB(wall - side * w, Vector3.ZERO).merge(AABB(wall + side * w + n * TIGHT + Vector3(0, h, 0), Vector3.ZERO))
		var far := AABB(wall - side * w, Vector3.ZERO).merge(AABB(wall + side * w + n * REACH + Vector3(0, h, 0), Vector3.ZERO))
		for it: Dictionary in ctx.z.get("items", []):
			if int(it.get("layer", 0)) != l:
				continue
			var t := ItemTypes.get_type(it.get("type", ""))
			if t == null or t.mount == "ceiling" or t.cat in SKIP_CATS:
				continue
			var wb: AABB = ctx.boxes.get(it.id, AABB())
			if wb.size.y < 0.08:
				continue            # mats and rugs
			var cover := wb.intersection(near)
			if cover.size.x > 0.02 and cover.size.z > 0.02 and cover.size.y > 0.02 and t.tuck != "table":
				out.append(issue("err", "%s挡住了管道口" % t.name, it.pos, {k = "item", id = it.id}, l))
			elif wb.intersects(far):
				out.append(issue("warn", "%s离管道口太近（1 m 内）" % t.name, it.pos, {k = "item", id = it.id}, l))
	return out
