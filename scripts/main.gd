extends Node3D
## Scene glue: hands the ship and the player to the Director, drives the film grade (fade,
## damage edge, the parasite's low-to-the-floor lens, the veil of a stolen body), global toggles.

@onready var ship: ShipBuilder = $Ship
@onready var player: CharacterBody3D = $Player
@onready var director: Director = $Director
@onready var post: ColorRect = $PostFX/Grade
@onready var env: Environment = $WorldEnvironment.environment

var _fade := 1.0
var _letterbox := 0.0
var _letterbox_on := false
var _monster := 1.0
var _veil := 0.0
var _low := 0.0
var _menu: Control
var _menu_on := false
var _pause: Control
var _last_blood := 0.0
var _blood_seed := 0.0


func _ready() -> void:
	Game.quality_changed.connect(_on_quality)
	_on_quality(Game.quality)
	director.state_changed.connect(func(s: String) -> void:
		if s == "play":
			_fade = maxf(_fade, 0.6))
	if Game.menu:
		_show_menu()
	else:
		director.start(ship, player)
	for l in find_children("*", "Light3D", true, false):
		l.add_to_group(&"_all_lights")


## Title screen over a live shot of the hold (built now, reused by the game).
func _show_menu() -> void:
	_menu_on = true
	$HUDLayer.visible = false
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ship.begin()
	ship.build_exterior()
	ship.set_meta(&"begun", true)
	await ship.build_zone(0)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_menu = preload("res://scripts/ui/menu.gd").new()
	_menu.set(&"cover", Game.cover_path != "")
	layer.add_child(_menu)
	_menu.call(&"stage", player, self)
	_menu.connect(&"chosen", _on_menu_chosen)
	if Game.cover_path != "":
		get_window().size = Vector2i(1920, 1080)
		for i in 240:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(Game.cover_path)
		print("cover: ", Game.cover_path)
		get_tree().quit()


func _on_menu_chosen(skip_tutorial: bool) -> void:
	Game.tutorial = not skip_tutorial
	await get_tree().create_timer(0.45).timeout
	_menu.call(&"clear_stage")
	_menu.get_parent().queue_free()
	_menu_on = false
	_fade = 1.0
	$HUDLayer.visible = true
	player.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	director.start(ship, player)


func _toggle_pause() -> void:
	if _pause:
		_close_pause()
		return
	var layer := CanvasLayer.new()
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_pause = preload("res://scripts/ui/pause_menu.gd").new()
	layer.add_child(_pause)
	_pause.connect(&"resume", _close_pause)
	_pause.connect(&"restart", func() -> void:
		_close_pause()
		director.restart_checkpoint())
	_pause.connect(&"to_title", func() -> void:
		get_tree().paused = false
		Engine.time_scale = 1.0
		get_tree().reload_current_scene())
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_pause() -> void:
	if _pause:
		_pause.get_parent().queue_free()
		_pause = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if not _menu_on and director.state in ["play", "fail"]:
			_toggle_pause()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"letterbox"):
		_letterbox_on = not _letterbox_on


func _process(delta: float) -> void:
	var loading := director.state == "loading" and not _menu_on
	_fade = move_toward(_fade, 1.0 if loading else 0.0, delta / 2.0)
	_letterbox = move_toward(_letterbox, 0.12 if _letterbox_on else 0.0, delta * 0.2)
	var form: String = player.get(&"form")
	_monster = move_toward(_monster, 1.0 if form == "monster" else 0.0, delta * 1.5)
	var veil := 0.0
	if form == "host":
		veil = 0.25 + (0.25 if player.call(&"host_flawed") else 0.0)
	if float(player.get(&"possess_t")) >= 0.4:
		veil = 0.8
	_veil = move_toward(_veil, veil, delta)
	var m := post.material as ShaderMaterial
	m.set_shader_parameter("fade", smoothstep(0.0, 1.0, _fade))
	m.set_shader_parameter("letterbox", _letterbox)
	m.set_shader_parameter("shake_blur", ShipMotion.shake * 0.6)
	m.set_shader_parameter("hurt", float(player.get(&"hurt")))
	m.set_shader_parameter("monster", _monster)
	m.set_shader_parameter("veil", _veil)
	_low = move_toward(_low, float(player.call(&"danger")), delta * 0.8)
	m.set_shader_parameter("low", _low)
	var bl: float = player.get(&"blood")
	if bl > _last_blood + 0.15:
		_blood_seed = randf() * 97.0
	_last_blood = bl
	m.set_shader_parameter("blood", bl)
	m.set_shader_parameter("blood_seed", _blood_seed)
	env.tonemap_exposure = lerpf(1.05, 1.32, _monster)


## F9 cycles: 2 = cinematic (everything), 1 = balanced, 0 = fast.
func _on_quality(level: int) -> void:
	env.sdfgi_enabled = level >= 1
	env.ssil_enabled = level >= 2
	env.ssr_enabled = level >= 1
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	var fade: float = [7.0, 10.0, 12.0][level]
	for l in get_tree().get_nodes_in_group(&"_all_lights"):
		(l as Light3D).distance_fade_shadow = fade
	get_viewport().positional_shadow_atlas_size = [2048, 4096, 4096][level]
