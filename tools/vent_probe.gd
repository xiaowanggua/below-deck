extends Node
## Builds every zone and sweeps a box through each duct mouth from the room side into the duct,
## listing whatever is in the way (items, stairs, doors, structure).
## godot --headless --path . res://tools/vent_probe.tscn

func _ready() -> void:
	ZoneDefs.ensure()
	var sb := ShipBuilder.new()
	sb.build_in_editor = false
	add_child(sb)
	sb.begin()
	for zi in ZoneDefs.count():
		await sb.build_zone(zi)
	for i in 5:
		await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	var vents := {}
	for v in get_tree().get_nodes_in_group(&"vent"):
		for b in v.find_children("*", "CollisionObject3D", true, false):
			vents[(b as CollisionObject3D).get_rid()] = true
	var bad := 0
	var total := 0
	for zi in ZoneDefs.count():
		var lay := ShipLayout.new(null, zi, ZoneDefs.zone(zi))
		lay.prepare()
		for mo: Dictionary in lay.mouths:
			total += 1
			var n: Vector3 = mo.n
			var p: Vector3 = mo.pos + Vector3(0, 0.3, 0)
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.5, 0.36, 0.5) if absf(n.z) > 0.5 else Vector3(0.5, 0.36, 0.5)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.collision_mask = 1
			q.exclude = vents.keys()
			var hits := []
			# from 1.0 m out in the room to 0.5 m inside the duct
			for k in 16:
				var t := -1.0 + k * 0.1
				q.transform = Transform3D(Basis.IDENTITY, p - n * t)
				for h: Dictionary in space.intersect_shape(q, 4):
					var col: Object = h.collider
					var nm := (col as Node).get_path() if col is Node else str(col)
					var s := "%s @%.1f" % [str(nm).get_slice("/", 4) + "/" + str(nm).get_file(), -t]
					if not hits.has(str(nm)):
						hits.append(str(nm))
						hits.append(s)
			if not hits.is_empty():
				bad += 1
				var desc := []
				for i in range(1, hits.size(), 2):
					desc.append(hits[i])
				print("%s L%d cell %s dir %s pos %s: %s" % [ZoneDefs.id_of(zi), mo.l, mo.c, mo.dir, mo.pos, ", ".join(desc)])
	print("vent probe: %d of %d mouths obstructed" % [bad, total])
	get_tree().quit()
