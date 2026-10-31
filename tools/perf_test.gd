extends Node
## Measures frame time with individual features disabled. Run: godot --path . -- --perf

const VIEWS := [
	["spine", Vector3(0.0, 0.05, 12.6), 0.0],
	["hall", Vector3(2.4, 0.05, 2.4), 45.0],
	["ring", Vector3(-6.0, 0.05, 13.5), 0.0],
]


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var env: Environment = get_tree().current_scene.get_node("WorldEnvironment").environment
	var lights := get_tree().current_scene.find_children("*", "Light3D", true, false)
	var counts := {}
	for l in lights:
		if (l as Light3D).shadow_enabled:
			var key: String = l.get_class()
			counts[key] = counts.get(key, 0) + 1
	print("shadowed lights by type: ", counts, " total lights: ", lights.size())
	for v: Array in VIEWS:
		Game.player.call(&"teleport", v[1], v[2], 0.0)
		var line := "%-9s" % v[0]
		for test in ["all", "no_sdfgi", "no_fog", "no_ssr", "no_ssil", "no_ssao", "no_shadows", "no_glow"]:
			env.sdfgi_enabled = test != "no_sdfgi"
			env.volumetric_fog_enabled = test != "no_fog"
			env.ssr_enabled = test != "no_ssr"
			env.ssil_enabled = test != "no_ssil"
			env.ssao_enabled = test != "no_ssao"
			env.glow_enabled = test != "no_glow"
			for l in lights:
				if l.has_meta(&"perf_shadow") == false:
					l.set_meta(&"perf_shadow", (l as Light3D).shadow_enabled)
				(l as Light3D).shadow_enabled = l.get_meta(&"perf_shadow") and test != "no_shadows"
			for i in 40:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			var frames := 90
			for i in frames:
				await get_tree().process_frame
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
			line += "  %s=%.1fms" % [test, ms]
		print(line)
	var info := "draw calls=%d  objects=%d  prims=%d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
	print(info)
	get_tree().quit()
