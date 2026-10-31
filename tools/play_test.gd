extends Node
## End-to-end gameplay test: godot --path . -- --playtest  (add --headless for CI)
## Drives the real player through the design's loop and prints PASS/FAIL per step.

var p: CharacterBody3D
var d: Director
var results := []


func _ready() -> void:
	var tree := get_tree()
	while Game.director == null or Game.director.get(&"state") != "play":
		await tree.process_frame
	d = Game.director
	p = Game.player
	await _wait(1.0)
	await _run()
	var ok := 0
	for r: Array in results:
		print("%s  %-34s %s" % ["PASS" if r[1] else "FAIL", r[0], r[2]])
		ok += 1 if r[1] else 0
	print("playtest: %d/%d passed" % [ok, results.size()])
	tree.quit()


func _wait(t: float) -> void:
	var e := 0.0
	while e < t:
		await get_tree().physics_frame
		e += get_physics_process_delta_time()


func _check(name: String, cond: bool, info := "") -> void:
	results.append([name, cond, info])


func _crew_near(pos: Vector3, r := 1.5) -> Crew:
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr.alive and cr.state != Crew.S.HOST and cr.global_position.distance_to(pos) < r:
			return cr
	return null


func _face(from: Vector3, to: Vector3) -> float:
	var v := to - from
	return rad_to_deg(atan2(-v.x, -v.z))


func _press(action: String, t: float, shot_at := -1.0, shot := "") -> void:
	Input.action_press(action)
	if shot_at >= 0.0:
		await _wait(shot_at)
		_shot(shot)
		await _wait(t - shot_at)
	else:
		await _wait(t)
	Input.action_release(action)


func _shot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		Game.save_screenshot("pt_" + name)


func _run() -> void:
	# A: take the lone engineer in the workshop from behind
	var eng := _crew_near(Vector3(-9, -4.5, -57.3), 1.2)
	_check("A workshop crew exists", eng != null)
	if eng == null:
		return
	var behind := eng.global_position - eng.forward() * 1.6
	p.call(&"teleport", behind, _face(behind, eng.global_position), 25.0)
	await _wait(0.3)
	var reason: String = p.call(&"possess_block", eng)
	_check("A possession allowed", reason == "", "reason=" + reason)
	_shot("hint")
	await _press("primary", 1.75, 0.9, "latch")
	await _wait(0.2)
	_check("A became host", p.get(&"form") == "host" and p.get(&"host") == eng, "form=%s" % p.get(&"form"))
	_check("A host intact (disguise)", not bool(p.call(&"host_flawed")))
	await _wait(0.5)
	_shot("host")
	# B: swipe the officer in the control room
	var off := _crew_near(Vector3(8.6, -4.5, -56.6), 1.5)
	_check("B control-room crew exists", off != null)
	if off:
		var stand := off.global_position + Vector3(-1.6, 0, 0.6)
		p.call(&"teleport", stand, _face(stand, off.global_position), 0.0)
		await _wait(0.3)
		await _press("primary", 0.6, 0.45, "aim")
		await _wait(0.42)
		_shot("sweep")
		await _wait(0.9)
		_check("B target killed", not off.alive)
		_check("B one arm spent", int(p.call(&"arms_left")) == 1, "arms=%d" % int(p.call(&"arms_left")))
		_check("B pistol dropped / flawed", bool(p.call(&"host_flawed")) and eng.body.holster_empty)
	# C: a miss against a wall costs nothing
	var wall_pt := Vector3(-9, -4.5, -57.0)
	p.call(&"teleport", wall_pt, 0.0, 0.0)
	await _wait(0.3)
	await _press("primary", 0.2)
	await _wait(1.3)
	_check("C miss keeps the arm", int(p.call(&"arms_left")) == 1)
	# console unlock (host hands) and the bulkhead to the engine room
	var con: Node3D = null
	for c in get_tree().get_nodes_in_group(&"console"):
		if int(c.get(&"zone")) == 0:
			con = c
	_check("F console exists", con != null)
	if con:
		var front := con.global_position + con.global_basis.z * 0.9
		p.call(&"teleport", front, _face(front, con.global_position + Vector3(0, -0.3, 0)), -20.0)
		await _wait(0.4)
		await _press("interact", 2.4, 1.0, "console")
		_check("F console unlocked", bool(con.get(&"unlocked")))
		await _wait(2.0)
		var door: Node3D = d.call(&"_bulkhead", 1)
		_check("F bulkhead open", door != null and float(door.get(&"target")) > 5.0, "door=%s" % door)
	# walk into zone 1 and let the door seal behind
	var sp1: Transform3D = d.call(&"spawn_point", 1)
	p.call(&"teleport", sp1.origin + Vector3(0, 0, 1.5), 180.0, 0.0)
	await _wait(0.5)
	_check("G entered zone 1", int(d.get(&"cur")) == 1, "cur=%d" % int(d.get(&"cur")))
	p.call(&"teleport", sp1.origin + Vector3(0, 0, 5.0), 180.0, 0.0)
	await _wait(3.0)
	_check("G zone 0 unloaded", not d.ship.zones.has(0))
	_check("G unplayed zones stay unloaded", not d.ship.zones.has(2) and not d.ship._building.has(2))
	# D: second hit spends the last arm -> fast detach
	var mech := _crew_near(Vector3(-8.0, -9.0, -31.0), 2.5)
	if mech == null:
		for c in get_tree().get_nodes_in_group(&"crew"):
			if (c as Crew).alive and (c as Crew).zone == 1 and (c as Crew).state != Crew.S.HOST:
				mech = c
				break
	_check("D zone 1 crew exists", mech != null)
	if mech:
		var st2 := mech.global_position + mech.forward() * -1.5
		p.call(&"teleport", st2, _face(st2, mech.global_position), 0.0)
		await _wait(0.3)
		await _press("primary", 0.2)
		await _wait(1.6)
		_check("D second target killed", not mech.alive)
		_check("D detached to parasite", p.get(&"form") == "monster", "form=%s" % p.get(&"form"))
	# E: into a duct and out of another mouth
	var vent: Node3D = null
	for v in get_tree().get_nodes_in_group(&"vent"):
		if (v as Node3D).global_position.y < -8.0 and (v as Node3D).global_position.z > -50.0:
			vent = v
			break
	_check("E vent exists", vent != null)
	if vent:
		var out_pt: Vector3 = vent.call(&"outside_point")
		p.call(&"teleport", out_pt - vent.global_basis.z * -0.3 + Vector3(0, 0.05, 0), _face(out_pt, vent.global_position), 0.0)
		await _wait(0.3)
		await _press("interact", 0.1)
		await _wait(0.9)
		_check("E inside duct", bool(p.get(&"in_duct")), "pos=%s" % p.global_position)
		_shot("duct")
		# crawl along the duct to the far mouth and get out
		var net: String = vent.get_meta(&"net")
		var far: Node3D = null
		for v2 in get_tree().get_nodes_in_group(&"vent"):
			if v2 != vent and v2.get_meta(&"net") == net:
				far = v2
		if far:
			var inside: Vector3 = far.call(&"inside_point")
			p.call(&"teleport", inside + far.global_basis.z * -0.2, _face(inside, far.global_position), 0.0)
			await _wait(0.3)
			await _press("interact", 0.1)
			await _wait(0.9)
			_check("E exited at far mouth", not bool(p.get(&"in_duct")) and p.global_position.distance_to(far.call(&"outside_point")) < 1.0)
	# H: stand in front of a crew member -> confirmation -> combat -> shots
	await _wait(3.0)
	var watcher: Crew = null
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr.alive and cr.zone == 1 and cr.state == Crew.S.WORK and cr.los(cr.eye(), cr.global_position + cr.forward() * 2.5 + Vector3(0, 0.2, 0)):
			watcher = cr
			break
	if watcher:
		var front2 := watcher.global_position + watcher.forward() * 2.5
		p.call(&"teleport", front2, _face(front2, watcher.global_position), 20.0)
		await _wait(2.0)
		_check("H crew confirmed the parasite", watcher.knows_monster and watcher.state == Crew.S.COMBAT, "state=%d confirm=%.2f" % [watcher.state, watcher.confirm])
		_check("H readies before shooting", watcher.ready_t > 0.0 and int(p.get(&"monster_hp")) == 2, "ready=%.2f" % watcher.ready_t)
		if vent:
			p.call(&"teleport", vent.call(&"inside_point"), 0.0, 0.0)
			await _wait(2.8)
			_check("I duct shakes them off", watcher.state in [Crew.S.RETURN, Crew.S.WORK] and not watcher.knows_monster, "state=%d" % watcher.state)
			p.call(&"teleport", front2, _face(front2, watcher.global_position), 20.0)
			await _wait(4.0)
		var t := 0.0
		while bool(p.get(&"alive")) and t < 25.0:
			await _wait(0.5)
			t += 0.5
			if int(t * 2.0) % 4 == 0:
				print("  combat t=%.1f state=%d vis=%s aim=%.2f burst=%d reload=%.2f hp=%d form=%s dist=%.1f" % [t, watcher.state, watcher.target_visible, watcher.aim_t, watcher.burst_left, watcher.reload_t, int(p.get(&"monster_hp")), p.get(&"form"), watcher.global_position.distance_to(p.global_position)])
		_check("H parasite shot dead", not bool(p.get(&"alive")), "%.1fs" % t)
		await _wait(0.5)
		_check("H fail state", d.state == "fail")
		await _wait(1.2)
		_shot("fail")
		d.restart_checkpoint()
		await _wait(1.5)
		_check("H checkpoint restored", d.state == "play" and bool(p.get(&"alive")) and int(d.get(&"cur")) == 1)
		_check("H host restored from checkpoint", p.get(&"form") == "host" and int(p.call(&"arms_left")) == 1, "form=%s" % p.get(&"form"))
