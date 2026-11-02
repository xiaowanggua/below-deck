@tool
extends MapCheck
## The console's links must point at doors that exist, and every exit door needs a console to open it.


func _init() -> void:
	id = "console_links"
	name = "控制台联动"


func run(ctx: MapValidator) -> Array:
	var out := []
	var con: Variant = ctx.z.get("console")
	var ids := {}
	for d: Dictionary in ctx.z.get("doors", []):
		ids[String(d.get("id", ""))] = d
	var targets := ZoneDefs.console_targets(ctx.z)
	if con is Dictionary:
		var at := ZoneDefs.cell_center(ctx.z, int(con.l), con.cell)
		for t: String in targets:
			if t != "next_entry" and not ids.has(t):
				out.append(issue("err", "控制台要打开的门 %s 不存在了" % t, at, {k = "console", id = "console"}, int(con.l)))
		if targets.is_empty():
			out.append(issue("warn", "控制台什么都不打开", at, {k = "console", id = "console"}, int(con.l)))
	for d: Dictionary in ctx.z.get("doors", []):
		var locked: bool = d.get("kind", "") == "exit" or d.get("state", "") == "locked"
		if locked and not (con is Dictionary and targets.has(String(d.get("id", "")))):
			var p := ZoneDefs.cell_center(ctx.z, int(d.l), d.cell) + Vector3((d.dir as Vector2i).x, 0, (d.dir as Vector2i).y) * ZoneDefs.S * 0.5
			out.append(issue("warn", "%s %s 是锁着的，但没有控制台打开它" % ["出口门" if d.get("kind", "") == "exit" else "门", d.get("id", "")], p, {k = "door", id = d.get("id", "")}, int(d.l)))
	return out
