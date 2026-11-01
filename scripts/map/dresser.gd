@tool
class_name Dresser
extends RefCounted
## A one-off dressing pass over a zone's spaces (corridor services, walkway lamps...). Every script
## under res://scripts/map/dressers/ extends this; the editor lists them as tools. Running one
## emits ordinary items through the Furnisher, which the designer can then edit or delete.

var id := ""
var name := ""
var hint := ""


## lay: the zone's ShipLayout after prepare(). only: grid cells ([layer, Vector2i]) to restrict the
## pass to, empty for the whole zone.
func dress(_lay: ShipLayout, _f: Furnisher, _only: Array = []) -> void:
	pass


static func _wanted(only: Array, l: int, c: Vector2i) -> bool:
	if only.is_empty():
		return true
	for e: Array in only:
		if int(e[0]) == l and e[1] == c:
			return true
	return false
