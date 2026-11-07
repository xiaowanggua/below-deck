extends Node
## Training deck run-through: godot --path . -- --qa=res://tools/tutorial_test.gd  (add --headless for no shots)
## Walks the five rooms: leap the pipes, climb the container and pounce on the deckhand, open the
## hatch, backstab, spear shot, smash the planks, throw a fuel can, push the stack, dash, console,
## detach, then out into the hold.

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


func _aim(at: Vector3) -> void:
	var cam: Vector3 = (p.get(&"camera") as Camera3D).global_position
	var v := at - cam
	p.call(&"teleport", p.global_position, rad_to_deg(atan2(-v.x, -v.z)), rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length())))


func _put(at: Vector3, look: Vector3) -> void:
	p.call(&"teleport", at, _face(at, look), 0.0)
	await _wait(0.15)
	_aim(look)
	await _wait(0.25)


func _in_room(c: Crew, z0: float, z1: float) -> bool:
	return c.global_position.z > z0 and c.global_position.z < z1


## Back to its post, calm: earlier noise in the test may have sent it off.
func _reset(c: Crew) -> void:
	if c == null or not c.alive:
		return
	c.hostile_host = null
	c.knows_monster = false
	c.target = null
	c.global_position = c.home
	c.set_state(Crew.S.WORK)
	c.set(&"_wander_t", 30.0)


func _heal() -> void:
	p.set(&"host_hp", 150.0)
	p.set(&"stamina", 1.0)


func _run() -> void:
	_check("starts on the training deck", d.in_tutorial() and int(d.cur) == ZoneDefs.tutorial, "cur=%d" % d.cur)
	_check("tutorial crew spawned", _crew().size() == 8, "n=%d" % _crew().size())
	_check("room a tip shown", tips.size() >= 1 and String(tips[0]).begins_with("WASD"), str(tips))
	_shot("start")
	# room a: leap the pipe run
	p.call(&"teleport", Vector3(-1.0, -29.95, -94.0), 180.0, 0.0)
	await _wait(0.5)
	await _press("dash", 0.08)
	await _wait(0.12)
	_check("leap takes off", bool(p.get(&"_air")), "y=%.2f" % p.global_position.y)
	await _wait(1.2)
	_check("leap clears the pipes", p.global_position.z > -91.6 and not bool(p.get(&"_air")), "z=%.2f" % p.global_position.z)
	# room b: up the strap onto the container
	var cl: Node3D = null
	for v in get_tree().get_nodes_in_group(&"climb"):
		if (v as Node3D).global_position.y < -20.0:
			cl = v
	_check("climb point built", cl != null)
	if cl == null:
		return
	var path: PackedVector3Array = cl.call(&"path_world")
	await _put(path[0] + Vector3(0, 0.05, 0), path[2])
	_check("climb hint", p.get(&"hint") == "climb", "hint=%s" % p.get(&"hint"))
	await _press("interact", 0.08)
	await _wait(2.4)
	_check("on top of the container", p.global_position.y > -27.6, "y=%.2f" % p.global_position.y)
	_shot("top")
	var c1: Crew = null
	for c: Crew in _crew():
		if _in_room(c, -86.0, -72.0):
			c1 = c
	_reset(c1)
	await _wait(0.1)
	_aim(c1.global_position + Vector3(0, 1.45, 0))
	await _wait(0.3)
	_check("pounce target found", p.get(&"pounce_target") == c1, "t=%s hint=%s" % [p.get(&"pounce_target"), p.get(&"hint")])
	await _press("dash", 0.08)
	await _wait(2.0)
	_check("pounce took the body", p.get(&"form") == "host" and p.get(&"host") == c1, "form=%s" % p.get(&"form"))
	_check("room b tips shown", tips.any(func(t: String) -> bool: return "飞扑寄生" in t), str(tips))
	_shot("host")
	if p.get(&"form") != "host":
		return
	# the hatch to room c needs hands
	var hatch: Node3D = null
	for h in get_tree().get_nodes_in_group(&"hands_hatch"):
		hatch = h
	_check("hatch found closed", hatch != null and hatch.get(&"state") == "closed")
	if hatch:
		await _put(Vector3(-1.0, -29.95, -73.4), Vector3(-1.0, -29.0, -71.0))
		await _press("interact", 0.1)
		await _wait(1.0)
		_check("host opens the hatch", hatch.get(&"state") == "open", "state=%s" % hatch.get(&"state"))
	# room c: backstab the engineer at the wall, then spear the deckhand at the far end
	_heal()
	var c2: Crew = null
	var c3: Crew = null
	for c: Crew in _crew():
		if _in_room(c, -70.0, -56.0):
			if c.patrol.is_empty():
				c2 = c
			else:
				c3 = c
	var st := c2.global_position - c2.forward() * 1.3
	await _put(st, c2.global_position + Vector3(0, 1.1, 0))
	_check("backstab hint", p.get(&"hint") == "backstab", "hint=%s" % p.get(&"hint"))
	await _press("primary", 0.08)
	await _wait(1.2)
	_check("backstab kills", not c2.alive)
	_shot("backstab")
	_heal()
	await _put(Vector3(-1.0, -29.95, -68.5), c3.global_position + Vector3(0, 1.25, 0))
	Input.action_press("charge")
	for i in 8:
		await _wait(0.1)
		_aim(c3.global_position + Vector3(0, 1.25, 0))
	_check("charge armed", float(p.get(&"charge_k")) >= 1.0 and p.get(&"shot_target") == c3, "k=%.2f" % float(p.get(&"charge_k")))
	Input.action_release("charge")
	await _wait(0.2)
	_shot("spear")
	await _wait(1.0)
	_check("spear kills at range", not c3.alive)
	_check("spear costs the right arm", not bool((p.get(&"arms") as Array)[0]) and bool((p.get(&"arms") as Array)[1]))
	# corridor to room d: smash the planks (and the engineer pressed behind them)
	_heal()
	var c4: Crew = null
	for c: Crew in _crew():
		if c.home.z > -54.0 and c.home.z < -52.0:
			c4 = c
	_reset(c4)
	await _put(Vector3(-1.0, -29.95, -55.6), Vector3(-1.0, -29.0, -53.0))
	_check("plank hint", p.get(&"hint") == "plank", "hint=%s" % p.get(&"hint"))
	await _press("primary", 0.1)
	await _wait(1.0)
	_check("blow through the planks kills", c4 != null and not c4.alive)
	await _press("primary", 0.1)
	await _wait(1.0)
	var planks_left := 0
	for pw in get_tree().get_nodes_in_group(&"plank"):
		planks_left += 1 if (pw as Node3D).global_position.y < -20.0 else 0
	_check("planks smashed", planks_left == 0, "left=%d" % planks_left)
	_shot("planks")
	# room d: pick up a fuel can and throw it at the pair
	_heal()
	await _put(Vector3(-5.2, -29.95, -52.7), Vector3(-5.3, -29.7, -51.5))
	_check("pickup hint", p.get(&"hint") == "pickup", "hint=%s" % p.get(&"hint"))
	await _press("interact", 0.08)
	await _wait(0.3)
	await _wait(0.5)
	_check("carrying a can", p.get(&"carry") != null)
	_shot("carry")
	var pair: Array = []
	for c: Crew in _crew():
		if c.alive and c.home.z > -48.0 and c.home.z < -40.0:
			_reset(c)
			pair.append(c)
	await _wait(0.3)
	if not pair.is_empty() and p.get(&"carry") != null:
		var tgt: Vector3 = (pair[0] as Crew).global_position
		await _put(Vector3(-1.0, -29.95, -51.0), tgt + Vector3(0, 1.9, 0))
		await _press("primary", 0.08)
		await _wait(3.5)
		_shot("blast")
		var dead := 0
		for c: Crew in pair:
			dead += 0 if c.alive else 1
		_check("the can explodes on the pair", dead >= 1, "%d of %d dead" % [dead, pair.size()])
	# room e: shove the stack onto the engineer, dash at the bosun
	_heal()
	var c7: Crew = null
	var c8: Crew = null
	for c: Crew in _crew():
		if _in_room(c, -40.0, -26.0):
			if c.patrol.is_empty():
				c7 = c
			else:
				c8 = c
	if c7:
		# the noise so far may have sent it off to look: put it back at its post for the test
		c7.global_position = Vector3(5.2, -30.0, -33.0)
		c7.hostile_host = null
		c7.knows_monster = false
		c7.target = null
		c7.set_state(Crew.S.WORK)
		c7.set(&"_wander_t", 30.0)
	await _put(Vector3(1.7, -29.95, -33.0), Vector3(3.4, -28.6, -33.0))
	_check("push hint", p.get(&"hint") == "push", "hint=%s" % p.get(&"hint"))
	await _press("interact", 0.08)
	await _wait(1.8)
	_check("the stack crushes the engineer", c7 != null and not c7.alive)
	_shot("stack")
	_heal()
	if c8 and c8.alive:
		_reset(c8)
		await _wait(0.3)
		var from := c8.global_position + Vector3(6.0, 0, 0)
		await _put(Vector3(from.x, -29.95, from.z), c8.global_position + Vector3(0, 1.2, 0))
		await _press("dash", 0.08)
		await _wait(0.75)
		_check("dash strike lands", not c8.alive or c8.state == Crew.S.DOWN or c8.hp < c8.max_hp, "state=%d hp=%.0f" % [c8.state, c8.hp])
		await _wait(0.3)
		if c8.alive:
			await _put(p.global_position, c8.global_position + Vector3(0, 1.1, 0))
			await _press("primary", 0.1)
			await _wait(0.8)
	# whoever is still up would keep the host under fire at the console
	for c: Crew in _crew():
		if c.alive and c.state != Crew.S.HOST:
			c.kill("swipe")
	await _wait(3.0)
	_heal()
	var con: Node3D = d.call(&"_console_of", ZoneDefs.tutorial)
	_check("training console exists", con != null)
	if con and p.get(&"form") == "host":
		var front := con.global_position + con.global_basis.z * 0.9
		p.call(&"teleport", front, _face(front, con.global_position + Vector3(0, -0.3, 0)), -20.0)
		await _wait(0.3)
		await _press("interact", 2.4)
		await _wait(0.6)
	_check("exit opened", bool(d.get(&"_exit_open")))
	await _press("detach", 0.7)
	await _wait(1.0)
	_check("X leaves the body", p.get(&"form") == "monster", "form=%s" % p.get(&"form"))
	var ex: Dictionary = ZoneDefs.zone(ZoneDefs.tutorial).exit
	var ep := ZoneDefs.cell_center(ZoneDefs.zone(ZoneDefs.tutorial), ex.l, ex.cell)
	p.call(&"teleport", ep + Vector3(0, 0.05, 0), -90.0, 0.0)
	var t := 0.0
	while d.in_tutorial() and t < 40.0:
		await _wait(0.5)
		t += 0.5
	await _wait(1.0)
	_check("entered the hold", int(d.cur) == 0 and d.state == "play", "cur=%d state=%s t=%.1f" % [d.cur, d.state, t])
	_check("as the parasite at full health", p.get(&"form") == "monster" and is_equal_approx(float(p.get(&"monster_hp")), 100.0), "form=%s" % p.get(&"form"))
	_check("training deck unloaded", not d.ship.zones.has(ZoneDefs.tutorial))
	_check("crew count is the hold+engine total", int(d.crew_left()) == d.total_crew, "%d/%d" % [d.crew_left(), d.total_crew])
	var climbs := 0
	for v in get_tree().get_nodes_in_group(&"climb"):
		climbs += 1
	_check("hold has climbing points", climbs >= 5, "n=%d" % climbs)
	await _wait(2.0)
	_shot("hold")
