extends Node
## Builds the exterior and every zone (with nav bake) and prints timings and layout warnings.
## godot --headless --path . res://tools/build_test.tscn
func _ready() -> void:
	ZoneDefs.ensure()
	var sb := ShipBuilder.new()
	sb.build_in_editor = false
	add_child(sb)
	sb.begin()
	var t0 := Time.get_ticks_msec()
	sb.build_exterior()
	print("exterior %d ms" % (Time.get_ticks_msec() - t0))
	for zi in ZoneDefs.campaign:
		await sb.build_zone(zi)
	var t1 := Time.get_ticks_msec()
	while true:
		var ok := true
		for zi in ZoneDefs.campaign:
			ok = ok and sb.zone_ready(zi)
		if ok or Time.get_ticks_msec() - t1 > 60000:
			break
		await get_tree().process_frame
	print("nav baked in %d ms" % (Time.get_ticks_msec() - t1))
	for zi in ZoneDefs.campaign:
		var nm: NavigationMesh = (sb.zones[zi].nav as NavigationRegion3D).navigation_mesh
		print("zone %d nav polys %d" % [zi, nm.get_polygon_count() if nm else -1])
	var nodes := sb.find_children("*", "", true, false).size()
	print("total nodes ", nodes, " tris ", sb.k.tri_count)
	get_tree().quit()
