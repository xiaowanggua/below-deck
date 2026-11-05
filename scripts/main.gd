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
var _touch_layer: CanvasLayer
var _touch: Control
var _booting := false             ## the first zone is still being built behind the black screen
var _last_blood := 0.0
var _blood_seed := 0.0


func _ready() -> void:
	if Game.editor_mode:
		return
	Game.quality_changed.connect(_on_quality)
	_on_quality(Game.quality)
	director.state_changed.connect(func(s: String) -> void:
		if s == "play":
			_fade = maxf(_fade, 0.6)
			_collect_lights())
	director.zone_entered.connect(func(_z: int) -> void: _collect_lights())
	if Game.menu:
		_show_menu()
	else:
		director.start(ship, player)
	if Game.touch:
		_make_touch()


## Title screen over a live shot of the hold (built now, reused by the game).
func _show_menu() -> void:
	_menu_on = true
	$HUDLayer.visible = false
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ship.begin()
	ship.build_exterior()
	ship.set_meta(&"begun", true)
	# build over several frames behind the black screen so the window never freezes, then let the
	# renderer compile its pipelines on a few hidden frames before fading in
	_booting = true
	ship.async_build = Game.cover_path == ""
	await ship.build_zone(ZoneDefs.campaign[0])
	ship.async_build = false
	await _warm_up()
	_booting = false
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


## Renders a few frames while the screen is still black: the first sight of every material
## compiles its shaders, and that is where the start-up hitches came from.
func _warm_up() -> void:
	for i in 24:
		await get_tree().process_frame


## On-screen controls: a phone gets a floating stick, one context button and two small keys
## over the same game.
func _make_touch() -> void:
	get_tree().quit_on_go_back = false          # back opens the pause menu instead of quitting
	_touch_layer = CanvasLayer.new()
	_touch_layer.layer = 9
	add_child(_touch_layer)
	_touch = preload("res://scripts/ui/touch_controls.gd").new()
	_touch.set(&"main", self)
	_touch.set(&"mouse_drive", not OS.has_feature("mobile"))
	_touch_layer.add_child(_touch)
	_touch_layer.visible = not _menu_on


func _on_menu_chosen(skip_tutorial: bool) -> void:
	Game.tutorial = not skip_tutorial
	await get_tree().create_timer(0.45).timeout
	_menu.call(&"clear_stage")
	_menu.get_parent().queue_free()
	_menu_on = false
	if _touch_layer:
		_touch_layer.visible = true
	_fade = 1.0
	$HUDLayer.visible = true
	player.set_physics_process(true)
	if not Game.free_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	director.start(ship, player)


func toggle_pause() -> void:
	if _pause:
		_close_pause()
		return
	if _touch:
		_touch.call(&"release_all")
	if _touch_layer:
		_touch_layer.visible = false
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
	if not Game.free_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _touch_layer and not _menu_on:
		_touch_layer.visible = true


## Android's back button: pause instead of quitting, and back out of the pause menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _pause:
			_close_pause()
		elif _menu_on:
			get_tree().quit()
		elif director and director.state in ["play", "fail"]:
			toggle_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if not _menu_on and director.state in ["play", "fail"]:
			toggle_pause()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"letterbox"):
		_letterbox_on = not _letterbox_on


func _process(delta: float) -> void:
	var loading := (director.state == "loading" and not _menu_on) or _booting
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
	env.tonemap_exposure = lerpf(1.24, 1.5, _monster)   # the fog no longer lifts the shadows, the exposure does a little


## F9 (or the pause menu) cycles: 2 = cinematic, 1 = balanced, 0 = fast. Every level keeps the
## soft look — TAA, SSAO and the volumetric fog stay on; what changes is the indirect light
## (SDFGI -> SSIL -> plain ambient, raised to make up for it) and the render scale. Screen-space
## reflections stay off: the ship is matte painted steel, and mirror-like floors looked wrong.
func _on_quality(level: int) -> void:
	var vp := get_viewport()
	env.sdfgi_enabled = level >= 2
	env.ssil_enabled = level >= 1
	env.ssr_enabled = false
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	env.ambient_light_energy = [1.15, 0.8, 0.5][level]
	vp.use_taa = true
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = [0.72, 0.8, 0.9][level]
	vp.positional_shadow_atlas_size = [2048, 4096, 4096][level]
	_collect_lights()


## Every light built so far follows the current shadow distance, and only the strongest ones keep
## their shadow map on the lower presets (each shadowed omni is six render passes, and the ship has
## ~160 lights). Zones stream in, so this runs again whenever one is entered.
func _collect_lights() -> void:
	var fade: float = [7.0, 10.0, 12.0][Game.quality]
	var budget: int = [12, 24, 999][Game.quality]
	var lights := find_children("*", "Light3D", true, false)
	# rank by energy: the ceiling spots and door lamps are what you actually see lit
	var ranked := lights.duplicate()
	ranked.sort_custom(func(a: Node, b: Node) -> bool:
		return (a as Light3D).light_energy > (b as Light3D).light_energy)
	var rank := {}
	for i in ranked.size():
		rank[ranked[i]] = i
	var guards := {}
	for l in lights:
		var li := l as Light3D
		li.add_to_group(&"_all_lights")
		li.distance_fade_shadow = fade
		if not li.has_meta(&"base_shadow"):
			li.set_meta(&"base_shadow", li.shadow_enabled)
		var keep := li is DirectionalLight3D or int(rank.get(li, 999)) < budget
		var zi := _zone_of(li)
		if zi >= 0 and li.has_meta(&"guard_range"):
			# a ship light: when the budget takes its shadow away it must not start shining through
			# the walls, so the guard shortens it instead
			if not guards.has(zi):
				guards[zi] = LightGuard.new(zi)
			(guards[zi] as LightGuard).guard(li, keep and bool(li.get_meta(&"base_shadow")))
		else:
			li.shadow_enabled = bool(li.get_meta(&"base_shadow")) and keep


## Index of the ship zone a node was built in (under Ship/Zone_N), -1 for anything else.
func _zone_of(n: Node) -> int:
	var p := n.get_parent()
	while p:
		if p.get_parent() == ship and String(p.name).begins_with("Zone_"):
			return int(String(p.name).trim_prefix("Zone_"))
		p = p.get_parent()
	return -1
