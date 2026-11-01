@tool
extends MapCheck
## What a zone needs to be played: a spawn point; a console to open the way on (all but the last
## campaign zone); an entry door (campaign zones after the first); an exit (the training deck).


func _init() -> void:
	id = "zone_basics"
	name = "区域要素"


func run(ctx: MapValidator) -> Array:
	var out := []
	var z := ctx.z
	var origin := ZoneDefs.cell_center(z, 0, Vector2i(8, 2)) if not (z.layers as Array).is_empty() else Vector3.ZERO
	if not z.has("spawn"):
		out.append(issue("err", "没有出生点", origin))
	var i := ZoneDefs.campaign.find(ctx.zi)
	if i >= 0 and i + 1 < ZoneDefs.campaign.size() and z.get("console") == null:
		out.append(issue("warn", "没有控制台：玩家打不开通往下一区的门", origin))
	if i > 0 and z.get("entry") == null:
		out.append(issue("warn", "没有区域入口门", origin))
	if ctx.zi == ZoneDefs.tutorial and z.get("exit") == null:
		out.append(issue("warn", "训练关没有出口", origin))
	return out
