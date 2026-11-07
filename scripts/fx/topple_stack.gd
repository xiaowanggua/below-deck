extends Node3D
## A tall stack of lashed crates that the host can shove over (E). It tips away from the pusher
## along whichever of its sides faces most away from them, hinging on the bottom edge, and comes
## down hard: crew under it die, crew at its edges are knocked flat. The crash carries far.
## Afterwards it lies where it fell and the zone's navmesh is re-baked around it.

var size := Vector3(1.3, 2.6, 1.3)        ## w, h, d
var mats: MatLib
var zone := -1
var seed_v := 0
var style := "item"                       ## hands only
var fallen := false

var _pivot: Node3D
var _body: AnimatableBody3D


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(&"push")
	if mats == null:
		mats = MatLib.new()
	_pivot = Node3D.new()
	add_child(_pivot)
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.set_meta(&"surface", Kit.SURF_WOOD)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, size.y * 0.5, 0)
	_body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = stack_mesh(mats, size, seed_v)
	_body.add_child(mi)
	_pivot.add_child(_body)


## Crates of a few sizes stacked on a pallet, a strap round the top, a little out of true.
static func stack_mesh(m: MatLib, s: Vector3, sd: int) -> ArrayMesh:
	var k := Kit.new(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	k.box(&"wood", Vector3(0, 0.07, 0), Vector3(s.x, 0.14, s.z), Basis.IDENTITY, false)
	var y := 0.14
	var layers := maxi(2, int((s.y - 0.14) / 0.62))
	var lh := (s.y - 0.14) / layers
	for i in layers:
		var off := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
		var shrink := rng.randf_range(0.0, 0.08)
		k.push_tint(Color.from_hsv(0.08, rng.randf_range(0.25, 0.45), rng.randf_range(0.6, 0.9)))
		k.box(&"wood", Vector3(0, y + lh * 0.5, 0) + off, Vector3(s.x - 0.04 - shrink, lh - 0.02, s.z - 0.04 - shrink), Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)), false)
		k.pop_tint()
		# battens on the crate faces
		for sx: float in [-1.0, 1.0]:
			k.box(&"wood", Vector3(sx * (s.x * 0.5 - 0.02 - shrink * 0.5), y + lh * 0.5, 0) + off, Vector3(0.03, lh - 0.06, s.z * 0.8), Basis.IDENTITY, false)
		y += lh
	for z: float in [-0.25, 0.25]:
		k.box(&"paint_black", Vector3(0, s.y * 0.5, z * s.z), Vector3(s.x + 0.02, s.y - 0.1, 0.03), Basis.IDENTITY, false)
	return k.build_mesh()


func interact() -> void:
	if Game.player and Game.player.get(&"form") == "host":
		Game.player.call(&"_tentacle_use", self)


## Shoved by the host's tentacles from `from`: it tips over a moment later.
func push_from(from: Vector3) -> void:
	if fallen:
		return
	fallen = true
	remove_from_group(&"interactable")
	remove_from_group(&"push")
	await get_tree().create_timer(0.28, false).timeout
	topple(global_position - from)


## Tip over roughly along `dir` (world, horizontal).
func topple(dir: Vector3) -> void:
	dir.y = 0.0
	var local := global_basis.inverse() * dir.normalized()
	var axis := Vector3.RIGHT
	var edge := Vector3.ZERO
	var ang := PI * 0.5
	if absf(local.x) > absf(local.z):
		var sx := signf(local.x)
		edge = Vector3(sx * size.x * 0.5, 0, 0)
		axis = Vector3.BACK
		ang = -sx * PI * 0.5
	else:
		var sz := signf(local.z)
		edge = Vector3(0, 0, sz * size.z * 0.5)
		axis = Vector3.RIGHT
		ang = sz * PI * 0.5
	_pivot.position = edge
	_body.position = -edge
	FxUtil.snd(["creak", "hit_metal"], global_position + Vector3(0, size.y, 0), -2.0, 0.6)
	# no collision while it swings down, or it would shove the people under it aside first
	_body.collision_layer = 0
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: _pivot.basis = Basis(axis, a), 0.0, ang * 0.985, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_landed.bind(edge, ang, axis))
	tw.tween_method(func(a: float) -> void: _pivot.basis = Basis(axis, a), ang * 0.985, ang * 0.94, 0.08)
	tw.tween_method(func(a: float) -> void: _pivot.basis = Basis(axis, a), ang * 0.94, ang * 0.985, 0.12)


func _landed(edge: Vector3, ang: float, axis: Vector3) -> void:
	_body.collision_layer = 1
	var fdir := global_basis * (edge.normalized())
	fdir.y = 0.0
	fdir = fdir.normalized()
	var perp := Vector3(-fdir.z, 0, fdir.x)
	var hinge := global_transform * edge
	var half_w := (size.z if absf(edge.x) > 0.0 else size.x) * 0.5
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if not cr.alive or cr.state == Crew.S.HOST:
			continue
		var rel := cr.global_position - hinge
		if absf(rel.y) > 1.2:
			continue
		var along := rel.dot(fdir)
		var lat := absf(rel.dot(perp))
		if along > -0.1 and along < size.y + 0.2 and lat < half_w + 0.25:
			cr.kill("crush", fdir)
		elif along > -0.5 and along < size.y + 1.0 and lat < half_w + 1.0:
			cr.call(&"knock_down", (cr.global_position - hinge).normalized(), 1.0)
	var mid := hinge + fdir * size.y * 0.5 + Vector3(0, 0.2, 0)
	FxUtil.snd(["crate_crash", "body_fall"], mid, 6.0, 0.8)
	FxUtil.snd(["hit_metal"], mid, 0.0, 0.5)
	FxUtil.dust(get_parent(), mid, Vector3(size.y * 0.5 * absf(fdir.x) + half_w * absf(perp.x), 0.1, size.y * 0.5 * absf(fdir.z) + half_w * absf(perp.z)), 40)
	var p := Game.player
	if p and (p as Node3D).global_position.distance_to(mid) < 12.0:
		p.call(&"jolt", 0.45)
	if Game.director:
		Game.director.call(&"noise", mid, 16.0, "impact", null)
		var ship: ShipBuilder = Game.director.get(&"ship")
		if ship and zone >= 0:
			var lay := Basis(axis, ang)
			var b := global_basis * lay
			var center := global_transform * (edge + lay * (-edge + Vector3(0, size.y * 0.5, 0)))
			ship.nav_set(zone, self, ship.nav_box_faces(center, size, b))
