@tool
class_name ItemTypes
extends RefCounted
## Registry of item types: every ItemType script under DIR, found by scanning the folder (works in
## exported builds too, where scripts are listed as *.remap / *.gdc).

const DIR := "res://scripts/map/items"

static var _types := {}
static var _order: Array[String] = []


static func all() -> Dictionary:
	if _types.is_empty():
		_scan(DIR)
		_order.sort_custom(func(a: String, b: String) -> bool:
			var ta: ItemType = _types[a]
			var tb: ItemType = _types[b]
			return ta.cat < tb.cat if ta.cat != tb.cat else ta.name < tb.name)
	return _types


## Type ids sorted by category, then name (palette order).
## Forget the scanned types (the next lookup scans again — used after scripts change on disk).
static func reset() -> void:
	_types.clear()
	_order.clear()


static func ids() -> Array[String]:
	all()
	return _order


static func get_type(id: String) -> ItemType:
	return all().get(id)


static func _scan(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(sub))
	var seen := {}
	for f in DirAccess.get_files_at(dir):
		var file := f.trim_suffix(".remap")
		if file.ends_with(".gdc"):
			file = file.trim_suffix(".gdc") + ".gd"
		if not file.ends_with(".gd") or seen.has(file):
			continue
		seen[file] = true
		var s: Script = load(dir.path_join(file))
		if s == null:
			continue
		var t: Object = s.new()
		if not t is ItemType or (t as ItemType).id == "":
			push_warning("not an item type: %s" % dir.path_join(file))
			continue
		var it := t as ItemType
		if _types.has(it.id):
			push_warning("duplicate item type id %s" % it.id)
		_types[it.id] = it
		_order.append(it.id)


## Item parameters merged over the type's defaults.
static func params_of(it: Dictionary) -> Dictionary:
	var t := get_type(it.get("type", ""))
	var p: Dictionary = t.params.duplicate(true) if t else {}
	p.merge(it.get("p", {}), true)
	return p


## Builds one item into b.k / b.dyn_root at its world transform. Each item seeds the builder's
## random generator from its own seed, so it looks the same however the zone was edited.
static func build(b: ShipBuilder, it: Dictionary, reseed := true) -> void:
	var t := get_type(it.get("type", ""))
	if t == null:
		push_warning("unknown item type %s" % it.get("type", ""))
		return
	if reseed:
		b.rng.seed = int(it.get("seed", 1))
	t.build(b, it.pos, float(it.get("yaw", 0.0)), params_of(it))


## Builds a type directly (exterior deck cargo and other code-placed things).
static func build_type(b: ShipBuilder, id: String, pos: Vector3, yaw := 0.0, p := {}) -> void:
	var t := get_type(id)
	if t == null:
		return
	var pp: Dictionary = t.params.duplicate(true)
	pp.merge(p, true)
	t.build(b, pos, yaw, pp)
