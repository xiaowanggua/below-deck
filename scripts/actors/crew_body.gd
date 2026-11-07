class_name CrewBody
extends Node3D
## Visual side of a crew member: a rigged character (tripo crew GLB, retargeted to Godot's humanoid
## profile on import) driven by an AnimationTree built here from the CC0 Universal Animation
## Library. Layers: locomotion blend space / full-body states, an upper-body pistol layer, one-shot
## fire / reload / hit. A SkeletonModifier3D adds head look-at, struggle tremor and the parasite's
## edits (a consumed arm collapses into a flesh stump). Possession shows as creeping veins.

const ANIM_FILES := ["res://assets/characters/anim/ual1.glb", "res://assets/characters/anim/ual2.glb"]
const FALLBACK := "res://assets/characters/anim/mannequin_female.glb"
const CREW_PATH := "res://assets/characters/crew_%s.glb"
const PISTOL := "res://assets/models/pistol.glb"
const UPPER := ["Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Little"]

static var _lib: AnimationLibrary
static var _noise: Texture2D

var model: Node3D
var skel: Skeleton3D
var tree: AnimationTree
var mods: CrewModifier
var pistol: Node3D
var muzzle: Node3D
var holster: Node3D
var hand: BoneAttachment3D
var meshes: Array[MeshInstance3D] = []
var overlay: ShaderMaterial
var height := 1.78
var pistol_in_hand := false
var holster_empty := false
var _base := "loco"
var _upper := "low"
var _work_node: AnimationNodeAnimation
var _flash: OmniLight3D
var _flash_t := 0.0
var _view_layer := 1
var ragdoll := false                ## the skeleton is driven by physics (until get-up, or for good)
var _sim: PhysicalBoneSimulator3D
var _pbs := {}                      ## bone name -> PhysicalBone3D


static func library() -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	for f: String in ANIM_FILES:
		if not ResourceLoader.exists(f):
			continue
		var inst := (load(f) as PackedScene).instantiate()
		for ap in inst.find_children("*", "AnimationPlayer", true, false):
			var p := ap as AnimationPlayer
			for n in p.get_animation_list():
				if _lib.has_animation(n):
					continue
				# the importer turns a "_Loop" suffix into loop mode and strips it; keep both names
				var a: Animation = p.get_animation(n).duplicate()
				_lib.add_animation(n, a)
				if a.loop_mode != Animation.LOOP_NONE and not _lib.has_animation(n + "_Loop"):
					_lib.add_animation(n + "_Loop", a)
		inst.free()
	# a few loops the library lacks
	for pair: Array in [["Interact", "Interact_Loop"], ["Fixing_Kneeling", "Fixing_Loop"], ["Hit_Knockback", "Struggle_Loop"], ["PickUp_Table", "Pick_Loop"]]:
		if _lib.has_animation(pair[0]):
			var l: Animation = _lib.get_animation(pair[0]).duplicate()
			l.loop_mode = Animation.LOOP_PINGPONG if pair[1] == "Struggle_Loop" else Animation.LOOP_LINEAR
			_lib.add_animation(pair[1], l)
	return _lib


static func work_anim(name: String) -> String:
	match name:
		"Interact": return "Interact_Loop"
		"Fixing_Kneeling": return "Fixing_Loop"
	return name


func setup(model_id: String, seed_v: int, h := 1.78) -> void:
	height = h
	var path := CREW_PATH % model_id
	if not ResourceLoader.exists(path):
		path = FALLBACK
	model = (load(path) as PackedScene).instantiate() as Node3D
	add_child(model)
	for ap in model.find_children("*", "AnimationPlayer", true, false):
		ap.free()
	skel = model.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skel == null:
		skel = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mi as MeshInstance3D)
	# scale to height, face Godot forward (-Z)
	var bb := AABB()
	for i in meshes.size():
		var m := meshes[i]
		var mb := m.get_aabb()
		bb = mb if i == 0 else bb.merge(mb)
	var s := h / maxf(bb.size.y, 0.01)
	model.scale = Vector3.ONE * s
	model.rotation.y = PI
	model.position.y = -bb.position.y * s
	# per-person variation
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var shade := rng.randf_range(0.82, 1.08)
	for m in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for si in m.get_surface_override_material_count():
			var base := m.get_active_material(si)
			if base is StandardMaterial3D:
				var dup := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = dup.albedo_color * Color(shade, shade * rng.randf_range(0.97, 1.02), shade * rng.randf_range(0.95, 1.03))
				if path == FALLBACK:
					dup.albedo_color = [Color(0.85, 0.42, 0.12), Color(0.18, 0.22, 0.32), Color(0.75, 0.75, 0.72), Color(0.3, 0.32, 0.26)][seed_v % 4]
				dup.roughness = maxf(dup.roughness, 0.55)
				m.set_surface_override_material(si, dup)
	_build_tree()
	mods = CrewModifier.new()
	skel.add_child(mods)
	_build_gear()
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.92, 0.8)
	_flash.omni_range = 6.0
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	add_child(_flash)


func _anim(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


func _build_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "Anim"
	add_child(tree)
	tree.add_animation_library("", library())
	tree.root_node = tree.get_path_to(model)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.add_blend_point(_anim("Idle_Loop"), 0.0, -1, &"idle")
	loco.add_blend_point(_anim("Walk_Loop"), 1.35, -1, &"walk")
	loco.add_blend_point(_anim("Jog_Fwd_Loop"), 3.3, -1, &"jog")
	loco.add_blend_point(_anim("Sprint_Loop"), 5.6, -1, &"sprint")
	loco.min_space = 0.0
	loco.max_space = 6.0
	bt.add_node("loco", loco)
	_work_node = _anim("Idle_Loop")
	bt.add_node("work", _work_node)
	bt.add_node("crouch", _anim("Crouch_Idle_Loop"))
	bt.add_node("dead", _anim("Death01"))
	bt.add_node("struggle", _anim("Struggle_Loop"))
	bt.add_node("search", _anim("Idle_Loop"))
	bt.add_node("getup", _anim("LayToIdle"))
	var base := AnimationNodeTransition.new()
	base.xfade_time = 0.35
	for n in ["loco", "work", "crouch", "dead", "struggle", "search", "getup"]:
		base.add_input(n)
	bt.add_node("base", base)
	for i in base.get_input_count():
		bt.connect_node("base", i, base.get_input_name(i))
	# upper body pistol layer
	var up := AnimationNodeTransition.new()
	up.xfade_time = 0.2
	up.add_input("low")
	up.add_input("aim")
	bt.add_node("upper", up)
	bt.add_node("gun_low", _anim("Pistol_Idle_Loop"))
	bt.add_node("gun_aim", _anim("Pistol_Aim_Neutral"))
	bt.connect_node("upper", 0, "gun_low")
	bt.connect_node("upper", 1, "gun_aim")
	for os: Array in [["fire", "Pistol_Shoot", "upper"], ["reload", "Pistol_Reload", "fire"]]:
		var o := AnimationNodeOneShot.new()
		o.fadein_time = 0.06
		o.fadeout_time = 0.15
		bt.add_node(os[0], o)
		bt.add_node(os[0] + "_a", _anim(os[1]))
		bt.connect_node(os[0], 0, os[2])
		bt.connect_node(os[0], 1, os[0] + "_a")
	var gun := AnimationNodeBlend2.new()
	gun.filter_enabled = true
	for bn in UPPER:
		gun.set_filter_path(NodePath("%GeneralSkeleton:" + bn), true)
	for side in ["Left", "Right"]:
		for f in FINGERS:
			for part in ["Metacarpal", "Proximal", "Intermediate", "Distal"]:
				gun.set_filter_path(NodePath("%%GeneralSkeleton:%s%s%s" % [side, f, part]), true)
	bt.add_node("gun", gun)
	bt.connect_node("gun", 0, "base")
	bt.connect_node("gun", 1, "reload")
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = 0.05
	hit.fadeout_time = 0.2
	hit.filter_enabled = true
	for bn in UPPER:
		hit.set_filter_path(NodePath("%GeneralSkeleton:" + bn), true)
	bt.add_node("hit", hit)
	bt.add_node("hit_a", _anim("Hit_Chest"))
	bt.connect_node("hit", 0, "gun")
	bt.connect_node("hit", 1, "hit_a")
	var speed := AnimationNodeTimeScale.new()
	bt.add_node("speed", speed)
	bt.connect_node("speed", 0, "hit")
	bt.connect_node("output", 0, "speed")
	tree.tree_root = bt
	tree.active = true
	tree.set("parameters/speed/scale", 1.0)
	# transitions output nothing until they get a first request
	tree.set("parameters/base/transition_request", "loco")
	tree.set("parameters/upper/transition_request", "low")


func _build_gear() -> void:
	# holster on the right hip, pistol inside; positions from the rest pose so any rig works
	var hips := skel.find_bone("Hips")
	var rh := skel.find_bone("RightHand")
	if hips < 0 or rh < 0:
		return
	var hold := BoneAttachment3D.new()
	hold.bone_name = "Hips"
	skel.add_child(hold)
	holster = Node3D.new()
	hold.add_child(holster)
	var hips_rest := skel.get_bone_global_rest(hips)
	# the model faces +Z in its own space: its right side is -X
	var hip_pt := hips_rest.origin + Vector3(-0.19, -0.1, 0.02) / model.scale.x
	holster.transform = hips_rest.affine_inverse() * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / model.scale.x), hip_pt)
	var hk := Kit.new(MatLib.new())
	hk.box(&"leather", Vector3(0, -0.04, 0), Vector3(0.05, 0.16, 0.11), Basis.IDENTITY, false)
	hk.box(&"leather", Vector3(0, 0.06, 0.0), Vector3(0.06, 0.03, 0.12), Basis.IDENTITY, false)
	var hm := MeshInstance3D.new()
	hm.mesh = hk.build_mesh()
	holster.add_child(hm)
	pistol = _make_pistol()
	holster.add_child(pistol)
	pistol.transform = _holster_pose()
	hand = BoneAttachment3D.new()
	hand.bone_name = "RightHand"
	skel.add_child(hand)
	var hand_grip := Node3D.new()
	hand_grip.name = "Grip"
	hand.add_child(hand_grip)
	var hr := skel.get_bone_global_rest(rh)
	var mid := skel.find_bone("RightMiddleProximal")
	var fingers := (skel.get_bone_global_rest(mid).origin - hr.origin).normalized() if mid >= 0 else Vector3.LEFT
	var grip_pt := hr.origin + fingers * (0.05 / model.scale.x) + Vector3(0, -0.02, 0) / model.scale.x
	# barrel forward (+Z of the model), grip down
	var gb := Basis.looking_at(Vector3(0, 0, 1), Vector3.UP).scaled(Vector3.ONE / model.scale.x)
	hand_grip.transform = hr.affine_inverse() * Transform3D(gb, grip_pt)


func _holster_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.02, 0))


func _make_pistol() -> Node3D:
	var root := Node3D.new()
	root.name = "Pistol"
	if ResourceLoader.exists(PISTOL):
		var inst := (load(PISTOL) as PackedScene).instantiate() as Node3D
		var holder := Node3D.new()
		holder.add_child(inst)
		inst.rotation.y = deg_to_rad(ShipBuilder.MODEL_FRONT_YAW)
		var bb := ShipBuilder._aabb_of(holder)
		var s := 0.19 / maxf(maxf(bb.size.x, bb.size.z), 0.01)
		inst.scale = Vector3.ONE * s
		inst.position = -bb.get_center() * s
		root.add_child(holder)
	else:
		var k := Kit.new(MatLib.new())
		k.box(&"paint_black", Vector3(0, 0.0, -0.05), Vector3(0.03, 0.035, 0.17), Basis.IDENTITY, false)
		k.box(&"paint_black", Vector3(0, -0.055, 0.0), Vector3(0.028, 0.09, 0.035), Basis(Vector3.RIGHT, -0.25), false)
		var mi := MeshInstance3D.new()
		mi.mesh = k.build_mesh()
		root.add_child(mi)
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.0, -0.15)
	root.add_child(muzzle)
	return root


# ------------------------------------------------------------------ control

func set_speed(v: float) -> void:
	if ragdoll:
		return
	tree.set("parameters/loco/blend_position", v)


func set_base(state: String) -> void:
	if ragdoll or state == _base:
		return
	_base = state
	tree.set("parameters/base/transition_request", state)


func set_work_anim(anim: String) -> void:
	_work_node.animation = work_anim(anim)


func set_gun(amount: float, aim: bool) -> void:
	if ragdoll:
		return
	tree.set("parameters/gun/blend_amount", amount)
	var u := "aim" if aim else "low"
	if u != _upper:
		_upper = u
		tree.set("parameters/upper/transition_request", u)
	var want_hand := amount > 0.5 and not holster_empty
	if want_hand != pistol_in_hand and pistol and is_instance_valid(pistol):
		pistol_in_hand = want_hand
		pistol.reparent(hand.get_node("Grip") if want_hand else holster, false)
		pistol.transform = Transform3D.IDENTITY if want_hand else _holster_pose()


func fire() -> void:
	tree.set("parameters/fire/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if muzzle and is_instance_valid(muzzle):
		_flash.global_position = muzzle.global_position
		if _flare == null:
			_flare = _make_flare()
		_flare.global_position = muzzle.global_position
		_flare.visible = true
		_flare.scale = Vector3.ONE * randf_range(0.8, 1.3)
		(_flare.get_child(0) as Node3D).rotation.z = randf() * TAU
	_flash.light_energy = 4.0
	_flash_t = 0.06


var _flare: Node3D

## Muzzle flash: a hot core and a ragged star of flame, camera-facing, additive.
func _make_flare() -> Node3D:
	var root := Node3D.new()
	root.top_level = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _flare_tex()
	mat.albedo_color = Color(1.0, 0.82, 0.55)
	mat.no_depth_test = false
	var star := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	qm.material = mat
	star.mesh = qm
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(star)
	root.visible = false
	add_child(root)
	return root


static var _flare_t: Texture2D

static func _flare_tex() -> Texture2D:
	if _flare_t:
		return _flare_t
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r := d.length()
			var a := atan2(d.y, d.x)
			var spikes := pow(absf(cos(a * 3.0)), 12.0) * 0.8 + pow(absf(cos(a * 3.0 + 0.5)), 30.0) * 0.5
			var v := clampf(exp(-r * 6.0) * 1.4 + spikes * clampf(1.0 - r, 0.0, 1.0), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.9 - r * 0.3, 0.7 - r * 0.5, v))
	_flare_t = ImageTexture.create_from_image(img)
	return _flare_t


func reload() -> void:
	tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func hit() -> void:
	tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func time_scale(v: float) -> void:
	tree.set("parameters/speed/scale", v)


func look_at_world(p: Variant) -> void:
	mods.look_target = p


func muzzle_pos() -> Vector3:
	if muzzle and is_instance_valid(muzzle) and pistol_in_hand:
		return muzzle.global_position
	return global_position + Vector3(0, height * 0.82, 0) - global_basis.z * 0.4


func head_pos() -> Vector3:
	var i := skel.find_bone("Head")
	if i >= 0:
		return skel.global_transform * skel.get_bone_global_pose(i).origin
	return global_position + Vector3(0, height * 0.92, 0)


func bone_world(name: String) -> Vector3:
	var i := skel.find_bone(name)
	if i < 0:
		return global_position + Vector3(0, height * 0.75, 0)
	return skel.global_transform * skel.get_bone_global_pose(i).origin


## The pistol leaves the holster for good: it falls to the deck as a physics prop.
func drop_pistol(out_dir: Vector3) -> void:
	if holster_empty or pistol == null:
		return
	holster_empty = true
	var at := pistol.global_transform
	var body := RigidBody3D.new()
	body.mass = 0.9
	body.collision_layer = 0
	body.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.04, 0.12, 0.19)
	cs.shape = bs
	body.add_child(cs)
	get_tree().current_scene.add_child(body)
	body.global_transform = at
	pistol.reparent(body, true)
	for v in pistol.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = 1
	body.linear_velocity = out_dir * 2.2 + Vector3.UP * 1.5
	body.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	body.add_to_group(&"zone_temp")
	Sfx.play_at("pistol_drop", at.origin, -4.0)
	pistol = null
	pistol_in_hand = false


func set_infection(amount: float, pulse := 1.0) -> void:
	if amount <= 0.0:
		for m in meshes:
			m.material_overlay = null
		overlay = null
		_xray = -1.0
		return
	if overlay == null:
		overlay = ShaderMaterial.new()
		overlay.shader = preload("res://shaders/parasite_overlay.gdshader")
		if _noise == null:
			_noise = load("res://assets/generated/noise_rgba.png")
		overlay.set_shader_parameter("noise_tex", _noise)
		var inv := 1.0 / model.scale.x
		overlay.set_shader_parameter("origin_l", Vector3(0.0, height * 0.86, -0.05) * inv)
		overlay.set_shader_parameter("origin_r", Vector3(0.0, height * 0.86, -0.05) * inv)
		for m in meshes:
			m.material_overlay = overlay
	overlay.set_shader_parameter("amount", amount / model.scale.x)
	overlay.set_shader_parameter("pulse", pulse)


## White silhouette line drawn where walls hide the body (the parasite's sense of nearby prey).
## 0 hides it.
static var _xray_mat: ShaderMaterial
var _xray := -1.0

func set_xray(v: float) -> void:
	if overlay != null or absf(v - _xray) < 0.02:
		return
	_xray = v
	if v <= 0.0:
		for m in meshes:
			m.material_overlay = null
		return
	if _xray_mat == null:
		_xray_mat = ShaderMaterial.new()
		_xray_mat.shader = preload("res://shaders/xray_mask.gdshader")
		_xray_mat.render_priority = 10
		var line := ShaderMaterial.new()
		line.shader = preload("res://shaders/xray_outline.gdshader")
		line.render_priority = 11
		_xray_mat.next_pass = line
	for m in meshes:
		if m.material_overlay != _xray_mat:
			m.material_overlay = _xray_mat
		m.set_instance_shader_parameter(&"xray", v)


## Arm side: 0 right, 1 left. Collapses the arm and leaves a flesh stump at the shoulder.
func consume_arm(side: int) -> void:
	mods.removed[side] = true
	var bone := "RightUpperArm" if side == 0 else "LeftUpperArm"
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	skel.add_child(att)
	var stump := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075 / model.scale.x
	sm.height = 0.16 / model.scale.x
	stump.mesh = sm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/flesh.gdshader")
	if _noise == null:
		_noise = load("res://assets/generated/noise_rgba.png")
	mat.set_shader_parameter("noise_tex", _noise)
	mat.set_shader_parameter("pulse", 1.0)
	stump.material_override = mat
	stump.layers = _view_layer
	att.add_child(stump)
	if overlay:
		overlay.set_shader_parameter("origin_r" if side == 0 else "origin_l", skel.get_bone_global_rest(skel.find_bone(bone)).origin)


## Layer 2 hides everything the body carries from the possessing player's own camera.
func set_view_layer(layer: int) -> void:
	_view_layer = layer
	for v in find_children("*", "VisualInstance3D", true, false):
		if v is GeometryInstance3D:
			(v as VisualInstance3D).layers = layer


func set_struggle(v: float) -> void:
	mods.tremor = v


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash.light_energy = 0.0
			if _flare:
				_flare.visible = false


# ------------------------------------------------------------------ ragdoll

## The bones that get a physics body, with the bone the segment runs towards, the capsule radius
## (metres), extra length past the child joint (hands, feet, head) and the body's mass.
const RAG := [
	["pelvis", "spine_01", 0.115, 0.0, 12.0],
	["spine_01", "spine_02", 0.11, 0.0, 8.0],
	["spine_02", "spine_03", 0.11, 0.0, 8.0],
	["spine_03", "neck_01", 0.095, 0.0, 6.0],
	["neck_01", "head", 0.05, 0.0, 1.2],
	["head", "", 0.085, 0.16, 5.0],
	["clavicle_l", "upperarm_l", 0.045, 0.0, 1.0],
	["upperarm_l", "lowerarm_l", 0.05, 0.0, 2.4],
	["lowerarm_l", "hand_l", 0.042, 0.0, 1.5],
	["hand_l", "", 0.034, 0.1, 0.5],
	["clavicle_r", "upperarm_r", 0.045, 0.0, 1.0],
	["upperarm_r", "lowerarm_r", 0.05, 0.0, 2.4],
	["lowerarm_r", "hand_r", 0.042, 0.0, 1.5],
	["hand_r", "", 0.034, 0.1, 0.5],
	["thigh_l", "calf_l", 0.075, 0.0, 8.0],
	["calf_l", "foot_l", 0.06, 0.0, 3.5],
	["foot_l", "ball_l", 0.048, 0.08, 1.2],
	["thigh_r", "calf_r", 0.075, 0.0, 8.0],
	["calf_r", "foot_r", 0.06, 0.0, 3.5],
	["foot_r", "ball_r", 0.048, 0.08, 1.2],
]


## Turns the skeleton physical: every listed bone becomes a capsule, pinned to its parent bone.
## Returns false when this skeleton doesn't have the crew bones (the caller keeps the old
## animation-based fall).
func _ensure_sim() -> bool:
	if _sim != null:
		return not _pbs.is_empty()
	_sim = PhysicalBoneSimulator3D.new()
	_sim.name = "Ragdoll"
	skel.add_child(_sim)
	var s := model.scale.x if model.scale.x > 0.01 else 1.0
	for row: Array in RAG:
		var bone_name: String = row[0]
		var bi := skel.find_bone(bone_name)
		if bi < 0:
			continue
		var r: float = row[2] / s
		var seg: Vector3
		var tail := String(row[1])
		if tail != "" and skel.find_bone(tail) >= 0:
			seg = skel.get_bone_global_pose(bi).affine_inverse() * skel.get_bone_global_pose(skel.find_bone(tail)).origin
		elif bi > 0:
			# no child to aim at: run on past the joint the way the parent came in
			var pi := skel.get_bone_parent(bi)
			var dir := skel.get_bone_global_pose(pi).origin - skel.get_bone_global_pose(bi).origin
			seg = dir.normalized() * 0.0
			seg = (skel.get_bone_global_pose(bi).basis.inverse() * dir.normalized()) * float(row[3]) / s
		else:
			continue
		var extra: float = row[3] / s
		if seg.length() < 0.001:
			continue
		if extra > 0.0:
			seg += seg.normalized() * extra
		var pb := PhysicalBone3D.new()
		pb.name = "PB_%s" % bone_name
		pb.bone_name = skel.get_bone_name(bi)
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE if bone_name == "pelvis" else PhysicalBone3D.JOINT_TYPE_PIN
		pb.mass = float(row[4])
		pb.friction = 0.9
		pb.bounce = 0.0
		pb.linear_damp = 0.25
		pb.angular_damp = 0.7
		pb.collision_layer = 0
		pb.collision_mask = 1
		_sim.add_child(pb)
		var cap := CapsuleShape3D.new()
		cap.radius = r
		cap.height = seg.length() + r * 1.6
		var cs := CollisionShape3D.new()
		cs.shape = cap
		var y := seg.normalized()
		var helper := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
		var x := y.cross(helper).normalized()
		cs.transform = Transform3D(Basis(x, y, x.cross(y)), seg * 0.5)
		pb.add_child(cs)
		_pbs[bone_name] = pb
	return _pbs.size() >= 6


## Drop the body: the animation stops, the bones take over, and `dir` (away from the blow) with
## `speed` in m/s throws it. Returns false if the skeleton couldn't be made physical.
func start_ragdoll(dir: Vector3, speed := 2.0) -> bool:
	if ragdoll:
		return true
	if not _ensure_sim():
		return false
	tree.active = false
	if mods:
		mods.active = false          # head-look / tremor edits would fight the physics pose
	_sim.physical_bones_start_simulation()
	ragdoll = true
	var d := dir
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else -global_basis.z
	var up := clampf(speed * 0.12, 0.0, 0.8)
	for bn: String in ["spine_03", "pelvis", "head", "thigh_l", "thigh_r"]:
		var pb: PhysicalBone3D = _pbs.get(bn)
		if pb == null:
			continue
		var m := pb.mass
		var k := 0.55 if bn == "head" else 1.0
		var imp := d * speed * m * 0.45 * k + Vector3(0, speed * m * 0.09, 0)
		pb.apply_central_impulse(imp)
		# a little spin where it was struck
		pb.apply_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.08 / maxf(model.scale.x, 0.01), Vector3(randf_range(-1, 1), up, randf_range(-1, 1)) * m * speed * 0.12 * k)
	return true


## Back to the animation (getting up): the bones stop and the pose snaps home.
func stop_ragdoll() -> void:
	if not ragdoll:
		return
	ragdoll = false
	if _sim:
		_sim.physical_bones_stop_simulation()
	tree.active = true
	if mods:
		mods.active = true
