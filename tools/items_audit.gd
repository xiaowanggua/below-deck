extends Node
## Checks every item type: metadata (id, name, category, mount, box), and builds all of them into a
## throwaway zone, failing on any script error while building. Also checks that interactive items
## created their ItemInteract node. godot --headless --path . res://tools/items_audit.tscn

const MOUNTS := ["floor", "wall", "ceiling", "surface", "free"]


func _ready() -> void:
	ZoneDefs.ensure()
	var log := AgentLogger.new()
	OS.add_logger(log)
	var bad := 0
	var ids := ItemTypes.ids()
	var cats := {}
	for id: String in ids:
		var t := ItemTypes.get_type(id)
		if t.name.strip_edges() == "" or t.cat.strip_edges() == "":
			print("FAIL meta %s: empty name/category" % id)
			bad += 1
		if not t.mount in MOUNTS:
			print("FAIL meta %s: mount '%s'" % [id, t.mount])
			bad += 1
		if not t.box.is_empty() and t.box.size() != 3:
			print("FAIL meta %s: box needs 3 numbers or param names" % id)
			bad += 1
		cats[t.cat] = int(cats.get(t.cat, 0)) + 1
	# build them all on one deck and watch for script errors
	var mark := log.mark()
	var b := ShipBuilder.new()
	b.async_build = false
	add_child(b)
	b.begin()
	var root := Node3D.new()
	root.name = "Audit"
	add_child(root)
	b._set_roots(root)
	b.k.aabb(&"plates_dark", Vector3(-40, -0.2, -40), Vector3(40, 0, 40), true)
	var n_int := 0
	for i in ids.size():
		var id: String = ids[i]
		var t := ItemTypes.get_type(id)
		var x := (i % 10 - 4.5) * 3.0
		var z := (floori(float(i) / 10) - 5.0) * 3.0
		var y := 2.7 if t.mount == "ceiling" else (0.9 if t.mount == "surface" else 0.0)
		ItemTypes.build_type(b, id, Vector3(x, y, z))
		if t.cat == "交互":
			n_int += 1
	b.k.flush("AuditItems")
	var errs := log.errors_since(mark)
	OS.remove_logger(log)
	for e: Dictionary in errs:
		print("FAIL build ", e.text)
	bad += errs.size()
	var n_nodes := get_tree().get_nodes_in_group(&"item_interact").size()
	if n_nodes < n_int:
		print("FAIL interactive nodes: %d for %d 交互 items" % [n_nodes, n_int])
		bad += 1
	# the working part really toggles
	var marks := get_tree().get_nodes_in_group(&"item_interact")
	if not marks.is_empty():
		var n: ItemInteract = marks[0]
		var before := n.on
		n.interact()
		if n.on == before:
			print("FAIL interact: %s did not change state" % n.kind)
			bad += 1
	var cat_list := []
	for c in cats:
		cat_list.append("%s %d" % [c, cats[c]])
	print("items audit: %d types (%s), %d interactive, failures: %d" % [ids.size(), ", ".join(cat_list), n_int, bad])
	get_tree().quit(1 if bad > 0 else 0)
