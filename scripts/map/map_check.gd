@tool
class_name MapCheck
extends RefCounted
## One rule a zone should keep. Every script under res://scripts/map/checks/ extends this and is run
## by MapValidator (the editor's issue list, and tools/map_check.tscn on the command line). run() returns issues:
## {sev = "err" | "warn", msg, at: Vector3 (world point), ref: {k, id} (what to select), layer}.

var id := ""
var name := ""


func run(_ctx: MapValidator) -> Array:
	return []


static func issue(sev: String, msg: String, at: Vector3, ref := {}, layer := 0) -> Dictionary:
	return {sev = sev, msg = msg, at = at, ref = ref, layer = layer}
