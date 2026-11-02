extends Node3D
## The world outside the hull: storm ocean, moon, rain and lightning. Everything here lives
## under `sea_pivot`, which counter-rotates and heaves so the static ship appears to roll.

@export var waterline := -4.6
@export var rain_amount := 1.0
@export var environment: Environment

var sea_pivot: Node3D
var moon: DirectionalLight3D
var ocean_mat: ShaderMaterial
var flash := 0.0
var _next_flash := 6.0
var _flash_seq: Array[float] = []
var _flash_t := 0.0
var _thunder_delay := -1.0
var _rain: GPUParticles3D


func _ready() -> void:
	sea_pivot = Node3D.new()
	sea_pivot.name = "SeaPivot"
	add_child(sea_pivot)
	_make_ocean()
	_make_moon()
	_make_rain()


func _make_ocean() -> void:
	var noise: Texture2D = load("res://assets/generated/noise_rgba.png")
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = load("res://shaders/ocean.gdshader")
	ocean_mat.set_shader_parameter("noise_tex", noise)
	ocean_mat.set_shader_parameter("hull_half_width", Exterior.HW + 0.2)
	ocean_mat.set_shader_parameter("hull_z_min", Exterior.DECK_Z0 - 10.0)
	ocean_mat.set_shader_parameter("hull_z_max", Exterior.AFT + 0.2)
	ocean_mat.set_shader_parameter("bow_tip_z", Exterior.BOW_TIP - 0.5)
	# near patch is dense, outer ring coarse
	var rings := [[220.0, 220], [900.0, 90]]
	for i in rings.size():
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(rings[i][0], rings[i][0])
		pm.subdivide_width = rings[i][1]
		pm.subdivide_depth = rings[i][1]
		mi.mesh = pm
		mi.material_override = ocean_mat
		mi.position = Vector3(0, waterline - i * 0.15, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.extra_cull_margin = 8.0
		sea_pivot.add_child(mi)
	if environment and environment.sky and environment.sky.sky_material is ShaderMaterial:
		(environment.sky.sky_material as ShaderMaterial).set_shader_parameter("noise_tex", noise)


func _make_moon() -> void:
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.72, 0.78, 0.86)
	moon.light_energy = 0.12
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 60.0
	moon.light_volumetric_fog_energy = 0.4
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.rotation = Vector3(deg_to_rad(-38), deg_to_rad(155), 0)
	sea_pivot.add_child(moon)


func _make_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 9000
	_rain.lifetime = 1.4
	_rain.preprocess = 1.4
	_rain.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 40)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 17.0
	pm.gravity = Vector3(1.5, -6, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_rain.process_material = pm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.016, 0.7)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.65, 0.7, 0.75, 0.22)
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	sm.billboard_keep_scale = true
	streak.material = sm
	_rain.draw_pass_1 = streak
	_rain.position = Vector3(0, 14, 0)
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea_pivot.add_child(_rain)
	# rain dies on the hull and superstructure so none falls inside
	for box: Array in [[Vector3(33.0, 24.0, 120.0), Vector3(0, -12.0, -66.0)], [Vector3(33.0, 10.2, 36.4), Vector3(0, 4.9, -32.0)],
			[Vector3(26.0, 8.2, 46.0), Vector3(0, 3.4, -75.0)]]:
		var col := GPUParticlesCollisionBox3D.new()
		col.size = box[0]
		col.position = box[1]
		add_child(col)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var wt: Transform3D = ShipMotion.world_transform_in_ship()
	sea_pivot.transform = wt
	var cam := get_viewport().get_camera_3d()
	if cam:
		# rain follows the view; the ship is 130 m long
		_rain.global_position = Vector3(cam.global_position.x * 0.5, 16.0, cam.global_position.z - 14.0)
		# and it only falls outdoors: with a deckhead or roof over the eye there is nothing to see
		_rain.visible = not _indoors(cam.global_position)
	if environment:
		environment.sky_rotation = wt.basis.get_euler()
	_update_lightning(delta)
	RenderingServer.global_shader_parameter_set(&"lightning", flash)
	ocean_mat.set_shader_parameter("flash", flash)
	if environment and environment.sky and environment.sky.sky_material is ShaderMaterial:
		(environment.sky.sky_material as ShaderMaterial).set_shader_parameter("flash", flash)
	moon.light_energy = 0.12 + flash * 2.5
	for l in get_tree().get_nodes_in_group(&"lightning_light"):
		var light := l as Light3D
		light.light_energy = float(light.get_meta(&"base_energy", 0.2)) + flash * 4.0


## Something solid above the eye (a deck, deckhead or roof): the weather is outside.
func _indoors(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.2, 0), p + Vector3(0, 30, 0))
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _update_lightning(delta: float) -> void:
	_next_flash -= delta
	if _next_flash <= 0.0 and _flash_seq.is_empty():
		# a stuttering strike: 2-4 pulses
		for i in randi_range(2, 4):
			_flash_seq.append(randf_range(0.03, 0.12))
			_flash_seq.append(randf_range(0.04, 0.16))
		_flash_t = 0.0
		_next_flash = randf_range(9.0, 26.0)
		_thunder_delay = randf_range(0.6, 3.5)
		if environment and environment.sky and environment.sky.sky_material is ShaderMaterial:
			(environment.sky.sky_material as ShaderMaterial).set_shader_parameter("flash_pos", Vector2(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8)))
	if not _flash_seq.is_empty():
		_flash_t += delta
		var on := _flash_seq.size() % 2 == 0
		flash = randf_range(0.7, 1.0) if on else 0.05
		if _flash_t >= _flash_seq[0]:
			_flash_t = 0.0
			_flash_seq.pop_front()
	else:
		flash = move_toward(flash, 0.0, delta * 3.0)
	if _thunder_delay > 0.0:
		_thunder_delay -= delta
		if _thunder_delay <= 0.0:
			Sfx.play_2d("thunder", -4.0, randf_range(0.85, 1.05), &"Outside")
