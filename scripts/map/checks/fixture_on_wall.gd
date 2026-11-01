@tool
extends MapCheck
## Doors, windows, the console and the zone entry must sit in a wall.


const NAMES := {console = "控制台", entry = "区域入口"}


func _init() -> void:
	id = "fixture_on_wall"
	name = "门窗不在墙上"


func run(ctx: MapValidator) -> Array:
	var out := []
	var list := []
	for d: Dictionary in ctx.z.get("doors", []):
		list.append(["door", d, "门"])
	for w: Dictionary in ctx.z.get("windows", []):
		list.append(["window", w, "窗"])
	for k in ["console", "entry"]:
		if ctx.z.get(k) is Dictionary:
			list.append([k, ctx.z[k], NAMES[k]])
	for e: Array in list:
		var o: Dictionary = e[1]
		var l := int(o.l)
		var c: Vector2i = o.cell
		var d2: Vector2i = o.dir
		var t := ctx.ch(l, c)
		var u := ctx.ch(l, c + d2)
		var kind := ctx.lay._edge_kind(l, c, t, c + d2, u) if ZoneDefs.walkable(t) else ""
		if not (kind in ["wall", "half", "outside"]):
			out.append(issue("err", "%s不在墙上" % e[2], ZoneDefs.cell_center(ctx.z, l, c) + Vector3(d2.x, 0, d2.y), {k = e[0], id = o.get("id", e[0])}, l))
	return out

