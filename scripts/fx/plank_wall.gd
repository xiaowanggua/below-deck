extends Node3D
## A doorway boarded up with nailed planks (door style "planks"). It blocks the way and the crew's
## navmesh. The host breaks it: a sweep cracks it (hp 2), a dash strike or a tentacle shot smashes
## it outright. Any blow kills whoever stands pressed against the far side of the boards. The crew
## never break it themselves; once it's down the zone re-bakes its navmesh and they walk through.
## Local frame: X across the opening, Y up, Z along the doorway (either side may be the front).

var width := 1.4
var height := 2.0
var mats: MatLib
var zone := -1
var seed_v := 0
var hp := 2
var broken := false

var _body: StaticBody3D
var _boards: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group(&"plank")
	if mats == null:
		mats = MatLib.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.set_meta(&"surface", Kit.SURF_WOOD)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.16)
	cs.shape = bs
	cs.position = Vector3(0, height * 0.5, 0)
	_body.add_child(cs)
	add_child(_body)
	# two battens behind the boards
	var k := Kit.new(mats)
	for sx: float in [-1.0, 1.0]:
		k.box(&"wood", Vector3(sx * (width * 0.5 - 0.07), height * 0.5, -0.04), Vector3(0.08, height, 0.06), Basis.IDENTITY, false)
	var mi := MeshInstance3D.new()
	mi.mesh = k.build_mesh()
	add_child(mi)
	_boards.append(mi)
	# boards across, gaps between them (you can see the crew through), each nailed at both ends
	var n := maxi(4, int(height / 0.34))
	for i in n:
		var kb := Kit.new(mats)
		var bh := rng.randf_range(0.15, 0.21)
		var bw := width + rng.randf_range(0.12, 0.3)
		kb.push_tint(Color.from_hsv(0.08, rng.randf_range(0.25, 0.4), rng.randf_range(0.55, 0.85)))
		kb.box(&"wood", Vector3.ZERO, Vector3(bw, bh, 0.035), Basis.IDENTITY, false)
		kb.pop_tint()
		for sx: float in [-1.0, 1.0]:
			kb.cyl(&"galv", Vector3(sx * (width * 0.5 - 0.07), 0.03, 0.015), Vector3(sx * (width * 0.5 - 0.07), 0.03, 0.028), 0.008, 6)
			kb.cyl(&"galv", Vector3(sx * (width * 0.5 - 0.07), -0.03, 0.015), Vector3(sx * (width * 0.5 - 0.07), -0.03, 0.028), 0.008, 6)
		var bm := MeshInstance3D.new()
		bm.mesh = kb.build_mesh()
		bm.position = Vector3(rng.randf_range(-0.06, 0.06), lerpf(0.25, height - 0.2, float(i) / (n - 1)), 0.03)
		bm.rotation.z = rng.randf_range(-0.1, 0.1)
		add_child(bm)
		_boards.append(bm)


## A host blow from `from`. power 1 = sweep, 2 = dash strike / tentacle shot. Returns the crew it
## killed through the boards.
func strike(power: int, from: Vector3) -> Array:
	var killed: Array = []
	if broken:
		return killed
	var n := global_basis.z
	var side := signf((from - global_position).dot(n))
	if side == 0.0:
		side = 1.0
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if not cr.alive or cr.state == Crew.S.HOST:
			continue
		var rel := cr.global_position - global_position
		var depth := -rel.dot(n) * side
		if depth > 0.0 and depth < 1.4 and absf(rel.dot(global_basis.x)) < width * 0.5 + 0.4 and absf(rel.y) < 1.0:
			cr.kill("stab", -n * side)
			if Game.director:
				Game.director.call(&"gore", cr, -n * side)
			killed.append(cr)
	hp -= power
	if hp <= 0:
		_break(from)
	else:
		_crack()
	return killed


func _crack() -> void:
	FxUtil.snd(["wood_hit", "hit_metal"], global_position + Vector3(0, 1.0, 0), 0.0, 0.8)
	for i in 2:
		var b := _boards[randi_range(1, _boards.size() - 1)]
		b.rotation.z += randf_range(-0.25, 0.25)
		b.position += Vector3(0, randf_range(-0.05, 0.05), randf_range(-0.04, 0.04))
	FxUtil.particles(get_parent(), global_position + Vector3(0, 1.0, 0), {amount = 14, life = 0.8, size = 0.06, speed = [1.0, 3.0],
		spread = 70.0, gravity = Vector3(0, -9.0, 0), box = Vector3(width * 0.4, 0.6, 0.05), color = Color(0.45, 0.33, 0.2, 1.0), scale_end = 1.0})


func _break(from: Vector3) -> void:
	broken = true
	remove_from_group(&"plank")
	_body.queue_free()
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else global_basis.z
	var scene := get_parent()
	for b in _boards:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 3.0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(width * 0.8, 0.12, 0.04) if b != _boards[0] else Vector3(width, 0.1, 0.1)
		cs.shape = bs
		rb.add_child(cs)
		scene.add_child(rb)
		rb.global_transform = b.global_transform
		b.reparent(rb, true)
		rb.linear_velocity = away * randf_range(3.0, 6.5) + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), 0)
		rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		rb.add_to_group(&"zone_temp")
	FxUtil.snd(["wood_break", "body_fall"], global_position + Vector3(0, 1.0, 0), 3.0, 0.9)
	FxUtil.snd(["wood_hit", "hit_metal"], global_position + Vector3(0, 1.0, 0), -2.0, 0.7)
	FxUtil.dust(scene, global_position + Vector3(0, 1.0, 0) + away * 0.4, Vector3(width * 0.5, 0.8, 0.2), 26)
	FxUtil.particles(scene, global_position + Vector3(0, 1.0, 0), {amount = 40, life = 1.0, size = 0.07, speed = [2.0, 6.0],
		dir = away, spread = 60.0, gravity = Vector3(0, -9.0, 0), box = Vector3(width * 0.4, 0.8, 0.05), color = Color(0.45, 0.33, 0.2, 1.0), scale_end = 1.0})
	if Game.director:
		Game.director.call(&"noise", global_position, 10.0, "impact", null)
		var ship: ShipBuilder = Game.director.get(&"ship")
		if ship and zone >= 0:
			ship.nav_set(zone, self, PackedVector3Array())
