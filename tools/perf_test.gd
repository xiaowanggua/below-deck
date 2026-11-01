extends Node
## Measures frame time with individual features disabled. Run: godot --path . -- --perf
## Configurations are interleaved and repeated so a drifting clock (thermal, background load)
## does not make the last test look slow.

const VIEW := Vector3(0.0, -8.95, -75.0)
const VIEW_YAW := 180.0
const WARM := 45
const FRAMES := 120

const CONFIGS := ["all", "no_shadows", "no_fog", "no_taa", "no_ssao", "no_glow", "no_lights"]


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var env: Environment = get_tree().current_scene.get_node("WorldEnvironment").environment
	var vp := get_viewport()
	var lights := get_tree().current_scene.find_children("*", "Light3D", true, false)
	var shadowed := 0
	for l in lights:
		if (l as Light3D).shadow_enabled:
			shadowed += 1
	print("lights=%d shadowed=%d  view=%s" % [lights.size(), shadowed, VIEW])
	Game.player.call(&"teleport", VIEW, VIEW_YAW, 0.0)
	var best := {}
	for pass_i in 3:
		for test: String in CONFIGS:
			_apply(env, vp, lights, test)
			for i in WARM:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for i in FRAMES:
				await get_tree().process_frame
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
			if not best.has(test) or ms < best[test]:
				best[test] = ms
	_apply(env, vp, lights, "all")
	var line := ""
	for test: String in CONFIGS:
		line += "%s=%.1fms  " % [test, best[test]]
	print(line)
	print("draw calls=%d  objects=%d  prims=%d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()


func _apply(env: Environment, vp: Viewport, lights: Array, test: String) -> void:
	env.sdfgi_enabled = Game.quality >= 2 and test != "no_sdfgi"
	env.volumetric_fog_enabled = test != "no_fog"
	env.ssao_enabled = test != "no_ssao"
	env.glow_enabled = test != "no_glow"
	vp.use_taa = test != "no_taa"
	for l in lights:
		var li := l as Light3D
		if not li.has_meta(&"perf_shadow"):
			li.set_meta(&"perf_shadow", li.shadow_enabled)
		li.shadow_enabled = bool(li.get_meta(&"perf_shadow")) and test != "no_shadows"
		li.visible = test != "no_lights"
