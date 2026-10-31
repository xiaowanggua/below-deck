extends Node3D
## Grille over a duct mouth, hinged at the top, swinging into the duct. Local +Z points into the
## room. The parasite opens it on its way in or out; it falls shut behind with a clank.

const W := ShipLayout.DUCT_W
const H := ShipLayout.DUCT_H

var mats: MatLib
var angle := 0.0
var target := 0.0
var _hold := 0.0
var _vel := 0.0
var _pivot: Node3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(&"vent")
	if mats == null:
		mats = MatLib.new()
	var k := Kit.new(mats)
	k.push_tint(Color(0.6, 0.6, 0.58))
	# louvred grille hanging from its hinge
	var w := W - 0.04
	var h := H - 0.03
	for s: float in [-1.0, 1.0]:
		k.box(&"galv", Vector3(s * (w * 0.5 - 0.015), -h * 0.5, 0), Vector3(0.03, h, 0.025), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, -0.015, 0), Vector3(w, 0.03, 0.025), Basis.IDENTITY, false)
	k.box(&"galv", Vector3(0, -h + 0.015, 0), Vector3(w, 0.03, 0.025), Basis.IDENTITY, false)
	for i in 7:
		k.box(&"galv", Vector3(0, -0.08 - i * 0.07, 0), Vector3(w - 0.04, 0.012, 0.05), Basis(Vector3.RIGHT, 0.7), false)
	k.pop_tint()
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, H, 0)
	add_child(_pivot)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.05)
	cs.shape = bs
	cs.position = Vector3(0, -h * 0.5, 0)
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = k.build_mesh()
	body.add_child(mi)
	_pivot.add_child(body)
	# frame around the mouth on the wall face
	var fk := Kit.new(mats)
	for s: float in [-1.0, 1.0]:
		fk.box(&"paint_grey", Vector3(s * (W * 0.5 + 0.03), H * 0.5, -0.01), Vector3(0.06, H + 0.06, 0.03), Basis.IDENTITY, false)
	fk.box(&"paint_grey", Vector3(0, H + 0.03, -0.01), Vector3(W + 0.12, 0.06, 0.03), Basis.IDENTITY, false)
	var fm := MeshInstance3D.new()
	fm.mesh = fk.build_mesh()
	add_child(fm)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 3.0
	_audio.position = Vector3(0, 0.3, 0)
	add_child(_audio)


func net() -> String:
	return get_meta(&"net", "")


## Floor point just outside the mouth, in the room.
func outside_point() -> Vector3:
	return global_position + global_basis.z * 0.5


## Floor point inside the duct.
func inside_point() -> Vector3:
	return global_position - global_basis.z * 0.75


func interact() -> void:
	open(1.2)


func open(seconds: float) -> void:
	if target < 1.0:
		var s := Sfx.get_stream("vent_hatch")
		if s:
			_audio.stream = s
			_audio.pitch_scale = randf_range(0.9, 1.1)
			_audio.play()
	target = 80.0
	_hold = seconds


func _physics_process(delta: float) -> void:
	_hold -= delta
	if _hold <= 0.0 and target > 0.0:
		target = 0.0
	_vel += ((target - angle) * 60.0 - _vel * 9.0) * delta
	angle += _vel * delta
	if target == 0.0 and angle < 0.0:
		if _vel < -40.0:
			Sfx.play_at("hit_metal", global_position, -14.0, 1.6, 3.0)
		angle = 0.0
		_vel = -_vel * 0.25
	_pivot.rotation = Vector3(deg_to_rad(angle), 0, 0)
