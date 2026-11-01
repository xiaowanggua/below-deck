extends Node
## Logs every slow frame during the first seconds after launch (startup stutter hunting).
## godot --path . -- --qa=res://tools/startup_probe.gd [--probe_secs=25]

var _t0 := 0
var _last := 0
var _secs := 25.0
var _slow: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--probe_secs="):
			_secs = float(a.trim_prefix("--probe_secs="))
	_t0 = Time.get_ticks_msec()
	_last = Time.get_ticks_usec()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var t := (Time.get_ticks_msec() - _t0) / 1000.0
	if ms > 40.0:
		var st: String = str(Game.director.get(&"state")) if Game.director else "-"
		_slow.append("%6.2fs  %6.0f ms  state=%s zones=%s" % [t, ms, st, str((get_tree().current_scene.get_node_or_null("Ship") as Node).get(&"zones").keys()) if get_tree().current_scene and get_tree().current_scene.get_node_or_null("Ship") else "-"])
	if t > 6.0 and not has_meta(&"started") and get_tree().current_scene and get_tree().current_scene.has_method(&"_on_menu_chosen") and get_tree().current_scene.get(&"_menu_on"):
		set_meta(&"started", true)
		_slow.append("%6.2fs  -- pressed start --" % t)
		get_tree().current_scene.call(&"_on_menu_chosen", false)
	if t > _secs:
		for s in _slow:
			print(s)
		print("slow frames: %d, total %.1fs" % [_slow.size(), t])
		get_tree().quit()
