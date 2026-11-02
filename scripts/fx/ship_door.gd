@tool
extends Node3D
## Hinged door leaf. The node sits on the hinge axis; the leaf extends along local +X.
## States: "closed", "open", "ajar" (unlatched — creaks back and forth with the roll), "locked".

@export var width := 0.8
@export var height := 1.95
@export var sill := 0.12
@export var state := "closed"
@export var open_angle := 100.0
@export var window := false
@export var auto_close := false          ## swings shut by itself a few seconds after being opened
@export var style := "watertight"       ## watertight (rounded, dogs) or plain
@export var leaf_material: StringName = &"wall_paint_clean"

var mats: MatLib
var angle := 0.0
var _open_t := 0.0
var target := 0.0
var _vel := 0.0
var _body: AnimatableBody3D
var _ajar_phase := 0.0
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(&"interactable")
	set_meta(&"initial_state", state)
	_build()
	match state:
		"open":
			angle = open_angle
		"ajar":
			angle = 18.0
	target = angle
	_apply()


func _build() -> void:
	if mats == null:
		mats = MatLib.new()
	var k := Kit.new(mats)
	var w := width - 0.02
	var h := height - sill - 0.02
	var t := 0.06
	var y0 := sill + 0.01
	if style == "plain":
		_plain_leaf(k, w, h, t, y0)
	else:
		_watertight_leaf(k, w, h, t, y0)
	var mi := MeshInstance3D.new()
	mi.mesh = k.build_mesh()
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.set_meta(&"surface", Kit.SURF_METAL)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, t + 0.04)
	cs.shape = bs
	cs.position = Vector3(w * 0.5, y0 + h * 0.5, -t * 0.5)
	_body.add_child(cs)
	_body.add_child(mi)
	add_child(_body)
	_audio = AudioStreamPlayer3D.new()
	_audio.position = Vector3(w * 0.5, 1.2, 0)
	_audio.unit_size = 4.0
	_audio.bus = &"SFX"
	add_child(_audio)


func _watertight_leaf(k: Kit, w: float, h: float, t: float, y0: float) -> void:
	# leaf slab with rounded corners matching the frame
	var outline := Kit.rounded_rect(w, h, 0.14, 3, Vector2(w * 0.5, y0 + h * 0.5))
	if window:
		k.extrude(leaf_material, outline, Vector3(0, 0, -t), Vector3.RIGHT, Vector3.UP, t)
	else:
		k.extrude(leaf_material, outline, Vector3(0, 0, -t), Vector3.RIGHT, Vector3.UP, t)
	# stiffeners on the swing side
	for yy: float in [0.45, 1.05, 1.6]:
		k.box(leaf_material, Vector3(w * 0.5, y0 + yy, 0.025), Vector3(w - 0.16, 0.06, 0.05), Basis.IDENTITY, false)
	# dog levers (clamps) around the edge, both faces
	for side: float in [1.0, -1.0]:
		var z: float = 0.0 if side > 0.0 else -t
		for yy: float in [0.35, h * 0.5, h - 0.3]:
			k.cyl(&"galv", Vector3(w - 0.06, y0 + yy, z), Vector3(w - 0.06, y0 + yy, z + side * 0.05), 0.022, 8)
			k.box(&"galv", Vector3(w - 0.13, y0 + yy, z + side * 0.06), Vector3(0.16, 0.03, 0.02), Basis(Vector3.BACK, 0.4), false)
		# central handle wheel / lever
		k.cyl(&"galv", Vector3(w * 0.72, y0 + 1.0, z), Vector3(w * 0.72, y0 + 1.0, z + side * 0.07), 0.025, 8)
		k.box(&"paint_black", Vector3(w * 0.72 - 0.06, y0 + 1.0, z + side * 0.08), Vector3(0.22, 0.04, 0.03), Basis.IDENTITY, false)
	# hinges
	for yy: float in [0.3, h - 0.3]:
		k.cyl(&"galv", Vector3(0.0, y0 + yy - 0.09, 0.03), Vector3(0.0, y0 + yy + 0.09, 0.03), 0.03, 8)


func _plain_leaf(k: Kit, w: float, h: float, t: float, y0: float) -> void:
	t = 0.045
	k.box(leaf_material, Vector3(w * 0.5, y0 + h * 0.5, -t * 0.5), Vector3(w, h, t), Basis.IDENTITY, false)
	# kick plate and a louvred vent low on the leaf
	for side: float in [1.0, -1.0]:
		var z: float = 0.003 if side > 0.0 else -t - 0.003
		k.box(&"stainless", Vector3(w * 0.5, y0 + 0.15, z), Vector3(w - 0.06, 0.25, 0.004), Basis.IDENTITY, false)
		for i in 5:
			k.box(&"paint_black", Vector3(w * 0.5, y0 + 0.4 + i * 0.05, z), Vector3(0.3, 0.012, 0.006), Basis.IDENTITY, false)
		# lever handle
		var hz: float = 0.0 if side > 0.0 else -t
		k.cyl(&"chrome", Vector3(w - 0.09, y0 + 1.0, hz), Vector3(w - 0.09, y0 + 1.0, hz + side * 0.05), 0.012, 8)
		k.box(&"chrome", Vector3(w - 0.17, y0 + 1.0, hz + side * 0.055), Vector3(0.14, 0.018, 0.018), Basis.IDENTITY, false)
		k.box(&"chrome", Vector3(w - 0.09, y0 + 1.0, hz + side * 0.003), Vector3(0.05, 0.16, 0.006), Basis.IDENTITY, false)
	for yy: float in [0.25, h - 0.25]:
		k.cyl(&"galv", Vector3(0.0, y0 + yy - 0.06, 0.01), Vector3(0.0, y0 + yy + 0.06, 0.01), 0.014, 6)


func reset_state() -> void:
	state = get_meta(&"initial_state", "closed")
	angle = open_angle if state == "open" else (18.0 if state == "ajar" else 0.0)
	target = angle
	_vel = 0.0
	_apply()


func interact() -> void:
	if state == "locked":
		_play("door_latch", 0.7)
		target = 2.5
		await get_tree().create_timer(0.12).timeout
		target = 0.0
		return
	if target > 5.0:
		target = 0.0
		state = "closed"
		_play("door_close")
	else:
		target = open_angle
		state = "open"
		_play("door_open")


func _play(snd: String, pitch := 1.0) -> void:
	var s := Sfx.get_stream(snd)
	if s:
		_audio.stream = s
		_audio.pitch_scale = pitch * randf_range(0.95, 1.05)
		_audio.play()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if auto_close and state == "open":
		_open_t += delta
		if _open_t > 3.0 and target > 5.0:
			target = 0.0
			state = "closed"
			_open_t = 0.0
	elif state != "open":
		_open_t = 0.0
	if state == "ajar":
		# an unlatched door wanders with the roll of the ship
		_ajar_phase += delta
		target = clampf(14.0 + rad_to_deg(ShipMotion.roll) * 6.0, 2.0, 45.0)
	var stiffness := 18.0 if state != "ajar" else 2.0
	_vel += ((target - angle) * stiffness - _vel * (6.0 if state != "ajar" else 2.2)) * delta
	angle += _vel * delta
	if state != "ajar" and absf(target - angle) < 0.05 and absf(_vel) < 0.05:
		angle = target
		_vel = 0.0
	_apply()


func _apply() -> void:
	if _body:
		_body.rotation = Vector3(0, -deg_to_rad(angle), 0)
