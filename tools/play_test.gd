extends Node
## End-to-end gameplay test: godot --path . -- --playtest  (add --headless for CI)
## Drives the real player through the design's loop and prints PASS/FAIL per step.
##
## Rules this follows: a stolen body is a disguise, not a two-hit resource. Swinging never costs
## the body health, the first strike breaks the disguise, and the body is only lost when it is
## shot dead. Two sweeps put any crew member down (damage = max(60, max_hp/2 + 0.5)); a strike
## from behind (2 m, within ±60° of their back) is a backstab and kills outright.

var p: CharacterBody3D
var d: Director
var results := []
var swing_hp0 := 0.0              ## host health either side of the last _swipe_at() strike
var swing_hp1 := 0.0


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


## Poll until `cond` holds (or the timeout runs out).
func _until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return cond.call()


func _check(name: String, cond: bool, info := "") -> void:
	results.append([name, cond, info])


## The nearest living crewman to `pos` (a possessed body is not a target), optionally capped by
## max health so a tougher neighbour doesn't get picked instead of the intended two-sweep target.
func _crew_near(pos: Vector3, r := 1.5, max_hp := 999.0) -> Crew:
	var best: Crew = null
	var bd := r
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if not cr.alive or cr.state == Crew.S.HOST or cr.max_hp > max_hp:
			continue
		var d := cr.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = cr
	return best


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


## One full sweep aimed at `target` from the front (from behind it would be a backstab). The
## strike lands ~0.28 s after the release, so the player is re-anchored right then: a crewman
## that backs away (combat keeps its distance) is still inside the arc, which is the difference
## between "the swing missed" and "the rules are wrong". Host health either side of the strike is
## kept in swing_hp0/swing_hp1 so the test can show that swinging doesn't cost the body health.
func _swipe_at(target: Crew, shot := "") -> void:
	var st := target.global_position + target.forward() * 1.2
	p.call(&"teleport", st, _face(st, target.global_position), 0.0)
	await _wait(0.15)
	Input.action_press("primary")
	swing_hp0 = float(p.get(&"host_hp"))
	await _wait(0.35)
	st = target.global_position + target.forward() * 1.2
	p.call(&"teleport", st, _face(st, target.global_position), 0.0)
	_shot(shot)
	Input.action_release("primary")
	# re-anchor again just before the hit lands: combat keeps its distance, and this is what
	# turns "the rules are wrong" into "the swing missed"
	await _wait(0.12)
	st = target.global_position + target.forward() * 1.2
	p.call(&"teleport", st, _face(st, target.global_position), 0.0)
	await _wait(0.38)
	swing_hp1 = float(p.get(&"host_hp"))
	print("  sweep %s hp=%.0f/%.0f host=%.0f" % [target.model_id, target.hp, target.max_hp, swing_hp1])


## A hold spot no crew member can see and nobody stands near: used for the swing-cost check so
## a stray bullet cannot be mistaken for a swing.
func _quiet_spot() -> Vector3:
	var spots: Array[Vector3] = [d.call(&"spawn_point", 0).origin, Vector3(-11, -9, -86), Vector3(11, -9, -86)]
	for s: Vector3 in spots:
		var seen: Array = d.call(&"watchers", [s + Vector3(0, 1.3, 0)], p, 12.0)
		if seen.is_empty() and _crew_near(s, 6.0) == null:
			return s
	return spots[0]


func _run() -> void:
	# A: take the lone engineer in the workshop from behind
	var eng := _crew_near(Vector3(-9, -4.5, -57.3), 1.6)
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
	# F: the stolen body has hands, so the console opens the bulkhead. Done while nobody has been
	# alerted: the only thing that can block it here is the rules (no hands / under fire).
	var con: Node3D = null
	for c in get_tree().get_nodes_in_group(&"console"):
		if int(c.get(&"zone")) == 0:
			con = c
			break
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
	# C: a swing costs the body nothing, even when it hits nothing, and the first swing tears the
	# disguise: the pistol drops.
	var quiet := _quiet_spot()
	p.call(&"teleport", quiet, 0.0, 0.0)
	await _wait(0.4)
	var hp0: float = float(p.get(&"host_hp"))
	await _press("primary", 0.6, 0.45, "whiff")
	await _wait(1.0)
	var hp1: float = float(p.get(&"host_hp"))
	_check("C a whiff costs nothing", is_equal_approx(hp1, hp0), "%.0f -> %.0f" % [hp0, hp1])
	_check("C the first swing breaks the disguise", bool(p.call(&"host_flawed")) and eng.body.holster_empty)
	_check("C the body survives its own swings", bool(p.get(&"alive")) and hp1 >= 1.0)
	# B: from the front, one sweep only wounds a crewman; the second puts him down. The body is
	# not charged for either swing (the first one is measured before anyone has had time to shoot).
	var off := _crew_near(Vector3(8.6, -4.5, -56.6), 3.5, 120.0)
	if off == null:
		off = _crew_near(Vector3(8.6, -4.5, -56.6), 12.0, 120.0)
	_check("B control-room crew exists", off != null)
	if off:
		await _swipe_at(off, "aim")
		_check("B one sweep only wounds", off.alive and off.hp < off.max_hp, "hp=%.0f/%.0f" % [off.hp, off.max_hp])
		_check("B the body is unhurt by its own swings", swing_hp1 >= swing_hp0 - 0.01,
			"hp=%.0f -> %.0f" % [swing_hp0, swing_hp1])
		_shot("wound")
		await _swipe_at(off, "kill")
		_check("B two sweeps kill", not off.alive)
		_shot("sweep")
	# walk into zone 1 and let the door seal behind
	var sp1: Transform3D = d.call(&"spawn_point", 1)
	p.call(&"teleport", sp1.origin + Vector3(0, 0, 1.5), 180.0, 0.0)
	await _wait(0.5)
	_check("G entered zone 1", int(d.get(&"cur")) == 1, "cur=%d" % int(d.get(&"cur")))
	p.call(&"teleport", sp1.origin + Vector3(0, 0, 5.0), 180.0, 0.0)
	await _wait(3.0)
	_check("G zone 0 unloaded", not d.ship.zones.has(0))
	_check("G unplayed zones stay unloaded", not d.ship.zones.has(2) and not d.ship._building.has(2))
	# J: a strike from behind (inside 2 m, within ±60° of the back) is a backstab and kills in one
	# blow. The engineer in the purifier room is alone behind a wall, so nobody sees it happen.
	var bs := _crew_near(Vector3(-11.0, -9.0, -45.0), 6.0, 120.0)
	_check("J backstab target exists", bs != null)
	if bs:
		# it may still be walking back to its post: re-anchor behind it until the hint agrees
		var lined_up := false
		for i in 3:
			var bpos := bs.global_position - bs.forward() * 1.2
			p.call(&"teleport", bpos, _face(bpos, bs.global_position), 0.0)
			await _wait(0.15)
			if p.get(&"hint") == "backstab":
				lined_up = true
				break
		_check("J hint shows backstab", lined_up, "hint=%s" % p.get(&"hint"))
		if lined_up:
			await _press("primary", 0.3)
			await _wait(0.6)
			_check("J one blow from behind kills", not bs.alive, "hp=%.0f/%.0f" % [bs.hp, bs.max_hp])
	# D: two sweeps drop a zone-1 crewman; the body is only lost when it is shot dead.
	var mech := _crew_near(Vector3(-8.0, -9.0, -31.0), 4.0, 120.0)
	if mech == null:
		for c in get_tree().get_nodes_in_group(&"crew"):
			var cr := c as Crew
			if cr.alive and cr.zone == 1 and cr.state != Crew.S.HOST and cr.max_hp <= 120.0:
				mech = cr
				break
	_check("D zone 1 crew exists", mech != null)
	if mech:
		for i in 2:
			await _swipe_at(mech, "d%d" % i)
		_check("D two sweeps drop the crewman", not mech.alive, "hp=%.0f" % mech.hp)
		_check("D swinging never ejects the body", p.get(&"form") == "host", "form=%s" % p.get(&"form"))
		p.call(&"take_damage", 999.0, mech)
		await _wait(1.5)
		_check("D the body shot dead -> detach", p.get(&"form") == "monster" and p.get(&"host") == null, "form=%s" % p.get(&"form"))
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
	# H: stand in front of a crew member -> confirmation -> ready -> combat -> shots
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
		var seen := await _until(func() -> bool: return watcher.state == Crew.S.COMBAT, 8.0)
		_check("H crew confirmed the parasite", seen and watcher.knows_monster, "state=%d confirm=%.2f" % [watcher.state, watcher.confirm])
		_check("H readies before shooting", watcher.ready_t > 0.0 and float(p.get(&"monster_hp")) >= 99.9,
			"ready=%.2f hp=%.0f" % [watcher.ready_t, float(p.get(&"monster_hp"))])
		if vent:
			p.call(&"teleport", vent.call(&"inside_point"), 0.0, 0.0)
			var shook := await _until(func() -> bool: return not watcher.knows_monster and watcher.state in [Crew.S.RETURN, Crew.S.WORK], 6.0)
			_check("I duct shakes them off", shook, "state=%d" % watcher.state)
			p.call(&"teleport", front2, _face(front2, watcher.global_position), 20.0)
			await _wait(4.0)
		var t := 0.0
		while bool(p.get(&"alive")) and t < 40.0:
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
		_check("H host restored from checkpoint", p.get(&"form") == "host" and bool(p.call(&"host_flawed")), "form=%s" % p.get(&"form"))
