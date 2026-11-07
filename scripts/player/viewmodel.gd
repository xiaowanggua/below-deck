extends Node3D
## First-person flesh. Parasite: three wet tendrils at the bottom of the view that paddle as it
## crawls and lash out when it takes a body. Host: the stolen forearms (a Tripo model, mirrored for
## the left). Aiming cocks the striking arm back by the shoulder and swells it; the wind-up splits it
## and coils a tentacle behind; the strike lashes it across the view while the arm drives through;
## the recovery overshoots, then reels the tentacle back in. Everything is rebuilt every frame as
## tubes, and a translucent ribbon between the last few frames of the lash is its motion smear.
##
## The rig lags a little behind the camera when you turn (look inertia), breathes when still, bobs
## on the walk and pumps on the run. A faint cold fill light that only touches the viewmodel layer
## keeps the hands readable in the dark rooms without lighting the scene.

const SLEEVES := {
	"deckhand": Color(0.85, 0.36, 0.08), "engineer": Color(0.12, 0.15, 0.24), "officer": Color(0.82, 0.82, 0.8),
	"cook": Color(0.86, 0.85, 0.82), "bosun": Color(0.82, 0.66, 0.12), "sailor_f": Color(0.13, 0.17, 0.26),
}
const GLOVES := {"deckhand": true, "engineer": true, "bosun": true}
const VM_LAYER := 1 << 19           ## render layer 20: the viewmodel, the only layer the fill light touches
const FILL := {"monster": 0.08, "host": 0.3}

var form := "monster"
var model_id := ""
var _flesh: ShaderMaterial
var _sleeve_mat: ShaderMaterial
var _skin_mat: ShaderMaterial
var _smear_mat: ShaderMaterial
var _im_flesh := ImmediateMesh.new()
var _im_sleeve := ImmediateMesh.new()
var _im_skin := ImmediateMesh.new()
var _im_smear := ImmediateMesh.new()
var _t := 0.0
var _speed := 0.0
var _bob := 0.0
var _fast := false
var _sprint := 0.0
var _possess := -1.0
var _aim := 0.0
var _aim_target := 0.0
var _side := 0
var _phase := ""
var _k := 0.0
var _gone := [false, false]
var _detach := -1.0
var _dead := 0.0
var _dying := false
var _arms: Array[Node3D] = []       ## right, left forearm models
var _arm_mat: ShaderMaterial
var _fill: OmniLight3D
var _cam_prev := Vector2.INF        ## camera yaw / pitch last frame, for the look inertia
var _sway := Vector3.ZERO           ## inertia offset: x, y, roll
var _sway_v := Vector3.ZERO         ## its velocity (second-order spring)
var _trail: Array[PackedVector3Array] = []   ## the lash on the last few frames (newest first)
var wear := 0.0
var _style := "sweep"
var _leap := 0.0
var _leap_target := 0.0
var _shot_end := Vector3.ZERO        ## world point the spear flies to
var _push := -1.0
var _throw := -1.0
var _carry := false
var _tentacled := false              ## the hands have turned into tentacles for good
var _morph := -1.0                   ## 0..1 while they turn (-1 = not turning)
var _grab_k := -1.0                  ## 0..1 tentacles reaching for a drum
var _grab_to := Vector3.ZERO         ## ... at this local point
var _carry_node: Node3D = null       ## the drum held up in the coils
const ARM_MODEL := "res://assets/models/host_arm.glb"
# the model's own frame: elbow -> fingertips, and the way the palm faces (right hand)
const ARM_AXIS := Vector3(-0.054, 0.300, 0.952)
const ARM_PALM := Vector3(0.99, 0.02, -0.13)
const ARM_HALF := 0.27
const TRAIL_FRAMES := 3
## Rest pose of the right arm in camera space (the left is mirrored). The hands sit out in the
## lower corners, towards the screen edges, leaving the middle of the view clear.
const ELBOW := Vector3(0.33, -0.385, 0.05)
const WRIST := Vector3(0.255, -0.24, -0.35)
const SHOT_TEAR_K := 0.56           ## Player.SHOT_TEAR / SHOT_TOTAL


func _ready() -> void:
	_flesh = ShaderMaterial.new()
	_flesh.shader = preload("res://shaders/flesh.gdshader")
	_flesh.set_shader_parameter("noise_tex", load("res://assets/generated/noise_rgba.png"))
	_flesh.set_shader_parameter("viewmodel", 1.0)
	_flesh.set_shader_parameter("pulse", 0.6)
	_sleeve_mat = _vm_mat(Color(0.5, 0.5, 0.5), 0.85)
	_skin_mat = _vm_mat(Color(0.62, 0.45, 0.38), 0.6)
	_smear_mat = ShaderMaterial.new()
	_smear_mat.shader = preload("res://shaders/flesh_smear.gdshader")
	for pair: Array in [[_im_flesh, _flesh], [_im_sleeve, _sleeve_mat], [_im_skin, _skin_mat], [_im_smear, _smear_mat]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.layers = VM_LAYER
		add_child(mi)
	_make_arms()
	# top fill from just above the eye: same cold white as the ship, only on the viewmodel layer
	_fill = OmniLight3D.new()
	_fill.light_color = ShipBuilder.LIGHT_COL
	_fill.light_energy = FILL.monster
	_fill.light_specular = 0.25
	_fill.omni_range = 2.3                # reaches a drum held up in the coils
	_fill.omni_attenuation = 1.2
	_fill.light_cull_mask = VM_LAYER
	_fill.shadow_enabled = false
	_fill.light_volumetric_fog_energy = 0.0
	_fill.position = Vector3(0.0, 0.3, 0.08)
	add_child(_fill)


func _make_arms() -> void:
	if not ResourceLoader.exists(ARM_MODEL):
		return
	var scene := load(ARM_MODEL) as PackedScene
	for side in 2:
		var root := scene.instantiate() as Node3D
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.extra_cull_margin = 2.0
			m.layers = VM_LAYER
			if _arm_mat == null:
				var src := m.get_active_material(0) as BaseMaterial3D
				_arm_mat = ShaderMaterial.new()
				_arm_mat.shader = preload("res://shaders/viewmodel_tex.gdshader")
				if src:
					_arm_mat.set_shader_parameter("albedo_tex", src.albedo_texture)
					_arm_mat.set_shader_parameter("normal_tex", src.normal_texture)
					_arm_mat.set_shader_parameter("orm_tex", src.roughness_texture)
					_arm_mat.set_shader_parameter("use_orm", 1.0 if src.roughness_texture else 0.0)
			m.material_override = _arm_mat
		var holder := Node3D.new()
		holder.add_child(root)
		if side == 1:
			root.scale = Vector3(-1, 1, 1)
		holder.visible = false
		add_child(holder)
		_arms.append(holder)


func _vm_mat(c: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/viewmodel_plain.gdshader")
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("noise_tex", load("res://assets/generated/noise_rgba.png"))
	return m


# ------------------------------------------------------------------ API

func set_form(f: String, host: Node) -> void:
	form = f
	_phase = ""
	_aim = 0.0
	_aim_target = 0.0
	_detach = -1.0
	_gone = [false, false]
	_tentacled = false
	_morph = -1.0
	_grab_k = -1.0
	_carry_node = null
	for a in _arms:
		a.scale = Vector3.ONE
	_trail.clear()
	if _fill:
		_fill.light_energy = FILL.get(f, FILL.monster)
	if host:
		model_id = host.get(&"model_id")
		_sleeve_mat.set_shader_parameter("albedo", SLEEVES.get(model_id, Color(0.4, 0.4, 0.4)))
		_skin_mat.set_shader_parameter("albedo", Color(0.1, 0.09, 0.08) if GLOVES.has(model_id) else Color(0.62, 0.45, 0.38))


func crawl(speed: float, bob: float, fast: bool) -> void:
	_speed = speed
	_bob = bob
	_fast = fast


func possess(k: float) -> void:
	_possess = k


## Swing shape for the next strike: sweep (flat), rising (low to high diagonal), slam (overhead).
func set_style(s: String) -> void:
	_style = s


func aim(v: float, side := 0) -> void:
	_aim_target = v
	_side = side
	if v <= 0.0:
		_phase = ""


func windup(k: float, side: int) -> void:
	_phase = "windup"
	_k = k
	_side = side


func sweep(k: float, side: int) -> void:
	_phase = "sweep"
	_k = k
	_side = side


func recover(k: float, side: int) -> void:
	_phase = "recover"
	_k = k
	_side = side


## Parasite mid-leap: the tendrils reach out ahead.
func leap(v: float) -> void:
	_leap_target = v


## RMB held: the striking arm cocks back and the tentacle coils into a spear (k 0..1).
func charge(k: float, side: int) -> void:
	_phase = "charge"
	_k = k
	_side = side
	_aim_target = 1.0


## The spear flies to `end` (world), holds, and the arm tears off at SHOT_TEAR_K.
func shot(k: float, side: int, end: Vector3) -> void:
	_phase = "shot"
	_k = k
	_side = side
	_shot_end = end
	_aim_target = 1.0


## Backstab: thrust in, lift, rip out.
func stab(k: float, side: int) -> void:
	_phase = "stab"
	_k = k
	_side = side
	_aim_target = 0.6


## The stolen hands split into tentacles, for good (instant: restored from a checkpoint).
func mutate(instant: bool) -> void:
	if _tentacled:
		return
	if instant:
		_tentacled = true
		_morph = 1.0
	elif _morph < 0.0:
		_morph = 0.0


func grab(k: float, to_local_pt: Vector3) -> void:
	_grab_k = k
	_grab_to = to_local_pt


func carry_node(n: Node3D) -> void:
	_carry_node = n


func push() -> void:
	_push = 0.0


func throw() -> void:
	_throw = 0.0


func carry(on: bool) -> void:
	_carry = on


func consume(side: int) -> void:
	_gone[side] = true


func detach(k: float) -> void:
	_detach = k


func die() -> void:
	_dying = true


func revive() -> void:
	_dying = false
	_dead = 0.0


# ------------------------------------------------------------------ build

func _process(delta: float) -> void:
	_t += delta
	_aim = move_toward(_aim, _aim_target, delta * 5.0)
	_dead = move_toward(_dead, 1.0 if _dying else 0.0, delta * 0.8)
	_sprint = move_toward(_sprint, 1.0 if _fast and _phase == "" and _aim < 0.05 else 0.0, delta * 4.0)
	_leap = move_toward(_leap, _leap_target, delta * 6.0)
	if _morph >= 0.0 and not _tentacled:
		_morph = minf(_morph + delta / 0.6, 1.0)
		if _morph >= 1.0:
			_tentacled = true
	if _push >= 0.0:
		_push += delta
		if _push > 0.6:
			_push = -1.0
	if _throw >= 0.0:
		_throw += delta
		if _throw > 0.4:
			_throw = -1.0
	_inertia(delta)
	for im in [_im_flesh, _im_sleeve, _im_skin, _im_smear]:
		(im as ImmediateMesh).clear_surfaces()
		(im as ImmediateMesh).surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if form == "monster" or _detach >= 0.0:
		_tendrils()
	for side in _arms.size():
		_arms[side].visible = false
	var lashing := false
	if form == "host" and _detach < 0.4:
		for side in 2:
			if not _gone[side]:
				lashing = _arm(side) or lashing
			else:
				_stump(side)
	if not lashing:
		_trail.clear()
	_smear()
	if _arm_mat:
		_arm_mat.set_shader_parameter("swell", _aim)
		_arm_mat.set_shader_parameter("wear", wear)
	_flesh.set_shader_parameter("pulse", 0.6 + _aim * 1.4 + (1.0 if _phase in ["windup", "sweep"] else 0.0))
	for im in [_im_flesh, _im_sleeve, _im_skin, _im_smear]:
		# ImmediateMesh refuses an empty surface; give it a degenerate triangle
		(im as ImmediateMesh).surface_set_normal(Vector3.UP)
		if im == _im_smear:
			_im_smear.surface_set_color(Color(0, 0, 0, 0))
		(im as ImmediateMesh).surface_add_vertex(Vector3.ZERO)
		(im as ImmediateMesh).surface_add_vertex(Vector3.ZERO)
		(im as ImmediateMesh).surface_add_vertex(Vector3.ZERO)
		(im as ImmediateMesh).surface_end()


## The rig trails the camera when it turns and rolls a little into the turn, then springs back:
## a damped spring (about 13 rad/s, damping 0.8), so it settles with a hint of overshoot instead
## of the dead ease of a plain lerp.
func _inertia(delta: float) -> void:
	var cam := get_parent() as Node3D
	if cam == null or delta <= 1e-5:
		return
	var f := -cam.global_basis.z
	var now := Vector2(atan2(-f.x, -f.z), asin(clampf(f.y, -1.0, 1.0)))
	var want := Vector3.ZERO
	if _cam_prev != Vector2.INF:
		var d := Vector2(wrapf(now.x - _cam_prev.x, -PI, PI), now.y - _cam_prev.y)
		if d.length() < 0.5:            # a teleport is not a turn
			var rate := d / delta
			want.x = clampf(rate.x * 0.006, -0.04, 0.04)
			want.y = clampf(-rate.y * 0.005, -0.03, 0.03)
			want.z = want.x * 1.4
	_cam_prev = now
	var w := 13.0
	var z := 0.8
	var steps := ceili(minf(delta, 0.1) / (1.0 / 120.0))
	var h := minf(delta, 0.1) / steps
	for i in steps:
		_sway_v += ((want - _sway) * w * w - _sway_v * 2.0 * z * w) * h
		_sway += _sway_v * h
	_sway = _sway.clamp(Vector3(-0.045, -0.035, -0.045), Vector3(0.045, 0.035, 0.045))
	# running: the whole rig bounces and rolls with the stride
	var run := _sprint if form == "host" else 0.0
	position = Vector3(_sway.x + sin(_bob) * 0.012 * run, _sway.y - absf(sin(_bob)) * 0.02 * run, 0.0)
	rotation = Vector3(0.0, 0.0, _sway.z + sin(_bob) * 0.03 * run)


func _tendrils() -> void:
	var gait := clampf(_speed / 3.0, 0.0, 1.0)
	var lunge := maxf(clampf(_possess, 0.0, 1.0) if _possess >= 0.0 else 0.0, _leap * 0.7)
	var appear := clampf(_detach * 2.0 - 0.4, 0.0, 1.0) if _detach >= 0.0 else 1.0
	for i in 3:
		var sx: float = [-0.11, 0.015, 0.12][i]
		var phase := _bob + i * 2.1
		var reach := 0.28 + sin(phase) * 0.07 * gait + lunge * (0.35 + i * 0.05)
		var lift := -0.02 + maxf(sin(phase), 0.0) * 0.04 * gait + lunge * 0.22
		reach *= appear
		var droop := _dead * 0.25
		var base := Vector3(sx * 1.4, -0.2 - droop, 0.02)
		var tip := Vector3(sx * (0.7 - lunge * 0.4) + sin(_t * 1.3 + i) * 0.015, -0.11 + lift - droop * 1.4, -0.06 - reach)
		var ctrl := (base + tip) * 0.5 + Vector3(sx * 0.3, 0.05 + lunge * 0.06, 0.0)
		var pts := PackedVector3Array()
		var radii := PackedFloat32Array()
		for s in 12:
			var u := s / 11.0
			var p := base.lerp(ctrl, u).lerp(ctrl.lerp(tip, u), u)
			p += Vector3(sin(u * 6.0 + _t * 4.0 + i), cos(u * 5.0 + _t * 3.3 + i), 0) * 0.006 * u
			pts.append(p)
			radii.append(lerpf(0.042, 0.004, pow(u, 0.8)) * (1.0 + lunge * 0.15))
		tube(_im_flesh, pts, radii, 9)


static func _ease_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c)


## Wrist and elbow offsets of the striking arm for the current phase: cocked back while aiming and
## winding up, driven through the target on the strike, eased home on the recovery.
func _strike_pose(sgn: float, raise: float) -> Array:
	var cock := Vector3(sgn * 0.07, 0.07, 0.13)
	var thru := Vector3(-sgn * 0.22, 0.03, -0.12)
	match _style:
		"rising":
			cock = Vector3(sgn * 0.08, -0.03, 0.1)
			thru = Vector3(-sgn * 0.18, 0.12, -0.1)
		"slam":
			cock = Vector3(sgn * 0.04, 0.15, 0.06)
			thru = Vector3(-sgn * 0.03, -0.13, -0.12)
	var w := cock * 0.7 * raise
	var ck := Vector3(sgn * 0.05, 0.04, 0.17)
	var fire := Vector3(-sgn * 0.05, 0.05, -0.2)
	var thrust := Vector3(-sgn * 0.09, -0.04, -0.3)
	match _phase:
		"charge":
			w = ck * _ease_out(minf(_k * 1.5, 1.0))
		"shot":
			if _k < 0.1:
				w = ck.lerp(fire, _ease_out(_k / 0.1))
			elif _k < SHOT_TEAR_K:
				w = fire
			else:
				w = fire.lerp(Vector3(sgn * 0.05, -0.12, 0.05), smoothstep(SHOT_TEAR_K, 1.0, _k))
		"stab":
			var c0 := Vector3(sgn * 0.02, 0.06, 0.12)
			if _k < 0.15:
				w = c0.lerp(thrust, _ease_out(_k / 0.15))
			elif _k < 0.65:
				w = thrust + Vector3(0, 0.09 * smoothstep(0.15, 0.4, _k), 0)
			else:
				w = (thrust + Vector3(0, 0.09, 0)).lerp(Vector3.ZERO, smoothstep(0.65, 1.0, _k))
		"windup":
			w = (cock * 0.7).lerp(cock, _ease_out(_k))
		"sweep":
			w = cock.lerp(thru, _ease_out(_k * 1.5))
		"recover":
			w = thru.lerp(Vector3.ZERO, smoothstep(0.0, 1.0, _k))
	return [w, w * 0.45]


## Returns true while this arm is lashing (so the smear trail keeps its history).
func _arm(side: int) -> bool:
	var sgn := 1.0 if side == 0 else -1.0       # right arm on the right of the view
	var mir := Vector3(sgn, 1, 1)
	var walk := clampf(_speed / 4.0, 0.0, 1.0) * (1.0 - _sprint)
	var ph := _bob + side * PI
	var breathe := sin(_t * 1.6 + side * 0.7) * 0.004 * (1.0 - walk)
	var sway := Vector3(sin(ph) * 0.014 * walk, absf(cos(_bob)) * 0.012 * walk + breathe, 0)
	# running: the arms pump fore and aft, swing across and bounce, a little lower and wider
	sway += Vector3(sgn * 0.03 + sin(ph) * 0.025, -0.04 + sin(ph * 2.0) * 0.025, -sin(ph) * 0.08) * _sprint
	# shoving with both hands; the throwing arm winds back and lets go
	if _push >= 0.0:
		var pk := sin(clampf(_push / 0.55, 0.0, 1.0) * PI)
		sway += Vector3(-sgn * 0.07, 0.1, -0.24) * pk
	if _throw >= 0.0 and side == 0:
		var tk := _throw / 0.35
		sway += Vector3(0, 0.12, 0.16) * sin(clampf(tk / 0.35, 0.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.35, 0.6, tk)) \
			+ Vector3(-0.05, 0.06, -0.3) * sin(clampf((tk - 0.35) / 0.65, 0.0, 1.0) * PI)
	if _carry and side == 0:
		sway += Vector3(0, -0.03, -0.04)
	var busy := _aim > 0.01 or _phase != ""
	var active := side == _side and busy
	var raise := _aim if active else 0.0
	var drop := clampf(_detach * 3.0, 0.0, 1.0) if _detach >= 0.0 else 0.0
	var tremble := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.004 * raise * (1.0 if _phase in ["", "windup"] else 0.0)
	var elbow := ELBOW * mir + sway
	var wrist := WRIST * mir + sway + tremble
	if active:
		var pose := _strike_pose(sgn, raise)
		wrist += pose[0]
		elbow += pose[1]
	elif busy:
		# the free hand drops away while the other one works
		wrist.y -= _aim * 0.035
		elbow.y -= _aim * 0.02
	wrist.y -= drop * 0.4
	elbow.y -= drop * 0.4
	var split := 0.0
	match _phase:
		"windup": split = _k if active else 0.0
		"sweep": split = 1.0 if active else 0.0
		"recover": split = (1.0 - _k) if active else 0.0
		"charge": split = _k if active else 0.0
		"shot": split = 1.0 if active else 0.0
		"stab": split = (1.0 if _k > 0.04 and _k < 0.8 else 0.0) if active else 0.0
	var fwd := (wrist - elbow).normalized()
	if _tentacled or _morph >= 0.0:
		return _tentacle_arm(side, elbow, wrist, fwd, sgn, split)
	if side < _arms.size():
		_place_arm(side, elbow, wrist, sgn, split)
		if split > 0.0:
			_tentacle(elbow + fwd * ARM_HALF * 1.25, fwd, sgn, split)
			return true
		return false
	# sleeve
	var sl := PackedVector3Array([elbow + Vector3(0, -0.05, 0.08), elbow, elbow.lerp(wrist, 0.55), wrist.lerp(elbow, 0.12)])
	var sr := PackedFloat32Array([0.058, 0.055, 0.047 + split * 0.01, 0.042 + split * 0.012])
	tube(_im_sleeve, sl, sr, 10)
	# hand: palm + fingers, curled; swollen flesh bursting from the cuff once it splits
	var right := fwd.cross(Vector3.UP).normalized() * sgn
	var up := right.cross(fwd).normalized() * sgn
	if split < 0.5:
		var palm0 := wrist.lerp(elbow, 0.08)
		var palm1 := wrist + fwd * 0.07
		tube(_im_skin, PackedVector3Array([palm0, wrist, palm1]), PackedFloat32Array([0.033, 0.037, 0.03]), 8, Vector3(1.0, 0.55, 1.0), up)
		for f in 4:
			var fo := palm1 + right * (-0.022 + f * 0.015) * sgn
			var curl := 0.55 + raise * 0.5
			var f1 := fo + fwd * 0.03 - up * 0.01
			var f2 := f1 + (fwd * cos(curl) - up * sin(curl)) * 0.03
			var f3 := f2 + (fwd * cos(curl * 2.0) - up * sin(curl * 2.0)) * 0.022
			tube(_im_skin, PackedVector3Array([fo, f1, f2, f3]), PackedFloat32Array([0.0085, 0.008, 0.0072, 0.006]), 6)
		var th0 := wrist + fwd * 0.02 + right * 0.03 * sgn
		tube(_im_skin, PackedVector3Array([th0, th0 + fwd * 0.03 - up * 0.01 + right * 0.012 * sgn, th0 + fwd * 0.05 - up * 0.025]), PackedFloat32Array([0.01, 0.009, 0.007]), 6)
	if raise > 0.05 or split > 0.0:
		# veins / flesh pushing out of the cuff
		for v in 3:
			var vp := wrist.lerp(elbow, 0.1 + v * 0.12) + up * 0.045
			tube(_im_flesh, PackedVector3Array([vp, vp + fwd * 0.04 + right * 0.01, vp + fwd * 0.08]), PackedFloat32Array([0.006 + raise * 0.006, 0.008 + raise * 0.008, 0.004]), 6)
	if split > 0.0:
		_tentacle(wrist, fwd, sgn, split)
		return true
	return false


## Pose the forearm model: cuff at the elbow point, pointing at the wrist, palm turned inwards
## and down; it pulls back and rolls as the arm splits open.
func _place_arm(side: int, elbow: Vector3, wrist: Vector3, sgn: float, split: float) -> void:
	var holder := _arms[side]
	holder.visible = true
	var f := (wrist - elbow).normalized()
	var want_palm := Vector3(-sgn, -0.7 - split * 0.4, 0.0)
	var q := (want_palm - f * want_palm.dot(f)).normalized()
	var mir := Vector3(sgn, 1, 1)                 # the left arm is the mirrored model
	var a := (ARM_AXIS * mir).normalized()
	var p := ARM_PALM * mir
	p = (p - a * p.dot(a)).normalized()
	var model_b := Basis(a, p, a.cross(p))
	var want_b := Basis(f, q, f.cross(q))
	var r := want_b * model_b.inverse()
	holder.basis = r.orthonormalized()
	holder.position = elbow + f * (ARM_HALF - 0.03) - f * split * 0.05


## The striking tentacle: grows from the wrist and coils back behind the shoulder on the wind-up,
## lashes across (its tip trailing, then snapping past), overshoots, and reels back in coiling.
func _tentacle(base: Vector3, fwd: Vector3, sgn: float, split: float) -> void:
	match _phase:
		"charge":
			_spear_coil(base, fwd)
			return
		"shot":
			_spear(base)
			return
		"stab":
			_stab_lash(base, fwd)
			return
	var axis := Vector3.UP
	var a0 := 75.0 * sgn            # cocked: behind the striking shoulder
	var a1 := -60.0 * sgn           # where the strike ends
	var tilt := 5.0                 # the flat sweep leans up so it crosses the middle of the view
	var full := 3.3
	var back := Vector3(sgn * 0.2, 0.15, 0.25)
	match _style:
		"rising":
			axis = Vector3(0.72 * sgn, 0.7, 0.0).normalized()
			tilt = 0.0
		"slam":
			axis = Vector3.RIGHT
			a0 = 105.0
			a1 = -35.0
			tilt = 0.0
			full = 2.9
			back = Vector3(sgn * 0.06, 0.26, 0.2)
	var length := 0.0
	var ang := 0.0
	var curl := 0.0                 # extra bend that grows towards the tip, in the cocked direction
	var coil_amt := 0.4
	var k := clampf(_k, 0.0, 1.0)
	match _phase:
		"windup":
			length = lerpf(0.1, 0.85, k)
			ang = deg_to_rad(lerpf(a0 * 0.6, a0, _ease_out(k)))
			curl = 0.9 * k
			coil_amt = 1.0
		"sweep":
			var e := 1.0 - pow(1.0 - k, 2.2)          # whips fast, then follows through
			length = lerpf(0.85, full, _ease_out(k * 2.5))
			ang = deg_to_rad(lerpf(a0, a1, e))
			curl = lerpf(0.9, -0.45, e)                # the tip lags, then snaps past
			coil_amt = 0.3
		"recover":
			# reels in fast at first so the view clears, settling into the cuff at the end
			var r := smoothstep(0.0, 1.0, k)
			length = lerpf(full * 0.94, 0.0, 1.0 - pow(1.0 - k, 2.6))
			var over := sin(minf(k * 2.5, 1.0) * PI * 0.5) * (1.0 - r)
			ang = deg_to_rad(a1 + (a1 - a0) * 0.08 * over - a1 * 0.5 * r)
			curl = lerpf(-0.45, 0.8, r)                # coils up as it comes home
			coil_amt = 0.4 + 0.8 * r
	var bend := signf(a0)
	var lean := Basis(Vector3.RIGHT, deg_to_rad(tilt))
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var n := 22
	for s in n:
		var u := s / float(n - 1)
		var d := length * u
		var a := ang * (0.3 + u * 0.7) + deg_to_rad(55.0) * curl * u * u * bend
		var coil := sin(u * 7.0 - _t * 9.0) * 0.06 * u * coil_amt
		var dir := (lean * (Basis(axis, a) * Vector3(0, 0, -1))).normalized()
		var p := base + fwd * minf(d, 0.08) + dir * maxf(d - 0.08, 0.0) + Vector3(coil, coil * 0.6 + sin(u * PI) * 0.036 * length, 0)
		if _phase == "windup":
			p += back * u * k
		pts.append(p)
		radii.append(lerpf(0.055, 0.008, pow(u, 0.7)) * (0.6 + split * 0.4))
	tube(_im_flesh, pts, radii, 10)
	_trail.push_front(pts)
	if _trail.size() > TRAIL_FRAMES:
		_trail.resize(TRAIL_FRAMES)


## Motion smear: a translucent ribbon swept between the lash on the last few frames. It has area
## only while the tentacle moves fast, so it shows on the strike and vanishes at rest (and freezes
## with the hit-stop, when consecutive frames are the same).
func _smear() -> void:
	if _trail.size() < 2:
		return
	var im := _im_smear
	im.surface_set_normal(Vector3(0, 0, 1))
	for j in _trail.size() - 1:
		var a: PackedVector3Array = _trail[j]
		var b: PackedVector3Array = _trail[j + 1]
		var n := mini(a.size(), b.size())
		var fa := 0.55 * (1.0 - float(j) / TRAIL_FRAMES)
		var fb := 0.55 * (1.0 - float(j + 1) / TRAIL_FRAMES)
		for s in n - 1:
			var u0 := float(s) / (n - 1)
			var u1 := float(s + 1) / (n - 1)
			var w0 := 0.15 + 0.85 * u0
			var w1 := 0.15 + 0.85 * u1
			var quad := [[a[s], fa * w0], [a[s + 1], fa * w1], [b[s], fb * w0], [b[s], fb * w0], [a[s + 1], fa * w1], [b[s + 1], fb * w1]]
			for q: Array in quad:
				im.surface_set_color(Color(1, 1, 1, q[1]))
				im.surface_add_vertex(q[0])


## Appends a tube along pts (radii per point) to an ImmediateMesh surface in progress.
static func tube(im: ImmediateMesh, pts: PackedVector3Array, radii: PackedFloat32Array, sides := 8, squash := Vector3.ONE, up_hint := Vector3.UP) -> void:
	var count := pts.size()
	if count < 2:
		return
	var rings: Array = []
	var norms: Array = []
	var t0 := (pts[1] - pts[0]).normalized()
	var nrm := t0.cross(up_hint).normalized()
	if nrm.length_squared() < 0.5:
		nrm = t0.cross(Vector3.RIGHT).normalized()
	var prev_t := t0
	for i in count:
		var t: Vector3
		if i == 0:
			t = t0
		elif i == count - 1:
			t = (pts[i] - pts[i - 1]).normalized()
		else:
			t = (pts[i + 1] - pts[i - 1]).normalized()
		var axis := prev_t.cross(t)
		if axis.length_squared() > 1e-10:
			nrm = nrm.rotated(axis.normalized(), prev_t.angle_to(t))
		nrm = (nrm - t * nrm.dot(t)).normalized()
		prev_t = t
		var bin := t.cross(nrm)
		var ring := PackedVector3Array()
		var rn := PackedVector3Array()
		for s in sides + 1:
			var a := TAU * s / sides
			var d := nrm * cos(a) * squash.x + bin * sin(a) * squash.y
			ring.append(pts[i] + d * radii[i])
			rn.append((nrm * cos(a) / squash.x + bin * sin(a) / squash.y).normalized())
		rings.append(ring)
		norms.append(rn)
	for i in count - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var n0: PackedVector3Array = norms[i]
		var n1: PackedVector3Array = norms[i + 1]
		var v0 := float(i) / (count - 1)
		var v1 := float(i + 1) / (count - 1)
		for s in sides:
			var u0 := float(s) / sides
			var u1 := float(s + 1) / sides
			for q: Array in [[r0, n0, s, u0, v0], [r1, n1, s, u0, v1], [r0, n0, s + 1, u1, v0], [r0, n0, s + 1, u1, v0], [r1, n1, s, u0, v1], [r1, n1, s + 1, u1, v1]]:
				im.surface_set_normal((q[1] as PackedVector3Array)[q[2]])
				im.surface_set_uv(Vector2(q[3], q[4]))
				im.surface_add_vertex((q[0] as PackedVector3Array)[q[2]])


## The spear forming: a tentacle wound round the wrist tightens and straightens forward; armed, it
## trembles and its barbs flare.
func _spear_coil(base: Vector3, fwd: Vector3) -> void:
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	var length := lerpf(0.06, 0.34, _k)
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * (0.003 if _k >= 1.0 else 0.0)
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for s in 18:
		var u := s / 17.0
		var coil := (1.0 - _k * 0.85) * 0.05 * u
		var ang := u * 9.0 + _t * 6.0
		pts.append(base + fwd * (length * u) + (side * cos(ang) + up * sin(ang)) * coil + shake * u)
		radii.append(lerpf(0.05, 0.008, pow(u, 0.6)) * (0.8 + 0.3 * _k))
	tube(_im_flesh, pts, radii, 9)
	if _k >= 1.0:
		var tip := pts[pts.size() - 1]
		for i in 3:
			var a := TAU * i / 3.0 + _t * 2.0
			var d := (side * cos(a) + up * sin(a)) * 0.03 - fwd * 0.04
			tube(_im_flesh, PackedVector3Array([tip - fwd * 0.03, tip - fwd * 0.03 + d]), PackedFloat32Array([0.01, 0.002]), 5)


## The shot: the spear whips straight out to the target point and stays taut until the arm tears.
func _spear(base: Vector3) -> void:
	if _k >= SHOT_TEAR_K:
		return
	var end := to_local(_shot_end)
	var tip := base.lerp(end, _ease_out(clampf(_k / 0.1, 0.0, 1.0)))
	var dirv := tip - base
	var side := dirv.cross(Vector3.UP).normalized() if dirv.length() > 0.01 else Vector3.RIGHT
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for s in 16:
		var u := s / 15.0
		var wob := sin(u * 9.0 - _t * 30.0) * 0.012 * (1.0 - u) * (1.0 if _k < 0.25 else 0.3)
		pts.append(base.lerp(tip, u) + side * wob)
		radii.append(lerpf(0.05, 0.012, pow(u, 0.5)))
	tube(_im_flesh, pts, radii, 9)
	_trail.push_front(pts)
	if _trail.size() > TRAIL_FRAMES:
		_trail.resize(TRAIL_FRAMES)


## Backstab: the tentacle bursts straight out of the wrist into the back in front of us, barbs open
## inside, and it's ripped back out.
func _stab_lash(base: Vector3, fwd: Vector3) -> void:
	var ext := _ease_out(clampf((_k - 0.04) / 0.1, 0.0, 1.0)) * (1.0 - smoothstep(0.65, 0.8, _k))
	var length := 0.75 * ext
	if length < 0.01:
		return
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for s in 14:
		var u := s / 13.0
		pts.append(base + fwd * length * u + Vector3(0, sin(u * PI) * 0.02, 0))
		radii.append(lerpf(0.06, 0.02, u))
	tube(_im_flesh, pts, radii, 9)
	var tip := pts[pts.size() - 1]
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	for i in 3:
		var a := TAU * i / 3.0
		var d := (side * cos(a) + up * sin(a)) * 0.07 * smoothstep(0.15, 0.3, _k)
		tube(_im_flesh, PackedVector3Array([tip - fwd * 0.05, tip + d - fwd * 0.1]), PackedFloat32Array([0.016, 0.003]), 5)


## A torn-off arm: a ragged stump at the elbow; right after the shot, the severed spear end
## whipping away after its target.
func _stump(side: int) -> void:
	var sgn := 1.0 if side == 0 else -1.0
	var mir := Vector3(sgn, 1, 1)
	var elbow := ELBOW * mir + Vector3(0, -0.07, 0.05)
	var fwd := (WRIST * mir - ELBOW * mir).normalized()
	var throb := 1.0 + sin(_t * 7.0 + side) * 0.08
	tube(_im_flesh, PackedVector3Array([elbow - fwd * 0.04, elbow, elbow + fwd * 0.07]), PackedFloat32Array([0.06, 0.058 * throb, 0.035]), 9)
	for i in 3:
		var a := TAU * i / 3.0 + side
		var d := Vector3(cos(a) * 0.03, sin(a) * 0.03, 0)
		var w := sin(_t * 5.0 + i) * 0.01
		tube(_im_flesh, PackedVector3Array([elbow + fwd * 0.06, elbow + fwd * 0.1 + d, elbow + fwd * 0.13 + d * 1.6 + Vector3(w, 0, 0)]), PackedFloat32Array([0.012, 0.008, 0.003]), 5)
	if _phase == "shot" and side == _side and _k >= SHOT_TEAR_K and _k < 0.9:
		var f := smoothstep(SHOT_TEAR_K, 0.9, _k)
		var end := to_local(_shot_end)
		var start := (WRIST * mir).lerp(end, f)
		tube(_im_flesh, PackedVector3Array([start, start.lerp(end, 0.5), end]), PackedFloat32Array([0.035 * (1.0 - f), 0.025 * (1.0 - f), 0.01]), 7)


# ------------------------------------------------------------------ tentacle arms

## After the first use the hands are gone for good: a torn cuff and a tentacle where the forearm
## was. While they turn (_morph 0..1) the hand swells and shudders, then splits away as the
## tentacle pushes out of the sleeve.
func _tentacle_arm(side: int, elbow: Vector3, wrist: Vector3, fwd: Vector3, sgn: float, split: float) -> bool:
	var m := 1.0 if _tentacled else _morph
	if side < _arms.size():
		var holder := _arms[side]
		if m < 0.55:
			_place_arm(side, elbow, wrist, sgn, maxf(split, m))
			var sw := 1.0 + m * 0.8
			holder.scale = Vector3(sw, sw * 1.1, sw)
			holder.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.008 * m
		else:
			holder.visible = false
			holder.scale = Vector3.ONE
	var cuff := elbow + fwd * 0.13
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	tube(_im_sleeve, PackedVector3Array([elbow + Vector3(0, -0.05, 0.08), elbow, cuff]), PackedFloat32Array([0.058, 0.056, 0.05]), 10)
	for i in 4:
		var a := TAU * i / 4.0 + side
		var d := (right * cos(a) + up * sin(a)) * 0.042
		var w := sin(_t * 4.0 + i * 1.7) * 0.006
		tube(_im_flesh, PackedVector3Array([cuff - fwd * 0.01 + d * 0.8, cuff + fwd * 0.045 + d * 1.25 + up * w]), PackedFloat32Array([0.013, 0.004]), 5)
	if m < 1.0 and m > 0.3:
		# bits of the hand torn off as it goes
		for i in 3:
			var off := Vector3(sin(i * 2.1 + side), cos(i * 1.3), -0.5) * (m - 0.3) * 0.25
			tube(_im_flesh, PackedVector3Array([wrist + off, wrist + off * 1.15 + fwd * 0.02]), PackedFloat32Array([0.012 * (1.0 - m), 0.004]), 5)
	if split > 0.0:
		_tentacle(cuff, fwd, sgn, split)
		return true
	_rest_tentacle(cuff, wrist, fwd, right, up, sgn, side, smoothstep(0.3, 1.0, m))
	return false


## The tentacle at rest (writhing, tip curled back), reaching for a drum, wrapped round one, or
## shoving / flinging.
func _rest_tentacle(cuff: Vector3, wrist: Vector3, fwd: Vector3, right: Vector3, up: Vector3, sgn: float, side: int, grow: float) -> void:
	if grow <= 0.0:
		return
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var n := 20
	var drum := _carry_node if _carry_node != null and is_instance_valid(_carry_node) and _carry_node.get_parent() == self else null
	if drum:
		# coiled round the drum: out to it, then a turn and a half round its body
		var xf := drum.transform
		var axis := xf.basis.y.normalized()
		var c := xf.origin + axis * 0.44
		var e1 := axis.cross(Vector3.RIGHT).normalized()
		var e2 := axis.cross(e1).normalized()
		var h0 := 0.3 if side == 0 else 0.1
		var a0 := (0.2 if side == 0 else PI - 0.2)
		var first := c + axis * h0 + (e1 * cos(a0) + e2 * sin(a0)) * 0.31
		for s in n:
			var u := s / (n - 1.0)
			var p: Vector3
			if u < 0.3:
				var k := u / 0.3
				p = cuff.lerp(first, k) + up * sin(k * PI) * 0.05
			else:
				var k2 := (u - 0.3) / 0.7
				var a := a0 + k2 * PI * 1.5 * sgn
				p = c + axis * (h0 + k2 * 0.08 * sgn) + (e1 * cos(a) + e2 * sin(a)) * (0.315 + sin(k2 * 9.0 + _t * 3.0) * 0.006)
			pts.append(p)
			radii.append(lerpf(0.048, 0.014, u))
		tube(_im_flesh, pts, radii, 9)
		return
	if _grab_k >= 0.0:
		# lashing out to the drum
		var tgt := _grab_to + right * sgn * 0.18 + up * (0.12 if side == 0 else -0.1)
		var reach := _ease_out(_grab_k)
		for s in n:
			var u := s / (n - 1.0)
			var p := cuff.lerp(tgt, u * reach)
			p += (right * sin(u * 7.0 - _t * 12.0) * 0.03 + up * cos(u * 5.0 - _t * 10.0) * 0.02) * u * (1.0 - reach * 0.6)
			pts.append(p)
			radii.append(lerpf(0.048, 0.01, pow(u, 0.8)))
		tube(_im_flesh, pts, radii, 9)
		return
	var push := sin(clampf(_push / 0.55, 0.0, 1.0) * PI) if _push >= 0.0 else 0.0
	var fling := sin(clampf(_throw / 0.35, 0.0, 1.0) * PI) if _throw >= 0.0 else 0.0
	var thrust := maxf(push, fling)
	# it lies where the forearm was, rising out of the cuff into the lower corner of the view
	var tip := wrist + Vector3(0, 0.05, -0.12) + Vector3(0, 0.06, -0.55) * thrust
	var curl := (1.0 - thrust) * (0.9 + sin(_t * 1.3 + side * 2.0) * 0.15)
	for s in n:
		var u := s / (n - 1.0)
		var bend := curl * u * u
		var p := cuff.lerp(cuff.lerp(tip, grow), u) - right * sgn * 0.05 * bend + up * (0.03 * sin(u * PI) - 0.03 * bend)
		p += right * sin(u * 5.0 - _t * 3.0 + side) * 0.018 * u * (1.0 - thrust) + up * cos(u * 4.0 - _t * 2.4 + side * 1.7) * 0.014 * u
		if u > 0.7:
			# the tip curls back on itself
			p += (-fwd * 0.22 + up * 0.12) * (u - 0.7) * curl
		pts.append(p)
		radii.append(lerpf(0.05, 0.008, pow(u, 0.75)) * (0.65 + 0.35 * grow) * (1.0 + thrust * 0.15))
	tube(_im_flesh, pts, radii, 9)
