extends CharacterBody3D
## The parasite. Two forms share the controls (WASD, mouse, Shift):
##  monster - a small mass of flesh close to the floor: quiet crawl, loud fast crawl, takes five
##            bullets, hold primary on an unwatched crew member to take him (1.5 s, latched after
##            0.4 s — once latched, gunfire no longer shakes it off), interact to slip into ducts.
##            Space springs forward (anywhere); from up high, aimed at a crew member below, it is a
##            pounce that takes the body in a moment. E at a climbing point carries it up / down.
##  host    - a stolen crew body (fifteen bullets) that passes as crew. Hold primary to aim a
##            tentacle sweep (Q backs out), release to commit (two sweeps kill; you keep moving).
##            From behind, primary is a backstab that kills outright. Hold the charge button (RMB)
##            to arm a tentacle spear, release to fire: one hit kills, the arm tears off with it;
##            with both arms gone the body is spent. Space is a long dash that lands in a strike
##            and bowls the target over. Hold X to leave the body. E picks up a fuel can (primary
##            throws it) or shoves over a crate stack. Attacking exposes the body unless it was a
##            clean kill nobody saw; exposed, crew who get a good look recognise it.
##            The body shot dead -> detach.
##  Both forms heal slowly back to half health after standing still for a few seconds.

signal form_changed(form: String)
signal damaged(from_dir: Vector3, amount: float)
signal denied(reason: String)      ## tried a door / console it can't use: no_hands, under_fire

const M_WALK := 1.45
const M_FAST := 3.9
const H_WALK := 2.1
const H_RUN := 4.4
const ACCEL := 10.0
const SPRINT_SECONDS := 7.0
const M_EYE := 0.2
const H_EYE := 1.62
const M_RADIUS := 0.15
const M_HEIGHT := 0.32
const H_RADIUS := 0.28
const H_HEIGHT := 1.75
const POSSESS_RANGE := 2.5
const POSSESS_TIME := 1.5
const LATCH_TIME := 0.4
const SWIPE_RANGE := 3.8
const SWIPE_HALF := 50.0
const WINDUP := 0.22             ## anticipation a touch longer, the strike itself snappier;
const SWEEP := 0.12              ## the hit still lands ~0.28 s after release and a swing
const RECOVER := 0.26            ## still takes ~0.6 s (a queued strike cuts the recovery)
const STYLES := ["sweep", "rising", "sweep", "slam"]    ## swing shapes, cycled in order (sides alternate too)
const POUNCE_MULT := 1.0        ## dash + strike: one sweep's worth, plus the knock-down
const MONSTER_HP := 100.0
const MONSTER_BULLET := 20.0    ## five bullets kill the parasite
const HOST_HP := 150.0
const HOST_BULLET := 10.0       ## fifteen for a stolen body
const SWIPE_DAMAGE := 60.0      ## crew have 100: two sweeps
const DASH_COST := 0.6          ## of the stamina bar
const DASH_TIME := 0.4
const DASH_REACH := 12.0
const DASH_HOP := 0.45          ## height of the leap's arc
const FIRE_LOCK := 2.5          ## seconds after a hit when hands are too busy for doors
const REGEN_DELAY := 3.0        ## seconds standing still before healing starts
const REGEN_RATE := 0.035       ## of max health per second
const REGEN_CAP := 0.5          ## healing stops at half health
const ATTACK_MOVE := 0.6        ## walking speed while swinging (attacks don't root you)
const STAB_RANGE := 2.0         ## backstab: this close, roughly in front of us ...
const STAB_FRONT := 40.0
const STAB_BEHIND := -0.5       ## ... and we're behind them (their forward . towards us)
const STAB_TOTAL := 0.85
const CHARGE_TIME := 0.6        ## RMB held this long arms the tentacle spear
const SHOT_RANGE := 15.0
const SHOT_ASSIST := 4.5        ## degrees of aim help
const SHOT_TEAR := 0.42         ## the arm tears off this far into the shot
const SHOT_TOTAL := 0.75
const DETACH_HOLD := 0.5
const LEAP_COST := 0.25         ## the parasite's spring / pounce
const LEAP_SPEED := 4.8
const LEAP_UP := 3.6
const POUNCE_HEIGHT := 1.3      ## pounce-possession: at least this far above the target ...
const POUNCE_REACH := 7.0       ## ... this close (flat) ...
const POUNCE_CONE := 14.0       ## ... and about where we look
const POUNCE_ARC := 0.6
const POUNCE_TAKE := 0.7        ## seconds on its back to finish (vs POSSESS_TIME on foot)
const CLIMB_SPEED := 1.9

@export var mouse_sensitivity := 0.0022
@export var fov := 74.0

var form := "monster"
var alive := true
var host: Crew = null
var in_duct := false
var duct_time := 0.0               ## how long we've been inside a duct
var moving_fast := false
var monster_hp := MONSTER_HP
var host_hp := HOST_HP
var host_hp_max := HOST_HP
var arms := [true, true]           ## right, left still available
var mutated := false
var stamina := 1.0
var exhausted := false
var noise := 0.0
var hint := ""                     ## current action icon: possess, door, vent, console, no_hands, ""
var block_reason := ""             ## why the crew member in front can't be taken
var candidate: Crew = null
var possess_t := -1.0              ## >= 0 while taking a body
var possess_target: Crew = null
var attack_phase := ""             ## "", aim, windup, sweep, recover
var attack_t := 0.0
var attack_side := 0
var detach_t := -1.0
var detach_len := 0.5
var console_t := 0.0
var transition_t := -1.0
var hurt := 0.0                    ## 0..1 recent damage, for the screen edge
var last_hit_dir := Vector3.ZERO
var regen_t := 0.0                 ## stamina recovery delay
var still_t := 0.0                 ## time standing still without being hit (healing)
var blood := 0.0                   ## 0..1 blood on the lens after a kill
var vent_hint: Node3D = null
var exposed := false               ## this body has been seen for what it is (_after_attack)
var charge_k := -1.0               ## RMB charge 0..1 (-1 = not charging)
var shot_target: Crew = null       ## who the spear would hit (aim help)
var pounce_target: Crew = null     ## up high: who a leap would take
var pounce_arc := PackedVector3Array()
var detach_k := -1.0               ## X held 0..1
var carry: Node3D = null           ## a fuel can in hand

var head: Node3D
var camera: Camera3D
var viewmodel: Node3D
var ray: RayCast3D
var probe: Area3D
var _shape: CollisionShape3D
var _yaw := 0.0
var _pitch := 0.0
var _yaw_s := 0.0
var _pitch_s := 0.0
var _eye := M_EYE
var _bob := 0.0
var _t := 0.0
var _noise_t := 0.0
var _noise_f := FastNoiseLite.new()
var _shake := 0.0
var _tr_from := Transform3D.IDENTITY
var _tr_to := Transform3D.IDENTITY
var _tr_len := 0.45
var _tr_vent: Node3D
var _step_audio: AudioStreamPlayer3D
var _breath: AudioStreamPlayer
var _struggle_snd := 0.0
var _console: Node3D
var _sense: OmniLight3D
var _low_audio: AudioStreamPlayer
var _low_stream := ""
var _choke: AudioStreamPlayer3D
var _hitstop_t := 0.0
var _witnesses: Array = []         ## crew who saw a latched possession; they turn on the new host
var dash_t := -1.0                 ## >= 0 while lunging
var attack_style := "sweep"
var _style_i := 0
var _queued := false               ## strike pressed during the last one's recovery
var _pounce := false               ## strike pressed during a lunge: hit on landing
var _dmg_mult := 1.0
var _dash_from := Vector3.ZERO
var _dash_to := Vector3.ZERO
var _fov_kick := 0.0
var _land := 0.0                   ## landing dip of the view after a lunge
var _last_hit := -100.0
var _deny_t := 0.0
var _air := false                  ## mid-leap
var _air_t := 0.0
var _fall_t := 0.0
var _stun_t := 0.0
var _pounce_c: Crew = null
var _pounce_t := -1.0
var _pounce_len := 0.5
var _pounce_from := Vector3.ZERO
var _pounce_to := Vector3.ZERO
var _pounce_c0 := Vector3.ZERO
var _quick := false                ## this possession began with a pounce
var _climb_path := PackedVector3Array()
var _climb_t := -1.0
var _climb_len := 1.0
var _climb_n := Vector3.ZERO
var _climb_snd := 0.0
var _stab_c: Crew = null
var _stab_victim: Crew = null
var _stab_done := false
var _shot_end := Vector3.ZERO
var _shot_victim: Crew = null
var _shot_obj: Node = null
var _shot_done := false
var _knock := false
var _first_strike := false
var _eye_s := M_EYE
var _settle := 0.0


func _ready() -> void:
	Game.player = self
	collision_layer = 2
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.3
	safe_margin = 0.01
	_shape = CollisionShape3D.new()
	_shape.shape = CapsuleShape3D.new()
	add_child(_shape)
	head = Node3D.new()
	add_child(head)
	camera = Camera3D.new()
	camera.fov = fov
	camera.near = 0.02
	camera.far = 600.0
	camera.current = true
	camera.cull_mask = 0xFFFFF & ~2       # layer 2: our own host body
	head.add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -2.2)
	ray.collision_mask = 1
	ray.add_exception(self)
	camera.add_child(ray)
	probe = Area3D.new()
	probe.collision_layer = 0
	probe.collision_mask = 4
	probe.monitorable = false
	var ps := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.2
	ps.shape = sph
	ps.position = Vector3(0, 0.15, 0)
	probe.add_child(ps)
	add_child(probe)
	viewmodel = preload("res://scripts/player/viewmodel.gd").new()
	camera.add_child(viewmodel)
	_sense = OmniLight3D.new()
	_sense.light_color = ShipBuilder.LIGHT_COL
	_sense.omni_range = 1.6
	_sense.light_energy = 0.0
	_sense.shadow_enabled = false
	_sense.light_volumetric_fog_energy = 0.0
	_sense.position = Vector3(0, 0.25, -0.2)
	add_child(_sense)
	_step_audio = AudioStreamPlayer3D.new()
	_step_audio.bus = &"SFX"
	_step_audio.unit_size = 2.0
	add_child(_step_audio)
	_breath = AudioStreamPlayer.new()
	_breath.bus = &"SFX"
	_breath.volume_db = -60.0
	_breath.stream = Sfx.get_loop("breath_heavy")
	add_child(_breath)
	_low_audio = AudioStreamPlayer.new()
	_low_audio.bus = &"SFX"
	_low_audio.volume_db = -60.0
	add_child(_low_audio)
	_choke = AudioStreamPlayer3D.new()
	_choke.bus = &"SFX"
	_choke.unit_size = 5.0
	add_child(_choke)
	_noise_f.frequency = 0.35
	_set_form("monster")


# ------------------------------------------------------------------ form

func _set_form(f: String) -> void:
	form = f
	if f != "monster":
		# the leap preview belongs to the crawling body; don't leave it on the screen
		pounce_target = null
		pounce_arc = PackedVector3Array()
	var cap := _shape.shape as CapsuleShape3D
	if f == "monster":
		cap.radius = M_RADIUS
		cap.height = M_HEIGHT
		floor_max_angle = deg_to_rad(55.0)
	else:
		cap.radius = H_RADIUS
		cap.height = H_HEIGHT
		floor_max_angle = deg_to_rad(50.0)
	_shape.position = Vector3(0, cap.height * 0.5, 0)
	viewmodel.call(&"set_form", f, host)
	form_changed.emit(f)


func teleport(pos: Vector3, yaw_deg: float, pitch_deg := 0.0) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_yaw = deg_to_rad(yaw_deg)
	_pitch = deg_to_rad(pitch_deg)
	_yaw_s = _yaw
	_pitch_s = _pitch


func yaw() -> float:
	return _yaw_s


func look_dir() -> Vector3:
	return -camera.global_basis.z


func host_flawed() -> bool:
	return form == "host" and (not arms[0] or not arms[1] or mutated or (host != null and host.body.holster_empty))


func arms_left() -> int:
	return int(arms[0]) + int(arms[1])


## Being shot at: no time for wheels and keyboards.
func under_fire() -> bool:
	if Time.get_ticks_msec() * 0.001 - _last_hit < FIRE_LOCK:
		return true
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr.alive and cr.state == Crew.S.COMBAT and cr.target_visible and cr.ready_t <= 0.0 \
				and (cr.target == self or (host != null and cr.target == host)):
			return true
	return false


func _deny() -> void:
	if _deny_t > 0.0:
		return
	_deny_t = 0.8
	Sfx.play_2d("door_latch", -6.0, 0.8)
	denied.emit("under_fire")


## Someone has seen this body for what it is and is out to kill it.
func host_exposed() -> bool:
	if form != "host" or host == null:
		return false
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr.alive and cr.hostile_host == host:
			return true
	return false


func hp_frac() -> float:
	return host_hp / HOST_HP if form == "host" else monster_hp / MONSTER_HP


## Damage one crew bullet does to the current form.
func bullet_damage() -> float:
	return HOST_BULLET if form == "host" else MONSTER_BULLET


## 0..1 how close to death: drives the screen edge and the low-health sound.
func danger() -> float:
	if not alive:
		return 0.0
	var f := hp_frac()
	if f >= REGEN_CAP:
		return 0.0
	return lerpf(0.3, 1.0, clampf((REGEN_CAP - f) / (REGEN_CAP - 0.1), 0.0, 1.0))


# ------------------------------------------------------------------ input

## Virtual (touch) input. The on-screen stick and button drive these instead of the real devices;
## they are ORed with the actions, so the same code path serves keyboard/mouse and a phone.
## A virtual press is latched until the player reads it, so nothing is lost between a touch event
## (idle frame) and the physics tick that acts on it.
var pad := Vector2.ZERO           ## -1..1 stick, +x right, +y back
var _virt := {}                   ## action -> held now
var _virt_edge := {}              ## action -> pressed since the last read


func touch_press(action: StringName) -> void:
	_virt[action] = true
	_virt_edge[action] = true


func touch_release(action: StringName) -> void:
	_virt.erase(action)


## The stick, as -1..1 (+x right, +y back).
func touch_stick(v: Vector2) -> void:
	pad = v.limit_length(1.0)


func touch_clear() -> void:
	_virt.clear()
	_virt_edge.clear()
	pad = Vector2.ZERO


## Turn the camera by a pixel delta (touch drag, or the mouse).
func look(rel: Vector2) -> void:
	if not alive or transition_t >= 0.0:
		return
	var sens := mouse_sensitivity * (0.35 if possess_t >= LATCH_TIME else 1.0)
	_yaw -= rel.x * sens
	_pitch = clampf(_pitch - rel.y * sens, deg_to_rad(-80), deg_to_rad(80))


func _held(action: StringName) -> bool:
	return bool(_virt.get(action, false)) or Input.is_action_pressed(action)


func _just(action: StringName) -> bool:
	if bool(_virt_edge.get(action, false)):
		_virt_edge.erase(action)
		return true
	return Input.is_action_just_pressed(action)


func _move() -> Vector2:
	var v := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return (v + pad).limit_length(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).relative)


func _interact() -> void:
	if transition_t >= 0.0 or possess_t >= 0.0 or detach_t >= 0.0 or _climb_t >= 0.0 or _pounce_t >= 0.0:
		return
	if form == "monster":
		var v := _vent_near()
		if v:
			_enter_or_exit_vent(v)
			return
		var cl := _climb_near()
		if not cl.is_empty():
			_start_climb(cl[0], cl[1])
			return
	elif carry:
		_drop_carry()
		return
	var t := _interact_target()
	if t == null:
		return
	if t.is_in_group(&"console"):
		return                       # held, see _console_tick
	if form == "monster" and t.get(&"style") != "plain":
		Sfx.play_2d("creature_chitter", -14.0)
		denied.emit("no_hands_item" if (t.is_in_group(&"gas_can") or t.is_in_group(&"push")) else "no_hands")
		return
	if form == "host" and (t.is_in_group(&"gas_can") or t.is_in_group(&"push")):
		_tentacle_use(t)
		return
	if form == "host" and under_fire() and not (t.is_in_group(&"gas_can") or t.is_in_group(&"push")):
		_deny()
		return
	if t.has_method(&"interact"):
		t.call(&"interact")


func _interact_target() -> Node:
	if not ray.is_colliding():
		return null
	var n: Node = ray.get_collider()
	while n:
		if n.is_in_group(&"interactable"):
			return n
		n = n.get_parent()
	return null


# ------------------------------------------------------------------ frame

func _physics_process(delta: float) -> void:
	_t += delta
	hurt = move_toward(hurt, 0.0, delta * 0.6)
	blood = move_toward(blood, 0.0, delta * 0.16)
	if not alive:
		velocity = velocity.move_toward(Vector3.ZERO, delta * 4.0)
		return
	in_duct = false
	for a in probe.get_overlapping_areas():
		if a.is_in_group(&"duct"):
			in_duct = true
	duct_time = duct_time + delta if in_duct else 0.0
	_sense.light_energy = move_toward(_sense.light_energy, 0.12 if in_duct else 0.0, delta * 0.3)
	if _just(&"cancel") and attack_phase in ["aim", "charge"]:
		_cancel_attack()
	if _just(&"interact"):
		_interact()
	if transition_t >= 0.0:
		_transition_tick(delta)
		return
	if detach_t >= 0.0:
		_detach_tick(delta)
		return
	if possess_t >= 0.0:
		_possess_tick(delta)
		return
	if _pounce_t >= 0.0:
		_pounce_tick(delta)
		return
	if _climb_t >= 0.0:
		_climb_tick(delta)
		return
	if dash_t >= 0.0:
		_dash_tick(delta)
		return
	_stun_t = maxf(_stun_t - delta, 0.0)
	if _just(&"dash"):
		if form == "host":
			_start_dash()
		elif _stun_t <= 0.0:
			_leap()
	var input := _move() if _stun_t <= 0.0 else Vector2.ZERO
	var wish := Basis(Vector3.UP, _yaw_s) * Vector3(input.x, 0, input.y)
	var mult := 1.0
	match attack_phase:
		"aim", "windup", "sweep", "recover":
			mult = ATTACK_MOVE
		"charge":
			mult = 0.5
		"shot":
			mult = 0.4
		"stab":
			mult = 0.25
		"grab":
			mult = 0.5
	if console_t > 0.0:
		mult = 0.0
	var fast := _held(&"sprint") and input.length() > 0.1 and not exhausted and attack_phase == "" and console_t <= 0.0
	if fast:
		stamina = maxf(stamina - delta / SPRINT_SECONDS, 0.0)
		regen_t = 0.5
		if stamina <= 0.0:
			exhausted = true
	else:
		regen_t -= delta
		if regen_t <= 0.0:
			stamina = minf(stamina + delta / 4.0, 1.0)
		if exhausted and stamina > 0.3:
			exhausted = false
	var speed := ((M_FAST if fast else M_WALK) if form == "monster" else (H_RUN if fast else H_WALK)) * mult
	var target_v := wish * speed
	if _air:
		# mid-leap: keep the momentum, only a little steering
		_air_t += delta
		if input.length() > 0.1:
			var av := Vector3(velocity.x, 0, velocity.z).move_toward(wish * LEAP_SPEED, 3.0 * delta)
			velocity.x = av.x
			velocity.z = av.z
		velocity.y -= 9.8 * delta
		move_and_slide()
		if _air_t > 0.12 and is_on_floor():
			_land_leap()
	else:
		var hv := Vector3(velocity.x, 0, velocity.z).move_toward(target_v, ACCEL * delta)
		velocity.x = hv.x
		velocity.z = hv.z
		if is_on_floor():
			if _fall_t > 0.35:
				# dropped off something high
				_land = minf(1.0, _fall_t * 1.5)
				Sfx.play_at("flesh_squelch" if form == "monster" else "step_metal", global_position, -6.0, 0.8)
			_fall_t = 0.0
			velocity.y = -0.3
		else:
			_fall_t += delta
			velocity.y -= 9.8 * delta
		move_and_slide()
	_deny_t = maxf(_deny_t - delta, 0.0)
	var hs := Vector3(velocity.x, 0, velocity.z).length()
	moving_fast = fast and hs > 1.8
	_sounds(delta, hs)
	_heal(delta, hs)
	if form == "monster":
		_monster_tick(delta)
	else:
		_host_tick(delta, hs)


func _sounds(delta: float, hs: float) -> void:
	var target_noise := 0.0
	if hs > 0.3:
		target_noise = 1.0 if moving_fast else 0.25
	noise = lerpf(noise, target_noise, 1.0 - exp(-6.0 * delta))
	if hs < 0.3:
		return
	_bob += delta * (7.0 if form == "monster" else 4.6 + hs * 1.5) * (1.4 if moving_fast else 1.0)
	_noise_t -= delta
	if _noise_t <= 0.0:
		_noise_t = 0.32 if form == "monster" else 0.45
		# walking is next to silent (and nobody hears it); only a fast crawl / run carries
		var snd := "flesh_squelch"
		var db := -36.0
		if form == "monster":
			if in_duct:
				snd = "vent_crawl"
				db = -16.0 if moving_fast else -36.0
			elif moving_fast:
				db = -12.0
		else:
			snd = "step_metal"
			db = -14.0 if moving_fast else -24.0
		var s := Sfx.get_stream(snd)
		if s:
			_step_audio.stream = s
			_step_audio.volume_db = db
			_step_audio.pitch_scale = randf_range(0.85, 1.15)
			_step_audio.play()
		if form == "monster" and moving_fast and Game.director:
			Game.director.call(&"noise", global_position, 7.0 if not in_duct else 4.0, "crawl", self)


# ------------------------------------------------------------------ monster

func _monster_tick(_delta: float) -> void:
	candidate = null
	block_reason = ""
	hint = ""
	pounce_target = _find_pounce()
	_pounce_preview()
	vent_hint = _vent_near()
	if vent_hint:
		hint = "vent"
	elif pounce_target:
		hint = "pounce"
	else:
		var cl := _climb_near()
		if not cl.is_empty():
			hint = "climb_down" if cl[1] else "climb"
	var best := 99.0
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if not cr.alive or cr.state == Crew.S.HOST or absf(cr.global_position.y - global_position.y) > 1.0:
			continue
		var torso := cr.global_position + Vector3(0, 0.9, 0)
		var to := torso - camera.global_position
		var d := Vector3(to.x, 0, to.z).length()
		if d > POSSESS_RANGE + 2.0:
			continue
		var ang := rad_to_deg(look_dir().angle_to(to.normalized()))
		var ang_h := rad_to_deg(Vector3(look_dir().x, 0, look_dir().z).angle_to(Vector3(to.x, 0, to.z)))
		if ang_h > 22.0 and ang > 28.0:
			continue
		if d < best:
			best = d
			candidate = cr
	if candidate:
		block_reason = possess_block(candidate)
		hint = "possess"
	elif hint == "":
		var t := _interact_target()
		if t and not vent_hint:
			hint = "door" if t.get(&"style") == "plain" else "no_hands"
	if _just(&"primary") and candidate and block_reason == "":
		_start_possess(candidate)


## Standing still for a while knits the flesh back together, up to half health.
func _heal(delta: float, hs: float) -> void:
	if hs > 0.25 or attack_phase != "" or possess_t >= 0.0:
		still_t = 0.0
		return
	still_t += delta
	if still_t < REGEN_DELAY:
		return
	if form == "host":
		if host_hp < HOST_HP * REGEN_CAP:
			host_hp = minf(host_hp + HOST_HP * REGEN_RATE * delta, HOST_HP * REGEN_CAP)
	elif monster_hp < MONSTER_HP * REGEN_CAP:
		monster_hp = minf(monster_hp + MONSTER_HP * REGEN_RATE * delta, MONSTER_HP * REGEN_CAP)


## "" when the crew member can be taken, otherwise the reason (shown as an icon).
func possess_block(c: Crew) -> String:
	var torso := c.global_position + Vector3(0, 0.9, 0)
	var d := Vector3(torso.x - global_position.x, 0, torso.z - global_position.z).length()
	if d > POSSESS_RANGE:
		return "far"
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, torso, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return "blocked"
	# the one thing that stops it: the target looking straight at you
	var to_me := global_position - c.global_position
	to_me.y = 0.0
	if to_me.length() > 0.05 and c.forward().dot(to_me.normalized()) > 0.5 and c.los(c.eye(), global_position + Vector3(0, 0.16, 0)):
		return "alert"
	return ""


func _start_possess(c: Crew) -> void:
	_witnesses.clear()
	pounce_target = null
	pounce_arc = PackedVector3Array()
	possess_t = 0.0
	possess_target = c
	viewmodel.call(&"possess", 0.0)
	Sfx.play_at("creature_chitter", global_position, -6.0)


func _possess_tick(delta: float) -> void:
	var c := possess_target
	var total := LATCH_TIME + POUNCE_TAKE if _quick else POSSESS_TIME
	if c == null or not c.alive:
		# the body died under us: thrown off next to it
		possess_t = -1.0
		_eject_near(c.global_position if c else global_position)
		return
	var latched := possess_t >= LATCH_TIME
	possess_t += delta
	if not latched and possess_t >= LATCH_TIME:
		c.begin_struggle()
		Sfx.play_at("possess_burrow", c.global_position + Vector3(0, 1.5, 0), 2.0)
		_choke.stream = Sfx.get_stream("possess_choke")
		_choke.volume_db = 0.0
		_choke.position = Vector3(0, 1.3, 0)
		_choke.play()
	if possess_t >= LATCH_TIME:
		c.struggle_amount(clampf((possess_t - LATCH_TIME) * 1.6, 0.3, 1.0))
		_struggle_snd -= delta
		if _struggle_snd <= 0.0:
			_struggle_snd = 0.5
			if Game.director:
				Game.director.call(&"noise", c.global_position, 6.0, "struggle", c)
	# ride up the body: lunge first, then clamp on behind the neck, looking down onto it
	var behind := c.global_position - c.forward() * 0.6
	var k := clampf(possess_t / LATCH_TIME, 0.0, 1.0)
	global_position = global_position.lerp(Vector3(behind.x, global_position.y, behind.z), k * 0.35)
	_eye = lerpf(M_EYE, 1.75, smoothstep(0.0, 1.0, k))
	var neck := c.body.bone_world("Neck") if possess_t >= LATCH_TIME else c.global_position + Vector3(0, 1.3, 0)
	var to := neck - (global_position + Vector3(0, _eye, 0))
	_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 0.25)
	_pitch = lerpf(_pitch, atan2(to.y, Vector2(to.x, to.z).length()), 0.25)
	viewmodel.call(&"possess", possess_t / total)
	# onlookers can't stop it, but they open fire and turn on the new host afterwards (a pounce
	# from above is over so fast only those close by notice)
	if Game.director:
		var w: Array = Game.director.call(&"watchers", [c.global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, _eye, 0)], c, 6.0 if _quick else Crew.SIGHT_RANGE)
		for wc: Crew in w:
			wc.confirm_monster(global_position)
			if not wc in _witnesses:
				_witnesses.append(wc)
	if not _quick and not _held(&"primary"):
		_interrupt_possess()
		return
	if possess_t >= total:
		_complete_possess(c)


func _interrupt_possess() -> void:
	var c := possess_target
	var latched := possess_t >= LATCH_TIME
	possess_t = -1.0
	possess_target = null
	_quick = false
	viewmodel.call(&"possess", -1.0)
	if c == null:
		return
	if latched:
		# torn loose mid-transfer: it costs us, and the half-taken body doesn't survive it
		_choke.stop()
		monster_hp -= MONSTER_BULLET * 2.0
		hurt = 1.0
		c.kill("possess")
		Sfx.play_at("detach_burst", c.global_position + Vector3(0, 1.2, 0), -2.0)
		_eject_near(c.global_position)
		if monster_hp <= 0:
			_die()
	else:
		c.end_struggle_alive()
		_eye = M_EYE


func _complete_possess(c: Crew) -> void:
	possess_t = -1.0
	possess_target = null
	_quick = false
	exposed = false
	_settle = 0.7                       # glide into the new body's view instead of snapping
	host = c
	c.become_host()
	c.body.set_view_layer(2)
	_pitch = 0.0
	host_hp = HOST_HP
	arms = [true, true]
	mutated = false
	still_t = 0.0
	global_position = c.global_position
	_yaw = c.rotation.y
	_set_form("host")
	_eye = H_EYE
	viewmodel.call(&"possess", -1.0)
	Sfx.play_2d("flesh_squelch", -4.0)
	for wc in _witnesses:
		if is_instance_valid(wc) and (wc as Crew).alive:
			(wc as Crew).confirm_host(c, 0.6)
	_witnesses.clear()
	if Game.director:
		Game.director.call(&"on_possessed", c)


# ------------------------------------------------------------------ host

func _host_tick(delta: float, hs: float) -> void:
	var c := host
	if c == null:
		return
	c.global_position = global_position
	c.rotation.y = _yaw_s
	c.body.set_speed(hs)
	var infected := 0.12 + (0.25 if mutated else 0.0) + (1.0 - hp_frac()) * 0.4
	c.body.set_infection(infected, 1.0 if mutated else 0.4)
	viewmodel.set(&"wear", 1.0 - hp_frac())
	hint = ""
	var t := _interact_target()
	_stab_c = _backstab_target() if attack_phase == "" and carry == null else null
	if carry:
		hint = "throw"
	elif _stab_c:
		hint = "backstab"
	elif t:
		if t.is_in_group(&"console"):
			hint = "console"
		elif t.is_in_group(&"gas_can"):
			hint = "pickup"
		elif t.is_in_group(&"push"):
			hint = "push"
		elif t.has_method(&"interact"):
			hint = "door"
		if hint in ["console", "door"] and under_fire():
			hint = "under_fire"
	if hint == "" and attack_phase == "" and _plank_ahead():
		hint = "plank"
	# the primary button works drums and crate stacks too (with the tentacles)
	if attack_phase == "" and carry == null and hint in ["pickup", "push"] and _just(&"primary"):
		_tentacle_use(t)
		return
	_console_tick(delta, t)
	_detach_input(delta)
	if detach_t >= 0.0:
		return
	if carry and attack_phase == "" and _just(&"primary"):
		_throw()
	_attack_tick(delta)


func _console_tick(delta: float, t: Node) -> void:
	var holding := _held(&"interact") and t != null and t.is_in_group(&"console") and attack_phase == ""
	if holding and under_fire():
		_deny()
		holding = false
	if holding and not bool(t.get(&"unlocked")):
		_console = t as Node3D
		console_t += delta
		if bool(t.call(&"operate", delta)):
			console_t = 0.0
	elif console_t > 0.0:
		console_t = 0.0
		if _console and is_instance_valid(_console):
			_console.call(&"cancel")


func console_progress() -> float:
	return float(_console.get(&"progress")) if _console and is_instance_valid(_console) and console_t > 0.0 else 0.0


func _attack_tick(delta: float) -> void:
	match attack_phase:
		"":
			if console_t > 0.0 or carry:
				return
			if _just(&"charge") and arms_left() > 0:
				_start_charge()
			elif _just(&"primary") or _queued:
				_queued = false
				if _stab_c:
					_start_stab(_stab_c)
					return
				attack_phase = "aim"
				attack_side = 1 - attack_side
				_style_i = (_style_i + 1) % STYLES.size()
				attack_style = STYLES[_style_i]
				viewmodel.call(&"set_style", attack_style)
				viewmodel.call(&"aim", 1.0, attack_side)
		"aim":
			if not _held(&"primary"):
				attack_phase = "windup"
				attack_t = 0.0
				still_t = 0.0
				_mutation_begins()
		"windup":
			attack_t += delta
			viewmodel.call(&"windup", attack_t / WINDUP, attack_side)
			if attack_t >= WINDUP:
				attack_phase = "sweep"
				attack_t = 0.0
				Sfx.play_at("tentacle_whoosh", global_position + Vector3(0, 1.4, 0), 1.0, 0.8)
		"sweep":
			var before := attack_t
			attack_t += delta
			viewmodel.call(&"sweep", attack_t / SWEEP, attack_side)
			if before < SWEEP * 0.5 and attack_t >= SWEEP * 0.5:
				_resolve_swipe()
			if attack_t >= SWEEP:
				attack_t = 0.0
				attack_phase = "recover"
		"recover":
			attack_t += delta
			viewmodel.call(&"recover", attack_t / RECOVER, attack_side)
			if _just(&"primary"):
				_queued = true
			# a queued strike cuts the recovery short
			if attack_t >= RECOVER or (_queued and attack_t >= RECOVER * 0.45):
				attack_phase = ""
				viewmodel.call(&"aim", 0.0)
		"charge":
			_charge_tick(delta)
		"shot":
			_shot_tick(delta)
		"stab":
			_stab_tick(delta)
		"throw":
			attack_t += delta
			if attack_t >= 0.35:
				attack_phase = ""
		"grab":
			_grab_tick(delta)


func _mutation_begins() -> void:
	Sfx.play_at("flesh_tear", global_position + Vector3(0, 1.4, 0), 0.0)
	_first_strike = not mutated
	if not mutated:
		# the stolen hands split and turn into tentacles for good: anyone who sees this body now
		# knows it at a glance (Crew._identify)
		mutated = true
		exposed = true
		host.body.drop_pistol(Basis(Vector3.UP, _yaw_s) * Vector3(0.6, 0, -0.3))
		viewmodel.call(&"mutate", false)
		Sfx.play_2d("flesh_tear", 2.0, 0.6)
		Sfx.play_2d("creature_screech", -14.0, 0.6)


## After a blow lands: whoever watched it turns on this body at once (no noise: only eyes count).
## Anyone who saw it, or anyone hit who's still standing, means the body is exposed from now on;
## a clean kill nobody saw (or a swing at nothing nobody saw) keeps the disguise.
func _after_attack(survivors: Array, killed: Array) -> void:
	if host == null:
		return
	var seen: Array = []
	if Game.director:
		for wc: Crew in Game.director.call(&"watchers", [global_position + Vector3(0, 1.3, 0)], host, 12.0):
			if not wc in killed:
				seen.append(wc)
	for wc: Crew in seen:
		wc.confirm_host(host, Crew.READY_FIRST_ATTACK if _first_strike else Crew.READY_TIME)
		wc.call_help(host)
	_first_strike = false
	var standing := false
	for v in survivors:
		if is_instance_valid(v) and (v as Crew).alive:
			standing = true
	if not seen.is_empty() or standing:
		exposed = true


func _resolve_swipe() -> void:
	var fwd := Vector3(-sin(_yaw_s), 0, -cos(_yaw_s))
	var origin := global_position + Vector3(0, 1.2, 0)
	var victims: Array[Crew] = []
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == host or not cr.alive or cr.state == Crew.S.HOST:
			continue
		var to := cr.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > SWIPE_RANGE or absf(cr.global_position.y - global_position.y) > 1.6:
			continue
		if d > 0.4 and rad_to_deg(fwd.angle_to(to.normalized())) > SWIPE_HALF:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, cr.global_position + Vector3(0, 1.1, 0), 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		victims.append(cr)
	var heavy := _knock
	var killed: Array = []
	var survivors: Array = []
	# boards in the arc crack (and kill whoever's pressed behind them); fuel cans burst
	var broke := false
	for pw in get_tree().get_nodes_in_group(&"plank"):
		var pn := pw as Node3D
		var tp := pn.global_position - global_position
		tp.y = 0.0
		if tp.length() < SWIPE_RANGE + 0.6 and absf(pn.global_position.y - global_position.y) < 1.5 \
				and (tp.length() < 0.9 or rad_to_deg(fwd.angle_to(tp.normalized())) < SWIPE_HALF + 10.0):
			killed.append_array(pw.call(&"strike", 2 if heavy else 1, global_position))
			broke = true
	for g in get_tree().get_nodes_in_group(&"gas_can"):
		var gn := g as Node3D
		var tg := gn.global_position - global_position
		tg.y = 0.0
		if gn.get(&"state") == "idle" and tg.length() < SWIPE_RANGE and rad_to_deg(fwd.angle_to(tg.normalized())) < SWIPE_HALF:
			g.call(&"rupture")
	if victims.is_empty():
		_dmg_mult = 1.0
		_knock = false
		if broke:
			_shake = 0.45
			_hitstop(0.05, 0.0)
		else:
			var q2 := PhysicsRayQueryParameters3D.create(origin, origin + fwd * SWIPE_RANGE, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q2)
			if hit:
				Sfx.play_at("hit_metal", hit.position, -2.0)
				_shake = 0.35
				if Game.director:
					Game.director.call(&"impact_fx", hit.position, hit.normal)
		_after_attack([], killed)
		return
	var n := 0
	for v in victims:
		var away := v.global_position - global_position
		away.y = 0.0
		away = (away.normalized() if away.length() > 0.05 else fwd)
		# two blows put anyone down, whatever their build
		if v.take_hit(maxf(SWIPE_DAMAGE, v.max_hp * 0.5 + 0.5) * _dmg_mult, away, host):
			n += 1
			killed.append(v)
		else:
			survivors.append(v)
			if heavy:
				v.knock_down(away, 1.0)
	_dmg_mult = 1.0
	_knock = false
	Sfx.play_2d("hit_flesh", 3.0, 0.7 if heavy else 0.8)
	Sfx.play_2d("flesh_tear", -1.0, 0.85)
	if heavy:
		Sfx.play_2d("body_fall", 0.0, 0.6)
	_shake = 0.45 + 0.15 * victims.size() + 0.2 * n + (0.35 if heavy else 0.0)
	_fov_kick = 1.0
	if n > 0:
		blood = minf(1.0, maxf(blood, 0.6 + 0.15 * n))
		_hitstop(0.075 + 0.025 * n + (0.04 if heavy else 0.0), 0.3 if n >= 2 or heavy else 0.0)
	else:
		_hitstop(0.07 if heavy else 0.045, 0.0)
	_after_attack(survivors, killed)


## Freeze-frame on impact, a breath of slow motion when the sweep takes several at once.
func _hitstop(stop: float, slow: float) -> void:
	_hitstop_t += 1.0
	var token := _hitstop_t
	Engine.time_scale = 0.05
	var tree := get_tree()
	await tree.create_timer(stop, true, false, true).timeout
	if token != _hitstop_t:
		return
	if slow > 0.0:
		Engine.time_scale = 0.35
		await tree.create_timer(slow, true, false, true).timeout
		if token != _hitstop_t:
			return
	Engine.time_scale = 1.0


## Lunge: a short burst along the ground, homing on the nearest crew member ahead.
func _start_dash() -> void:
	if carry or attack_phase in ["charge", "shot", "stab", "throw"]:
		return
	if stamina < DASH_COST or attack_phase in ["windup", "sweep"] or console_t > 0.0:
		if stamina < DASH_COST:
			Sfx.play_2d("human_grunt", -14.0, 0.8)
		return
	stamina -= DASH_COST
	regen_t = 0.9
	var fwd := Vector3(-sin(_yaw_s), 0, -cos(_yaw_s))
	var best: Crew = null
	var best_d := DASH_REACH
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == host or not cr.alive or cr.state == Crew.S.HOST:
			continue
		var to := cr.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > best_d or d < 0.5 or rad_to_deg(fwd.angle_to(to.normalized())) > 35.0 or absf(cr.global_position.y - global_position.y) > 1.2:
			continue
		best = cr
		best_d = d
	var dir := fwd
	var dist := 7.5
	_pounce = true                      # it always lands in a strike
	if attack_phase in ["aim", "recover"]:
		attack_phase = ""
		viewmodel.call(&"aim", 0.0)
	if best:
		var to2 := best.global_position - global_position
		to2.y = 0.0
		dir = to2.normalized()
		dist = clampf(to2.length() - 1.5, 0.6, DASH_REACH)
		_yaw = atan2(-dir.x, -dir.z)
	# stop short of walls
	var from := global_position + Vector3(0, 0.9, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * (dist + 0.4), 1, [get_rid()]))
	if hit:
		dist = maxf(from.distance_to(hit.position) - 0.45, 0.0)
	_dash_from = global_position
	_dash_to = global_position + dir * dist
	# land on the floor under the end point
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_dash_to + Vector3(0, 1.0, 0), _dash_to + Vector3(0, -1.5, 0), 1))
	if down:
		_dash_to.y = down.position.y + 0.02
	dash_t = 0.0
	_fov_kick = 1.4
	_shake = maxf(_shake, 0.25)
	Sfx.play_at("tentacle_whoosh", global_position + Vector3(0, 1.2, 0), 2.0, 0.6)
	Sfx.play_2d("human_grunt", -8.0, 0.9)


## Lunge + strike: lands straight into an overhead slam with no wind-up to speak of.
func _pounce_strike() -> void:
	_pounce = false
	if form != "host" or attack_phase in ["windup", "sweep", "charge", "shot", "stab"]:
		return
	attack_side = 1 - attack_side
	attack_style = "slam"
	viewmodel.call(&"set_style", "slam")
	viewmodel.call(&"aim", 1.0, attack_side)
	attack_phase = "windup"
	attack_t = WINDUP * 0.55
	_dmg_mult = POUNCE_MULT
	_knock = true
	still_t = 0.0
	_mutation_begins()


func _dash_tick(delta: float) -> void:
	dash_t += delta
	var k := clampf(dash_t / DASH_TIME, 0.0, 1.0)
	# a low leap: up and over, then down onto them
	var want := _dash_from.lerp(_dash_to, 1.0 - pow(1.0 - k, 1.6))
	want.y = lerpf(_dash_from.y, _dash_to.y, k) + DASH_HOP * 4.0 * k * (1.0 - k)
	velocity = (want - global_position) / maxf(delta, 1e-4)
	move_and_slide()
	velocity = Vector3.ZERO
	if form == "host" and host:
		host.global_position = global_position
		host.rotation.y = _yaw_s
		host.body.set_speed(6.0)
	if dash_t >= DASH_TIME:
		dash_t = -1.0
		if _pounce and form == "host":
			_pounce_strike()
		_land = 1.0
		_shake = maxf(_shake, 0.4)
		Sfx.play_at("step_metal", global_position, 2.0, 0.7)
		Sfx.play_at("body_fall", global_position, -10.0, 1.3)


func take_damage(amount: float, from: Node3D) -> void:
	if not alive or detach_t >= 0.0 or transition_t >= 0.0:
		return
	if from:
		last_hit_dir = (from.global_position - global_position).normalized()
		damaged.emit(last_hit_dir, amount)
	hurt = 1.0
	_shake = 0.5
	still_t = 0.0
	_last_hit = Time.get_ticks_msec() * 0.001
	if possess_t >= 0.0 and possess_t < LATCH_TIME:
		_interrupt_possess()
		if not alive:
			return
	if form == "monster":
		monster_hp -= amount
		Sfx.play_at("hit_flesh", global_position, -2.0)
		Sfx.play_2d("creature_screech", -10.0, 1.3)
		if monster_hp <= 0:
			_die()
	else:
		host_hp -= amount
		Sfx.play_2d("human_grunt", -6.0)
		Sfx.play_at("hit_flesh", global_position + Vector3(0, 1.2, 0), -4.0)
		host.body.hit()
		if host_hp <= 0.0:
			attack_phase = ""
			_begin_detach(1.0)


# ------------------------------------------------------------------ detach

func _begin_detach(seconds: float) -> void:
	_drop_carry()
	charge_k = -1.0
	shot_target = null
	detach_k = -1.0
	detach_t = 0.0
	detach_len = seconds
	attack_phase = ""
	viewmodel.call(&"aim", 0.0)
	var c := host
	if c:
		c.body.set_view_layer(1)
		c.state = Crew.S.DEAD
		c.alive = true
		c.set_physics_process(true)
		c.kill("host")
		c.body.set_infection(0.9, 1.0)
	Sfx.play_at("detach_burst", global_position + Vector3(0, 1.0, 0), 0.0)
	if Game.director and c:
		for wc: Crew in Game.director.call(&"watchers", [global_position + Vector3(0, 1.0, 0)], c, 12.0):
			wc.confirm_monster(global_position)


func _detach_tick(delta: float) -> void:
	detach_t += delta
	var k := clampf(detach_t / detach_len, 0.0, 1.0)
	_eye = lerpf(H_EYE, M_EYE + 0.15, smoothstep(0.0, 1.0, k))
	_pitch = lerpf(_pitch, deg_to_rad(-20.0), delta * 3.0)
	viewmodel.call(&"detach", k)
	if detach_t >= detach_len:
		detach_t = -1.0
		var corpse := host
		host = null
		_set_form("monster")
		_eye = M_EYE
		monster_hp = maxf(monster_hp, MONSTER_BULLET)
		_eject_near(corpse.global_position if corpse else global_position)
		if Game.director:
			Game.director.call(&"on_detached", corpse)


## Put the parasite on free floor next to `p`, preferring the side we're facing.
func _eject_near(p: Vector3) -> void:
	_eye = M_EYE
	if form != "monster":
		_set_form("monster")
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = M_RADIUS + 0.02
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.collision_mask = 1
	for r: float in [0.8, 1.1, 0.5, 1.5]:
		for a: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
			var dir := Basis(Vector3.UP, _yaw_s + deg_to_rad(a)) * Vector3(0, 0, -1)
			var c := p + dir * r + Vector3(0, 0.25, 0)
			params.transform = Transform3D(Basis.IDENTITY, c)
			if not space.intersect_shape(params, 1).is_empty():
				continue
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 0.8, 1))
			var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.25, 0), c, 1))
			if down and up.is_empty():
				global_position = down.position + Vector3(0, 0.02, 0)
				velocity = Vector3.ZERO
				return
	global_position = p + Vector3(0, 0.05, 0)


func _die() -> void:
	alive = false
	_hitstop_t += 1.0
	Engine.time_scale = 1.0
	_choke.stop()
	possess_t = -1.0
	attack_phase = ""
	_pounce_t = -1.0
	_climb_t = -1.0
	_air = false
	touch_clear()
	Sfx.play_2d("creature_screech", -2.0, 0.8)
	viewmodel.call(&"die")
	if Game.director:
		Game.director.call(&"player_died")


# ------------------------------------------------------------------ ducts

func _vent_near() -> Node3D:
	var best: Node3D = null
	var best_d := 1.3
	for v in get_tree().get_nodes_in_group(&"vent"):
		var vn := v as Node3D
		var p: Vector3 = vn.call(&"inside_point") if in_duct else vn.call(&"outside_point")
		var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z).length()
		if absf(p.y - global_position.y) > 0.6 or d > best_d:
			continue
		var to := vn.global_position - global_position
		to.y = 0.0
		if to.length() > 0.05 and look_dir().normalized().dot(to.normalized()) < 0.3:
			continue
		best_d = d
		best = vn
	return best


func _enter_or_exit_vent(v: Node3D) -> void:
	var entering := not in_duct
	v.call(&"open", 1.4)
	_tr_vent = v
	var vb := v.global_basis
	var from := Transform3D(Basis(Vector3.UP, _yaw_s), global_position)
	var dest: Vector3 = v.call(&"inside_point") if entering else v.call(&"outside_point")
	var face := -vb.z if entering else vb.z
	_tr_from = from
	_tr_to = Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), dest + Vector3(0, 0.02, 0))
	transition_t = 0.0
	_tr_len = 0.55
	Sfx.play_at("vent_crawl", v.global_position, -8.0)
	if Game.director:
		Game.director.call(&"noise", v.global_position, 3.0, "vent", self)
		if entering:
			for wc: Crew in Game.director.call(&"watchers", [global_position + Vector3(0, 0.16, 0)], null, 8.0):
				wc.saw_vent(v)


func _transition_tick(delta: float) -> void:
	transition_t += delta
	var k := smoothstep(0.0, 1.0, clampf(transition_t / _tr_len, 0.0, 1.0))
	global_position = _tr_from.origin.lerp(_tr_to.origin, k)
	var y0 := _tr_from.basis.get_euler().y
	var y1 := _tr_to.basis.get_euler().y
	_yaw = lerp_angle(y0, y1, k)
	_yaw_s = _yaw
	_pitch = lerpf(_pitch, 0.0, k)
	velocity = Vector3.ZERO
	if transition_t >= _tr_len:
		transition_t = -1.0


# ------------------------------------------------------------------ camera

func _process(delta: float) -> void:
	var a := 1.0 - exp(-(7.0 if _settle > 0.0 else 24.0) * delta)
	_settle = maxf(_settle - delta, 0.0)
	_yaw_s = lerp_angle(_yaw_s, _yaw, a)
	_pitch_s = lerpf(_pitch_s, _pitch, a)
	_shake = move_toward(_shake, 0.0, delta * 1.5)
	var hs := Vector3(velocity.x, 0, velocity.z).length()
	var bob_amt := clampf(hs / 3.0, 0.0, 1.0)
	var bob_y := 0.0
	var bob_x := 0.0
	var roll := 0.0
	if form == "monster":
		# a crawling gait: short lurches, a low side-to-side roll
		bob_y = absf(sin(_bob)) * 0.025 * bob_amt
		roll = sin(_bob) * 0.05 * bob_amt
	else:
		bob_y = sin(_bob * 2.0) * 0.035 * bob_amt
		bob_x = sin(_bob) * 0.025 * bob_amt
		roll = sin(_bob) * 0.006 * bob_amt
	var target_eye := _eye if Game.shot_eye < 0.0 else Game.shot_eye
	if not alive:
		target_eye = 0.06
	_eye_s = lerpf(_eye_s, target_eye, 1.0 - exp(-14.0 * delta))
	head.position = Vector3(bob_x, _eye_s + bob_y - _land * _land * 0.12, 0)
	var n := Vector3(_noise_f.get_noise_2d(_t * 7.0, 0.0), _noise_f.get_noise_2d(0.0, _t * 7.0), 0) * 0.004
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.02 + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * ShipMotion.shake * 0.01
	rotation = Vector3(0, _yaw_s, 0)
	var leap := sin(clampf(dash_t / DASH_TIME, 0.0, 1.0) * PI) * 0.05 if dash_t >= 0.0 else 0.0
	if dash_t >= 0.0:
		var dd := (_dash_to - _dash_from)
		dd.y = 0.0
		var lat := dd.normalized().dot(global_basis.x) if dd.length() > 0.1 else 0.0
		roll -= lat * 0.07 * sin(clampf(dash_t / DASH_TIME, 0.0, 1.0) * PI)
	if attack_phase == "sweep":
		var sk := sin(clampf(attack_t / SWEEP, 0.0, 1.0) * PI)
		match attack_style:
			"slam": leap -= sk * 0.05
			"rising": leap += sk * 0.025
			_: roll += sk * 0.035 * (1.0 if attack_side == 0 else -1.0)
	head.rotation = Vector3(_pitch_s + n.x + sh.x - ShipMotion.pitch * 0.3 + leap - _land * _land * 0.07, n.y + sh.y, roll - ShipMotion.roll * (0.42 if form == "host" else 0.8) + sh.x)
	_fov_kick = move_toward(_fov_kick, 0.0, delta * 4.0)
	_land = move_toward(_land, 0.0, delta * 3.0)
	camera.fov = lerpf(camera.fov, fov + (6.0 if moving_fast else 0.0) - (8.0 if possess_t >= LATCH_TIME else 0.0) + _fov_kick * 9.0, 1.0 - exp(-(12.0 if _fov_kick > 0.0 else 4.0) * delta))
	if _climb_t >= 0.0:
		viewmodel.call(&"crawl", 3.0, _bob, true)
	else:
		viewmodel.call(&"crawl", hs, _bob, moving_fast)
	_low_health_sound(delta)
	if _breath.stream:
		var want := linear_to_db(clampf((1.0 - stamina) * 1.1 - 0.15 + hurt * 0.4, 0.0001, 1.0)) - 10.0
		_breath.volume_db = lerpf(_breath.volume_db, want, 1.0 - exp(-2.0 * delta))
		_breath.pitch_scale = 1.3 if form == "monster" else 1.0
		if not _breath.playing:
			_breath.play()


func _low_health_sound(delta: float) -> void:
	var dg := danger()
	var want := "host_lowhp" if form == "host" else "heartbeat"
	if dg > 0.0 and _low_stream != want:
		_low_stream = want
		_low_audio.stream = Sfx.get_loop(want)
		_low_audio.volume_db = -40.0
		_low_audio.play()
	var db := linear_to_db(lerpf(0.35, 1.0, dg)) - (2.0 if form == "host" else 6.0) if dg > 0.0 else -60.0
	_low_audio.volume_db = lerpf(_low_audio.volume_db, db, 1.0 - exp(-3.0 * delta))
	if dg <= 0.0 and _low_audio.volume_db < -50.0 and _low_audio.playing:
		_low_audio.stop()
		_low_stream = ""


# ------------------------------------------------------------------ checkpoints

func snapshot() -> Dictionary:
	return {form = form, model = host.model_id if host else "", arms = arms.duplicate(), mutated = mutated,
		holster = host.body.holster_empty if host else false, hp = host_hp, mhp = monster_hp, exposed = exposed}


func restore(d: Dictionary, pos: Vector3, yaw_deg: float) -> void:
	alive = true
	possess_t = -1.0
	possess_target = null
	detach_t = -1.0
	transition_t = -1.0
	attack_phase = ""
	console_t = 0.0
	hurt = 0.0
	stamina = 1.0
	dash_t = -1.0
	_pounce = false
	_queued = false
	_knock = false
	if carry and is_instance_valid(carry):
		carry.queue_free()
	carry = null
	viewmodel.call(&"carry_node", null)
	_grab_obj = null
	charge_k = -1.0
	shot_target = null
	detach_k = -1.0
	pounce_target = null
	pounce_arc = PackedVector3Array()
	_pounce_t = -1.0
	_climb_t = -1.0
	_air = false
	_stun_t = 0.0
	_quick = false
	touch_clear()
	_dmg_mult = 1.0
	monster_hp = float(d.get("mhp", MONSTER_HP))
	blood = 0.0
	still_t = 0.0
	_hitstop_t += 1.0
	Engine.time_scale = 1.0
	host = null
	_set_form("monster")
	viewmodel.call(&"revive")
	teleport(pos, yaw_deg)
	_eye = M_EYE
	if d.get("form", "monster") == "host" and Game.director:
		var c: Crew = Game.director.call(&"spawn_host_body", d.model, pos, yaw_deg)
		_complete_possess(c)
		arms = d.arms.duplicate()
		mutated = d.mutated
		if mutated:
			viewmodel.call(&"mutate", true)
		host_hp = d.hp
		exposed = bool(d.get("exposed", false))
		for side in 2:
			if not arms[side]:
				c.body.consume_arm(side)
				viewmodel.call(&"consume", side)
		if d.holster:
			c.body.drop_pistol(Vector3.ZERO)


# ------------------------------------------------------------------ host: new moves

func _cancel_attack() -> void:
	attack_phase = ""
	charge_k = -1.0
	shot_target = null
	viewmodel.call(&"aim", 0.0)


## Hold X: leave the body. Seen doing it while still trusted, the onlookers open fire on the
## parasite at once (_begin_detach does the watching).
func _detach_input(delta: float) -> void:
	if _held(&"detach") and attack_phase in ["", "aim", "recover"] and console_t <= 0.0 and dash_t < 0.0:
		detach_k = maxf(detach_k, 0.0) + delta / DETACH_HOLD
		if detach_k >= 1.0:
			detach_k = -1.0
			_cancel_attack()
			_begin_detach(0.6)
	else:
		detach_k = -1.0


## Arms go one at a time (right first); with both gone the body is spent.
func _consume_arm(side: int) -> void:
	if not arms[side]:
		return
	arms[side] = false
	if host:
		host.body.consume_arm(side)
	viewmodel.call(&"consume", side)
	Sfx.play_2d("flesh_tear", 0.0, 0.7)
	hurt = maxf(hurt, 0.5)


## Someone close, roughly ahead of us, with their back to us.
func _backstab_target() -> Crew:
	var fwd := Vector3(-sin(_yaw_s), 0, -cos(_yaw_s))
	var best: Crew = null
	var best_d := STAB_RANGE
	var space := get_world_3d().direct_space_state
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == host or not cr.alive or cr.state in [Crew.S.HOST, Crew.S.STRUGGLE, Crew.S.DEAD]:
			continue
		var to := cr.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > best_d or d < 0.2 or absf(cr.global_position.y - global_position.y) > 1.0:
			continue
		if rad_to_deg(fwd.angle_to(to / d)) > STAB_FRONT:
			continue
		if cr.forward().dot(-to / d) > STAB_BEHIND:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.2, 0), cr.global_position + Vector3(0, 1.1, 0), 1)).is_empty():
			continue
		best = cr
		best_d = d
	return best


func _start_stab(c: Crew) -> void:
	attack_phase = "stab"
	attack_t = 0.0
	_stab_victim = c
	_stab_done = false
	attack_side = 0 if arms[0] else 1
	var to := c.global_position - global_position
	_yaw = atan2(-to.x, -to.z)
	viewmodel.call(&"stab", 0.0, attack_side)
	_mutation_begins()
	Sfx.play_at("tentacle_whoosh", global_position + Vector3(0, 1.3, 0), -2.0, 0.9)


func _stab_tick(delta: float) -> void:
	attack_t += delta
	viewmodel.call(&"stab", attack_t / STAB_TOTAL, attack_side)
	if not _stab_done and attack_t >= 0.13:
		_stab_done = true
		var c := _stab_victim
		var killed: Array = []
		if c and is_instance_valid(c) and c.alive:
			var dir := c.global_position - global_position
			dir.y = 0.0
			c.kill_backstab(dir.normalized())
			killed.append(c)
			FxUtil.snd(["stab_flesh", "hit_flesh"], c.global_position + Vector3(0, 1.2, 0), 2.0, 0.8)
			Sfx.play_2d("flesh_tear", -2.0, 0.7)
			blood = maxf(blood, 0.75)
			_shake = 0.55
			_fov_kick = 0.8
			_hitstop(0.09, 0.25)
		_after_attack([], killed)
	if attack_t >= STAB_TOTAL:
		attack_phase = ""
		viewmodel.call(&"aim", 0.0)


func _start_charge() -> void:
	attack_phase = "charge"
	charge_k = 0.0
	attack_side = 0 if arms[0] else 1
	viewmodel.call(&"charge", 0.0, attack_side)
	Sfx.play_2d("flesh_squelch", -8.0, 0.7)


func _charge_tick(delta: float) -> void:
	if _just(&"primary"):
		_cancel_attack()
		return
	var was := charge_k
	charge_k = minf(charge_k + delta / CHARGE_TIME, 1.0)
	if was < 1.0 and charge_k >= 1.0:
		Sfx.play_2d("creature_chitter", -10.0, 0.7)
	shot_target = _shot_assist()
	viewmodel.call(&"charge", charge_k, attack_side)
	if not _held(&"charge"):
		if charge_k >= 1.0:
			_fire_shot()
		else:
			_cancel_attack()


## The crew member nearest the crosshair within a few degrees, in range and in clear view.
func _shot_assist() -> Crew:
	var best: Crew = null
	var best_a := SHOT_ASSIST
	var cam := camera.global_position
	var space := get_world_3d().direct_space_state
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == host or not cr.alive or cr.state in [Crew.S.HOST, Crew.S.DEAD]:
			continue
		var torso := cr.global_position + Vector3(0, 1.25, 0)
		var to := torso - cam
		if to.length() > SHOT_RANGE:
			continue
		var a := rad_to_deg(look_dir().angle_to(to))
		if a > best_a:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(cam, torso, 1)).is_empty():
			continue
		best = cr
		best_a = a
	return best


func _fire_shot() -> void:
	attack_phase = "shot"
	attack_t = 0.0
	_shot_done = false
	_shot_victim = null
	_shot_obj = null
	var from := camera.global_position
	var end := from + look_dir() * SHOT_RANGE
	if shot_target:
		_shot_victim = shot_target
		end = shot_target.global_position + Vector3(0, 1.25, 0)
	else:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, 1 | 8, [get_rid()]))
		if hit:
			end = hit.position
			var n: Node = hit.collider
			if n is Crew:
				_shot_victim = n as Crew
			while n and _shot_victim == null:
				if n.is_in_group(&"plank") or n.is_in_group(&"gas_can"):
					_shot_obj = n
					break
				n = n.get_parent()
	_shot_end = end
	charge_k = -1.0
	shot_target = null
	viewmodel.call(&"shot", 0.0, attack_side, end)
	FxUtil.snd(["spear_whoosh", "tentacle_whoosh"], global_position + Vector3(0, 1.4, 0), 3.0, 1.2)
	_fov_kick = 1.0
	_shake = maxf(_shake, 0.3)
	_mutation_begins()


func _shot_tick(delta: float) -> void:
	attack_t += delta
	viewmodel.call(&"shot", attack_t / SHOT_TOTAL, attack_side, _shot_end)
	if not _shot_done and attack_t >= 0.07:
		_shot_done = true
		_resolve_shot()
	if attack_t >= SHOT_TEAR and arms[attack_side]:
		_consume_arm(attack_side)
	if attack_t >= SHOT_TOTAL:
		attack_phase = ""
		viewmodel.call(&"aim", 0.0)
		if arms_left() == 0:
			_begin_detach(0.8)


func _resolve_shot() -> void:
	var killed: Array = []
	var v := _shot_victim
	if v and is_instance_valid(v) and v.alive:
		var dir := _shot_end - camera.global_position
		dir.y = 0.0
		dir = dir.normalized()
		v.kill("shot", dir)
		if Game.director:
			Game.director.call(&"gore", v, dir)
		killed.append(v)
		FxUtil.snd(["stab_flesh", "hit_flesh"], _shot_end, 3.0, 0.75)
		blood = maxf(blood, 0.3)
		_hitstop(0.07, 0.18)
	elif _shot_obj and is_instance_valid(_shot_obj):
		if _shot_obj.is_in_group(&"plank"):
			killed.append_array(_shot_obj.call(&"strike", 2, global_position))
		elif _shot_obj.is_in_group(&"gas_can"):
			_shot_obj.call(&"explode")
	else:
		Sfx.play_at("hit_metal", _shot_end, 0.0, 0.7)
		if Game.director:
			Game.director.call(&"impact_fx", _shot_end, (camera.global_position - _shot_end).normalized())
	_after_attack([], killed)


func _plank_ahead() -> bool:
	var from := camera.global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + look_dir() * SWIPE_RANGE, 1))
	var n: Node = hit.get("collider")
	while n:
		if n.is_in_group(&"plank"):
			return true
		n = n.get_parent()
	return false


## Drums and crate stacks are worked with the tentacles (first use turns the hands for good).
func _tentacle_use(t: Node) -> void:
	if form != "host" or attack_phase != "" or carry != null or detach_t >= 0.0 or console_t > 0.0:
		return
	if t.is_in_group(&"gas_can"):
		if t.get(&"state") == "idle":
			_start_grab(t as Node3D)
	elif t.is_in_group(&"push") and not bool(t.get(&"fallen")):
		_mutation_begins()
		viewmodel.call(&"push")
		Sfx.play_2d(FxUtil.pick(["push_strain", "human_grunt"]), -6.0)
		_shake = maxf(_shake, 0.2)
		t.call(&"push_from", global_position)
		attack_phase = "throw"
		attack_t = 0.0


## Called by a drum when E is pressed on it.
func pick_up(can: Node3D) -> void:
	_tentacle_use(can)


const GRAB_REACH := 0.3          ## tentacles reach the drum ...
const GRAB_TOTAL := 0.62         ## ... coil round it and haul it in
const CARRY_AT := Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0.05, -0.98, -1.0))
var _grab_obj: Node3D = null


func _start_grab(d: Node3D) -> void:
	_mutation_begins()
	attack_phase = "grab"
	attack_t = 0.0
	_grab_obj = d
	d.call(&"grabbed")
	Sfx.play_2d("flesh_squelch", -4.0, 0.8)


func _grab_tick(delta: float) -> void:
	attack_t += delta
	var d := _grab_obj
	if d == null or not is_instance_valid(d):
		attack_phase = ""
		viewmodel.call(&"grab", -1.0, Vector3.ZERO)
		return
	if attack_t < GRAB_REACH:
		viewmodel.call(&"grab", attack_t / GRAB_REACH, viewmodel.to_local(d.global_position + Vector3(0, 0.44, 0)))
	elif carry == null:
		carry = d
		d.call(&"carried", viewmodel, CARRY_AT)
		viewmodel.call(&"grab", -1.0, Vector3.ZERO)
		viewmodel.call(&"carry_node", d)
		Sfx.play_2d("flesh_squelch", -2.0, 0.6)
	if attack_t >= GRAB_TOTAL:
		attack_phase = ""


func _throw() -> void:
	var c := carry
	carry = null
	attack_phase = "throw"
	attack_t = 0.0
	viewmodel.call(&"carry_node", null)
	viewmodel.call(&"throw")
	if not is_instance_valid(c):
		return
	var from := camera.global_position + look_dir() * 0.9 - Vector3(0, 0.45, 0)
	c.call(&"throw_from", from, look_dir() * 8.5 + Vector3.UP * 2.6 + Vector3(velocity.x, 0, velocity.z), host)
	Sfx.play_2d("tentacle_whoosh", -4.0, 0.6)
	Sfx.play_2d("human_grunt", -10.0, 0.9)


func _drop_carry() -> void:
	if _grab_obj and is_instance_valid(_grab_obj) and carry == null and attack_phase == "grab":
		carry = _grab_obj
	_grab_obj = null
	if carry == null:
		return
	var c := carry
	carry = null
	viewmodel.call(&"carry_node", null)
	viewmodel.call(&"grab", -1.0, Vector3.ZERO)
	if is_instance_valid(c):
		c.call(&"throw_from", global_position + Vector3(0, 0.3, 0) + look_dir() * 0.7, Vector3.ZERO, null)


## A blast or a crash nearby shakes the view.
func jolt(v: float) -> void:
	_shake = maxf(_shake, v)


# ------------------------------------------------------------------ parasite: leap, pounce, climb

## Space: a short forward spring, anywhere (also just to get about faster). Up high, aimed at a
## crew member below, it becomes a pounce that takes the body.
func _leap() -> void:
	if in_duct or not is_on_floor() or _air or possess_t >= 0.0:
		return
	if stamina < LEAP_COST:
		Sfx.play_2d("creature_chitter", -16.0, 0.7)
		return
	if pounce_target:
		_start_pounce(pounce_target)
		return
	stamina -= LEAP_COST
	regen_t = 0.9
	var fwd := Vector3(-sin(_yaw_s), 0, -cos(_yaw_s))
	velocity = fwd * LEAP_SPEED + Vector3.UP * LEAP_UP
	_air = true
	_air_t = 0.0
	_fov_kick = 0.8
	viewmodel.call(&"leap", 1.0)
	Sfx.play_at("creature_chitter", global_position, -10.0, 1.2)
	Sfx.play_2d("flesh_squelch", -12.0, 1.3)


func _land_leap() -> void:
	_air = false
	_land = 0.6
	viewmodel.call(&"leap", 0.0)
	Sfx.play_at("flesh_squelch", global_position, -8.0, 0.9)
	if Game.director:
		Game.director.call(&"noise", global_position, 4.0, "crawl", self)


func _find_pounce() -> Crew:
	if in_duct or _air or not is_on_floor():
		return null
	var best: Crew = null
	var best_a := POUNCE_CONE
	var space := get_world_3d().direct_space_state
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if not cr.alive or cr.state in [Crew.S.HOST, Crew.S.STRUGGLE, Crew.S.DEAD, Crew.S.DOWN]:
			continue
		if cr.state == Crew.S.COMBAT and cr.target == self:
			continue
		if global_position.y - cr.global_position.y < POUNCE_HEIGHT:
			continue
		var neck := cr.global_position + Vector3(0, 1.45, 0)
		var flat := Vector2(neck.x - global_position.x, neck.z - global_position.z).length()
		if flat > POUNCE_REACH or flat < 0.6:
			continue
		var to := neck - camera.global_position
		var a := rad_to_deg(look_dir().angle_to(to))
		if a > best_a:
			continue
		# looked at from a little above the eye, so the edge we crouch on doesn't hide them
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position + Vector3(0, 0.45, 0), neck, 1)).is_empty():
			continue
		best = cr
		best_a = a
	return best


func _pounce_end(c: Crew) -> Vector3:
	return c.global_position - c.forward() * 0.45


## The flight line for the HUD: from here onto the target's back.
func _pounce_preview() -> void:
	pounce_arc = PackedVector3Array()
	if pounce_target == null:
		return
	var a := global_position
	var b := _pounce_end(pounce_target)
	for i in 16:
		var k := i / 15.0
		pounce_arc.append(a.lerp(b, k) + Vector3(0, POUNCE_ARC * 4.0 * k * (1.0 - k) + lerpf(0.15, 1.2, k), 0))


func _start_pounce(c: Crew) -> void:
	stamina -= LEAP_COST
	regen_t = 0.9
	_pounce_c = c
	_pounce_from = global_position
	_pounce_to = _pounce_end(c)
	_pounce_c0 = c.global_position
	var flat := Vector2(_pounce_to.x - _pounce_from.x, _pounce_to.z - _pounce_from.z).length()
	_pounce_len = clampf(0.3 + flat / 10.0, 0.4, 0.8)
	_pounce_t = 0.0
	pounce_target = null
	pounce_arc = PackedVector3Array()
	_fov_kick = 1.2
	viewmodel.call(&"possess", 0.2)
	Sfx.play_at("creature_screech", global_position, -12.0, 1.4)
	Sfx.play_2d(FxUtil.pick(["spear_whoosh", "tentacle_whoosh"]), -6.0, 1.3)


func _pounce_tick(delta: float) -> void:
	_pounce_t += delta
	var k := clampf(_pounce_t / _pounce_len, 0.0, 1.0)
	var c := _pounce_c
	var ok := c != null and is_instance_valid(c) and c.alive and c.state not in [Crew.S.HOST, Crew.S.DEAD, Crew.S.DOWN]
	# a little homing: keep on its back while it hasn't gone far
	if ok and c.global_position.distance_to(_pounce_c0) < 2.5:
		_pounce_to = _pounce_end(c)
	var p := _pounce_from.lerp(_pounce_to, k)
	p.y += POUNCE_ARC * 4.0 * k * (1.0 - k)
	global_position = p
	velocity = Vector3.ZERO
	_eye = lerpf(M_EYE, 1.45, smoothstep(0.25, 1.0, k))
	if ok:
		var to := c.global_position + Vector3(0, 1.45, 0) - (p + Vector3(0, _eye, 0))
		_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 0.18)
		_pitch = lerpf(_pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 0.6), 0.18)
	viewmodel.call(&"possess", lerpf(0.2, 0.9, k))
	if k < 1.0:
		return
	_pounce_t = -1.0
	if ok and c.global_position.distance_to(_pounce_c0) < 2.5 and not (c.state == Crew.S.COMBAT and c.target == self):
		_latch_pounce(c)
	else:
		_pounce_miss()


func _latch_pounce(c: Crew) -> void:
	_witnesses.clear()
	_quick = true
	possess_target = c
	possess_t = LATCH_TIME
	c.begin_struggle()
	Sfx.play_at("possess_burrow", c.global_position + Vector3(0, 1.5, 0), 2.0)
	_choke.stream = Sfx.get_stream("possess_choke")
	_choke.volume_db = -3.0
	_choke.position = Vector3(0, 1.3, 0)
	_choke.play()
	_shake = 0.5
	_hitstop(0.06, 0.0)


func _pounce_miss() -> void:
	_eye = M_EYE
	_stun_t = 0.5
	_land = 1.0
	_shake = 0.45
	viewmodel.call(&"possess", -1.0)
	Sfx.play_at("body_fall", global_position, -8.0, 1.6)
	Sfx.play_2d("creature_screech", -14.0, 1.1)
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -3.0, 0), 1))
	if down:
		global_position = down.position + Vector3(0, 0.02, 0)
	if Game.director:
		Game.director.call(&"noise", global_position, 7.0, "crawl", self)


## [climb point, from_top] when the parasite stands at either end of a climbing route, facing it.
func _climb_near() -> Array:
	if form != "monster" or in_duct or _air:
		return []
	var look := Vector3(look_dir().x, 0, look_dir().z).normalized()
	for v in get_tree().get_nodes_in_group(&"climb"):
		var path: PackedVector3Array = v.call(&"path_world")
		if path.size() < 2:
			continue
		for top: bool in [false, true]:
			var e: Vector3 = path[path.size() - 1] if top else path[0]
			var nxt: Vector3 = path[path.size() - 2] if top else path[1]
			if Vector2(e.x - global_position.x, e.z - global_position.z).length() > 0.9 or absf(e.y - global_position.y) > 0.7:
				continue
			var to := nxt - global_position
			to.y = 0.0
			if to.length() > 0.05 and look.dot(to.normalized()) < 0.1:
				continue
			return [v, top]
	return []


func _start_climb(v: Node3D, from_top: bool) -> void:
	var path: PackedVector3Array = v.call(&"path_world")
	if from_top:
		path.reverse()
	path[0] = global_position
	_climb_path = path
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	_climb_len = clampf(total / CLIMB_SPEED, 0.6, 2.5)
	_climb_t = 0.0
	_climb_n = v.global_basis.z
	velocity = Vector3.ZERO
	_air = false
	FxUtil.snd(["claw_scrape", "vent_crawl"], global_position, -8.0)


static func _path_at(path: PackedVector3Array, k: float) -> Vector3:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var want := total * clampf(k, 0.0, 1.0)
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if want <= seg or i == path.size() - 2:
			return path[i].lerp(path[i + 1], clampf(want / maxf(seg, 1e-4), 0.0, 1.0))
		want -= seg
	return path[path.size() - 1]


func _climb_tick(delta: float) -> void:
	_climb_t += delta
	var k := smoothstep(0.0, 1.0, clampf(_climb_t / _climb_len, 0.0, 1.0))
	var p := _path_at(_climb_path, k)
	var ahead := _path_at(_climb_path, minf(k + 0.1, 1.0)) - p
	global_position = p
	velocity = Vector3.ZERO
	# face the wall, look up (or down) it while it's steep, level out over the edge
	_yaw = lerp_angle(_yaw, atan2(_climb_n.x, _climb_n.z), 0.15)
	var steep := absf(ahead.normalized().y) if ahead.length() > 0.01 else 0.0
	_pitch = lerpf(_pitch, deg_to_rad(50.0 if ahead.y > 0.0 else -35.0) * steep, 0.12)
	_bob += delta * 9.0
	viewmodel.call(&"crawl", 3.0, _bob, true)
	_climb_snd -= delta
	if _climb_snd <= 0.0:
		_climb_snd = 0.3
		FxUtil.snd(["claw_scrape", "vent_crawl"], global_position, -14.0, randf_range(0.9, 1.2))
	if _climb_t >= _climb_len:
		_climb_t = -1.0
		_pitch = 0.0
