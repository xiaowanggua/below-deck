class_name CameraRig
extends Node3D
## Editor camera.
## 3D is a free fly camera, like a creative mode: hold the right button to look around, WASD to move,
## E / Space up, Q / C down, Shift faster; the wheel moves forward and back (with the right button
## held it sets the flying speed instead); middle-drag pans; Alt + left-drag orbits round the point
## in the middle of the view. No collision: it flies through walls.
## 2D is a top-down orthographic view of the current deck (bow up): right or middle drag pans, WASD
## pans, the wheel zooms.

signal moved

const LOOK := 0.2            ## degrees per pixel

var cam: Camera3D
var mode := "3d"
## 3D
var eye := Vector3(0, -3, -60)
var yaw := 35.0
var pitch := -20.0
var speed := 6.0             ## metres per second
var fly_ok := Callable()     ## func() -> bool: may the keyboard fly the camera right now
var shell: Node              ## the zone's walls and decks: what F framing keeps the camera in front of
## 2D
var target := Vector3(0, -5, -60)
var ortho_size := 26.0
var deck_y := 0.0

var _drag := ""              ## look, pan, orbit
var _pivot := Vector3.ZERO
var _press_at := Vector2.ZERO
var _vel := Vector3.ZERO


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.05
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	_apply()


func set_mode(m: String) -> void:
	mode = m
	_vel = Vector3.ZERO
	_apply()


func set_deck(y: float) -> void:
	deck_y = y
	if mode == "2d":
		target.y = y
	_apply()


func forward() -> Vector3:
	return -Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)).z


func _apply() -> void:
	if cam == null:
		return
	if mode == "2d":
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = ortho_size
		cam.far = 200.0
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90), 0, 0)), Vector3(target.x, deck_y + 60.0, target.z))
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.far = 600.0
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)), eye)
	moved.emit()


## Stand at p (eye height above it) facing `face_yaw`, looking slightly down.
func stand_at(p: Vector3, face_yaw: float) -> void:
	eye = p + Vector3(0, 1.6, 0)
	yaw = face_yaw
	pitch = -12.0
	_apply()


## Frame a box: 3D backs off far enough to see it, from `prefer_yaw` (an object's front) or the
## current heading, turning to another side when a wall is in the way; 2D centres it.
func focus(box: AABB, prefer_yaw := NAN) -> void:
	var r := maxf(box.size.length(), 2.0)
	if mode == "2d":
		target = Vector3(box.get_center().x, deck_y, box.get_center().z)
		ortho_size = clampf(r * 1.1, 6.0, 120.0)
	else:
		# look from whichever side has room: walls and ceilings stand in the way in game rendering
		var c := box.get_center()
		var want_d := clampf(r * 1.15, 2.5, 90.0)
		var space := get_world_3d().direct_space_state
		var best := {}
		if not is_nan(prefer_yaw):
			yaw = prefer_yaw
		for dy: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
			for pt: float in [minf(pitch, -20.0), -40.0]:
				var f := -Basis.from_euler(Vector3(deg_to_rad(pt), deg_to_rad(yaw + dy), 0)).z
				var hit := _shell_ray(space, c, c - f * want_d)
				var free := want_d if hit.is_empty() else maxf(c.distance_to(hit.position) - 0.35, 0.3)
				if best.is_empty() or free > float(best.free) + 0.25:
					best = {free = free, yaw = yaw + dy, pitch = pt, f = f}
				if free >= want_d:
					break
			if not best.is_empty() and float(best.free) >= want_d:
				break
		yaw = wrapf(float(best.yaw), -180.0, 180.0)
		pitch = float(best.pitch)
		eye = c - (best.f as Vector3) * float(best.free)
	_apply()


## First wall / deck hit between a and b (furniture and crew are looked through).
func _shell_ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 1
	var skip: Array[RID] = []
	for i in 8:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty() or shell == null or (hit.collider is Node and shell.is_ancestor_of(hit.collider as Node)):
			return hit
		skip.append(hit.rid)
	return {}


## The deck point in the middle of the 3D view (or straight below the eye when looking up).
func view_center_on_deck() -> Vector3:
	var p: Variant = Plane(Vector3.UP, deck_y).intersects_ray(eye, forward())
	if p == null or (p as Vector3).distance_to(eye) > 40.0:
		return Vector3(eye.x, deck_y, eye.z)
	return p


## Navigation input; true when the event was used.
func handle(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				var up := mb.button_index == MOUSE_BUTTON_WHEEL_UP
				if mode == "2d":
					ortho_size = clampf(ortho_size * (0.88 if up else 1.0 / 0.88), 3.0, 160.0)
				elif _drag == "look":
					speed = clampf(speed * (1.25 if up else 0.8), 0.5, 60.0)
				else:
					# towards the point under the cursor, so it zooms where you point
					var dir := cam.project_ray_normal(mb.position)
					eye += dir * clampf(speed * 0.3, 0.3, 8.0) * (1.0 if up else -1.0)
				_apply()
			return true
		var nav := mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and mb.alt_pressed)
		if not nav:
			return false
		if mb.pressed:
			if mode == "2d" or mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_RIGHT and mb.shift_pressed):
				_drag = "pan"
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_drag = "orbit"
				_pivot = view_center_on_deck()
			else:
				_drag = "look"
				_press_at = mb.global_position
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_end_drag()
		return true
	if ev is InputEventMouseMotion and _drag != "":
		var d := (ev as InputEventMouseMotion).relative
		match _drag:
			"look":
				yaw = wrapf(yaw - d.x * LOOK, -180.0, 180.0)
				pitch = clampf(pitch - d.y * LOOK, -89.0, 89.0)
			"orbit":
				var dist := eye.distance_to(_pivot)
				yaw = wrapf(yaw - d.x * 0.3, -180.0, 180.0)
				pitch = clampf(pitch - d.y * 0.3, -89.0, 20.0)
				eye = _pivot - forward() * dist
			"pan":
				_pan(d)
		_apply()
		return true
	return false


func _end_drag() -> void:
	if _drag == "look":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Input.warp_mouse(_press_at)
	_drag = ""


func is_dragging() -> bool:
	return _drag != ""


## Moving under keyboard control this frame (the overlay has to follow).
func is_flying() -> bool:
	return _vel.length_squared() > 0.0001


func _pan(d: Vector2) -> void:
	var vp_h := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	if mode == "2d":
		var u := ortho_size / vp_h
		target += Vector3(-d.x * u, 0, -d.y * u)
	else:
		var u2 := clampf(speed * 0.004, 0.004, 0.08)
		eye += -cam.global_basis.x * d.x * u2 + cam.global_basis.y * d.y * u2


func _process(delta: float) -> void:
	if _drag == "look" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_end_drag()             # released outside the viewport
	var v := Vector3.ZERO
	var keys_ok := _drag == "look" or (fly_ok.is_valid() and bool(fly_ok.call()))
	if keys_ok:
		if Input.is_physical_key_pressed(KEY_W): v.z -= 1
		if Input.is_physical_key_pressed(KEY_S): v.z += 1
		if Input.is_physical_key_pressed(KEY_A): v.x -= 1
		if Input.is_physical_key_pressed(KEY_D): v.x += 1
		if Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_SPACE): v.y += 1
		if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_C): v.y -= 1
	var fast := 3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	var want := Vector3.ZERO
	if mode == "2d":
		want = Vector3(v.x, 0, v.z) * ortho_size * 0.8 * fast
	else:
		# horizontal moves follow the heading only (like walking), up / down are straight up / down
		var flat := Basis(Vector3.UP, deg_to_rad(yaw))
		want = (flat * Vector3(v.x, 0, v.z)) * speed * fast + Vector3(0, v.y, 0) * speed * fast
	_vel = _vel.lerp(want, 1.0 - exp(-14.0 * delta))
	if want == Vector3.ZERO and _vel.length() < 0.05:
		_vel = Vector3.ZERO
	if _vel == Vector3.ZERO:
		return
	if mode == "2d":
		target += _vel * delta
	else:
		eye += _vel * delta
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
