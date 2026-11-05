extends Node
## Builds the exterior and every zone (with nav bake) and prints timings and layout warnings.
## godot --headless --path . res://tools/build_test.tscn

## Light must stay on its own side of the walls (see LightGuard). A light's shadow bias erodes its
## occluders by that many metres; the deckhead is only CEIL thick, so a bias bigger than this makes the
## lamps of the next room show along the wall top. Soft (PCSS) and dual-paraboloid shadows leak too.
const MAX_SHADOW_BIAS := 0.02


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
	var loose: Array = []
	var soft: Array = []          # PCSS (light_size) reads past thin walls
	var paraboloid: Array = []    # dual-paraboloid omni shadows leak at wall corners
	var through: Array = []       # no shadow, yet the range reaches the space behind a wall
	var uncaged: Array = []       # a cage lamp without its cage shadow looks wrong next to one with it
	for zi: int in sb.zones:
		var g := LightGuard.new(zi)
		for n in (sb.zones[zi].root as Node).find_children("*", "Light3D", true, false):
			var l: Light3D = n
			var tag := "z%d %s %s" % [zi, l.get_parent().name, l.global_position.snapped(Vector3.ONE * 0.1)]
			if l.shadow_enabled and l.shadow_bias > MAX_SHADOW_BIAS:
				loose.append("%s %.3f" % [tag, l.shadow_bias])
			if l.light_size > 0.0:
				soft.append(tag)
			if l is OmniLight3D and l.shadow_enabled and (l as OmniLight3D).omni_shadow_mode == OmniLight3D.SHADOW_DUAL_PARABOLOID:
				paraboloid.append(tag)
			if l.has_meta(&"cage") and not l.shadow_enabled:
				uncaged.append(tag)
			if not l.shadow_enabled and l.light_energy > 0.0 and g.reach_into_other(l, LightGuard.range_of(l)) < LightGuard.range_of(l) - 0.01:
				through.append(tag)
	print("lights over shadow bias %.3f: %d %s" % [MAX_SHADOW_BIAS, loose.size(), loose.slice(0, 6)])
	print("lights with soft (PCSS) shadows: %d %s" % [soft.size(), soft.slice(0, 6)])
	print("omni lights with dual-paraboloid shadows: %d %s" % [paraboloid.size(), paraboloid.slice(0, 6)])
	print("lights shining through walls: %d %s" % [through.size(), through.slice(0, 6)])
	print("cage lamps without a shadow: %d %s" % [uncaged.size(), uncaged.slice(0, 6)])
	var bad := loose.size() + soft.size() + paraboloid.size() + through.size() + uncaged.size()
	get_tree().quit(1 if bad > 0 else 0)
