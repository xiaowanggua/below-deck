@tool
class_name DresserTypes
extends RefCounted
## Registry of dressers: every Dresser script under DIR.

const DIR := "res://scripts/map/dressers"

static var _types := {}


static func all() -> Dictionary:
	if _types.is_empty():
		var seen := {}
		for f in DirAccess.get_files_at(DIR):
			var file := f.trim_suffix(".remap")
			if file.ends_with(".gdc"):
				file = file.trim_suffix(".gdc") + ".gd"
			if not file.ends_with(".gd") or seen.has(file):
				continue
			seen[file] = true
			var s: Script = load(DIR.path_join(file))
			var t: Object = s.new() if s else null
			if t is Dresser and (t as Dresser).id != "":
				_types[(t as Dresser).id] = t
	return _types


## Forget the scanned types (the next lookup scans again).
static func reset() -> void:
	_types.clear()


static func get_type(id: String) -> Dresser:
	return all().get(id)
