@tool
extends Node3D
## Rotating alarm beacon: twin spot lights sweeping around under a red dome.

@export var color := Color(1.0, 0.1, 0.03)
@export var energy := 4.0
@export var rpm := 50.0
var mats: MatLib
var _rotor: Node3D


func _ready() -> void:
	if mats == null:
		mats = MatLib.new()
	var k := Kit.new(mats)
	k.cyl(&"paint_black", Vector3(0, 0, 0), Vector3(0, -0.05, 0), 0.07, 12)
	var base := MeshInstance3D.new()
	base.mesh = k.build_mesh()
	add_child(base)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.065
	sm.height = 0.13
	sm.is_hemisphere = true
	dome.mesh = sm
	var m: StandardMaterial3D = mats.unique(&"lamp_red")
	m.emission = color
	dome.material_override = m
	dome.rotation = Vector3(PI, 0, 0)
	dome.position = Vector3(0, -0.05, 0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, -0.1, 0)
	add_child(_rotor)
	for i in 2:
		var s := SpotLight3D.new()
		s.light_color = color
		s.light_energy = energy
		s.spot_range = 12.0
		s.spot_angle = 24.0
		s.spot_angle_attenuation = 0.5
		s.shadow_enabled = i == 0
		s.shadow_bias = 0.015      # keep it under the deckhead thickness (ShipLayout.CEIL)
		s.shadow_normal_bias = 1.2
		s.light_volumetric_fog_energy = 2.5
		s.distance_fade_enabled = true
		s.distance_fade_begin = 30.0
		s.rotation = Vector3(-0.25, PI * i, 0)
		_rotor.add_child(s)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = energy * 0.15
	glow.omni_range = 3.0
	glow.position = Vector3(0, -0.1, 0)
	add_child(glow)


func _process(delta: float) -> void:
	_rotor.rotate_y(rpm / 60.0 * TAU * delta)
