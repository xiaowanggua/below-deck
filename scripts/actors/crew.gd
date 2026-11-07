class_name Crew
extends CharacterBody3D
## An armed crew member. Works or patrols; notices the parasite through a confirmation meter
## (narrow front cone, close range); repeated glimpses build suspicion and lead to an
## investigation; gunshots and corpses put them on guard; a stolen body is only recognised by
## watching it strike. A confirmed enemy is shot at in aimed bursts (30 % hits on the parasite,
## 70 % on a host) with a reload after each. A possessed crew member keeps its body here
## (state HOST) and is driven by the player.

enum S { WORK, PATROL, RETURN, SUSPICIOUS, INVESTIGATE, ALERT, SEARCH, COMBAT, CHECK_VENT, WARY, STRUGGLE, DEAD, HOST, WANDER, DOWN }

const WALK := 1.35
const BRISK := 2.1
const RUN := 3.3
const EYE := 1.62
const VIEW_COS := 0.98481        ## a fixed 20-degree cone straight ahead (10 degrees either side)
const MONSTER_RANGE := 5.5       ## straight ahead, the parasite is picked out this far
const SIDE_COS := 0.5            ## +-60 degrees: ...
const SIDE_RANGE := 2.6          ## ... catches it this close
const TOUCH_RANGE := 1.3         ## and anything this close is felt, whichever way they face
const SIGHT_RANGE := 12.0        ## hosts, corpses and the parasite's tell-tale acts
const READY_TIME := 1.5          ## after the alarm: stand and ready the gun before aiming
const READY_FIRST_ATTACK := 2.5  ## ... longer when a crewmate's body first turns on them
const DUCT_GIVE_UP := 2.0        ## seconds the parasite must stay in a duct to shake them off
const TURN := 5.0
const HIT_MONSTER := 0.3
const HIT_HOST := 0.7
const XRAY_RANGE := 15.0         ## the parasite senses the living through walls this close
const MAX_HP := 100.0
const HELP_RANGE := 16.0         ## a crewmate under attack calls in everyone this close
const IDENT_RANGE := 6.0         ## an exposed host is recognised this close ...
const IDENT_TIME := 2.0          ## ... after about this long in view (faster up close)
const HIGH_ABOVE := 0.4          ## the parasite this far above their eyes: they don't look up
const HIGH_RANGE := 2.5          ## ... and only spot it this close, in front

## How each kind of crew member fights. hp; burst [min, max] rounds; gap between rounds; aim
## [min, max] s before a burst; reload s; hit chance multiplier; damage multiplier (bullets);
## keep [near, far] distance to a host; strafe every [min, max] s (0 = holds still); move speed.
const PROFILES := {
	"deckhand": {hp = 90.0, burst = [4, 6], gap = 0.16, aim = [0.35, 0.55], reload = 1.3, hit = 0.8, dmg = 1.0, keep = [2.2, 6.0], strafe = [1.0, 1.8], speed = 3.6},
	"engineer": {hp = 100.0, burst = [3, 4], gap = 0.22, aim = [0.5, 0.8], reload = 1.4, hit = 1.0, dmg = 1.0, keep = [3.6, 9.0], strafe = [1.4, 2.6], speed = 3.3},
	"bosun": {hp = 160.0, burst = [2, 2], gap = 0.5, aim = [0.8, 1.1], reload = 1.8, hit = 1.0, dmg = 2.0, keep = [3.0, 8.0], strafe = [0.0, 0.0], speed = 2.6},
	"officer": {hp = 80.0, burst = [1, 1], gap = 0.3, aim = [0.9, 1.2], reload = 0.6, hit = 1.3, dmg = 1.5, keep = [7.0, 13.0], strafe = [2.0, 3.0], speed = 3.3},
	"sailor_f": {hp = 85.0, burst = [4, 5], gap = 0.13, aim = [0.45, 0.7], reload = 1.2, hit = 0.85, dmg = 1.0, keep = [4.0, 9.0], strafe = [0.6, 1.1], speed = 3.8},
	"cook": {hp = 120.0, burst = [5, 7], gap = 0.11, aim = [0.6, 0.8], reload = 1.6, hit = 0.75, dmg = 1.0, keep = [1.8, 4.5], strafe = [1.6, 2.4], speed = 3.4},
}

signal died(crew: Crew)

var zone := 0
var model_id := "deckhand"
var body: CrewBody
var agent: NavigationAgent3D
var state := S.WORK
var state_t := 0.0
var home := Vector3.ZERO
var home_yaw := 0.0
var work := "Idle_Loop"
var seat := false
var patrol: Array[Vector3] = []
var patrol_i := 0
var alive := true
var hp := MAX_HP
var max_hp := MAX_HP
var prof: Dictionary = PROFILES["engineer"]
var _wander_t := 0.0
var _strafe_t := 0.0
var _help_t := -100.0

# perception
var confirm := 0.0
var suspicion := 0.0
var host_doubt := 0.0
var identify := 0.0               ## 0..1 recognising an exposed host (the HUD shows it)
var _down_t := 0.0                ## knocked flat: seconds left on the deck
var _rag_down := false            ## ... falling as a physical ragdoll
var _getting_up := false
var knows_monster := false
var hostile_host: Crew = null
var last_seen := Vector3.ZERO
var last_seen_t := -100.0
var target: Node3D = null
var target_visible := false
var interest := Vector3.ZERO
var heightened_until := -100.0
var _peak := 0.0
var _seen_monster := false
var _percept_t := 0.0
var _found := {}
var _mumble_t := 0.0

# combat
var aim_t := 0.0
var aim_need := 0.85
var burst_left := 0
var shot_t := 0.0
var reload_t := 0.0
var lost_t := 0.0
var ready_t := 0.0

var _yaw := 0.0
var _want_yaw := 0.0
var _speed := 0.0
var _move_speed := WALK
var _arrived := true
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _look_t := 0.0
var _search_pts: Array[Vector3] = []
var _vent: Node3D
var _audio: AudioStreamPlayer3D
var _wait := 0.0
var _goal := Vector3.ZERO
var _retries := 0


func setup(zi: int, d: Dictionary, pos: Vector3, pts: Array[Vector3]) -> void:
	zone = zi
	model_id = d.get("model", "deckhand")
	prof = (PROFILES.get(model_id, PROFILES["engineer"]) as Dictionary).duplicate(true)
	var over: Variant = d.get("stats")
	if over is Dictionary:
		prof.merge(over, true)          # per-crew overrides from the map editor
	max_hp = float(prof.hp)
	hp = max_hp
	home = pos
	home_yaw = deg_to_rad(float(d.get("yaw", 0.0)))
	work = d.get("anim", "Idle_Loop")
	seat = d.get("seat", false)
	patrol = pts
	state = S.PATROL if not patrol.is_empty() else S.WORK
	_wander_t = randf_range(4.0, 14.0)


func _ready() -> void:
	add_to_group(&"crew")
	collision_layer = 8
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	add_child(cs)
	body = CrewBody.new()
	add_child(body)
	body.setup(model_id, hash(name) + int(home.x * 13.0 + home.z * 7.0), randf_range(1.72, 1.86))
	body.set_work_anim(work)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.5
	agent.target_desired_distance = 0.45
	agent.radius = 0.32
	agent.height = 1.75
	agent.path_max_distance = 3.0
	add_child(agent)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 4.0
	_audio.position = Vector3(0, 1.6, 0)
	add_child(_audio)
	global_position = home
	_yaw = home_yaw
	_want_yaw = home_yaw
	rotation.y = _yaw
	_percept_t = randf() * 0.1
	aim_need = randf_range(prof.aim[0], prof.aim[1])
	if seat:
		_make_seat()
	_last_pos = global_position


func _make_seat() -> void:
	var k := Kit.new(MatLib.new())
	k.box(&"wood", Vector3(0, 0.43, 0.08), Vector3(0.44, 0.05, 0.42), Basis.IDENTITY, false)
	for sx: float in [-0.19, 0.19]:
		for sz: float in [-0.11, 0.27]:
			k.box(&"paint_black", Vector3(sx, 0.21, sz), Vector3(0.03, 0.42, 0.03), Basis.IDENTITY, false)
	var mi := MeshInstance3D.new()
	mi.mesh = k.build_mesh()
	mi.top_level = true
	add_child(mi)
	mi.global_transform = Transform3D(Basis(Vector3.UP, home_yaw), home)


# ------------------------------------------------------------------ helpers

func eye() -> Vector3:
	return global_position + Vector3(0, EYE, 0)


func forward() -> Vector3:
	return -Vector3(sin(_yaw), 0, cos(_yaw))


func is_calm() -> bool:
	return state in [S.WORK, S.PATROL, S.RETURN, S.SUSPICIOUS, S.INVESTIGATE, S.WANDER]


func is_guarded() -> bool:
	return state in [S.ALERT, S.SEARCH, S.COMBAT, S.CHECK_VENT, S.WARY]


func heightened() -> bool:
	return Time.get_ticks_msec() * 0.001 < heightened_until


func los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Can this crew member see world point p (cone + range + line of sight)?
func sees(p: Vector3, max_range: float, cone_cos := VIEW_COS, near_any := 0.0) -> bool:
	if not alive or state in [S.STRUGGLE, S.HOST, S.DOWN]:
		return false
	var e := eye()
	var to := p - e
	var d := to.length()
	if d > max_range:
		return false
	if d > near_any:
		var h := Vector3(to.x, 0, to.z).normalized()
		if forward().dot(h) < cone_cos:
			return false
	return los(e, p)


func set_state(s: S) -> void:
	if state == S.DEAD:
		return
	state = s
	state_t = 0.0
	_arrived = false
	_stuck_t = 0.0


func _say(snd: String, db := -6.0) -> void:
	var st := Sfx.get_stream(snd)
	if st:
		_audio.stream = st
		_audio.volume_db = db
		_audio.pitch_scale = randf_range(0.9, 1.05)
		_audio.play()


func go(p: Vector3, speed: float) -> void:
	agent.target_position = p
	_goal = p
	_retries = 0
	_move_speed = speed
	_arrived = false


## The agent says it's done but we're nowhere near the goal (a path asked for while the map was
## still syncing ends early): ask again a couple of times before giving up.
func _short_of_goal() -> bool:
	if global_position.distance_to(_goal) < 1.0 or _retries >= 3:
		return false
	_retries += 1
	agent.target_position = _goal + Vector3(0.01 * _retries, 0, 0)
	return true


# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	if state == S.HOST or state == S.DEAD:
		return
	if state == S.DOWN:
		_down_tick(delta)
		return
	var active: bool = Game.director == null or bool(Game.director.call(&"crew_active", self))
	state_t += delta
	if active:
		_percept_t -= delta
		if _percept_t <= 0.0:
			_percept_t = 0.1
			_perceive(0.1)
	_think(delta)
	_move(delta)
	_animate(delta)


func _perceive(dt: float) -> void:
	var p: Node3D = Game.player
	if p == null or not bool(p.get(&"alive")) or Game.shot_eye >= 0.0:
		target_visible = false
		return
	var form: String = p.get(&"form")
	var now := Time.get_ticks_msec() * 0.001
	target_visible = false
	# ---- the parasite itself
	var monster_seen := false
	if form == "monster" and not bool(p.get(&"in_duct")) and state != S.STRUGGLE:
		var mp: Vector3 = p.global_position + Vector3(0, 0.16, 0)
		var e := eye()
		var to := mp - e
		var d := to.length()
		var rate := 0.0
		var c := forward().dot(Vector3(to.x, 0, to.z).normalized())
		var flat := Vector2(to.x, to.z).length()
		if to.y > HIGH_ABOVE:
			# up on a container / beam: nobody looks up unless it's right over them, in front
			if flat < HIGH_RANGE and c > SIDE_COS and los(e, mp):
				monster_seen = true
				rate = 1.6
		elif d < MONSTER_RANGE and c > VIEW_COS and los(e, mp):
			monster_seen = true
			var centre := clampf((c - VIEW_COS) / (1.0 - VIEW_COS), 0.0, 1.0)
			rate = lerpf(0.9, 1.3, centre) * lerpf(3.0, 1.1, d / MONSTER_RANGE)
		elif flat < SIDE_RANGE and c > SIDE_COS and los(e, mp):
			monster_seen = true
			rate = 2.6
		elif flat < TOUCH_RANGE and absf(to.y) < 2.0:
			monster_seen = true
			rate = 2.0
		if heightened():
			rate *= 1.6
		if bool(p.get(&"moving_fast")):
			rate *= 1.3
		if knows_monster and monster_seen:
			rate = 99.0
		if monster_seen:
			confirm = minf(confirm + rate * dt, 1.0)
			_peak = maxf(_peak, confirm)
			last_seen = mp
			last_seen_t = now
			if target == p:
				target_visible = true
			if confirm >= 1.0:
				confirm_monster(mp)
			elif is_calm() and confirm > 0.06 and state != S.SUSPICIOUS:
				_suspicious(mp)
	if not monster_seen:
		if _seen_monster:
			suspicion += _peak * 0.5
			_peak = 0.0
		confirm = maxf(confirm - (0.7 if confirm < 0.5 else 0.3) * dt, 0.0)
		if suspicion >= 1.0 and is_calm() and state != S.INVESTIGATE:
			suspicion = 0.35
			_investigate(last_seen)
		suspicion = maxf(suspicion - dt * 0.03, 0.0)
	_seen_monster = monster_seen
	# ---- the host
	if form == "host":
		var h: Crew = p.get(&"host")
		if h and h != self:
			var hp := h.global_position + Vector3(0, 1.3, 0)
			var vis := sees(hp, SIGHT_RANGE)
			if hostile_host == h:
				if vis:
					last_seen = hp
					last_seen_t = now
					target_visible = target == h
					if state != S.COMBAT:
						_combat(h)
			else:
				host_doubt = maxf(host_doubt - dt * 0.05, 0.0)
				_identify(dt, p, h, hp)
	else:
		identify = 0.0
	# ---- corpses
	if is_calm() or state == S.ALERT:
		for c in get_tree().get_nodes_in_group(&"corpse"):
			var cn := c as Node3D
			if _found.has(cn.get_instance_id()):
				continue
			if sees(cn.global_position + Vector3(0, 0.3, 0), 10.0):
				_found[cn.get_instance_id()] = true
				_say("human_alert", -2.0)
				heightened_until = now + 120.0
				_alert(cn.global_position, true)
				break


func confirm_monster(at: Vector3) -> void:
	if state in [S.DEAD, S.HOST]:
		return
	if state == S.DOWN:
		knows_monster = true
		return
	knows_monster = true
	confirm = 1.0
	last_seen = at
	last_seen_t = Time.get_ticks_msec() * 0.001
	if state == S.STRUGGLE or (state == S.COMBAT and target == Game.player):
		return
	_combat(Game.player)


## An exposed host in view: a bar fills (faster the closer it is); full = they know, shoot and
## shout. Out of sight it slowly drains.
func _identify(dt: float, p: Node3D, h: Crew, hp: Vector3) -> void:
	if not bool(p.get(&"exposed")) or state in [S.COMBAT, S.STRUGGLE]:
		identify = maxf(identify - dt * 0.25, 0.0)
		return
	var d := global_position.distance_to(h.global_position)
	if bool(p.get(&"mutated")):
		# tentacles where its hands were: there's no mistaking that, at any distance they can see
		if sees(hp, SIGHT_RANGE, SIDE_COS, 1.5):
			identify = minf(identify + dt / 0.25, 1.0)
			if identify >= 1.0:
				confirm_host(h, READY_TIME)
				call_help(h)
		else:
			identify = maxf(identify - dt * 0.25, 0.0)
		return
	if d < IDENT_RANGE and sees(hp, IDENT_RANGE, SIDE_COS, 1.2):
		identify = minf(identify + dt / IDENT_TIME * lerpf(2.2, 0.8, d / IDENT_RANGE), 1.0)
		if is_calm() and identify > 0.25 and state != S.SUSPICIOUS:
			_suspicious(h.global_position)
		if state == S.SUSPICIOUS:
			interest = h.global_position + Vector3(0, 1.5, 0)
			state_t = minf(state_t, 1.0)
		if identify >= 1.0:
			confirm_host(h, 0.45)
			call_help(h)
	else:
		identify = maxf(identify - dt * 0.25, 0.0)


## Saw the host do something only the parasite does: this host is an enemy now.
func confirm_host(h: Crew, prep := READY_TIME) -> void:
	if state in [S.DEAD, S.HOST, S.STRUGGLE]:
		return
	if state == S.DOWN:
		hostile_host = h
		return
	hostile_host = h
	last_seen = h.global_position + Vector3(0, 1.3, 0)
	last_seen_t = Time.get_ticks_msec() * 0.001
	_combat(h, prep)


func _combat(t: Node3D, prep := READY_TIME) -> void:
	if state != S.COMBAT:
		_alarm()
		_say("human_alert", -1.0)
		Sfx.play_at("gun_raise", global_position + Vector3(0, 1.1, 0), -10.0)
		ready_t = prep
		agent.target_position = global_position
	target = t
	set_state(S.COMBAT)
	aim_t = 0.0
	lost_t = 0.0


## Short alarm sting when the alert bar fills.
func _alarm() -> void:
	var s := Sfx.get_stream("alarm_short")
	if s == null:
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = s
	a.bus = &"SFX"
	a.unit_size = 6.0
	a.volume_db = -4.0
	a.pitch_scale = 1.2
	a.position = Vector3(0, 1.6, 0)
	add_child(a)
	a.play()
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(a, "volume_db", -40.0, 0.3)
	tw.tween_callback(a.queue_free)


func _suspicious(p: Vector3) -> void:
	interest = p
	set_state(S.SUSPICIOUS)
	if _mumble_t <= 0.0:
		_say("human_mumble", -9.0)
		_mumble_t = 6.0


func _investigate(p: Vector3) -> void:
	interest = p
	set_state(S.INVESTIGATE)
	go(p, WALK)
	_say("human_mumble", -8.0)


func _alert(p: Vector3, search_after := true) -> void:
	interest = p
	set_state(S.ALERT)
	go(p, BRISK)
	if not search_after:
		state_t = 0.0


func _search(center: Vector3) -> void:
	set_state(S.SEARCH)
	interest = center
	_search_pts.clear()
	for i in 3:
		var off := Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		_search_pts.append(NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, center + off))
	go(center, BRISK)


## Noise heard (Director routes it). kind: crawl, struggle, gunshot, impact, mutation, body_fall, vent, drop
func hear(pos: Vector3, kind: String) -> void:
	if state in [S.DEAD, S.STRUGGLE, S.HOST, S.COMBAT, S.DOWN]:
		return
	if kind == "gunshot":
		if state != S.ALERT:
			Sfx.play_at("gun_raise", global_position + Vector3(0, 1.1, 0), -12.0)
		_alert(pos)
		return
	if is_calm():
		if kind in ["crawl", "struggle"] and global_position.distance_to(pos) < 6.0:
			# something scuttling right here: wheel round to look
			_suspicious(pos)
			_want_yaw = atan2(-(pos.x - global_position.x), -(pos.z - global_position.z))
			_yaw = lerp_angle(_yaw, _want_yaw, 0.5)
			return
		if state == S.INVESTIGATE:
			interest = pos
			go(pos, WALK)
		else:
			_investigate(pos)
	elif state in [S.ALERT, S.SEARCH]:
		interest = pos
		go(pos, BRISK)


## Saw the parasite slip into a duct.
func saw_vent(v: Node3D) -> void:
	if state in [S.DEAD, S.STRUGGLE, S.HOST, S.DOWN]:
		return
	_vent = v
	knows_monster = true
	set_state(S.CHECK_VENT)
	go(v.call(&"outside_point"), BRISK)


func _back_to_routine(slow := false) -> void:
	if knows_monster:
		heightened_until = Time.get_ticks_msec() * 0.001 + 90.0
	knows_monster = false
	target = null
	confirm = 0.0
	ready_t = 0.0
	set_state(S.RETURN)
	var sp := WALK * (0.7 if slow else 1.0)
	if patrol.is_empty():
		go(home, sp)
	else:
		patrol_i = _nearest_patrol()
		go(patrol[patrol_i], sp)


func _nearest_patrol() -> int:
	var best := 0
	for i in patrol.size():
		if patrol[i].distance_to(global_position) < patrol[best].distance_to(global_position):
			best = i
	return best


func _think(delta: float) -> void:
	_mumble_t -= delta
	var p: Node3D = Game.player
	# the parasite stayed in a duct long enough: they lose it and drift back to their posts
	if p and p.get(&"form") == "monster" and float(p.get(&"duct_time")) >= DUCT_GIVE_UP:
		if state in [S.COMBAT, S.SEARCH, S.CHECK_VENT, S.ALERT] and (target == p or knows_monster or state != S.COMBAT):
			_back_to_routine(true)
	match state:
		S.WORK:
			body.look_at_world(null)
			if global_position.distance_to(home) > 0.6:
				set_state(S.RETURN)
				go(home, WALK)
			else:
				_want_yaw = home_yaw
				# nobody stands at one post for ever: stretch the legs, look at something, come back
				_wander_t -= delta
				if _wander_t <= 0.0 and not seat:
					_wander_t = randf_range(10.0, 22.0)
					var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(2.5, 6.0)
					var map := get_world_3d().navigation_map
					var pt := NavigationServer3D.map_get_closest_point(map, home + off)
					if pt.distance_to(home) > 1.5 and absf(pt.y - home.y) < 0.5:
						set_state(S.WANDER)
						go(pt, WALK * 0.85)
						_wait = randf_range(2.0, 5.0)
		S.WANDER:
			if agent.is_navigation_finished() and state_t > 0.5:
				_wait -= delta
				if _wait <= 0.0:
					set_state(S.RETURN)
					go(home, WALK * 0.85)
		S.PATROL:
			if _arrived:
				_wait -= delta
				if _wait <= 0.0:
					patrol_i = (patrol_i + 1) % patrol.size()
					go(patrol[patrol_i], WALK)
					_wait = randf_range(1.5, 4.0)
			elif agent.is_navigation_finished() and state_t > 0.5 and not _short_of_goal():
				_arrived = true
		S.RETURN:
			if agent.is_navigation_finished() and state_t > 0.3 and not _short_of_goal():
				if patrol.is_empty():
					global_position = global_position.lerp(Vector3(home.x, global_position.y, home.z), 0.2)
					set_state(S.WORK)
				else:
					set_state(S.PATROL)
					_arrived = true
		S.SUSPICIOUS:
			_face(interest)
			body.look_at_world(interest)
			if state_t > 2.8 and confirm < 0.05:
				body.look_at_world(null)
				_back_to_routine()
		S.INVESTIGATE:
			body.look_at_world(interest + Vector3(0, 0.3, 0) if state_t < 1.5 else null)
			if agent.is_navigation_finished() and state_t > 0.3:
				_look_around(delta)
				if _look_t > randf_range(3.0, 5.0):
					_back_to_routine()
		S.ALERT:
			if agent.is_navigation_finished() and state_t > 0.3:
				_look_around(delta)
				if _look_t > 4.0:
					_search(interest)
		S.SEARCH:
			if agent.is_navigation_finished() and state_t > 0.3:
				_look_around(delta)
				if _look_t > 1.8 and not _search_pts.is_empty():
					go(_search_pts.pop_back(), BRISK)
					_look_t = 0.0
				elif (_search_pts.is_empty() and _look_t > 2.0) or state_t > 14.0:
					_back_to_routine()
		S.CHECK_VENT:
			if agent.is_navigation_finished() and state_t > 0.3:
				if _vent:
					_face(_vent.global_position)
				_look_t += delta
				if _look_t > 2.5:
					_search(global_position)
		S.WARY:
			var h: Crew = p.get(&"host") if p and p.get(&"form") == "host" else null
			if h == null or host_doubt <= 0.2 or state_t > 25.0:
				_back_to_routine()
			else:
				_face(h.global_position)
				body.look_at_world(h.global_position + Vector3(0, 1.5, 0))
				var dd := global_position.distance_to(h.global_position)
				if dd > 5.0:
					go(h.global_position, WALK)
				elif dd < 2.5:
					go(global_position + (global_position - h.global_position).normalized() * 1.5, WALK)
				else:
					agent.target_position = global_position
				host_doubt = maxf(host_doubt - delta * 0.02, 0.0)
		S.COMBAT:
			_combat_tick(delta)
		S.STRUGGLE:
			pass


## Hold position and keep watching straight ahead (no scanning around).
func _look_around(delta: float) -> void:
	_look_t += delta
	body.look_at_world(null)


func _face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		_want_yaw = atan2(-d.x, -d.z)


func _combat_tick(delta: float) -> void:
	var t := target
	var gone := t == null or not is_instance_valid(t)
	if not gone:
		if t == Game.player:
			gone = not bool(t.get(&"alive"))
		elif t is Crew:
			gone = not (t as Crew).alive or (t as Crew).state != S.HOST
	if gone:
		_back_to_routine()
		return
	if t == Game.player and Game.player.get(&"form") != "monster":
		# the parasite changed bodies; unless we saw it, we lost it
		if hostile_host == null or Game.player.get(&"host") != hostile_host:
			_search(last_seen)
			return
	var tp := _target_point()
	if ready_t > 0.0:
		# alarm raised: stand still, face it and ready the gun; no shots yet
		ready_t -= delta
		agent.target_position = global_position
		_face(tp)
		body.look_at_world(tp)
		if target_visible:
			lost_t = 0.0
		return
	if target_visible:
		lost_t = 0.0
		_face(tp)
		body.look_at_world(tp)
		var d := global_position.distance_to(Vector3(tp.x, global_position.y, tp.z))
		var vs_host := target is Crew
		var keep: Array = prof.keep
		var spd: float = prof.speed
		_strafe_t -= delta
		if vs_host and d < float(keep[0]):
			# too close to that thing: back off while shooting
			var away := global_position - Vector3(tp.x, global_position.y, tp.z)
			go(global_position + away.normalized() * 3.0 + _side_step(away) * 0.8, spd * 0.8)
		elif d > float(keep[1]) + 3.0 or (vs_host and d > float(keep[1])):
			# close in to their own fighting distance (rushers come right up)
			var to_t := Vector3(tp.x, global_position.y, tp.z) - global_position
			go(global_position + to_t.normalized() * (d - (float(keep[0]) + float(keep[1])) * 0.5), spd)
		elif _strafe_t <= 0.0 and float(prof.strafe[1]) > 0.0:
			# sidestep now and then so they aren't sitting ducks
			_strafe_t = randf_range(prof.strafe[0], prof.strafe[1])
			var to_t := Vector3(tp.x, global_position.y, tp.z) - global_position
			var pt := global_position + _side_step(to_t) * randf_range(1.2, 2.4)
			pt = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, pt)
			if los(pt + Vector3(0, EYE, 0), tp):
				go(pt, WALK)
		elif agent.is_navigation_finished():
			agent.target_position = global_position
		if reload_t > 0.0:
			reload_t -= delta
		elif burst_left > 0:
			shot_t -= delta
			if shot_t <= 0.0:
				_shoot(tp)
				burst_left -= 1
				shot_t = float(prof.gap)
				if burst_left == 0:
					reload_t = float(prof.reload)
					body.reload()
					Sfx.play_at("gun_reload", global_position + Vector3(0, 1.2, 0), -6.0)
		else:
			aim_t += delta
			if aim_t >= aim_need:
				burst_left = randi_range(prof.burst[0], prof.burst[1])
				shot_t = 0.0
				aim_t = 0.0
				aim_need = randf_range(prof.aim[0], prof.aim[1])
	else:
		aim_t = maxf(aim_t - delta, 0.0)
		lost_t += delta
		if reload_t > 0.0:
			reload_t -= delta
		if lost_t > 0.8:
			_search(last_seen)


## A sideways direction (left or right at random) relative to `fwd`.
func _side_step(fwd: Vector3) -> Vector3:
	var side := Vector3(-fwd.z, 0, fwd.x).normalized()
	return side if randf() < 0.5 else -side


func _target_point() -> Vector3:
	if target == Game.player and Game.player.get(&"form") == "monster":
		return Game.player.global_position + Vector3(0, 0.16, 0)
	if target is Crew:
		return (target as Crew).global_position + Vector3(0, 1.25, 0)
	return last_seen


func _shoot(tp: Vector3) -> void:
	body.fire()
	var mz := body.muzzle_pos()
	Sfx.play_at("gunshot", mz, 2.0, randf_range(0.95, 1.05), 14.0)
	if Game.director:
		Game.director.call(&"noise", mz, 10.0, "gunshot", self)
	var p: Node3D = Game.player
	var small: bool = p.get(&"form") == "monster"
	var chance := clampf((HIT_MONSTER if small else HIT_HOST) * float(prof.hit), 0.05, 0.95)
	var hit_player: bool = (target == p or (target is Crew and target == p.get(&"host"))) and randf() < chance
	if hit_player:
		p.call(&"take_damage", float(p.call(&"bullet_damage")) * float(prof.dmg), self)
		_tracer(mz, tp)
	else:
		var miss := tp + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.5), randf_range(-0.6, 0.6))
		var dir := (miss - mz).normalized()
		var q := PhysicsRayQueryParameters3D.create(mz, mz + dir * 40.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end: Vector3 = hit.position if hit else mz + dir * 40.0
		_tracer(mz, end)
		if hit:
			Sfx.play_at("hit_metal", end, -14.0, randf_range(1.6, 2.2), 3.0)
			if Game.director:
				Game.director.call(&"impact_fx", end, hit.normal)


func _tracer(a: Vector3, c: Vector3) -> void:
	if Game.director:
		Game.director.call(&"tracer", a, c)


func _move(delta: float) -> void:
	var g := ShipMotion.gravity_local * 9.8 if ShipMotion else Vector3.DOWN * 9.8
	var want := Vector3.ZERO
	var navigating := state not in [S.WORK, S.SUSPICIOUS, S.STRUGGLE] and not agent.is_navigation_finished()
	if state == S.PATROL and _arrived:
		navigating = false
	if navigating:
		var nxt := agent.get_next_path_position()
		var dir := nxt - global_position
		dir.y = 0.0
		if dir.length() > 0.05:
			want = dir.normalized() * _move_speed
			if state != S.COMBAT and state != S.WARY:
				_want_yaw = atan2(-dir.x, -dir.z)
		_open_doors(want)
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(want, (8.0 if want.length() > 0.1 else 10.0) * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y += g.y * delta
	move_and_slide()
	_speed = Vector3(velocity.x, 0, velocity.z).length()
	_yaw = lerp_angle(_yaw, _want_yaw, 1.0 - exp(-TURN * delta))
	rotation.y = _yaw
	# stuck: give up on the current goal
	if navigating:
		if global_position.distance_to(_last_pos) < _move_speed * delta * 0.25:
			_stuck_t += delta
			if _stuck_t > 2.5:
				_stuck_t = 0.0
				agent.target_position = global_position
				_arrived = true
		else:
			_stuck_t = 0.0
	_last_pos = global_position


func _open_doors(want: Vector3) -> void:
	if want.length() < 0.1:
		return
	for d in get_tree().get_nodes_in_group(&"interactable"):
		if not d.has_method(&"interact") or d.get(&"state") != "closed":
			continue
		var dn := d as Node3D
		var to := dn.global_position - global_position
		to.y = 0.0
		if to.length() < 1.6 and to.normalized().dot(want.normalized()) > 0.1:
			d.call(&"interact")


func _animate(delta: float) -> void:
	var gun := 0.0
	var aim := false
	match state:
		S.WORK:
			body.set_base("work")
		S.CHECK_VENT:
			body.set_base("crouch" if agent.is_navigation_finished() else "loco")
			gun = 1.0
		S.STRUGGLE:
			body.set_base("struggle")
		_:
			body.set_base("loco")
	if state in [S.ALERT, S.SEARCH, S.WARY]:
		gun = 1.0
	elif state == S.COMBAT:
		gun = 1.0
		aim = reload_t <= 0.0 and target_visible and ready_t <= 0.0
	body.set_gun(gun, aim)
	body.set_speed(_speed)


# ------------------------------------------------------------------ possession / death

## Struggle while the parasite takes over. Returns to normal with `release(true)`.
func begin_struggle() -> void:
	set_state(S.STRUGGLE)
	agent.target_position = global_position
	velocity = Vector3.ZERO
	body.set_struggle(0.0)
	body.set_base("struggle")


func struggle_amount(v: float) -> void:
	body.set_struggle(v)


func end_struggle_alive() -> void:
	body.set_struggle(0.0)
	confirm_monster(Game.player.global_position)


## Player takes the body: AI stops, collision off, appearance starts to turn.
func become_host() -> void:
	state = S.HOST
	body.set_struggle(0.0)
	body.look_at_world(null)
	collision_layer = 0
	collision_mask = 0
	agent.target_position = global_position
	body.set_base("loco")
	body.set_gun(0.0, false)
	body.set_infection(0.08, 0.5)
	remove_from_group(&"crew_alive")


## Struck by the host's sweep. Returns true when it kills.
func take_hit(dmg: float, dir: Vector3, attacker: Crew) -> bool:
	if not alive:
		return false
	hp -= dmg
	if hp <= 0.0:
		kill("swipe", dir)
		if Game.director:
			Game.director.call(&"gore", self, dir)
		return true
	# bleeding and furious, shouting for the others; a solid blow puts them on the deck
	_say("human_grunt", -2.0)
	if dmg >= 35.0:
		knock_down(dir, 0.9)
	else:
		body.hit()
	if Game.director:
		Game.director.call(&"wound", self, dir)
	var to := global_position + dir * 0.7
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), to + Vector3(0, 0.9, 0), 1)
	if dmg < 35.0 and get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(self, "global_position", to, 0.18)
	if attacker:
		confirm_host(attacker, 0.35)
		call_help(attacker)
	return false


## Bowled over (dash strike, a can, the edge of a falling stack): flat on the deck for `secs`, then
## back up and straight back into the fight.
func knock_down(dir: Vector3, secs := 1.0) -> void:
	if not alive or state in [S.HOST, S.STRUGGLE, S.DEAD]:
		return
	set_state(S.DOWN)
	_down_t = secs + 1.0
	_getting_up = false
	agent.target_position = global_position
	velocity = Vector3.ZERO
	body.set_gun(0.0, false)
	body.look_at_world(null)
	dir.y = 0.0
	# physics takes the body down; if the skeleton can't be made physical, fall back to animation
	_rag_down = body.start_ragdoll(dir, 2.2)
	if not _rag_down:
		body.set_base("dead")
		body.time_scale(1.7)
		if dir.length() > 0.05:
			_slide(dir.normalized(), 1.4, 0.3)
	_say("human_grunt", 0.0)


func _down_tick(delta: float) -> void:
	_down_t -= delta
	if _rag_down and not _getting_up and _down_t < 0.5:
		_getting_up = true
		body.stop_ragdoll()
		body.set_base("getup")
	elif not _rag_down and _down_t < 1.1 and _down_t + delta >= 1.1:
		body.time_scale(1.0)
		body.set_base("getup")
	if _down_t <= 0.0:
		_rag_down = false
		_getting_up = false
		body.set_base("loco")
		var h: Crew = Game.player.get(&"host") if Game.player else null
		if hostile_host and hostile_host == h:
			set_state(S.ALERT)
			confirm_host(h, 0.3)
		else:
			set_state(S.ALERT)
			_alert(global_position)


## Slide along the deck, stopping short of walls.
func _slide(dir: Vector3, dist: float, secs: float) -> void:
	var from := global_position + Vector3(0, 0.9, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * (dist + 0.4), 1))
	if hit:
		dist = maxf(from.distance_to(hit.position) - 0.45, 0.0)
	create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).tween_property(self, "global_position", global_position + dir * dist, secs)


## Run through from behind: lifted on the tentacle, a last spasm, dropped face down.
func kill_backstab(dir: Vector3) -> void:
	if not alive:
		return
	var p0 := global_position
	kill("backstab")
	body.set_base("struggle")
	body.set_struggle(1.0)
	_say("human_death", -2.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", p0 + Vector3(0, 0.24, 0) + dir * 0.08, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.4)
	tw.tween_callback(func() -> void:
		body.set_struggle(0.0)
		body.time_scale(1.4)
		if Game.director:
			Game.director.call(&"gore", self, dir))
	tw.tween_property(self, "global_position", p0 + dir * 0.55, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if not body.start_ragdoll(dir, 0.8):
			body.set_base("dead"))


## Shout for help: everyone in earshot turns on the host and closes in.
func call_help(h: Crew) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _help_t < 2.0 or h == null:
		return
	_help_t = now
	_say("human_alert", 0.0)
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == self or not cr.alive or cr.state in [S.HOST, S.STRUGGLE, S.DEAD]:
			continue
		if cr.global_position.distance_to(global_position) > HELP_RANGE:
			continue
		if cr.hostile_host == h and cr.state == S.COMBAT:
			continue
		cr.confirm_host(h, randf_range(0.5, 1.1))
		if not cr.sees(h.global_position + Vector3(0, 1.3, 0), SIGHT_RANGE * 1.5, -1.0):
			cr.go(h.global_position, RUN)


func kill(cause := "", knock := Vector3.ZERO) -> void:
	if not alive:
		return
	alive = false
	state = S.DEAD
	body.set_xray(0.0)
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	body.set_struggle(0.0)
	body.look_at_world(null)
	body.set_gun(0.0, false)
	add_to_group(&"corpse")
	_say("human_death", -4.0)
	Sfx.play_at("body_fall", global_position + Vector3(0, 0.3, 0), -4.0)
	if Game.director:
		Game.director.call(&"noise", global_position, 5.0, "body_fall", self)
	died.emit(self)
	set_physics_process(false)
	# the body drops as a physical ragdoll; with no usable skeleton, the old animation fall
	var away := knock if knock.length() > 0.01 else -global_basis.z
	var speed := 2.4
	match cause:
		"explosion": speed = 6.0
		"shot": speed = 3.4
		"crush": speed = 1.0
		"stab": speed = 1.4
		"host": speed = 0.8
		"backstab": speed = 0.0          # settle after the scripted lift, in kill_backstab
	if cause == "backstab" or not body.start_ragdoll(away, speed):
		body.set_base("dead")
		match cause:
			"explosion":
				_blast(knock)
			"shot":
				body.time_scale(1.5)
				_fling(knock, 1.8, 0.2)
			"crush":
				body.time_scale(2.6)
			_:
				if knock != Vector3.ZERO:
					_fling(knock)


## Thrown by a blast: up and out in an arc, tumbling, and down hard.
func _blast(dir: Vector3) -> void:
	body.time_scale(1.8)
	var from := global_position + Vector3(0, 0.9, 0)
	var dist := randf_range(2.0, 3.4)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * (dist + 0.4), 1))
	if hit:
		dist = maxf(from.distance_to(hit.position) - 0.45, 0.0)
	var p0 := global_position
	var p1 := p0 + dir * dist
	var up := randf_range(0.7, 1.2)
	var tilt := randf_range(0.5, 1.1)
	_yaw = atan2(dir.x, dir.z)
	rotation.y = _yaw
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		global_position = p0.lerp(p1, k) + Vector3(0, up * 4.0 * k * (1.0 - k), 0)
		body.rotation.x = -tilt * sin(k * PI), 0.0, 1.0, 0.55)
	tw.tween_callback(func() -> void: body.rotation.x = 0.0)


## Thrown back by the blow: slide the body away (stopping short of walls) while it falls.
func _fling(dir: Vector3, far := 1.6, secs := 0.35) -> void:
	var from := global_position + Vector3(0, 0.9, 0)
	var dist := randf_range(far * 0.65, far)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (dist + 0.4), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		dist = maxf(from.distance_to(hit.position) - 0.45, 0.0)
	var to := global_position + dir * dist
	var tw := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", to, secs)
	_yaw = atan2(dir.x, dir.z)
	rotation.y = _yaw


func _process(_delta: float) -> void:
	# the parasite's sense: the living show through walls nearby
	var p: Node3D = Game.player
	if p == null or not alive or state == S.HOST:
		return
	var d := global_position.distance_to(p.global_position)
	body.set_xray(clampf((XRAY_RANGE - d) / 3.0, 0.0, 1.0))
