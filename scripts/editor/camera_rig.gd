class_name CameraRig
extends Node3D
## Editor camera. 3D: right-drag orbits around the focus point, middle-drag (or Shift+right) pans,
## the wheel zooms, WASD / Q E fly the focus point while the right button is held. 2D: a top-down
## orthographic view of the current deck (bow up); right or middle drag pans, the wheel zooms.

signal moved

var cam: Camera3D
var mode := "3d"
var target := Vector3(0, -5, -60)
var yaw := 35.0
var pitch := -50.0
var dist := 30.0
var ortho_size := 26.0
var deck_y := 0.0
var _drag := ""
var _last := Vector2.ZERO


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.near = 0.05
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	_apply()


func set_mode(m: String) -> void:
	mode = m
	_apply()


func set_deck(y: float) -> void:
	deck_y = y
	if mode == "2d":
		target.y = y
	_apply()


func _apply() -> void:
	if cam == null:
		return
	if mode == "2d":
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = ortho_size
		cam.near = 0.05
		cam.far = 200.0
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90), 0, 0)), Vector3(target.x, deck_y + 60.0, target.z))
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.near = 0.05
		cam.far = 600.0
		var b := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
		cam.global_transform = Transform3D(b, target + b * Vector3(0, 0, dist))
	moved.emit()


func focus(box: AABB) -> void:
	target = box.get_center()
	var r := maxf(box.size.length(), 2.0)
	dist = clampf(r * 1.15, 3.0, 120.0)
	ortho_size = clampf(r * 1.1, 6.0, 120.0)
	if mode == "2d":
		target.y = deck_y
	_apply()


## Navigation input; true when the event was used.
func handle(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				var f := 0.88 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.88
				if mode == "2d":
					ortho_size = clampf(ortho_size * f, 3.0, 160.0)
				else:
					dist = clampf(dist * f, 1.5, 200.0)
				_apply()
			return true
		var nav := mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and mb.alt_pressed)
		if not nav:
			return false
		if mb.pressed:
			var pan := mb.button_index == MOUSE_BUTTON_MIDDLE or mb.shift_pressed or mode == "2d"
			_drag = "pan" if pan else "orbit"
			_last = mb.position
		else:
			_drag = ""
		return true
	if ev is InputEventMouseMotion and _drag != "":
		var mm := ev as InputEventMouseMotion
		var d := mm.position - _last
		_last = mm.position
		if _drag == "orbit":
			yaw -= d.x * 0.3
			pitch = clampf(pitch - d.y * 0.3, -89.0, -5.0)
		else:
			_pan(d)
		_apply()
		return true
	return false


func is_dragging() -> bool:
	return _drag != ""


func _pan(d: Vector2) -> void:
	var vp_h := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	if mode == "2d":
		var u := ortho_size / vp_h
		target += Vector3(-d.x * u, 0, -d.y * u)
	else:
		var u2 := dist * 1.1 / vp_h
		var right := cam.global_basis.x
		var fwd := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
		target += -right * d.x * u2 - fwd * d.y * u2


func _process(delta: float) -> void:
	if mode != "3d" or _drag != "orbit":
		return
	var v := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.z -= 1
	if Input.is_physical_key_pressed(KEY_S): v.z += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	if Input.is_physical_key_pressed(KEY_Q): v.y -= 1
	if Input.is_physical_key_pressed(KEY_E): v.y += 1
	if v == Vector3.ZERO:
		return
	var speed := clampf(dist * 0.6, 3.0, 40.0) * (3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	target += (b * Vector3(v.x, 0, v.z)) * speed * delta + Vector3(0, v.y, 0) * speed * delta
	_apply()


func ray(screen: Vector2) -> Array:
	return [cam.project_ray_origin(screen), cam.project_ray_normal(screen)]


## Point under the cursor on the horizontal plane at height y (or null).
func on_plane(screen: Vector2, y: float) -> Variant:
	var r := ray(screen)
	return Plane(Vector3.UP, y).intersects_ray(r[0], r[1])


func unproject(p: Vector3) -> Vector2:
	return cam.unproject_position(p)


func behind(p: Vector3) -> bool:
	return cam.is_position_behind(p)
