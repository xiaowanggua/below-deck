@tool
extends MapCheck
## A duct mouth needs exactly one floor cell to open onto (or a direction in `mouths`).


func _init() -> void:
	id = "duct_mouth"
	name = "管道口"


func run(ctx: MapValidator) -> Array:
	var out := []
	for l in (ctx.z.layers as Array).size():
		var m: Array = ctx.z.layers[l].map
		for j in m.size():
			for i in (m[j] as String).length():
				var c := Vector2i(i, j)
				if ctx.ch(l, c) == "@" and ctx.lay._mouth_dir(l, c) == Vector2i.ZERO:
					out.append(issue("warn", "管道口打不开：四周要正好有一格地板", ZoneDefs.cell_center(ctx.z, l, c), {k = "cell", id = "%d,%d,%d" % [l, i, j]}, l))
	return out
