@tool
extends MapCheck
## Stairs start on a floor and arrive on a floor of the deck above.


func _init() -> void:
	id = "stairs_landing"
	name = "楼梯落点"


func run(ctx: MapValidator) -> Array:
	var out := []
	for s: Dictionary in ctx.z.get("stairs", []):
		var l := int(s.l)
		var c: Vector2i = s.cell
		var d: Vector2i = s.dir
		var at := ZoneDefs.cell_center(ctx.z, l, c)
		var ref := {k = "stairs", id = s.get("id", "")}
		if l + 1 >= (ctx.z.layers as Array).size():
			out.append(issue("err", "楼梯在最上层，没有可去的上一层", at, ref, l))
			continue
		var bottom := ctx.ch(l, c)
		if not ZoneDefs.walkable(bottom) or bottom == "O":
			out.append(issue("err", "楼梯起点不在地板上", at, ref, l))
		var top := c + d * int(s.get("len", 3))
		var t := ctx.ch(l + 1, top)
		if not ZoneDefs.walkable(t) or t == "O":
			out.append(issue("err", "楼梯顶端落在%s" % ("挑空" if t == "O" else "墙里"), ZoneDefs.cell_center(ctx.z, l + 1, top), ref, l))
	return out
