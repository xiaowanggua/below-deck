extends Node
## Training deck run-through: godot --path . -- --qa=res://tools/tutorial_test.gd  (add --headless for no shots)
## Takes the patrol in room b, opens the hatch with hands, cuts down room c, walks out into the hold.

var p: CharacterBody3D
var d: Director
var results := []
var tips: Array = []


func _ready() -> void:
	var tree := get_tree()
	while Game.director == null or Game.director.get(&"state") != "play":
		await tree.process_frame
	d = Game.director
	p = Game.player
	d.tip.connect(func(l: Array) -> void: tips.append_array(l))
	await _wait(1.0)
	await _run()
	var ok := 0
	for r: Array in results:
		print("%s  %-36s %s" % ["PASS" if r[1] else "FAIL", r[0], r[2]])
		ok += 1 if r[1] else 0
	print("tutorial test: %d/%d passed" % [ok, results.size()])
	tree.quit()


func _wait(t: float) -> void:
	var e := 0.0
	while e < t:
		await get_tree().physics_frame
		e += get_physics_process_delta_time()


func _check(n: String, cond: bool, info := "") -> void:
	results.append([n, cond, info])


func _shot(n: String) -> void:
	if DisplayServer.get_name() != "headless":
		Game.save_screenshot("tut_" + n)


func _face(from: Vector3, to: Vector3) -> float:
	var v := to - from
	return rad_to_deg(atan2(-v.x, -v.z))


func _press(action: String, t: float) -> void:
	Input.action_press(action)
	await _wait(t)
	Input.action_release(action)


func _crew() -> Array:
	var out := []
	for c in get_tree().get_nodes_in_group(&"crew"):
		if (c as Crew).zone == ZoneDefs.tutorial:
			out.append(c)
	return out


func _run() -> void:
	_check("starts on the training deck", d.in_tutorial() and int(d.cur) == ZoneDefs.tutorial, "cur=%d" % d.cur)
	_check("tutorial crew spawned", _crew().size() == 3, "n=%d" % _crew().size())
	_check("room a tip shown", tips.size() >= 1 and String(tips[0]).begins_with("WASD"), str(tips))
	_shot("start")
	# watch the stair patrol: it must climb onto the catwalk at some point
	var climber: Crew = null
	for c in _crew():
		if (c as Crew).patrol.size() == 2 and absf((c as Crew).patrol[1].y - (c as Crew).patrol[0].y) > 2.0:
			climber = c
	var top := -99.0
	for i in 40:
		await _wait(0.5)
		if climber:
			top = maxf(top, climber.global_position.y)
	_check("stair patrol reaches the catwalk", top > -26.5, "max y=%.2f" % top)
	# room b: behind the patrol
	var patrol: Crew = null
	for c in _crew():
		if (c as Crew).global_position.z < -72.0 and (c as Crew).global_position.z > -86.0:
			patrol = c
	_check("room b patrol exists", patrol != null)
	if patrol == null:
		return
	# wait until it is walking away along its beat, then drop in behind it
	var t0 := 0.0
	while t0 < 20.0 and not (patrol.velocity.length() > 0.8 and absf(patrol.global_position.x + 1.0) < 2.5):
		await _wait(0.1)
		t0 += 0.1
	var behind := patrol.global_position - patrol.velocity.normalized() * 1.4
	p.call(&"teleport", behind + Vector3(0, 0.05, 0), _face(behind, patrol.global_position), 20.0)
	await _wait(0.2)
	_check("room b tips shown", tips.has("绕道背后进行寄生"), str(tips))
	var reason: String = p.call(&"possess_block", patrol)
	_check("patrol can be taken from behind", reason == "", "reason=" + reason)
	await _press("primary", 1.75)
	await _wait(0.3)
	_check("became host", p.get(&"form") == "host", "form=%s" % p.get(&"form"))
	_shot("host")
	# the hatch to room c needs hands
	var hatch: Node3D = null
	for i in 40:                      # the deck may still be finishing its build
		for n in get_tree().get_nodes_in_group(&"interactable"):
			var dn := n as Node3D
			if dn.get(&"style") == "watertight" and absf(dn.global_position.z + 74.0) < 1.0 and dn.global_position.y < -20.0:
				hatch = dn
		if hatch != null:
			break
		await _wait(0.05)
	var near_doors := []
	for n2 in get_tree().get_nodes_in_group(&"interactable"):
		var d2 := n2 as Node3D
		if d2.get(&"style") == "watertight" and d2.global_position.y < -20.0:
			near_doors.append("%s z=%.1f %s" % [d2.name, d2.global_position.z, d2.get(&"state")])
	_check("room b hatch found closed", hatch != null and hatch.get(&"state") == "closed", str(near_doors))
	if hatch:
		var front := Vector3(-1.0, -29.95, -75.3)
		p.call(&"teleport", front, 180.0, -5.0)
		await _wait(0.3)
		await _press("interact", 0.1)
		await _wait(1.0)
		_check("host opens the hatch", hatch.get(&"state") == "open", "state=%s" % hatch.get(&"state"))
	# room c: strike each gate crew from behind
	var gates := []
	for c in _crew():
		if (c as Crew).has_meta(&"role") and String(c.get_meta(&"role")) == "gate":
			gates.append(c)
	_check("two gate crew", gates.size() == 2)
	p.call(&"teleport", Vector3(-1.0, -29.95, -71.0), 180.0, 0.0)
	await _wait(0.6)
	_check("room c tips shown", tips.any(func(t: String) -> bool: return "每次攻击都会消耗宿主的血量" in t), str(tips))
	for g: Crew in gates:
		if not bool(p.get(&"alive")) or p.get(&"form") != "host":
			break
		var st := g.global_position - g.forward() * 1.8
		p.call(&"teleport", st, _face(st, g.global_position), 0.0)
		await _wait(0.25)
		await _press("primary", 0.25)
		await _wait(0.8)
		_check("first sweep only wounds", g.alive and g.hp < Crew.MAX_HP, "hp=%.0f" % g.hp)
		_shot("wound_%s" % g.name)
		if g.alive:
			var st2 := g.global_position + (p.global_position - g.global_position).normalized() * 1.6
			p.call(&"teleport", st2, _face(st2, g.global_position), 0.0)
			await _wait(0.1)
			await _press("primary", 0.25)
			await _wait(1.0)
		_check("second sweep kills", not g.alive, g.name)
		_shot("kill_%s" % g.name)
	await _wait(0.5)
	_check("still a host after four swings", p.get(&"form") == "host" and float(p.get(&"host_hp")) > 0.0, "form=%s hp=%.0f" % [p.get(&"form"), float(p.get(&"host_hp"))])
	var con: Node3D = d.call(&"_console_of", ZoneDefs.tutorial)
	_check("training console exists", con != null)
	if con and p.get(&"form") == "host":
		_check("objective points at the console", bool(d.get(&"objective_on")))
		var front := con.global_position + con.global_basis.z * 0.9
		p.call(&"teleport", front, _face(front, con.global_position + Vector3(0, -0.3, 0)), -20.0)
		await _wait(0.3)
		_shot("console")
		await _press("interact", 2.4)
		await _wait(0.6)
	_check("exit opened", bool(d.get(&"_exit_open")))
	_check("exit highlighted", bool(d.get(&"objective_on")))
	var ex: Dictionary = ZoneDefs.zone(ZoneDefs.tutorial).exit
	var ep := ZoneDefs.cell_center(ZoneDefs.zone(ZoneDefs.tutorial), ex.l, ex.cell)
	p.call(&"teleport", Vector3(-1.0, -29.95, -53.0), 180.0, 0.0)
	await _wait(0.3)
	_shot("exit")
	p.call(&"teleport", ep + Vector3(0, 0.05, 0), -90.0, 0.0)
	var t := 0.0
	while d.in_tutorial() and t < 40.0:
		await _wait(0.5)
		t += 0.5
	await _wait(1.0)
	_check("entered the hold", int(d.cur) == 0 and d.state == "play", "cur=%d state=%s t=%.1f" % [d.cur, d.state, t])
	_check("as the parasite at full health", p.get(&"form") == "monster" and is_equal_approx(float(p.get(&"monster_hp")), 100.0), "form=%s" % p.get(&"form"))
	_check("training deck unloaded", not d.ship.zones.has(ZoneDefs.tutorial))
	_check("highlight cleared after passing", not bool(d.get(&"objective_on")))
	_check("crew count is the hold+engine total", int(d.crew_left()) == d.total_crew, "%d/%d" % [d.crew_left(), d.total_crew])
	await _wait(2.0)
	_shot("hold")
