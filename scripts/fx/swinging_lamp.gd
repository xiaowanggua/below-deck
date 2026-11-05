@tool
extends Node3D
## Lamp (or bare hook chain) hanging from a pivot. A 2D spherical pendulum driven by the ship's
## changing gravity direction and roll acceleration — shadows sweep across the room.

@export var length := 1.0
@export var style := "shade"            ## shade, cage, hook, bulb
@export var light_color := Color(1.0, 0.8, 0.55)
@export var energy := 2.2
@export var light_range := 8.0
@export var shadow := true
@export var flicker := ""
@export var damping := 0.35
var payload: Node3D

var mats: MatLib
var _arm: Node3D
var _ang := Vector2.ZERO               ## x: rotation about X (fore/aft swing), y: about Z (athwartships)
var _vel := Vector2.ZERO
var _light: Light3D


func _ready() -> void:
	if mats == null:
		mats = MatLib.new()
	_arm = Node3D.new()
	add_child(_arm)
	var k := Kit.new(mats)
	# ceiling plate
	k.cyl(&"paint_grey", Vector3(0, 0.0, 0), Vector3(0, -0.03, 0), 0.06, 10)
	var plate := MeshInstance3D.new()
	plate.mesh = k.build_mesh()
	add_child(plate)
	# chain: alternating links approximated by thin flattened tori
	var links := int(length / 0.055)
	for i in links:
		var y := -0.04 - i * 0.055
		var axis := Vector3.RIGHT if i % 2 == 0 else Vector3.FORWARD
		k.torus(&"galv", Vector3(0, y, 0), axis, 0.022, 0.0055, 10, 4)
	var end_y := -0.04 - links * 0.055
	match style:
		"shade":
			k.cone(&"paint_green", Vector3(0, end_y, 0), Vector3(0, end_y - 0.2, 0), 0.04, 0.26, 18, false)
			k.cone(&"paint_grey", Vector3(0, end_y - 0.2, 0), Vector3(0, end_y - 0.19, 0), 0.26, 0.04, 18, false)
			k.cyl(&"galv", Vector3(0, end_y + 0.01, 0), Vector3(0, end_y - 0.06, 0), 0.045, 10)
		"cage":
			k.cyl(&"paint_grey", Vector3(0, end_y, 0), Vector3(0, end_y - 0.08, 0), 0.08, 12)
			for i in 6:
				var a := TAU * i / 6.0
				k.pipe(&"paint_grey", PackedVector3Array([Vector3(cos(a) * 0.075, end_y - 0.08, sin(a) * 0.075),
					Vector3(cos(a) * 0.1, end_y - 0.2, sin(a) * 0.1), Vector3(0, end_y - 0.3, 0)]), 0.006, 4, 0.06)
			k.torus(&"paint_grey", Vector3(0, end_y - 0.17, 0), Vector3.UP, 0.098, 0.006, 16, 4)
		"hook":
			k.pipe(&"metal_rusty", PackedVector3Array([Vector3(0, end_y, 0), Vector3(0, end_y - 0.12, 0),
				Vector3(0.05, end_y - 0.2, 0), Vector3(0.08, end_y - 0.14, 0)]), 0.012, 6, 0.04)
		"bulb":
			k.cyl(&"black_rubber", Vector3(0, end_y, 0), Vector3(0, end_y - 0.05, 0), 0.02, 8)
		"pot":
			var pr := randf_range(0.09, 0.15)
			k.pipe(&"stainless", PackedVector3Array([Vector3(0, end_y, 0), Vector3(0, end_y - 0.06, 0), Vector3(pr * 0.3, end_y - 0.2, 0)]), 0.008, 5, 0.03)
			k.cyl(&"stainless", Vector3(pr * 0.3 + 0.02, end_y - 0.2, 0), Vector3(pr * 0.3 + 0.02 + pr * 0.8, end_y - 0.2, 0), 0.01, 6, true)
			k.sweep(&"stainless", PackedVector3Array([Vector3(pr * 1.3, end_y - 0.13, 0), Vector3(pr * 1.3, end_y - 0.13 - pr * 1.2, 0)]), pr, 16, false, true)
	var mi := MeshInstance3D.new()
	mi.mesh = k.build_mesh()
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if style == "cage":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # its bars would cross the room
	_arm.add_child(mi)
	if payload:
		# something heavy hangs from the hook (a carcass): drop it under the hook point
		if payload.get_parent():
			payload.get_parent().remove_child(payload)
		_arm.add_child(payload)
		var h := ShipBuilder._aabb_of(payload).size.y
		payload.position = Vector3(0, end_y - 0.12 - h, 0)
		damping = 0.12
	if style == "hook" or style == "pot":
		return
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.11
	sm.radial_segments = 10
	sm.rings = 5
	bulb.mesh = sm
	var bulb_mat: Material = mats.unique(&"bulb_warm") if flicker != "" else mats.get_mat(&"bulb_warm")
	bulb.material_override = bulb_mat
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb_y := end_y - (0.16 if style == "shade" else 0.15 if style == "cage" else 0.09)
	bulb.position = Vector3(0, bulb_y, 0)
	_arm.add_child(bulb)
	var l: Light3D
	if style == "shade":
		var s := SpotLight3D.new()
		s.spot_range = light_range
		s.spot_angle = 62.0
		s.spot_angle_attenuation = 0.6
		s.rotation = Vector3(-PI * 0.5, 0, 0)
		l = s
		# a dim omni for the spill above the shade
		var spill := OmniLight3D.new()
		spill.omni_range = 2.5
		spill.light_energy = energy * 0.1
		spill.light_color = light_color
		spill.position = Vector3(0, bulb_y + 0.25, 0)
		_arm.add_child(spill)
	else:
		var o := OmniLight3D.new()
		o.omni_range = light_range
		o.omni_attenuation = 1.3
		l = o
	l.light_color = light_color
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.shadow_bias = 0.015          # keep it under the deckhead thickness (ShipLayout.CEIL)
	l.shadow_normal_bias = 1.0
	l.light_size = 0.0             # no PCSS: it lets light seep through thin walls (see ShipBuilder.shadow_settings)
	l.light_volumetric_fog_energy = 1.6
	l.distance_fade_enabled = true
	l.distance_fade_begin = 24.0
	l.distance_fade_length = 6.0
	l.distance_fade_shadow = 14.0
	l.position = Vector3(0, bulb_y - 0.02, 0)
	_arm.add_child(l)
	_light = l
	if flicker != "":
		var f: Node = load("res://scripts/fx/flicker_light.gd").new()
		f.set(&"mode", flicker)
		f.set(&"lights", [l])
		f.set(&"material", bulb_mat)
		add_child(f)
	_ang = Vector2(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var g := ShipMotion.gravity_local
	# equilibrium angles where the lamp hangs along true gravity
	var eq := Vector2(atan2(-g.z, -g.y), atan2(g.x, -g.y))
	var omega2 := 9.8 / maxf(length, 0.2)
	# pivot acceleration from the roll (ceiling sits ~4-8 m above the roll centre)
	var lever := global_position.y + 6.0
	var drive := Vector2(0.0, -ShipMotion.roll_accel * lever / 9.8 * 0.6)
	var acc := -(_ang - eq - drive) * omega2 - _vel * damping
	_vel += acc * delta
	_ang += _vel * delta
	_arm.rotation = Vector3(_ang.x, 0.0, _ang.y)
