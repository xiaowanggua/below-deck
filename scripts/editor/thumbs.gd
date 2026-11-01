class_name EdThumbs
extends Node
## Little renders of every item type for the asset panel, made in the background a couple a frame
## in an off-screen viewport and cached for the session.

signal ready_one(key: String, tex: Texture2D)

const SIZE := Vector2i(96, 72)

var preview: EditorPreview
var cache := {}
var _queue: Array = []
var _vp: SubViewport
var _cam: Camera3D
var _stage: Node3D
var _pending := ""
var _wait := 0


func setup(p: EditorPreview) -> void:
	preview = p
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.78)
	e.ambient_light_energy = 1.0
	env.environment = e
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.1
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_vp.add_child(_cam)
	_stage = Node3D.new()
	_vp.add_child(_stage)


func request(key: String, item: Dictionary) -> Texture2D:
	if cache.has(key):
		return cache[key]
	if not _queue.any(func(q: Dictionary) -> bool: return q.key == key):
		_queue.append({key = key, item = item})
	return null


func _process(_d: float) -> void:
	if _pending != "":
		_wait -= 1
		if _wait > 0:
			return
		var img := _vp.get_texture().get_image()
		var tex := ImageTexture.create_from_image(img)
		cache[_pending] = tex
		ready_one.emit(_pending, tex)
		_pending = ""
		for c in _stage.get_children():
			c.queue_free()
	if _queue.is_empty() or preview == null:
		return
	var q: Dictionary = _queue.pop_front()
	var it: Dictionary = q.item
	var t := ItemTypes.get_type(it.get("type", ""))
	if t == null:
		return
	var node := Node3D.new()
	_stage.add_child(node)
	var pp: Dictionary = t.params.duplicate(true)
	pp.merge(it.get("p", {}), true)
	preview._build_into(node, func() -> void: t.build(preview.b, Vector3.ZERO, 0.0, pp))
	for n in node.find_children("*", "", true, false):
		if n is Light3D or n is FogVolume:
			n.queue_free()
	var bb := ShipBuilder._aabb_of(node)
	if bb.size == Vector3.ZERO:
		bb = AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 0.6, 0.6))
	var c := bb.get_center()
	var r := maxf(bb.size.length() * 0.5, 0.2)
	var dir := Vector3(0.75, 0.62, 1.0).normalized()
	_cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), c + dir * r * 3.4)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pending = q.key
	_wait = 3
