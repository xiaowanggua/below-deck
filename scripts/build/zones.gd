@tool
class_name ZoneDefs
extends RefCounted
## The ship's zones, loaded from the map files (maps/ship.json + maps/zones/<id>.json, written by
## the map editor). Zones share one ship-wide grid: one cell is S x S metres, columns 0..15 span the
## beam (-16..16 m), rows count aft from the bow end of the hold (z = Z0 + row * S).
##
## Grid characters on a layer:
##   '#' solid          'C' corridor        'X' open hall / stairwell (no doors to corridors)
##   'K' tall machinery / cargo space       '.' grating walkway (railing towards 'O')
##   'O' open to the layer below            'v' crawl duct (parasite only)
##   '@' duct mouth (grille onto its one walkable neighbour; `mouths` names it when ambiguous)
##   lowercase: a room, its type in `rooms` under "layer:letter"
## A layer's walls rise to the floor of the next layer; cells under 'O' are open to the top.
## Cells of a neighbouring zone are detected automatically, both sides then build half walls.

const S := 2.0
const X0 := -16.0
const Z0 := -100.0
const T := 0.24
const MAP_DIR := "res://maps"

static var map_dir := MAP_DIR         ## the editor's play-test points this at a scratch copy
static var campaign: Array[int] = []  ## zones played, in order
static var tutorial := -1             ## the training deck played before campaign[0], or -1
static var superstructure_row := 25   ## first row of the accommodation block (exterior walls above deck)
static var _zones: Array = []
static var _ids: Array[String] = []


static func ensure() -> void:
	if _zones.is_empty():
		load_all()


static func load_all(dir := "") -> void:
	if dir != "":
		map_dir = dir
	_zones.clear()
	_ids.clear()
	campaign.clear()
	var ship: Dictionary = MapIO.load_json(map_dir.path_join("ship.json"))
	if ship.is_empty():
		push_error("map: no ship.json in %s" % map_dir)
		return
	for id: String in ship.get("zones", []):
		var d: Dictionary = MapIO.load_json(map_dir.path_join("zones/%s.json" % id))
		if d.is_empty():
			push_error("map: zone %s missing" % id)
			d = {id = id, name = id, layers = []}
		_zones.append(MapIO.zone_from_json(d))
		_ids.append(id)
	for id: String in ship.get("campaign", []):
		if _ids.has(id):
			campaign.append(_ids.find(id))
	tutorial = _ids.find(ship.get("tutorial", ""))
	superstructure_row = int(ship.get("superstructure_row", 25))


static func count() -> int:
	ensure()
	return _zones.size()


static func zone(zi: int) -> Dictionary:
	ensure()
	return _zones[zi] if zi >= 0 and zi < _zones.size() else {}


static func id_of(zi: int) -> String:
	ensure()
	return _ids[zi] if zi >= 0 and zi < _ids.size() else ""


static func index_of(id: String) -> int:
	ensure()
	return _ids.find(id)


## Replaces a zone in memory (the editor previews unsaved edits this way).
static func set_zone(zi: int, z: Dictionary) -> void:
	ensure()
	if zi >= 0 and zi < _zones.size():
		_zones[zi] = z


static func is_playable(zi: int) -> bool:
	ensure()
	return campaign.has(zi)


## The zone played after zi: the tutorial leads into the first campaign zone; -1 after the last.
static func next_zone(zi: int) -> int:
	ensure()
	if zi == tutorial:
		return campaign[0] if not campaign.is_empty() else -1
	var i := campaign.find(zi)
	return campaign[i + 1] if i >= 0 and i + 1 < campaign.size() else -1


## The zone physically aft of zi along the ship (whose entry door is in zi's end wall), or -1.
static func next_physical(zi: int) -> int:
	ensure()
	if zi == tutorial or zi + 1 >= _zones.size() or zi + 1 == tutorial:
		return -1
	return zi + 1


## What a zone's console opens when it is unlocked: door ids of that zone, and "next_entry" for the
## next zone's entry bulkhead. A console without an `opens` list keeps the original behaviour:
## the next zone's entry plus every exit-kind door of its own zone.
static func console_targets(zone: Dictionary) -> Array:
	var c: Variant = zone.get("console")
	if c is Dictionary and (c as Dictionary).has("opens"):
		return ((c as Dictionary).opens as Array).duplicate()
	var out := ["next_entry"]
	for d: Dictionary in zone.get("doors", []):
		if d.get("kind", "") == "exit":
			out.append(String(d.get("id", "")))
	return out


static func cell_center(zone: Dictionary, layer: int, c: Vector2i) -> Vector3:
	var y: float = (zone.layers[layer] as Dictionary).y
	return Vector3(X0 + (c.x + 0.5) * S, y, Z0 + (int(zone.row0) + c.y + 0.5) * S)


## The character at ship-wide grid cell (gx, gz) on the floor at height y in zone `zi`, '#' outside.
static func char_at(zi: int, y: float, gx: int, gz: int) -> String:
	var z := zone(zi)
	for ly: Dictionary in z.get("layers", []):
		if not is_equal_approx(float(ly.y), y):
			continue
		var j: int = gz - int(z.row0)
		var m: Array = ly.map
		if j < 0 or j >= m.size() or gx < 0 or gx >= (m[j] as String).length():
			return "#"
		return (m[j] as String)[gx]
	return "#"


static func walkable(t: String) -> bool:
	return t != "#" and t != "v" and t != "@" and t != ""


## True when another played zone has walkable space in this ship cell at floor height y.
static func foreign(zi: int, y: float, gx: int, gz: int) -> bool:
	for oz in campaign:
		if oz == zi:
			continue
		if walkable(char_at(oz, y, gx, gz)):
			return true
	return false
