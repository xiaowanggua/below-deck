@tool
class_name RoomTypes
extends RefCounted
## Registry of room types: every RoomType script under DIR.

const DIR := "res://scripts/map/rooms"
const FALLBACK := "store"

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
			if t is RoomType and (t as RoomType).id != "":
				_types[(t as RoomType).id] = t
	return _types


## Forget the scanned types (the next lookup scans again).
static func reset() -> void:
	_types.clear()


static func get_type(id: String) -> RoomType:
	var t: RoomType = all().get(id)
	return t if t else all().get(FALLBACK)


static func ids() -> Array:
	var out := all().keys()
	out.sort_custom(func(a: String, b: String) -> bool: return (_types[a] as RoomType).name < (_types[b] as RoomType).name)
	return out
