@tool
class_name RoomType
extends RefCounted
## One kind of room. Every script under res://scripts/map/rooms/ extends this and RoomTypes finds it
## by `id`; adding a room type = adding one file there.
##
## The fields are the room's defaults (finishes, footsteps, how its door is left, portholes);
## furnish() lays out its furniture once, for the editor's "auto-furnish" button and the map
## converter. What it emits becomes ordinary items the designer can then move or delete.

var id := ""
var name := ""
var color := Color(0.4, 0.42, 0.44)    ## editor swatch
var floor: StringName = &"floor_paint"
var wall: StringName = &"wall_paint"
var surface: StringName = Kit.SURF_METAL
var door := "closed"                   ## state of its door: open, closed, ajar
var leaf: StringName = &"wall_paint_clean"
var portholes := true                  ## gets a porthole when it touches the hull above the main deck


func furnish(_rb: RoomBox, _f: Furnisher) -> void:
	pass
