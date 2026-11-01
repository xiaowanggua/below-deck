class_name MapDoc
extends RefCounted
## The map being edited: ship settings and every zone (the same dictionaries ZoneDefs builds from),
## which zone is open, unsaved changes, and undo / redo.
##
## Edits follow begin(label) -> change the zone dictionary -> commit(what). `what` tells the
## preview what to rebuild: {structure = true} for grid, doors, windows, stairs and fixtures,
## {items = [ids]} / {items_all = true}, {crew = true}, {meta = true}.

signal changed(what: Dictionary)
signal zone_switched(zi: int)
signal saved(zi: int)

const MAX_UNDO := 200

var dir := ZoneDefs.MAP_DIR
var ship := {}
var zones: Array = []
var ids: Array[String] = []
var zi := 0
var dirty := {}                 ## zone index -> true
var undo_stack: Array = []      ## {label, zi, before, after, time}
var redo_stack: Array = []
var _saved := {}                ## zone index -> hash of the zone as last loaded / saved
var _pending := {}
var _pending_label := ""
var _seq := 0


func load_all() -> void:
	ZoneDefs.load_all(dir)
	ship = MapIO.load_json(dir.path_join("ship.json"))
	zones = ZoneDefs._zones
	ids = ZoneDefs._ids
	dirty.clear()
	_saved.clear()
	for i in zones.size():
		_saved[i] = str(zones[i]).hash()
	undo_stack.clear()
	redo_stack.clear()
	zi = clampi(zi, 0, maxi(zones.size() - 1, 0))


func zone() -> Dictionary:
	return zones[zi] if zi < zones.size() else {}


func switch_to(i: int) -> void:
	if i < 0 or i >= zones.size() or i == zi:
		return
	zi = i
	zone_switched.emit(zi)


# ------------------------------------------------------------------ edits

func begin(label: String) -> void:
	_pending = zone().duplicate(true)
	_pending_label = label


func is_editing() -> bool:
	return not _pending.is_empty()


## Ends an edit started with begin(); a no-op edit leaves no history entry.
func commit(what := {}) -> void:
	if _pending.is_empty():
		return
	var after := zone().duplicate(true)
	if str(after) != str(_pending):
		undo_stack.append({label = _pending_label, zi = zi, before = _pending, after = after, time = Time.get_time_string_from_system().substr(0, 5)})
		if undo_stack.size() > MAX_UNDO:
			undo_stack.pop_front()
		redo_stack.clear()
		_mark(zi)
	_pending = {}
	changed.emit(what)


## Drops an edit in progress and puts the zone back as it was.
func cancel() -> void:
	if _pending.is_empty():
		return
	_replace(zi, _pending)
	_pending = {}
	changed.emit({all = true})


## One-shot edit: fn() changes the zone, everything in between is one history step.
func edit(label: String, what: Dictionary, fn: Callable) -> void:
	begin(label)
	fn.call()
	commit(what)


func undo() -> void:
	if undo_stack.is_empty():
		return
	var e: Dictionary = undo_stack.pop_back()
	if e.zi != zi:
		switch_to(e.zi)
	_replace(e.zi, (e.before as Dictionary).duplicate(true))
	redo_stack.append(e)
	_mark(e.zi)
	changed.emit({all = true})


func redo() -> void:
	if redo_stack.is_empty():
		return
	var e: Dictionary = redo_stack.pop_back()
	if e.zi != zi:
		switch_to(e.zi)
	_replace(e.zi, (e.after as Dictionary).duplicate(true))
	undo_stack.append(e)
	_mark(e.zi)
	changed.emit({all = true})


## Unsaved when the zone differs from the file (undoing back to it clears the mark).
func _mark(i: int) -> void:
	if str(zones[i]).hash() == _saved.get(i, -1):
		dirty.erase(i)
	else:
		dirty[i] = true


func _replace(i: int, z: Dictionary) -> void:
	zones[i] = z
	ZoneDefs.set_zone(i, z)


# ------------------------------------------------------------------ files

func save(i := -1) -> Error:
	if i < 0:
		i = zi
	var err := MapIO.save_json(dir.path_join("zones/%s.json" % ids[i]), MapIO.zone_to_json(zones[i]))
	if err == OK:
		dirty.erase(i)
		_saved[i] = str(zones[i]).hash()
		saved.emit(i)
	return err


func save_all() -> Error:
	var err := OK
	for i in dirty.keys():
		var e := save(i)
		if e != OK:
			err = e
	var e2 := save_ship()
	return err if err != OK else e2


func save_ship() -> Error:
	ship.zones = ids
	return MapIO.save_json(dir.path_join("ship.json"), ship)


## A copy of every zone (with unsaved edits) under `to`, for play-testing.
func export_to(to: String) -> void:
	MapIO.save_json(to.path_join("ship.json"), ship)
	for i in zones.size():
		MapIO.save_json(to.path_join("zones/%s.json" % ids[i]), MapIO.zone_to_json(zones[i]))


# ------------------------------------------------------------------ lookups

## A fresh id for a new object of `prefix` (i item, c crew, d door, w window, s stairs).
func new_id(prefix: String) -> String:
	var used := {}
	var z := zone()
	for key in ["items", "crew", "doors", "windows", "stairs"]:
		for o: Dictionary in z.get(key, []):
			used[o.get("id", "")] = true
	while true:
		_seq += 1
		var id := "%s%d" % [prefix, (z.get("items", []) as Array).size() + _seq]
		if not used.has(id):
			return id
	return ""


func find_item(id: String) -> Dictionary:
	for it: Dictionary in zone().get("items", []):
		if it.id == id:
			return it
	return {}


func list_for(kind: String) -> Array:
	match kind:
		"item": return zone().get("items", [])
		"crew": return zone().get("crew", [])
		"door": return zone().get("doors", [])
		"window": return zone().get("windows", [])
		"stairs": return zone().get("stairs", [])
	return []


## The dictionary behind a selection ref ({k, id}); empty when it no longer exists.
func get_obj(ref: Dictionary) -> Dictionary:
	match ref.k:
		"item", "crew", "door", "window", "stairs":
			for o: Dictionary in list_for(ref.k):
				if o.get("id", "") == ref.id:
					return o
		"console", "entry", "spawn", "exit":
			var v: Variant = zone().get(ref.k)
			return v if v is Dictionary else {}
		"room":
			return (zone().get("rooms", {}) as Dictionary).get(ref.id, {})
	return {}


func remove_obj(ref: Dictionary) -> void:
	match ref.k:
		"item", "crew", "door", "window", "stairs":
			var arr := list_for(ref.k)
			for i in arr.size():
				if (arr[i] as Dictionary).get("id", "") == ref.id:
					arr.remove_at(i)
					return
		"console", "entry", "exit":
			zone()[ref.k] = null
