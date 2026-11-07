class_name GasCan
extends RigidBody3D
## A jerrycan of fuel. The host picks it up with E and throws it with the primary button. It
## bursts where it lands (or on whoever it hits), the spill catches fire and about two seconds
## later it explodes: everyone within 4.5 m with a clear line to it dies, the player too gets hurt
## up close. A sweep that catches a can bursts it; a tentacle shot sets it off at once. Other cans
## nearby go up with it. Fire and blast may be warm-coloured (the one exception to the cold light).

const BLAST := 4.5
const FUSE := 2.0
const BURN_R := 1.5

var mats: MatLib
var style := "item"          ## hands only: the parasite can't pick it up
var state := "idle"          ## idle, carried, thrown, burning, spent
var thrower: Node3D = null   ## the host that threw it (the crew it hits turn on that body)

var _mesh: MeshInstance3D
var _cs: CollisionShape3D
var _fuse := 0.0
var _tick := 0.0
var _fire: Node3D
var _light: OmniLight3D
var _audio: AudioStreamPlayer3D
var _t := 0.0


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(&"gas_can")
	collision_layer = 1
	collision_mask = 1 | 8
	mass = 14.0
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	body_entered.connect(_on_body)
	_cs = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.18, 0.46, 0.35)
	_cs.shape = bs
	_cs.position = Vector3(0, 0.23, 0)
	add_child(_cs)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = can_mesh(mats if mats else MatLib.new())
	add_child(_mesh)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 4.0
	add_child(_audio)


## The jerrycan: pressed-steel body with the X stiffener, three-bar handle, spout cap.
static func can_mesh(m: MatLib) -> ArrayMesh:
	var k := Kit.new(m)
	k.push_tint(Color(0.95, 0.3, 0.2))
	k.box(&"paint_red", Vector3(0, 0.2, 0), Vector3(0.17, 0.38, 0.34), Basis.IDENTITY, false)
	k.box(&"paint_red", Vector3(0, 0.405, -0.02), Vector3(0.15, 0.035, 0.28), Basis.IDENTITY, false)
	for sx: float in [-1.0, 1.0]:
		for d: float in [-1.0, 1.0]:
			k.box(&"paint_red", Vector3(sx * 0.087, 0.2, 0), Vector3(0.012, 0.03, 0.4), Basis(Vector3.RIGHT, atan2(0.3, 0.26) * d), false)
	for z: float in [-0.1, 0.0, 0.1]:
		k.box(&"paint_red", Vector3(0, 0.45, z - 0.04), Vector3(0.028, 0.06, 0.03), Basis.IDENTITY, false)
	k.box(&"paint_red", Vector3(0, 0.485, -0.04), Vector3(0.03, 0.026, 0.26), Basis.IDENTITY, false)
	k.pop_tint()
	k.cyl(&"galv", Vector3(0, 0.4, 0.12), Vector3(0, 0.47, 0.155), 0.026, 10)
	k.cyl(&"paint_black", Vector3(0, 0.465, 0.15), Vector3(0, 0.49, 0.162), 0.03, 10)
	return k.build_mesh()


func interact() -> void:
	if state == "idle" and Game.player:
		Game.player.call(&"pick_up", self)


## Held in the host's hand: frozen, no collision, drawn on the viewmodel layer.
func carried(holder: Node3D, at: Transform3D) -> void:
	state = "carried"
	freeze = true
	collision_layer = 0
	collision_mask = 0
	remove_from_group(&"interactable")
	reparent(holder, false)
	transform = at
	_mesh.layers = 1 << 19
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	FxUtil.snd(["can_pickup", "hit_metal"], global_position, -6.0, 1.3)


## Let go of it at `pos` with `vel` (zero = just set it down).
func throw_from(pos: Vector3, vel: Vector3, by: Node3D) -> void:
	var world: Node = Game.director.get(&"ship") if Game.director else get_tree().current_scene
	reparent(world if world else get_tree().current_scene, false)
	global_position = pos
	_mesh.layers = 1
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	collision_layer = 1
	collision_mask = 1 | 8
	freeze = false
	linear_velocity = vel
	angular_velocity = Vector3(randf_range(-4, 4), randf_range(-2, 2), randf_range(-6, 6)) if vel.length() > 1.0 else Vector3.ZERO
	thrower = by
	if vel.length() > 1.0:
		state = "thrown"
	else:
		state = "idle"
		add_to_group(&"interactable")


func _on_body(body: Node) -> void:
	if state != "thrown":
		return
	if body is Crew and (body as Crew).alive:
		var cr := body as Crew
		var dir := linear_velocity
		dir.y = 0.0
		cr.take_hit(35.0, dir.normalized(), thrower as Crew)
		if cr.alive:
			cr.call(&"knock_down", dir.normalized(), 0.8)
	rupture()


## Burst open: fuel spills and burns; the fuse runs.
func rupture() -> void:
	if state in ["burning", "spent"]:
		return
	state = "burning"
	_fuse = FUSE
	remove_from_group(&"interactable")
	linear_velocity *= 0.3
	var floor_y := _floor_y()
	FxUtil.snd(["liquid_spill", "flesh_squelch"], global_position, 0.0, 0.8)
	FxUtil.snd(["fuel_ignite", "tentacle_whoosh"], global_position, 2.0, 0.6)
	var at := Vector3(global_position.x, floor_y + 0.05, global_position.z)
	_fire = FxUtil.flame(get_parent(), at, 0.45)
	var d := Decal.new()
	d.texture_albedo = load(MatLib.GEN % "decal_grime")
	d.modulate = Color(0.05, 0.04, 0.03, 0.9)
	d.size = Vector3(2.2, 0.6, 2.2)
	d.cull_mask = 1
	get_parent().add_child(d)
	d.global_position = at
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.25)
	_light.light_energy = 1.6
	_light.omni_range = 3.2
	_light.shadow_enabled = true
	ShipBuilder.shadow_settings(_light)
	get_parent().add_child(_light)
	_light.global_position = at + Vector3(0, 0.6, 0)
	var loop := Sfx.get_loop(FxUtil.pick(["fire_loop", "vent_hum"])) if Sfx.has_method(&"get_loop") else null
	if loop:
		_audio.stream = loop
		_audio.volume_db = -4.0
		_audio.play()


func _physics_process(delta: float) -> void:
	_t += delta
	if state != "burning":
		return
	_fuse -= delta
	_light.light_energy = 1.4 + sin(_t * 23.0) * 0.25 + sin(_t * 9.0) * 0.3
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_burn(_fire.global_position)
	if _fuse <= 0.0:
		explode()


## The flames hurt whoever stands in them.
func _burn(at: Vector3) -> void:
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr.alive and cr.state != Crew.S.HOST and Vector2(cr.global_position.x - at.x, cr.global_position.z - at.z).length() < BURN_R and absf(cr.global_position.y - at.y) < 1.2:
			cr.take_hit(14.0, (cr.global_position - at).normalized(), thrower as Crew)
	var p := Game.player
	if p and bool(p.get(&"alive")) and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < BURN_R * 0.8 and absf(p.global_position.y - at.y) < 1.2:
		p.call(&"take_damage", 6.0, self)


func explode() -> void:
	if state == "spent":
		return
	state = "spent"
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_mesh.visible = false
	var at := global_position + Vector3(0, 0.3, 0)
	var space := get_world_3d().direct_space_state
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if not cr.alive or cr.state == Crew.S.HOST:
			continue
		var chest := cr.global_position + Vector3(0, 1.0, 0)
		var d := at.distance_to(chest)
		if d > BLAST:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, chest, 1, [get_rid()])).is_empty():
			continue
		var dir := chest - at
		dir.y = 0.0
		cr.kill("explosion", dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD)
	var p := Game.player
	if p and bool(p.get(&"alive")):
		var pd := at.distance_to(p.global_position + Vector3(0, 0.5, 0))
		if pd < BLAST and space.intersect_ray(PhysicsRayQueryParameters3D.create(at, p.global_position + Vector3(0, 0.5, 0), 1, [get_rid()])).is_empty():
			p.call(&"take_damage", lerpf(70.0, 10.0, pd / BLAST), self)
		if pd < 18.0:
			p.call(&"jolt", clampf(1.4 - pd / 14.0, 0.2, 1.2))
	for g in get_tree().get_nodes_in_group(&"gas_can"):
		var gc := g as GasCan
		if gc != self and gc.state in ["idle", "thrown"] and gc.global_position.distance_to(at) < 3.5:
			gc.rupture()
			gc._fuse = 0.18
	for pw in get_tree().get_nodes_in_group(&"plank"):
		if (pw as Node3D).global_position.distance_to(at) < 3.0:
			pw.call(&"strike", 2, at)
	FxUtil.snd(["explosion", "detach_burst"], at, 8.0, 0.8)
	FxUtil.snd(["body_fall", "hit_metal"], at, 2.0, 0.5)
	var parent := get_parent()
	var ball := FxUtil.ramp([Color(1.0, 0.95, 0.75, 1.0), Color(1.0, 0.6, 0.2, 0.95), Color(0.6, 0.18, 0.05, 0.6), Color(0.05, 0.04, 0.03, 0.0)])
	FxUtil.particles(parent, at, {amount = 46, life = 0.75, size = 1.3, speed = [2.0, 7.0], spread = 180.0, gravity = Vector3(0, 3.0, 0),
		damp = 6.0, radius = 0.4, color = ball, additive = true, scale_start = 0.5, scale_end = 2.2})
	FxUtil.particles(parent, at + Vector3(0, 0.6, 0), {amount = 30, life = 3.2, size = 1.6, speed = [0.8, 2.5], spread = 120.0,
		gravity = Vector3(0, 0.7, 0), damp = 1.5, radius = 0.8, color = Color(0.07, 0.06, 0.055, 0.55), scale_end = 3.2})
	FxUtil.particles(parent, at, {amount = 40, life = 1.2, size = 0.05, speed = [5.0, 13.0], spread = 180.0, gravity = Vector3(0, -9.0, 0),
		color = Color(1.0, 0.7, 0.3, 1.0), additive = true, scale_end = 0.4})
	FxUtil.dust(parent, Vector3(at.x, _floor_y() + 0.1, at.z), Vector3(1.6, 0.1, 1.6), 30)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.62, 0.3)
	flash.light_energy = 9.0
	flash.omni_range = 9.0
	flash.shadow_enabled = true
	ShipBuilder.shadow_settings(flash)
	parent.add_child(flash)
	flash.global_position = at + Vector3(0, 0.5, 0)
	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_callback(flash.queue_free)
	var scorch := Decal.new()
	scorch.texture_albedo = load(MatLib.GEN % "decal_grime")
	scorch.modulate = Color(0.02, 0.02, 0.02, 1.0)
	scorch.size = Vector3(3.4, 1.0, 3.4)
	scorch.cull_mask = 1
	parent.add_child(scorch)
	scorch.global_position = Vector3(at.x, _floor_y(), at.z)
	if Game.director:
		Game.director.call(&"noise", at, 24.0, "gunshot", null)
	# the spill keeps burning a little while, then dies down
	var t2 := create_tween()
	t2.tween_interval(4.0)
	t2.tween_callback(func() -> void:
		if _fire:
			for pp in _fire.get_children():
				(pp as CPUParticles3D).emitting = false
		_audio.stop())
	t2.tween_property(_light, "light_energy", 0.0, 1.5)
	t2.tween_interval(3.0)
	t2.tween_callback(func() -> void:
		if _fire:
			_fire.queue_free()
		_light.queue_free()
		queue_free())


func _floor_y() -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.4, 0), global_position + Vector3(0, -3.0, 0), 1, [get_rid()]))
	return float(hit.position.y) if hit else global_position.y
