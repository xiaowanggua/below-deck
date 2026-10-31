extends Node3D
## First-person flesh. Parasite: three wet tendrils at the bottom of the view that paddle as it
## crawls and lash out when it takes a body. Host: the stolen forearms (a Tripo model, mirrored for
## the left); aiming swells the arm, the wind-up splits it and a tentacle whips across 100 degrees
## (with a smear of lagging copies), then retracts. Tendrils are rebuilt every frame as tubes.

const SLEEVES := {
	"deckhand": Color(0.85, 0.36, 0.08), "engineer": Color(0.12, 0.15, 0.24), "officer": Color(0.82, 0.82, 0.8),
	"cook": Color(0.86, 0.85, 0.82), "bosun": Color(0.82, 0.66, 0.12), "sailor_f": Color(0.13, 0.17, 0.26),
}
const GLOVES := {"deckhand": true, "engineer": true, "bosun": true}

var form := "monster"
var model_id := ""
var _flesh: ShaderMaterial
var _sleeve_mat: ShaderMaterial
var _skin_mat: ShaderMaterial
var _im_flesh := ImmediateMesh.new()
var _im_sleeve := ImmediateMesh.new()
var _im_skin := ImmediateMesh.new()
var _t := 0.0
var _speed := 0.0
var _bob := 0.0
var _fast := false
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
var wear := 0.0
var _style := "sweep"
const ARM_MODEL := "res://assets/models/host_arm.glb"
# the model's own frame: elbow -> fingertips, and the way the palm faces (right hand)
const ARM_AXIS := Vector3(-0.054, 0.300, 0.952)
const ARM_PALM := Vector3(0.99, 0.02, -0.13)
const ARM_HALF := 0.27


func _ready() -> void:
	_flesh = ShaderMaterial.new()
	_flesh.shader = preload("res://shaders/flesh.gdshader")
	_flesh.set_shader_parameter("noise_tex", load("res://assets/generated/noise_rgba.png"))
	_flesh.set_shader_parameter("viewmodel", 1.0)
	_flesh.set_shader_parameter("pulse", 0.6)
	_sleeve_mat = _vm_mat(Color(0.5, 0.5, 0.5), 0.85)
	_skin_mat = _vm_mat(Color(0.62, 0.45, 0.38), 0.6)
	for pair: Array in [[_im_flesh, _flesh], [_im_sleeve, _sleeve_mat], [_im_skin, _skin_mat]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
	_make_arms()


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
	_im_flesh.clear_surfaces()
	_im_sleeve.clear_surfaces()
	_im_skin.clear_surfaces()
	_im_flesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_im_sleeve.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_im_skin.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if form == "monster" or _detach >= 0.0:
		_tendrils()
	for side in _arms.size():
		_arms[side].visible = false
	if form == "host" and _detach < 0.4:
		for side in 2:
			if not _gone[side]:
				_arm(side)
	if _arm_mat:
		_arm_mat.set_shader_parameter("swell", _aim)
		_arm_mat.set_shader_parameter("wear", wear)
	_flesh.set_shader_parameter("pulse", 0.6 + _aim * 1.4 + (1.0 if _phase in ["windup", "sweep"] else 0.0))
	for im in [_im_flesh, _im_sleeve, _im_skin]:
		# ImmediateMesh refuses an empty surface; give it a degenerate triangle
		(im as ImmediateMesh).surface_set_normal(Vector3.UP)
		(im as ImmediateMesh).surface_add_vertex(Vector3.ZERO)
		(im as ImmediateMesh).surface_add_vertex(Vector3.ZERO)
		(im as ImmediateMesh).surface_add_vertex(Vector3.ZERO)
		(im as ImmediateMesh).surface_end()


func _tendrils() -> void:
	var gait := clampf(_speed / 3.0, 0.0, 1.0)
	var lunge := clampf(_possess, 0.0, 1.0) if _possess >= 0.0 else 0.0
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
			radii.append(lerpf(0.042, 0.004, pow(u, 0.8)) * (1.0 + lunge * 0.25))
		tube(_im_flesh, pts, radii, 9)


func _arm(side: int) -> void:
	var sgn := 1.0 if side == 0 else -1.0       # right arm on the right of the view
	var walk := clampf(_speed / 4.0, 0.0, 1.0)
	var sway := Vector3(sin(_bob + side * PI) * 0.012 * walk, absf(cos(_bob)) * 0.01 * walk, 0)
	var active := side == _side and (_aim > 0.01 or _phase != "")
	var raise := _aim if active else 0.0
	var drop := clampf(_detach * 3.0, 0.0, 1.0) if _detach >= 0.0 else 0.0
	var tremble := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.004 * raise
	var elbow := Vector3(sgn * 0.3, -0.42, 0.06) + sway
	var wrist := Vector3(sgn * 0.21, -0.27 + raise * 0.08, -0.34 + raise * 0.06) + sway + tremble
	wrist.y -= drop * 0.4
	elbow.y -= drop * 0.4
	var split := 0.0
	match _phase:
		"windup": split = _k if active else 0.0
		"sweep": split = 1.0 if active else 0.0
		"recover": split = (1.0 - _k) if active else 0.0
	if side < _arms.size():
		_place_arm(side, elbow, wrist, sgn, split)
		var fwd2 := (wrist - elbow).normalized()
		if split > 0.0:
			_tentacle(elbow + fwd2 * ARM_HALF * 1.25, fwd2, sgn, split)
			if _phase == "sweep":
				var k2 := _k
				for g in 2:
					_k = maxf(k2 - 0.12 * (g + 1), 0.0)
					_tentacle(elbow + fwd2 * ARM_HALF * 1.25, fwd2, sgn, split * (0.55 - g * 0.2))
				_k = k2
		return
	# sleeve
	var sl := PackedVector3Array([elbow + Vector3(0, -0.05, 0.08), elbow, elbow.lerp(wrist, 0.55), wrist.lerp(elbow, 0.12)])
	var sr := PackedFloat32Array([0.058, 0.055, 0.047 + split * 0.01, 0.042 + split * 0.012])
	tube(_im_sleeve, sl, sr, 10)
	# hand: palm + fingers, curled; swollen flesh bursting from the cuff once it splits
	var fwd := (wrist - elbow).normalized()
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
		if _phase == "sweep":
			# motion smear: thinner copies trailing the swing
			var k := _k
			for g in 2:
				_k = maxf(k - 0.12 * (g + 1), 0.0)
				_tentacle(wrist, fwd, sgn, split * (0.55 - g * 0.2))
			_k = k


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


## The striking tentacle: grows from the wrist, coils back during the wind-up, whips right-to-left.
func _tentacle(base: Vector3, fwd: Vector3, sgn: float, split: float) -> void:
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var length := 0.0
	var ang := 0.0
	# the plane of the swing and its start / end angles per style
	var axis := Vector3.UP
	var a0 := 55.0 * sgn
	var a1 := -55.0 * sgn
	var back := 75.0 * sgn
	match _style:
		"rising":
			axis = Vector3(0.55 * sgn, 0.84, 0.0).normalized()
		"slam":
			axis = Vector3.RIGHT
			a0 = 70.0
			a1 = -32.0
			back = 100.0
	match _phase:
		"windup":
			length = lerpf(0.08, 0.8, _k)
			ang = deg_to_rad(lerpf(a0, back, _k))
		"sweep":
			length = 3.3 if _style != "slam" else 2.9
			var e := 1.0 - pow(1.0 - _k, 2.2)          # whips fast, then follows through
			ang = deg_to_rad(lerpf(a0, a1, e))
		"recover":
			length = lerpf(2.0, 0.0, _k)
			ang = deg_to_rad(a1 * 1.02)
	var n := 22
	var dir0 := fwd
	for s in n:
		var u := s / float(n - 1)
		var d: float = length * u
		var a: float = ang * (0.3 + u * 0.7)
		var coil := sin(u * 7.0 - _t * 9.0) * 0.06 * u * (1.0 if _phase == "windup" else 0.4)
		var dir := (Basis(axis, a) * Vector3(0, 0, -1)).normalized()
		var p := base + dir0 * minf(d, 0.08) + dir * maxf(d - 0.08, 0.0) + Vector3(coil, coil * 0.6 + sin(u * PI) * 0.12 * length * 0.3, 0)
		if _phase == "windup":
			p += Vector3(sgn * 0.2, 0.15, 0.25) * u * _k
		pts.append(p)
		radii.append(lerpf(0.055, 0.008, pow(u, 0.7)) * (0.6 + split * 0.4))
	tube(_im_flesh, pts, radii, 10)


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
