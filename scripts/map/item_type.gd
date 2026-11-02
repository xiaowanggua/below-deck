@tool
class_name ItemType
extends RefCounted
## One kind of placeable map item. Every script under res://scripts/map/items/ (sub-folders too)
## extends this, sets its fields in _init() and implements build(); ItemTypes finds it by `id`.
## Adding a new item = adding one file there.
##
## An item instance in a zone file is {id, type, layer, pos, yaw, seed, p, parent?, anchor?}.
## build() receives the world position, yaw in degrees and the parameters merged over `params`.
## Local frame: +X width, +Y up, +Z the front (towards the room for wall items), origin on the floor.

var id := ""
var name := ""
var cat := "其他"
var mount := "floor"          ## floor, wall, ceiling, surface: how the editor snaps it
var params := {}              ## defaults, and the full set of keys a map file may set
## Editor fields: [key, label, min, max, step] numbers, [key, label, [options]] choices,
## [key, label] booleans, [key, label, "color"] colours.
var ui := []
var box := []                 ## local size [x, y, z] as numbers or parameter names
var center := false           ## origin at the middle of the box (wall plates, clocks)
var hang := 0.0               ## hangs this far below its origin (ceiling items)
var handles := []             ## [param, axis] pairs exposed as drag handles; axis x, y or z
var tuck := ""                ## "seat" slides under a "table" without counting as an overlap


func build(_b: ShipBuilder, _pos: Vector3, _yaw: float, _p: Dictionary) -> void:
	pass


## Local bounds, used for selection, snapping, handles and overlap checks. An empty AABB means
## "measure the built mesh instead".
func local_box(p: Dictionary) -> AABB:
	if box.size() != 3:
		return AABB()
	var s := Vector3(_num(box[0], p), _num(box[1], p), _num(box[2], p))
	var y0 := 0.0
	if center:
		y0 = -s.y * 0.5
	elif hang > 0.0:
		y0 = -s.y
	return AABB(Vector3(-s.x * 0.5, y0, -s.z * 0.5), s)


## Sets the parameter behind the `axis` handle from a dragged length. False when there is none.
func set_from_handle(p: Dictionary, axis: String, length: float) -> bool:
	for h: Array in handles:
		if h[1] == axis:
			p[h[0]] = clamp_param(h[0], length)
			return true
	return false


func handle_length(p: Dictionary, axis: String) -> float:
	var bb := local_box(p)
	match axis:
		"x": return bb.size.x
		"y": return bb.size.y
	return bb.size.z


func clamp_param(key: String, v: float) -> Variant:
	for f: Array in ui:
		if f[0] == key and f.size() >= 5:
			var out := clampf(v, float(f[2]), float(f[3]))
			if typeof(params.get(key)) == TYPE_INT:
				return int(round(out))
			return snappedf(out, float(f[4]))
	return v


static func _num(v: Variant, p: Dictionary) -> float:
	if v is String:
		return float(p.get(v, 0.5))
	return float(v)


## Adds the interactive part of an interactive item (E to work it; host only): see ItemInteract.
## kind: switch, alarm, keypad, intercom, valve, fire, winch, hoist. box / box_center are local
## (metres, +Z towards the room) and decide what the player's ray can hit.
static func interact(b: ShipBuilder, pos: Vector3, yaw: float, kind: String, box: Vector3, box_center: Vector3, opts := {}) -> void:
	if b == null or b.dyn_root == null:
		return
	var n := ItemInteract.new()
	n.name = "Interact_%s_%d" % [kind, b.dyn_root.get_child_count()]
	n.kind = kind
	n.mats = b.mats
	n.box = box
	n.box_center = box_center
	n.position = pos
	n.rotation.y = deg_to_rad(yaw)
	if opts.has("on"):
		n.on = bool(opts.on)
	if opts.has("led_at"):
		n.led_at = opts.led_at
	b.dyn_root.add_child(n)


## Registers a gameplay marker at a world point: an Area3D in the group `tag` (and
## "item_marker") with a box shape, for systems added later (switches, alarms, climbing, noise).
## It has no collision layer, so it never affects movement or picking.
static func marker(b: ShipBuilder, pos: Vector3, tag: String, size := Vector3(0.4, 0.4, 0.4)) -> void:
	if b == null or b.dyn_root == null:
		return
	var a := Area3D.new()
	a.name = "Marker_%s" % tag
	a.add_to_group(StringName(tag))
	a.add_to_group(&"item_marker")
	a.set_meta(&"tag", tag)
	a.position = pos
	a.collision_layer = 0
	a.collision_mask = 0
	a.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	a.add_child(cs)
	b.dyn_root.add_child(a)


## Colour from a map-file value: [r, g, b(, a)], "#rrggbb" or a Color.
static func col(v: Variant) -> Color:
	if v is Color:
		return v
	if v is Array:
		var a: Array = v
		return Color(a[0], a[1], a[2], a[3] if a.size() > 3 else 1.0)
	if v is String:
		return Color.html(v)
	return Color.WHITE


static func vec(v: Variant) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and (v as Array).size() >= 3:
		return Vector3(v[0], v[1], v[2])
	return Vector3.ZERO
