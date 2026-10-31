class_name CrewModifier
extends SkeletonModifier3D
## Runs after the animation each frame: turns head and neck towards a look target, adds a tremor
## while the body is being taken over, and collapses arms the parasite has spent.

var look_target: Variant = null      ## Vector3 world position or null
var tremor := 0.0
var removed := [false, false]        ## right, left
var _look_w := 0.0
var _t := 0.0
var _ids := {}
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 2.5


func _bone(n: String) -> int:
	if not _ids.has(n):
		_ids[n] = get_skeleton().find_bone(n)
	return _ids[n]


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var dt := get_process_delta_time()
	_t += dt
	_look_w = move_toward(_look_w, 1.0 if look_target != null else 0.0, dt * 2.5)
	if _look_w > 0.001 and look_target != null:
		var target_l: Vector3 = sk.global_transform.affine_inverse() * (look_target as Vector3)
		_aim_bone(sk, _bone("Neck"), target_l, 0.4 * _look_w, 45.0)
		_aim_bone(sk, _bone("Head"), target_l, 0.75 * _look_w, 60.0)
	if tremor > 0.0:
		for n in ["Spine", "Chest", "Neck", "Head", "LeftUpperArm", "RightUpperArm"]:
			var i := _bone(n)
			if i < 0:
				continue
			var j := Vector3(_noise.get_noise_2d(_t * 9.0, i * 13.0), _noise.get_noise_2d(i * 7.0, _t * 9.0), _noise.get_noise_2d(_t * 7.0, i * 3.0)) * 0.35 * tremor
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion.from_euler(j))
	for side in 2:
		if removed[side]:
			var i := _bone("RightUpperArm" if side == 0 else "LeftUpperArm")
			if i >= 0:
				sk.set_bone_pose_scale(i, Vector3.ONE * 0.001)


## Rotate bone so its rest-forward (the model's +Z at rest) points at target, clamped.
func _aim_bone(sk: Skeleton3D, i: int, target: Vector3, weight: float, max_deg: float) -> void:
	if i < 0:
		return
	var rest := sk.get_bone_global_rest(i)
	var local_fwd := (rest.basis.inverse() * Vector3(0, 0, 1)).normalized()
	var g := sk.get_bone_global_pose(i)
	var cur := (g.basis * local_fwd).normalized()
	var want := (target - g.origin).normalized()
	var ang := cur.angle_to(want)
	if ang < 0.001:
		return
	var axis := cur.cross(want).normalized()
	if not axis.is_normalized():
		return
	var q := Quaternion(axis, minf(ang, deg_to_rad(max_deg)) * weight)
	var new_g := Basis(q) * g.basis
	var p := sk.get_bone_parent(i)
	var parent_b := sk.get_bone_global_pose(p).basis if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (parent_b.inverse() * new_g).get_rotation_quaternion())
