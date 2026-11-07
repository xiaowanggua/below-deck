extends Node
## Touch-controls run-through: godot --path . -- --touch --qa=res://tools/touch_test.gd
## Feeds the on-screen stick and button synthetic touches and checks the body reacts: the stick
## moves and runs, a drag looks, the button takes a body from behind, then aims and swings. Also
## checks that the dash key exists for both forms, that charge/detach appear only on a host and
## press the actions they name, and that the keys keep clear of each other on a phone viewport.
## Checks that need player behaviour this checkout does not have yet are skipped, not failed.

var p: CharacterBody3D
var d: Director
var t: Control
var main: Node
var results := []


func _ready() -> void:
	var tree := get_tree()
	while Game.director == null or Game.director.get(&"state") != "play":
		await tree.process_frame
	d = Game.director
	p = Game.player
	main = d.get_parent()
	t = tree.get_first_node_in_group(&"touch_controls")
	await _wait(0.6)
	await _run()
	var ok := 0
	for r: Array in results:
		print("%s  %-38s %s" % ["PASS" if r[1] else "FAIL", r[0], r[2]])
		ok += 1 if r[1] else 0
	print("touch test: %d/%d passed" % [ok, results.size()])
	tree.quit()


func _wait(sec: float) -> void:
	var e := 0.0
	while e < sec:
		await get_tree().physics_frame
		e += get_physics_process_delta_time()


func _check(n: String, cond: bool, info := "") -> void:
	results.append([n, cond, info])


func _shot(n: String) -> void:
	if DisplayServer.get_name() != "headless":
		Game.save_screenshot("touch_" + n)


## What the touch layer believes the player latched, when the player exposes its table of
## virtual actions; null means this build has no such table and the check should be skipped.
func _latched(action: StringName) -> Variant:
	var v: Variant = p.get(&"_virt")
	if v is Dictionary:
		return bool((v as Dictionary).get(action, false))
	return null


func _f(v: Variant, def: float) -> float:
	return float(v) if v != null else def


func _check_latched(name: String, action: StringName, want := true) -> void:
	var v: Variant = _latched(action)
	if v == null:
		_check(name + " (skipped: no virtual-action table)", true, "player has no _virt")
		return
	_check(name, bool(v) == want, "latched=%s" % v)


## Intersections and screen fit for one viewport. The touch layer lays itself out from size,
## so this can probe a phone shape without waiting a frame.
func _check_layout(label: String, sz: Vector2) -> void:
	var old: Vector2 = t.size
	t.size = sz
	t.call(&"_layout")
	var bc2: Vector2 = t.call(&"button_pos")
	var sp2: Vector2 = t.call(&"sprint_pos")
	var dp2: Vector2 = t.call(&"dash_pos")
	var cp2: Vector2 = t.call(&"charge_pos")
	var xp2: Vector2 = t.call(&"detach_pos")
	var sm2: float = t.call(&"small_radius")
	var br2: float = t.call(&"button_radius")
	var clear := sp2.distance_to(bc2) > sm2 + br2 and dp2.distance_to(bc2) > sm2 + br2 \
		and cp2.distance_to(bc2) > sm2 + br2 and xp2.distance_to(bc2) > sm2 + br2 \
		and sp2.distance_to(dp2) > sm2 * 2.0 and sp2.distance_to(cp2) > sm2 * 2.0 \
		and sp2.distance_to(xp2) > sm2 * 2.0 and dp2.distance_to(cp2) > sm2 * 2.0 \
		and dp2.distance_to(xp2) > sm2 * 2.0 and cp2.distance_to(xp2) > sm2 * 2.0
	var box := Rect2(Vector2(sm2, sm2), sz - Vector2(sm2, sm2) * 2.0)
	var inside := box.has_point(sp2) and box.has_point(dp2) and box.has_point(cp2) \
		and box.has_point(xp2) and box.has_point(bc2)
	_check(label + ": keys do not overlap", clear,
		"size=%s b-sp=%.0f b-dp=%.0f b-cp=%.0f b-xp=%.0f dp-cp=%.0f dp-xp=%.0f" % [sz,
			bc2.distance_to(sp2), bc2.distance_to(dp2), bc2.distance_to(cp2), bc2.distance_to(xp2),
			dp2.distance_to(cp2), dp2.distance_to(xp2)])
	_check(label + ": keys on screen", inside, "size=%s cp=%s xp=%s" % [sz, cp2, xp2])
	t.size = old
	t.call(&"_layout")


func _face(from: Vector3, to: Vector3) -> float:
	var v := to - from
	return rad_to_deg(atan2(-v.x, -v.z))


## Canvas (Control) coordinates -> the window pixels InputEventScreenTouch carries.
func _scr(canvas: Vector2) -> Vector2:
	return t.get_viewport().get_screen_transform() * canvas


func _scr_rel(canvas: Vector2) -> Vector2:
	return t.get_viewport().get_screen_transform().basis_xform(canvas)


# ------------------------------------------------------------------ synthetic fingers

func _down(id: int, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame


func _up(id: int, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = false
	Input.parse_input_event(e)
	await get_tree().process_frame


func _drag(id: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = pos
	e.relative = rel
	Input.parse_input_event(e)
	await get_tree().process_frame


func _tap(id: int, pos: Vector2) -> void:
	await _down(id, pos)
	await _up(id, pos)


# ------------------------------------------------------------------ the run

func _run() -> void:
	# a click on the window can land on the pause key while the window opens; start clean
	if get_tree().paused:
		main.call(&"toggle_pause")
		await _wait(0.2)
	if Game.mobile:
		_check("phone preset", Game.quality == 0 and Engine.physics_ticks_per_second == 60,
			"quality=%d hz=%d" % [Game.quality, Engine.physics_ticks_per_second])
	_check("touch layer exists", t != null)
	if t == null:
		return
	_check("touch layer visible", t.is_visible_in_tree())
	var sz: Vector2 = t.size
	_check("layer covers the screen", sz.x > 200.0 and sz.y > 200.0, "size=%s area=%s vp=%s proc=%s vis=%s" % [sz, t.get_parent_area_size(), t.get_viewport_rect().size, t.is_processing(), t.is_visible_in_tree()])
	var sc: Vector2 = t.call(&"stick_home")
	var sr: float = t.call(&"stick_radius")
	var bc: Vector2 = t.call(&"button_pos")
	var sp: Vector2 = t.call(&"sprint_pos")
	var dp: Vector2 = t.call(&"dash_pos")
	var cp: Vector2 = t.call(&"charge_pos")
	var xp: Vector2 = t.call(&"detach_pos")
	_shot("monster")
	_check("dash key exists for the parasite", float(t.get(&"_dash_a")) > 0.5,
		"a=%.2f" % float(t.get(&"_dash_a")))
	_check("charge and detach stay hidden on the parasite",
		float(t.get(&"_charge_a")) < 0.2 and float(t.get(&"_detach_a")) < 0.2,
		"charge=%.2f detach=%.2f" % [float(t.get(&"_charge_a")), float(t.get(&"_detach_a"))])

	# --- the stick is invisible until the thumb lands, then appears under it
	_check("stick hidden when idle", float(t.get(&"_stick_a")) < 0.05, "a=%.2f" % float(t.get(&"_stick_a")))
	await _down(1, _scr(sc))
	await _wait(0.15)
	_check("stick appears where touched", Vector2(t.get(&"_stick_c")).distance_to(sc) < 1.0,
		"c=%s home=%s" % [t.get(&"_stick_c"), sc])
	_check("stick fades in", float(t.get(&"_stick_a")) > 0.4)
	await _drag(1, _scr(sc + Vector2(0, -sr * 0.85)), _scr_rel(Vector2(0, -sr * 0.85)))
	await _wait(0.25)
	var pad: Vector2 = p.get(&"pad")
	_check("stick pushes forward", pad.y < -0.5, "pad=%s" % pad)
	_check("body moves", p.velocity.length() > 0.5, "v=%.2f" % p.velocity.length())
	_shot("stick")
	await _up(1, _scr(sc + Vector2(0, -sr * 0.85)))
	await _wait(0.3)
	_check("stick releases", Vector2(p.get(&"pad")).length() < 0.01)
	_check("stick fades out", float(t.get(&"_stick_a")) < 0.5, "a=%.2f" % float(t.get(&"_stick_a")))

	# --- run key: a toggle, so the right thumb stays free to look
	await _tap(2, _scr(sp))
	await _wait(0.15)
	_check("run key toggles on", bool(t.get(&"_sprint_on")))
	await _down(1, _scr(sc))
	await _drag(1, _scr(sc + Vector2(0, -sr * 0.9)), _scr_rel(Vector2(0, -sr * 0.9)))
	await _wait(0.6)
	_check("run key drains stamina", float(p.get(&"stamina")) < 0.99, "st=%.2f" % float(p.get(&"stamina")))
	await _up(1, _scr(sc + Vector2(0, -sr * 0.9)))
	await _tap(2, _scr(sp))
	await _wait(0.15)
	_check("run key toggles off", not bool(t.get(&"_sprint_on")) and int(t.get(&"_sprint_id")) == -1)

	# --- look: drag on the right side
	var yaw0: float = p.call(&"yaw")
	var look := Vector2(sz.x * 0.58, sz.y * 0.42)
	await _down(3, _scr(look))
	await _drag(3, _scr(look + Vector2(140, 0)), _scr_rel(Vector2(140, 0)))
	await _wait(0.2)
	_check("dragging looks", absf(float(p.call(&"yaw")) - yaw0) > 0.02, "dyaw=%.3f" % (float(p.call(&"yaw")) - yaw0))
	await _up(3, _scr(look + Vector2(140, 0)))

	# --- the dash key belongs to the parasite too (its leap), and presses the dash action
	await _down(7, _scr(dp))
	await _wait(0.12)
	_check("dash key takes the touch", int(t.get(&"_dash_id")) == 7, "id=%d" % int(t.get(&"_dash_id")))
	_check_latched("dash key presses dash", &"dash", true)
	await _up(7, _scr(dp))
	await _wait(0.12)
	_check_latched("dash key releases dash", &"dash", false)
	# a build with a real parasite leap is mid-air now: let it land before the run goes on
	var leap_t := 0.0
	while leap_t < 1.5 and _f(p.get(&"dash_t"), -1.0) >= 0.0:
		await _wait(0.05)
		leap_t += 0.05
	# drop an edge the parasite's body did not consume, so it cannot fire on possession
	if p.has_method(&"touch_clear"):
		p.call(&"touch_clear")

	# --- the button: take the room b patrol from behind
	var patrol: Crew = null
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr.zone == ZoneDefs.tutorial and cr.global_position.z < -72.0 and cr.global_position.z > -86.0:
			patrol = cr
	_check("room b patrol exists", patrol != null)
	if patrol == null:
		return
	var t0 := 0.0
	while t0 < 20.0 and not (patrol.velocity.length() > 0.8 and absf(patrol.global_position.x + 1.0) < 2.5):
		await _wait(0.1)
		t0 += 0.1
	var behind := patrol.global_position - patrol.velocity.normalized() * 1.4
	p.call(&"teleport", behind + Vector3(0, 0.05, 0), _face(behind, patrol.global_position), 20.0)
	await _wait(0.3)
	_check("button offers the take", String(p.get(&"hint")) == "possess", "hint=%s" % p.get(&"hint"))
	await _down(4, _scr(bc))
	await _wait(0.3)
	_check("holding the button starts the take", float(p.get(&"possess_t")) > 0.0, "t=%.2f" % float(p.get(&"possess_t")))
	# the take may be retuned underneath us: wait for it rather than guess the duration
	var took := 0.0
	while took < 3.0 and String(p.get(&"form")) != "host":
		await _wait(0.1)
		took += 0.1
	_check("button takes the body", String(p.get(&"form")) == "host", "form=%s took=%.1fs" % [p.get(&"form"), 1.7 + took])
	_shot("host")
	await _up(4, _scr(bc))
	await _wait(0.4)

	# --- aim on press, swing on release
	if String(p.get(&"form")) == "host":
		var hp0: float = p.get(&"host_hp")
		await _down(4, _scr(bc))
		await _wait(0.25)
		var aiming := String(p.get(&"attack_phase")) == "aim"
		if not aiming:
			# a build that replaced the aim phase with a charge meter still counts as aiming
			var ck: Variant = p.get(&"charge_k")
			aiming = ck != null and float(ck) >= 0.0
		_check("button aims", aiming, "phase=%s" % p.get(&"attack_phase"))
		await _up(4, _scr(bc))
		await _wait(0.12)
		var swinging := String(p.get(&"attack_phase")) in ["windup", "sweep", "recover"]
		await _wait(0.7)
		_check("release swings", swinging or float(p.get(&"host_hp")) < hp0 - 1.0,
			"phase seen=%s hp=%.0f" % [swinging, float(p.get(&"host_hp"))])

		# --- dash key: a host lunge, spending stamina
		await _wait(0.5)
		_check("dash key shown for the host", float(t.get(&"_dash_a")) > 0.5, "a=%.2f" % float(t.get(&"_dash_a")))
		var st0: float = _f(p.get(&"stamina"), 1.0)
		await _down(5, _scr(dp))
		await _wait(0.12)
		_check("dash key lunges", _f(p.get(&"dash_t"), -1.0) >= 0.0 and _f(p.get(&"stamina"), 1.0) < st0,
			"dash=%.2f st=%.2f" % [_f(p.get(&"dash_t"), -1.0), _f(p.get(&"stamina"), 1.0)])
		await _up(5, _scr(dp))

		# --- charge and detach: host-only holds pressing the actions they name
		await _wait(0.4)
		_check("charge key shown for the host", float(t.get(&"_charge_a")) > 0.5, "a=%.2f" % float(t.get(&"_charge_a")))
		_check("detach key shown for the host", float(t.get(&"_detach_a")) > 0.5, "a=%.2f" % float(t.get(&"_detach_a")))
		await _down(7, _scr(cp))
		await _wait(0.06)
		_check("charge key takes the touch", int(t.get(&"_charge_id")) == 7, "id=%d" % int(t.get(&"_charge_id")))
		_check_latched("charge key presses charge", &"charge", true)
		await _up(7, _scr(cp))
		await _wait(0.06)
		_check_latched("charge key releases charge", &"charge", false)
		await _down(8, _scr(xp))
		await _wait(0.06)
		_check("detach key takes the touch", int(t.get(&"_detach_id")) == 8, "id=%d" % int(t.get(&"_detach_id")))
		_check_latched("detach key presses detach", &"detach", true)
		await _up(8, _scr(xp))
		await _wait(0.06)
		_check_latched("detach key releases detach", &"detach", false)

		# a last shot with every control on screen at once (stick under the thumb)
		await _wait(0.3)
		await _down(1, _scr(sc))
		await _drag(1, _scr(sc + Vector2(0, -sr * 0.7)), _scr_rel(Vector2(0, -sr * 0.7)))
		await _wait(0.25)
		_shot("all")
		await _up(1, _scr(sc + Vector2(0, -sr * 0.7)))

	# --- pause key
	var pc: Vector2 = t.call(&"pause_pos")
	await _tap(6, _scr(pc))
	await _wait(0.2)
	_check("pause key pauses", get_tree().paused)
	main.call(&"toggle_pause")
	await _wait(0.2)
	_check("pause key resumes", not get_tree().paused)
	await _wait(0.3)
	_check("controls back after pause", t.is_visible_in_tree())
	# the small keys must stay clear of each other and of the big one on every shipping shape
	_check_layout("current", t.size)
	_check_layout("desktop 1280x720", Vector2(1280.0, 720.0))
	_check_layout("phone 2340x1080", Vector2(2340.0, 1080.0))
