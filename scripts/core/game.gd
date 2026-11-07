extends Node
## Global setup: input map, mouse capture, quality, screenshot tooling.
##
## Automated captures (used for look-dev):
##   godot --path . -- --shots="name:x,y,z,yaw,pitch;name2:..." [--settle=120] [--out=/tmp/shots]

signal quality_changed(level: int)

var quality := 2                       ## 0 fast, 1 balanced, 2 cinematic (phones start at 0)
var player: Node3D
var director: Node
var all_zones := false                 ## debug: build every zone at start
var tutorial := true                   ## start on the training deck (--notutorial skips it)
var menu := true                       ## title screen first (off for tests and shots)
var cover_path := ""                   ## --cover=out.png: render the title art without items
var mobile := false                    ## a phone/tablet build: touch controls and the fast preset
var touch := false                     ## on-screen controls (phones; --touch forces them on desktop)
var shot_eye := -1.0                   ## debug: camera height override for screenshots
var quality_set := false               ## --quality=N was given (wins over the phone default)
var show_fps := false                  ## --fps / F3: frame counter in the corner
var start_zone := ""                   ## --zone=<id>: start in this zone (the map editor's play-test)
var start_at := Vector4.INF            ## --at=x,y,z,yaw: and here instead of its spawn point
var editor_mode := false               ## the map editor is running: leave the mouse alone
var free_mouse := false                ## --qa runs / --freemouse: never capture the mouse (tests while you work)
var _shots: Array = []
var _shot_dir := "user://screenshots"
var _settle := 150


func _enter_tree() -> void:
	_setup_input()
	mobile = OS.has_feature("mobile")
	touch = mobile
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_parse_args()
	ZoneDefs.ensure()
	if not editor_mode:
		_preload()
	if mobile:
		# a phone gets the fast preset and half the physics ticks; the pause menu can raise the
		# quality again if the device can take more
		if not quality_set:
			quality = 0
		Engine.physics_ticks_per_second = 60
	if OS.get_cmdline_user_args().has("--mapeditor"):
		editor_mode = true
		get_tree().change_scene_to_file.call_deferred("res://scenes/map_editor.tscn")
	elif not _shots.is_empty():
		_run_shots.call_deferred()
	elif not free_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _setup_input() -> void:
	var keys := {
		&"move_forward": [KEY_W, KEY_UP], &"move_back": [KEY_S, KEY_DOWN],
		&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
		&"sprint": [KEY_SHIFT], &"cancel": [KEY_Q], &"restart": [KEY_R],
		&"interact": [KEY_E], &"toggle_hud": [KEY_H],
		&"fullscreen": [KEY_F11], &"screenshot": [KEY_F12], &"quality": [KEY_F9],
		&"letterbox": [KEY_L], &"dash": [KEY_SPACE], &"detach": [KEY_X],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for pair: Array in [[&"primary", MOUSE_BUTTON_LEFT], [&"charge", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _shots.is_empty() and not editor_mode and not free_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"fullscreen"):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif event.is_action_pressed(&"screenshot"):
		save_screenshot("shot_%d" % Time.get_ticks_msec())
	elif event.is_action_pressed(&"quality"):
		set_quality((quality + 1) % 3)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		show_fps = not show_fps


## Starts loading textures and models on worker threads at launch, so building the first zone
## finds them ready instead of decoding them one by one on the main thread.
func _preload() -> void:
	var paths: Array[String] = []
	for dir in DirAccess.get_directories_at("res://assets/textures"):
		for f in DirAccess.get_files_at("res://assets/textures/" + dir):
			if f.ends_with(".import"):
				paths.append("res://assets/textures/%s/%s" % [dir, f.trim_suffix(".import")])
	for d2 in ["res://assets/models", "res://assets/characters"]:
		for f2 in DirAccess.get_files_at(d2):
			if f2.ends_with(".glb.import"):
				paths.append(d2.path_join(f2.trim_suffix(".import")))
	for p in paths:
		ResourceLoader.load_threaded_request(p, "", true)
	ItemTypes.all()


func set_quality(level: int) -> void:
	quality = level
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.72, 0.8, 0.9][level]
	quality_changed.emit(level)


func save_screenshot(file_name: String) -> String:
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var img := get_viewport().get_texture().get_image()
	var path := _shot_dir.path_join(file_name + ".png")
	img.save_png(path)
	print("screenshot: ", ProjectSettings.globalize_path(path))
	return path


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots=") and not OS.get_cmdline_user_args().has("--tutorial"):
			tutorial = false
		if a.begins_with("--shots=") or a.begins_with("--qa=") or a in ["--playtest", "--allzones", "--perf", "--nomenu"]:
			menu = false
		if a.begins_with("--qa=") or a == "--freemouse":
			free_mouse = true
		if a.begins_with("--cover="):
			cover_path = a.trim_prefix("--cover=")
		if a.begins_with("--shots="):
			for spec in a.trim_prefix("--shots=").split(";", false):
				var parts := spec.split(":")
				var v := parts[1].split(",")
				_shots.append({name = parts[0], pos = Vector3(float(v[0]), float(v[1]), float(v[2])),
					yaw = float(v[3]), pitch = float(v[4]) if v.size() > 4 else 0.0})
		elif a.begins_with("--out="):
			_shot_dir = a.trim_prefix("--out=")
		elif a.begins_with("--settle="):
			_settle = int(a.trim_prefix("--settle="))
		elif a == "--allzones":
			all_zones = true
			tutorial = false
		elif a == "--notutorial":
			tutorial = false
		elif a == "--keepmenu":
			menu = true
		elif a.begins_with("--maps="):
			ZoneDefs.load_all(a.trim_prefix("--maps="))
		elif a.begins_with("--zone="):
			start_zone = a.trim_prefix("--zone=")
			tutorial = false
			menu = false
		elif a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			if v.size() >= 4:
				start_at = Vector4(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
		elif a == "--fps":
			show_fps = true
		elif a == "--touch":
			touch = true
		elif a == "--mobile":
			# desktop QA for the phone path: fast preset, 60 Hz, touch controls
			mobile = true
			touch = true
		elif a.begins_with("--quality="):
			quality = clampi(int(a.trim_prefix("--quality=")), 0, 2)
			quality_set = true
		elif a.begins_with("--shoteye="):
			shot_eye = float(a.trim_prefix("--shoteye="))
		elif a == "--perf":
			var pt: Node = load("res://tools/perf_test.gd").new()
			add_child.call_deferred(pt)
		elif a.begins_with("--qa="):
			var qa: Node = load(a.trim_prefix("--qa=")).new()
			add_child.call_deferred(qa)
		elif a == "--playtest":
			tutorial = false
			var pt2: Node = load("res://tools/play_test.gd").new()
			add_child.call_deferred(pt2)


func _run_shots() -> void:
	var tree := get_tree()
	for i in 10:
		await tree.process_frame
	while director == null or director.get(&"state") == "loading":
		await tree.process_frame
	for s in _shots:
		if player and player.has_method(&"teleport"):
			player.teleport(s.pos, s.yaw, s.pitch)
		for i in _settle:
			await tree.process_frame
		save_screenshot(s.name)
	print("fps: ", Engine.get_frames_per_second())
	tree.quit()
