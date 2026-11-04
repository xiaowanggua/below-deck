extends Node3D
## Zone control console. Only human hands work it: a host holds the interact key for OPERATE_TIME
## to release the next bulkhead. The screens show a slowly scrolling lock pattern, then open.

const OPERATE_TIME := 2.0

var zone := 0
var mats: MatLib
var unlocked := false
var progress := 0.0
var _screen_mat: ShaderMaterial
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(&"console")
	var body := StaticBody3D.new()
	for spec: Array in [[Vector3(1.5, 0.98, 0.64), Vector3(0, 0.49, 0.01)], [Vector3(1.36, 0.56, 0.24), Vector3(0, 1.44, -0.22)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[0]
		cs.shape = bs
		cs.position = spec[1]
		body.add_child(cs)
	body.collision_layer = 1
	add_child(body)
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = preload("res://shaders/console_screen.gdshader")
	for i in 2:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.56, 0.38)
		mi.mesh = qm
		mi.material_override = _screen_mat
		mi.position = Vector3(-0.34 + i * 0.68, 1.466, -0.18)
		mi.rotation = Vector3(0.12, 0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = ShipBuilder.LIGHT_COL
	l.light_energy = 0.35
	l.omni_range = 2.2
	l.position = Vector3(0, 1.42, 0.35)
	add_child(l)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	_audio.position = Vector3(0, 1.2, 0)
	add_child(_audio)


## Called every frame while a host holds interact on it. Returns true when the job is done.
func operate(delta: float) -> bool:
	if unlocked:
		return true
	var before := progress
	progress = minf(progress + delta / OPERATE_TIME, 1.0)
	if int(before * 6.0) != int(progress * 6.0):
		_beep(1.0 + progress * 0.5)
	_screen_mat.set_shader_parameter("progress", progress)
	if progress >= 1.0:
		unlocked = true
		_beep(1.8)
		_screen_mat.set_shader_parameter("unlocked", 1.0)
		if Game.director:
			Game.director.call(&"console_unlocked", zone)
		return true
	return false


func cancel() -> void:
	if not unlocked:
		progress = 0.0
		_screen_mat.set_shader_parameter("progress", 0.0)


func reset() -> void:
	unlocked = false
	progress = 0.0
	_screen_mat.set_shader_parameter("progress", 0.0)
	_screen_mat.set_shader_parameter("unlocked", 0.0)


func _beep(pitch: float) -> void:
	var s := Sfx.get_stream("console_beep")
	if s:
		_audio.stream = s
		_audio.pitch_scale = pitch
		_audio.play()
