class_name Director
extends Node
## Game flow. Starts on the training deck (ZoneDefs.tutorial: room tips, an exit that opens once
## its last room is clear, then a fade into the hold as the parasite). Streams zones (the current
## one plus the next, built over several frames while the player is still behind the locked
## bulkhead; the one behind is freed once its door seals), spawns crew, routes noise and witness
## checks, keeps the checkpoint taken at every zone entry, and decides fail / win. Crew left alive
## in a sealed zone retreat into the next one.

signal state_changed(state: String)
signal zone_entered(zi: int)
signal crew_killed(left: int)
signal tip(lines: Array)              ## guide text for the HUD, one line after another

var ship: ShipBuilder
var player: CharacterBody3D
var state := "loading"           ## loading, play, fail, win
var cur := 0
var total_crew := 0
var killed := 0
var carried := 0
var checkpoint := {}
var unlocked := {}
var crew_root: Node3D
var fx_root: Node3D
var _crew := {}                  ## zi -> Array[Crew]
var _sealing := -1
var _fail_t := 0.0
var _t := 0.0
var _tips_shown := {}
var _exit_open := false
var _leaving := false
var objective := Vector3.ZERO      ## where the HUD marker points (an opened door, a console)
var objective_on := false
var _beacon: OmniLight3D
var _glowing: Array[MeshInstance3D] = []
var _glow_mat: ShaderMaterial


func _ready() -> void:
	Game.director = self
	for zi in ZoneDefs.campaign:
		total_crew += (ZoneDefs.zone(zi).crew as Array).size()


func start(p_ship: ShipBuilder, p_player: CharacterBody3D) -> void:
	ship = p_ship
	player = p_player
	crew_root = Node3D.new()
	crew_root.name = "Crew"
	add_child(crew_root)
	fx_root = Node3D.new()
	fx_root.name = "FX"
	add_child(fx_root)
	if not ship.has_meta(&"begun"):          # the title screen may have built the hold already
		ship.begin()
		ship.build_exterior()
	if Game.tutorial and ZoneDefs.tutorial >= 0:
		await _start_tutorial()
		return
	var first := _first_zone()
	ship.async_build = true               # the screen is black while loading: keep frames coming
	await ship.build_zone(first)
	await _wait_nav(first)
	_spawn_zone(first, 0)
	if Game.all_zones:
		for zi in ZoneDefs.campaign:
			if zi == first:
				continue
			await ship.build_zone(zi)
			await _wait_nav(zi)
			_spawn_zone(zi, 0)
	cur = first
	var sp := spawn_point(first)
	if Game.start_at != Vector4.INF:
		sp = Transform3D(Basis(Vector3.UP, deg_to_rad(Game.start_at.w)), Vector3(Game.start_at.x, Game.start_at.y, Game.start_at.z))
	player.call(&"teleport", sp.origin, rad_to_deg(sp.basis.get_euler().y))
	checkpoint = {zone = first, snap = player.call(&"snapshot"), carried = 0, killed = 0}
	_set_state("play")
	ship.async_build = true
	_prepare(next_zone(first))


## The zone a run starts in: the first campaign zone, or the one the editor asked to play.
func _first_zone() -> int:
	if Game.start_zone != "" and ZoneDefs.index_of(Game.start_zone) >= 0:
		return ZoneDefs.index_of(Game.start_zone)
	return ZoneDefs.campaign[0]


func _start_tutorial() -> void:
	var tz := ZoneDefs.tutorial
	if not player.is_connected(&"denied", _on_denied):
		player.connect(&"denied", _on_denied)
		player.connect(&"form_changed", func(f: String) -> void:
			if f == "host":
				_event_tip("host"))
	ship.async_build = true
	await ship.build_zone(tz)
	await _wait_nav(tz)
	_spawn_zone(tz, 0)
	cur = tz
	var sp := spawn_point(tz)
	player.call(&"teleport", sp.origin, rad_to_deg(sp.basis.get_euler().y))
	checkpoint = {zone = tz, snap = player.call(&"snapshot"), carried = 0, killed = 0}
	_set_state("play")
	ship.async_build = true
	_prepare(next_zone(tz))


func in_tutorial() -> bool:
	return cur == ZoneDefs.tutorial


## The zone that follows zi in play order, -1 after the last.
func next_zone(zi: int) -> int:
	return ZoneDefs.next_zone(zi)


## The zone played before zi, -1 for the first.
func prev_zone(zi: int) -> int:
	var i := ZoneDefs.campaign.find(zi)
	return ZoneDefs.campaign[i - 1] if i > 0 else -1


func _tutorial_tick() -> void:
	var z: Dictionary = ZoneDefs.zone(cur)
	var p := player.global_position
	var gx := int(floor((p.x - ZoneDefs.X0) / ZoneDefs.S))
	var gz := int(floor((p.z - ZoneDefs.Z0) / ZoneDefs.S)) - int(z.row0)
	var room := ZoneDefs.char_at(cur, float(z.layers[0].y), gx, gz + int(z.row0))
	var tips := _tip_set(z, "tips")
	if tips.has(room) and not _tips_shown.has(room):
		_tips_shown[room] = true
		tip.emit(tips[room])
	if not _exit_open:
		# the way on, one thing at a time: the hatch that needs hands, then the console
		var con := _console_of(cur)
		var hatch: Node3D = null
		for h in get_tree().get_nodes_in_group(&"hands_hatch"):
			hatch = h as Node3D
		if hatch and hatch.get(&"state") != "open" and room in ["a", "b", ""]:
			_set_objective(_door_mid(hatch), true, true, hatch)
		elif con and not unlocked.get(cur, false):
			_set_objective(con.global_position + Vector3(0, 1.3, 0), true, true, con)
		if unlocked.get(cur, false):
			_exit_open = true          # console_unlocked opened the doors and set the objective
			tip.emit(["舱门已开启，穿过高亮的舱门"])
	_exit_tick()


## The zone's exit marker: walk into it (once the zone allows leaving) and the level changes —
## fade, load the target zone, put the player down at its spawn point. The tutorial leaves for the
## hold as the parasite with a fresh kill count; the settings live in the zone's `exit` data.
func _exit_tick() -> void:
	if _leaving:
		return
	var z: Dictionary = ZoneDefs.zone(cur)
	var ex: Variant = z.get("exit")
	if not ex is Dictionary:
		return
	var need_unlock: bool = bool((ex as Dictionary).get("after_unlock", z.get("console") is Dictionary))
	if need_unlock and not unlocked.get(cur, false):
		return
	var ep := ZoneDefs.cell_center(z, int(ex.l), ex.cell)
	var p := player.global_position
	if Vector2(p.x - ep.x, p.z - ep.z).length() < 1.6 and absf(p.y - ep.y) < 1.5:
		_transition(ex)


## Fade out of the training deck and wake up in the hold as the parasite.
func _transition(ex: Dictionary) -> void:
	_leaving = true
	_set_objective(Vector3.ZERO, false, false)
	_set_state("loading")
	var t0 := Time.get_ticks_msec()
	await get_tree().create_timer(1.8).timeout
	var target := ZoneDefs.index_of(String(ex.get("to", "")))
	if target < 0:
		target = next_zone(cur)
	while not ship.zone_ready(target) and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	if not _crew.has(target):
		_spawn_zone(target, 0)
	var from := cur
	for c in _crew.get(from, []):
		if is_instance_valid(c):
			(c as Node).queue_free()
	_crew.erase(from)
	for f in fx_root.get_children():
		f.queue_free()
	ship.unload_zone(from)
	cur = target
	if bool(ex.get("reset", false)):
		killed = 0
	var sp := spawn_point(target)
	var form := String(ex.get("form", "keep"))
	var snap: Dictionary = player.call(&"snapshot") if form == "keep" else {form = form}
	player.call(&"restore", snap, sp.origin, rad_to_deg(sp.basis.get_euler().y))
	checkpoint = {zone = target, snap = player.call(&"snapshot"), carried = 0, killed = killed}
	_leaving = false
	_set_state("play")
	zone_entered.emit(target)
	_prepare(next_zone(target))


func _set_state(s: String) -> void:
	state = s
	state_changed.emit(s)


func _wait_nav(zi: int) -> void:
	var t0 := Time.get_ticks_msec()
	while not ship.zone_ready(zi) and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame


## Build zone zi in the background and populate it (its crew idle until the player is near).
func _prepare(zi: int) -> void:
	if zi < 0 or not ZoneDefs.is_playable(zi) or ship.zones.has(zi):
		return
	# not during the fade-in: the first seconds in a zone are when hitches show most
	await get_tree().create_timer(3.0).timeout
	if ship.zones.has(zi):
		return
	await ship.build_zone(zi)
	await _wait_nav(zi)
	if not _crew.has(zi):
		_spawn_zone(zi, 0)
	if unlocked.get(prev_zone(zi), false):
		_open_bulkhead(zi)


func spawn_point(zi: int) -> Transform3D:
	var z: Dictionary = ZoneDefs.zone(zi)
	var s: Dictionary = z.spawn
	var p := ZoneDefs.cell_center(z, s.l, s.cell) + Vector3(s.off.x, 0, s.off.y)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(s.yaw)), p + Vector3(0, 0.05, 0))


func _spawn_zone(zi: int, extra: int) -> void:
	var list: Array = []
	var z: Dictionary = ZoneDefs.zone(zi)
	for d: Dictionary in z.crew:
		list.append(_spawn_crew(zi, d))
	# survivors of the zone behind: they fell back here and walk the corridors on edge
	var routes := _corridor_cells(zi)
	for i in extra:
		if routes.size() < 2:
			break
		var a: Array = routes[(i * 7) % routes.size()]
		var b: Array = routes[(i * 7 + routes.size() / 2) % routes.size()]
		var d2 := {model = ["deckhand", "engineer", "bosun", "sailor_f"][i % 4], anim = "Idle_Loop", l = a[0], c = a[1],
			patrol = [a[1], b[1]], patrol_layer = b[0]}
		var cr := _spawn_crew(zi, d2)
		cr.heightened_until = 1e9
		list.append(cr)
	_crew[zi] = list


func _spawn_crew(zi: int, d: Dictionary) -> Crew:
	var z: Dictionary = ZoneDefs.zone(zi)
	var l: int = d.get("l", 0)
	var c: Vector2i = d.c
	var off: Vector2 = d.get("off", Vector2.ZERO)
	var pos := ZoneDefs.cell_center(z, l, c) + Vector3(off.x, 0.05, off.y)
	var pts: Array[Vector3] = []
	for pc in d.get("patrol", []):
		if pc is Vector3i:            # (x, row, layer): a route across floors
			pts.append(ZoneDefs.cell_center(z, (pc as Vector3i).z, Vector2i(pc.x, pc.y)) + Vector3(0, 0.05, 0))
		else:
			pts.append(ZoneDefs.cell_center(z, d.get("patrol_layer", l), pc) + Vector3(0, 0.05, 0))
	var cr := Crew.new()
	cr.name = "Crew_%d_%d" % [zi, crew_root.get_child_count()]
	cr.setup(zi, d, pos, pts)
	var role := String(d.get("role", "gate" if d.get("gate", false) else ""))
	if role != "":
		cr.set_meta(&"role", role)
	crew_root.add_child(cr)
	cr.died.connect(_on_crew_died)
	return cr


func _corridor_cells(zi: int) -> Array:
	var out := []
	var z: Dictionary = ZoneDefs.zone(zi)
	for l in (z.layers as Array).size():
		var m: Array = z.layers[l].map
		for j in m.size():
			for i in 16:
				var t := (m[j] as String)[i]
				if t == "C" or t == "X":
					out.append([l, Vector2i(i, j)])
	return out


## Host body recreated when a checkpoint is restored with the player inside a host.
func spawn_host_body(model: String, pos: Vector3, yaw_deg: float) -> Crew:
	var cr := _spawn_crew(cur, {model = model, anim = "Idle_Loop", c = Vector2i.ZERO, yaw = yaw_deg})
	cr.global_position = pos
	cr.home = pos
	return cr


func _on_crew_died(c: Crew) -> void:
	if c.zone == ZoneDefs.tutorial:
		return
	killed += 1
	crew_killed.emit(total_crew - killed)
	if killed >= total_crew and state == "play":
		_set_state("win")
		Sfx.play_2d("creature_screech", -6.0, 0.7)


func crew_left() -> int:
	return total_crew - killed


# ------------------------------------------------------------------ zones

func zone_at(p: Vector3) -> int:
	var gx := int(floor((p.x - ZoneDefs.X0) / ZoneDefs.S))
	var gz := int(floor((p.z - ZoneDefs.Z0) / ZoneDefs.S))
	var best := -1
	var best_dy := 99.0
	for zi in ZoneDefs.campaign:
		var z: Dictionary = ZoneDefs.zone(zi)
		for ly: Dictionary in z.layers:
			var y: float = ly.y
			var dy := p.y - y
			if dy < -0.6 or dy > 4.0:
				continue
			var t := ZoneDefs.char_at(zi, y, gx, gz)
			if (ZoneDefs.walkable(t) or t == "v" or t == "@") and dy < best_dy:
				best_dy = dy
				best = zi
	return best


## The zone's console has been worked: open what it is linked to (ZoneDefs.console_targets, set
## in the map editor) and point the HUD at the first door it opened.
func console_unlocked(zi: int) -> void:
	unlocked[zi] = true
	Sfx.play_2d("alarm_short", -14.0)
	var first: Node3D = null
	for t: String in ZoneDefs.console_targets(ZoneDefs.zone(zi)):
		if t == "next_entry":
			var nz := next_zone(zi)
			if ship.zones.has(nz):
				_open_bulkhead(nz)
			continue
		var d := _zone_door(zi, t)
		if d == null:
			continue
		d.set(&"state", "closed")
		d.call(&"interact")
		Sfx.play_at("bulkhead_open", d.global_position + Vector3(0, 1.2, 0), 2.0)
		if first == null:
			first = d
	if first:
		_set_objective(_door_mid(first), true, true, first)


func _zone_door(zi: int, id: String) -> Node3D:
	for d in get_tree().get_nodes_in_group(&"zone_door"):
		if int(d.get_meta(&"zone", -1)) == zi and String(d.get_meta(&"door_id", "")) == id:
			return d as Node3D
	return null


func _console_of(zi: int) -> Node3D:
	for c in get_tree().get_nodes_in_group(&"console"):
		if int(c.get(&"zone")) == zi:
			return c as Node3D
	return null


## Centre of a hinged door's opening (the node sits on the hinge).
func _door_mid(d: Node3D) -> Vector3:
	return d.global_position + d.global_basis.x * float(d.get(&"width")) * 0.5 + Vector3(0, 1.1, 0)


## A zone may carry `<key>_touch` variants of its tips for the on-screen controls (no keys to
## name on a phone); they override one room at a time.
func _tip_set(z: Dictionary, key: String) -> Dictionary:
	var base: Dictionary = z.get(key, {})
	var over: Dictionary = z.get(key + "_touch", {})
	if not Game.touch or over.is_empty():
		return base
	var out := base.duplicate()
	for k in over:
		out[k] = over[k]
	return out


func _event_tip(key: String) -> void:
	if not in_tutorial():
		return
	var ev := _tip_set(ZoneDefs.zone(cur), "event_tips")
	if ev.has(key) and not _tips_shown.has("ev_" + key):
		_tips_shown["ev_" + key] = true
		tip.emit(ev[key])


func _on_denied(reason: String) -> void:
	_event_tip(reason)


## The HUD marker and a pulsing light at the target, with the target itself glowing — until the
## player gets there.
func _set_objective(p: Vector3, on: bool, light: bool, glow: Node = null) -> void:
	if on and objective_on and p.is_equal_approx(objective):
		return
	objective = p
	objective_on = on
	for m in _glowing:
		if is_instance_valid(m):
			m.material_overlay = null
	_glowing.clear()
	if on and glow:
		if _glow_mat == null:
			_glow_mat = ShaderMaterial.new()
			_glow_mat.shader = preload("res://shaders/objective_glow.gdshader")
		for mi in glow.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.material_overlay == null:
				m.material_overlay = _glow_mat
				_glowing.append(m)
	if light and on:
		if _beacon == null or not is_instance_valid(_beacon):
			_beacon = OmniLight3D.new()
			_beacon.light_color = Color(0.9, 0.95, 1.0)
			_beacon.omni_range = 4.5
			_beacon.shadow_enabled = false
			add_child(_beacon)
		_beacon.global_position = p
		_beacon.visible = true
	elif _beacon and is_instance_valid(_beacon):
		_beacon.visible = false


func _bulkhead(zi: int) -> Node3D:
	if not ship.zones.has(zi):
		return null
	for d in (ship.zones[zi].root as Node).find_children("*", "", true, false):
		if d.is_in_group(&"bulkhead"):
			return d as Node3D
	return null


func _open_bulkhead(zi: int) -> void:
	var d := _bulkhead(zi)
	if d == null:
		return
	d.set(&"state", "closed")
	d.call(&"interact")
	Sfx.play_at("bulkhead_open", d.global_position + Vector3(0, 1.2, 0), 2.0)
	_set_objective(_door_mid(d), true, true, d)


func _enter_zone(zi: int) -> void:
	_set_objective(Vector3.ZERO, false, false)
	var prev := cur
	cur = zi
	if player.get(&"host") != null:
		(player.get(&"host") as Crew).zone = zi
	checkpoint = {zone = zi, snap = player.call(&"snapshot"), carried = 0, killed = killed}
	_sealing = prev
	zone_entered.emit(zi)


func _spawn_zone_extra(zi: int, n: int, list: Array) -> void:
	# they arrive somewhere the player can't see them appear: far off and out of sight
	var routes: Array = []
	var z: Dictionary = ZoneDefs.zone(zi)
	var eye := player.global_position + Vector3(0, 1.6, 0)
	var space := get_viewport().world_3d.direct_space_state
	for r: Array in _corridor_cells(zi):
		var p := ZoneDefs.cell_center(z, r[0], r[1]) + Vector3(0, 1.4, 0)
		if p.distance_to(eye) < 18.0:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, p, 1)).is_empty():
			continue
		routes.append(r)
	if routes.is_empty():
		routes = _corridor_cells(zi)
	for i in n:
		var a: Array = routes[(i * 11 + 5) % routes.size()]
		var b: Array = routes[(i * 11 + 5 + routes.size() / 2) % routes.size()]
		var cr := _spawn_crew(zi, {model = ["deckhand", "engineer", "bosun", "sailor_f"][i % 4], anim = "Idle_Loop", l = a[0], c = a[1], patrol = [a[1], b[1]], patrol_layer = b[0]})
		cr.heightened_until = 1e9
		list.append(cr)


func _seal_behind() -> void:
	if _sealing < 0:
		return
	var door := _bulkhead(cur)
	if door and door.global_position.distance_to(player.global_position) < 3.0:
		return
	if door:
		if door.get(&"target") as float > 5.0:
			door.call(&"interact")
		door.set(&"state", "locked")
		Sfx.play_at("door_close", door.global_position + Vector3(0, 1.2, 0), 0.0, 0.7)
	var old := _sealing
	_sealing = -1
	# survivors fall back into this zone; their old bodies and the zone behind go
	carried = 0
	for c in _crew.get(old, []):
		if not is_instance_valid(c):
			continue
		var cr := c as Crew
		if cr.state == Crew.S.HOST:
			continue
		if cr.alive:
			carried += 1
		cr.queue_free()
	_crew.erase(old)
	if carried > 0 and _crew.has(cur):
		_spawn_zone_extra(cur, carried, _crew[cur])
	checkpoint.carried = carried
	checkpoint.killed = killed
	ship.unload_zone(old)
	_prepare(next_zone(cur))


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	_t += delta
	if _beacon and is_instance_valid(_beacon) and _beacon.visible:
		_beacon.light_energy = 0.8 + 0.7 * sin(_t * 4.0)
	if state == "play" and in_tutorial():
		_tutorial_tick()
	elif state == "play":
		var z := zone_at(player.global_position)
		if z >= 0 and z == next_zone(cur) and ship.zones.has(z):
			_enter_zone(z)
		_exit_tick()
		if _sealing >= 0:
			_seal_behind()
	elif state == "fail":
		_fail_t += delta
		if _fail_t > 1.0 and Input.is_action_just_pressed(&"restart"):
			restart_checkpoint()


func player_died() -> void:
	_fail_t = 0.0
	_set_state("fail")


func restart_checkpoint() -> void:
	var zi: int = checkpoint.zone
	for k in _crew.keys():
		for c in _crew[k]:
			if is_instance_valid(c):
				(c as Node).queue_free()
	_crew.clear()
	for n in get_tree().get_nodes_in_group(&"zone_temp"):
		n.queue_free()
	for f in fx_root.get_children():
		f.queue_free()
	killed = checkpoint.killed
	cur = zi
	_sealing = -1
	unlocked.erase(zi)
	_tips_shown.clear()
	_exit_open = false
	_set_objective(Vector3.ZERO, false, false)
	await get_tree().process_frame
	_spawn_zone(zi, 0)
	if checkpoint.carried > 0:
		_spawn_zone_extra(zi, checkpoint.carried, _crew[zi])
	var nz := next_zone(zi)
	if ship.zones.has(nz):
		_spawn_zone(nz, 0)
		var d := _bulkhead(nz)
		if d:
			d.set(&"target", 0.0)
			d.set(&"state", "locked")
	for c in get_tree().get_nodes_in_group(&"console"):
		if int(c.get(&"zone")) == zi:
			c.call(&"reset")
	for d2 in get_tree().get_nodes_in_group(&"interactable"):
		if d2.has_meta(&"initial_state") and d2.has_method(&"reset_state"):
			d2.call(&"reset_state")
	var sp := spawn_point(zi)
	player.call(&"restore", checkpoint.snap, sp.origin, rad_to_deg(sp.basis.get_euler().y))
	_set_state("play")


func crew_active(c: Crew) -> bool:
	if c.zone == cur:
		return true
	return c.global_position.distance_to(player.global_position) < 16.0


# ------------------------------------------------------------------ senses

## Crew members (other than `exclude`) who can see any of the points right now.
func watchers(points: Array, exclude: Node, max_range := Crew.SIGHT_RANGE) -> Array:
	var out: Array = []
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == exclude or not cr.alive or cr.state in [Crew.S.HOST, Crew.S.STRUGGLE, Crew.S.DEAD]:
			continue
		if not crew_active(cr):
			continue
		for p: Vector3 in points:
			if cr.sees(p, max_range):
				out.append(cr)
				break
	return out


func noise(pos: Vector3, radius: float, kind: String, source: Node) -> void:
	var space := get_viewport().world_3d.direct_space_state
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == source or not cr.alive or not crew_active(cr):
			continue
		var d := cr.global_position.distance_to(pos)
		if d > radius:
			continue
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.3, 0), cr.eye(), 1)
		if not space.intersect_ray(q).is_empty() and d > radius * 0.55:
			continue
		cr.hear(pos, kind)


func on_possessed(_c: Crew) -> void:
	pass


func on_detached(_c: Crew) -> void:
	pass


# ------------------------------------------------------------------ fx

func tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.95, 0.85, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)
	im.surface_end()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_root.add_child(mi)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)


func impact_fx(pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 35.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -9.8, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.015, 0.015)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.6)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = mat
	p.mesh = qm
	fx_root.add_child(p)
	p.global_position = pos + normal * 0.02
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func blood(pos: Vector3, dir: Vector3) -> void:
	if ship == null:
		return
	var d := Decal.new()
	d.texture_albedo = load(MatLib.GEN % "decal_blood")
	d.size = Vector3(1.8, 0.6, 1.8)
	d.cull_mask = 1
	fx_root.add_child(d)
	d.global_position = pos + Vector3(0, 0.05, 0)
	d.rotation.y = randf() * TAU
	get_tree().create_timer(40.0).timeout.connect(d.queue_free)
	# a spatter on whatever is behind the victim
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.2, 0), pos + Vector3(0, 1.2, 0) + dir * 2.5, 1)
	var hit := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if hit:
		var w := Decal.new()
		w.texture_albedo = d.texture_albedo
		w.size = Vector3(1.0, 0.4, 1.2)
		w.cull_mask = 1
		fx_root.add_child(w)
		var up: Vector3 = hit.normal
		var ref := Vector3.UP if absf(up.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var x := ref.cross(up).normalized()
		w.global_transform = Transform3D(Basis(x, up, x.cross(up)), hit.position)


## Soft round puff for the blood mist (an untextured quad read as a hard red square).
var _puff_tex: Texture2D


func _puff() -> Texture2D:
	if _puff_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_puff_tex = t
	return _puff_tex


## A body cut down by the sweep: a burst of blood and mist thrown along the blow, spatter on the
## floor and on whatever stands behind. No coloured flash light: the ship keeps one light colour.
func gore(c: Crew, dir: Vector3) -> void:
	var chest := c.global_position + Vector3(0, 1.15, 0)
	for pass_i in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = 70 if pass_i == 0 else 26
		p.lifetime = 0.9 if pass_i == 0 else 0.6
		p.direction = (dir + Vector3(0, 0.45, 0)).normalized()
		p.spread = 38.0 if pass_i == 0 else 70.0
		p.initial_velocity_min = 2.5 if pass_i == 0 else 0.6
		p.initial_velocity_max = 7.5 if pass_i == 0 else 2.0
		p.gravity = Vector3(0, -12.0, 0) if pass_i == 0 else Vector3(0, -1.0, 0)
		p.damping_min = 0.5
		p.damping_max = 2.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.6
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0.2 if pass_i == 0 else 1.6))
		p.scale_amount_curve = curve
		var qm := QuadMesh.new()
		qm.size = Vector2(0.03, 0.03) if pass_i == 0 else Vector2(0.22, 0.22)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.42, 0.02, 0.02) if pass_i == 0 else Color(0.3, 0.02, 0.02, 0.4)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if pass_i == 1 else BaseMaterial3D.TRANSPARENCY_DISABLED
		if pass_i == 1:
			mat.albedo_texture = _puff()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = false
		qm.material = mat
		p.mesh = qm
		fx_root.add_child(p)
		p.global_position = chest
		p.emitting = true
		get_tree().create_timer(2.0).timeout.connect(p.queue_free)
	blood(c.global_position + dir * 0.6, dir)
	# a long smear along the throw
	if ship != null:
		var d := Decal.new()
		d.texture_albedo = load(MatLib.GEN % "decal_blood")
		d.size = Vector3(1.4, 0.6, 2.8)
		d.cull_mask = 1
		fx_root.add_child(d)
		d.global_position = c.global_position + dir * 1.6 + Vector3(0, 0.05, 0)
		d.rotation.y = atan2(dir.x, dir.z)
		get_tree().create_timer(40.0).timeout.connect(d.queue_free)
	Sfx.play_at("blood_splash", chest, 0.0)
	Sfx.play_at("bone_crunch", chest, -2.0)


## A sweep that didn't kill: a spurt of blood from the wound and a splash at the feet.
func wound(c: Crew, dir: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 34
	p.lifetime = 0.7
	p.direction = (dir + Vector3(0, 0.6, 0)).normalized()
	p.spread = 30.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(0.028, 0.028)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.42, 0.02, 0.02)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = mat
	p.mesh = qm
	fx_root.add_child(p)
	p.global_position = c.global_position + Vector3(0, 1.2, 0)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
	blood(c.global_position + dir * 0.4, dir)
	Sfx.play_at("hit_flesh", c.global_position + Vector3(0, 1.2, 0), 2.0, 0.9)
