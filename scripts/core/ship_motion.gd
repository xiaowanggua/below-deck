extends Node
## Ship motion in a storm. The ship's geometry never moves (static GI, stable physics); instead
## the sea, sky and moon are counter-rotated, and everything that should *feel* the motion —
## the player's balance, hanging lamps, chains, loose props, sounds — reads from here.

signal wave_impact(strength: float)        ## a big sea hits the hull
signal hull_stress(strength: float)        ## creaks near the extremes of a roll

@export var roll_amplitude_deg := 6.0
@export var pitch_amplitude_deg := 2.0
@export var heave_amplitude := 0.9
@export var storm := 0.85                   ## 0..1, scales everything
@export var physics_tilt_gain := 1.8        ## exaggerate gravity tilt for loose props

var time := 0.0
var roll := 0.0                             ## radians, about ship Z (+ = port side up)
var pitch := 0.0                            ## radians, about ship X (+ = bow up)
var heave := 0.0                            ## metres
var roll_velocity := 0.0
var roll_accel := 0.0
var ship_basis := Basis.IDENTITY            ## ship orientation in the true world
var gravity_local := Vector3.DOWN           ## true "down" expressed in ship space
var shake := 0.0                            ## transient vibration after impacts (0..1)

var _kick := 0.0
var _kick_vel := 0.0
var _next_impact := 9.0
var _prev_roll_vel := 0.0
var _stress_armed := true


func _physics_process(delta: float) -> void:
	time += delta
	var s := storm
	# irregular sea: incommensurate sines
	var r := sin(time * 0.58) * 0.62 + sin(time * 0.31 + 1.3) * 0.26 + sin(time * 1.07 + 0.4) * 0.12
	var p := sin(time * 0.93 + 0.7) * 0.7 + sin(time * 0.47 + 2.1) * 0.3
	var hv := sin(time * 0.81) * 0.6 + sin(time * 0.53 + 0.9) * 0.4

	# impacts: damped spring kicked by random big seas
	_next_impact -= delta
	if _next_impact <= 0.0:
		var strength := randf_range(0.35, 1.0) * s
		_kick_vel += strength * deg_to_rad(5.0) * (1.0 if randf() < 0.5 else -1.0) * 6.0
		shake = maxf(shake, strength)
		wave_impact.emit(strength)
		_next_impact = randf_range(14.0, 32.0) / maxf(s, 0.2)
	_kick_vel += (-_kick * 9.0 - _kick_vel * 1.6) * delta
	_kick += _kick_vel * delta
	shake = move_toward(shake, 0.0, delta * 0.7)

	var new_roll := deg_to_rad(roll_amplitude_deg) * r * s + _kick
	roll_velocity = (new_roll - roll) / maxf(delta, 1e-4)
	roll_accel = (roll_velocity - _prev_roll_vel) / maxf(delta, 1e-4)
	_prev_roll_vel = roll_velocity
	roll = new_roll
	pitch = deg_to_rad(pitch_amplitude_deg) * p * s
	heave = heave_amplitude * hv * s

	ship_basis = Basis.from_euler(Vector3(pitch, 0.0, roll))
	gravity_local = ship_basis.inverse() * Vector3.DOWN

	# creak as the roll turns around
	var speed := absf(roll_velocity)
	if speed < deg_to_rad(0.4) and _stress_armed and absf(roll) > deg_to_rad(2.0):
		_stress_armed = false
		hull_stress.emit(clampf(absf(roll) / deg_to_rad(roll_amplitude_deg), 0.0, 1.0))
	elif speed > deg_to_rad(1.5):
		_stress_armed = true

	var tilted := Basis.from_euler(Vector3(pitch * physics_tilt_gain, 0.0, roll * physics_tilt_gain))
	var g_dir := tilted.inverse() * Vector3.DOWN
	var vp := get_viewport()
	if vp and vp.world_3d:
		PhysicsServer3D.area_set_param(vp.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, g_dir)


## Transform of the true world (sea, sky, moon) as seen from the ship.
func world_transform_in_ship() -> Transform3D:
	return Transform3D(ship_basis.inverse(), Vector3(0.0, heave, 0.0))
