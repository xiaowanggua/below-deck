@tool
class_name MapValidator
extends RefCounted
## Runs every MapCheck over a zone. The context gives the checks a prepared ShipLayout (rooms,
## doors, mouths, stairs), the zone dictionary and world boxes of the items.

const DIR := "res://scripts/map/checks"

static var _checks: Array = []

var z: Dictionary
var zi := 0
var lay: ShipLayout
var boxes := {}           ## item id -> world AABB (from the editor, else from the type's bounds)


## Forget the loaded checks (the next run loads them again).
static func reset() -> void:
	_checks.clear()


static func checks() -> Array:
	if _checks.is_empty():
		var seen := {}
		for f in DirAccess.get_files_at(DIR):
			var file := f.trim_suffix(".remap")
			if file.ends_with(".gdc"):
				file = file.trim_suffix(".gdc") + ".gd"
			if not file.ends_with(".gd") or seen.has(file):
				continue
			seen[file] = true
			var s: Script = load(DIR.path_join(file))
			var c: Object = s.new() if s else null
			if c is MapCheck:
				_checks.append(c)
	return _checks


## zone_index / zone: what to check; lay: a prepared layout (one is made when null);
## boxes: item id -> world AABB when the caller knows them.
func run(zone_index: int, zone: Dictionary, layout: ShipLayout = null, item_boxes := {}) -> Array:
	zi = zone_index
	z = zone
	lay = layout
	if lay == null:
		lay = ShipLayout.new(null, zi, z)
		lay.prepare()
	boxes = item_boxes
	if boxes.is_empty():
		for it: Dictionary in z.get("items", []):
			boxes[it.id] = box_of(it)
	var out := []
	for c: MapCheck in checks():
		out.append_array(c.run(self))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sev == "err" and b.sev != "err")
	return out


static func box_of(it: Dictionary) -> AABB:
	var t := ItemTypes.get_type(it.get("type", ""))
	if t == null:
		return AABB(it.pos, Vector3.ZERO)
	var bb := t.local_box(ItemTypes.params_of(it))
	if bb.size == Vector3.ZERO:
		bb = AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.5, 0.5))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(it.get("yaw", 0.0)))), it.pos) * bb


func ch(l: int, c: Vector2i) -> String:
	return lay.ch(l, c)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - ZoneDefs.X0) / ZoneDefs.S), floori((p.z - ZoneDefs.Z0) / ZoneDefs.S) - int(z.row0))


func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(ZoneDefs.X0 + c.x * ZoneDefs.S, ZoneDefs.Z0 + (int(z.row0) + c.y) * ZoneDefs.S, ZoneDefs.S, ZoneDefs.S)
