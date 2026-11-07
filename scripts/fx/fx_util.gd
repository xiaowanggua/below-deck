class_name FxUtil
extends RefCounted
## Small shared helpers for the breakable / throwable props: one-shot particle bursts, a looping
## flame, sounds with fall-backs (a new sound that isn't in the library yet uses an older one).

static var _soft: Texture2D


static func soft_tex() -> Texture2D:
	if _soft:
		return _soft
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	_soft = t
	return _soft


## First sound name in `names` that exists in the library (the last one otherwise).
static func pick(names: Array) -> String:
	for n: String in names:
		if Sfx.get_stream(n) != null:
			return n
	return names[names.size() - 1]


static func snd(names: Array, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	Sfx.play_at(pick(names), pos, db, pitch)


static func _mat(col: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_tex()
	m.albedo_color = col
	return m


## Particles: o = {amount, life, size, speed [min,max], spread, dir, gravity, color (Gradient or Color),
## additive, box (Vector3 emission box) or radius, one_shot, scale_end}
static func particles(parent: Node, pos: Vector3, o: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(o.get("amount", 24))
	p.lifetime = float(o.get("life", 1.0))
	p.one_shot = bool(o.get("one_shot", true))
	p.explosiveness = float(o.get("explosive", 0.9 if p.one_shot else 0.0))
	p.direction = o.get("dir", Vector3.UP)
	p.spread = float(o.get("spread", 45.0))
	var sp: Array = o.get("speed", [1.0, 3.0])
	p.initial_velocity_min = sp[0]
	p.initial_velocity_max = sp[1]
	p.gravity = o.get("gravity", Vector3(0, -2.0, 0))
	p.damping_min = float(o.get("damp", 0.0))
	p.damping_max = float(o.get("damp", 0.0))
	if o.has("box"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = o.box
	elif o.has("radius"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = o.radius
	var qm := QuadMesh.new()
	var s: float = o.get("size", 0.3)
	qm.size = Vector2(s, s)
	qm.material = _mat(Color.WHITE, bool(o.get("additive", false)))
	p.mesh = qm
	var c: Variant = o.get("color", Color(0.5, 0.5, 0.5, 0.6))
	if c is Gradient:
		p.color_ramp = c
	else:
		var g := Gradient.new()
		g.set_color(0, c)
		g.set_color(1, Color(c.r, c.g, c.b, 0.0))
		p.color_ramp = g
	var curve := Curve.new()
	curve.add_point(Vector2(0, float(o.get("scale_start", 0.6))))
	curve.add_point(Vector2(1, float(o.get("scale_end", 1.4))))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	if p.one_shot:
		p.get_tree().create_timer(p.lifetime + 0.6, false).timeout.connect(p.queue_free)
	return p


static func ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	for i in cols.size():
		offs.append(float(i) / (cols.size() - 1))
	g.offsets = offs
	g.colors = PackedColorArray(cols)
	return g


## Rolling dust where something heavy hits the deck.
static func dust(parent: Node, pos: Vector3, extent := Vector3(0.5, 0.05, 0.5), amount := 30) -> void:
	particles(parent, pos, {amount = amount, life = 1.6, size = 0.7, speed = [0.4, 1.4], spread = 80.0,
		gravity = Vector3(0, 0.15, 0), damp = 1.2, box = extent, color = Color(0.42, 0.4, 0.37, 0.35), scale_end = 2.6})


## A living flame: flickering additive tongues and a smoke column. Returns the holder node.
static func flame(parent: Node, pos: Vector3, radius := 0.4) -> Node3D:
	var h := Node3D.new()
	parent.add_child(h)
	h.global_position = pos
	var fire := ramp([Color(1.0, 0.86, 0.5, 0.0), Color(1.0, 0.62, 0.22, 0.9), Color(0.85, 0.25, 0.06, 0.6), Color(0.2, 0.05, 0.02, 0.0)])
	particles(h, pos, {amount = 36, life = 0.7, size = 0.42, speed = [0.6, 1.6], spread = 18.0, gravity = Vector3(0, 2.2, 0),
		one_shot = false, radius = radius, color = fire, additive = true, scale_start = 1.0, scale_end = 0.35})
	particles(h, pos + Vector3(0, 0.7, 0), {amount = 18, life = 2.6, size = 0.9, speed = [0.4, 0.9], spread = 15.0, gravity = Vector3(0, 0.6, 0),
		one_shot = false, radius = radius * 0.6, color = Color(0.08, 0.07, 0.065, 0.45), scale_end = 3.0})
	return h
