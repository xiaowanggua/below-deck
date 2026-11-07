extends Control
## On-screen controls for the phone build. Nothing is drawn until it is used:
##  - a floating stick: touch anywhere in the left half and it appears under the thumb
##  - one context button bottom-right that is whichever verb the body has right now
##    (take a crew member / sweep a tentacle / work a door or console)
##  - two small keys for the run and the lunge
##  - a pause key, and drag-anywhere look
## Same vector language as the HUD: thin pale lines, no text.
##
## It never touches gameplay state directly: the stick feeds Player.pad, the keys press and
## release virtual actions, and look deltas go through Player.look(). A mouse drives it too
## (--touch on desktop), so the layout can be tried without a device.
##
##   left half   : touch, the stick appears there; drag to move (no dead stick sitting on screen)
##   right half  : drag to look
##   bottom right: hold the big key (aim / take), release to commit; facing a door, duct,
##                 console, climb, pickup or push it works it instead, and holding fills the ring
##   small keys  : run (a toggle, so the right thumb stays free to look), dash (both forms: the
##                 host's lunge or the parasite's leap, dims until stamina allows it), and, as a
##                 host, charge and detach (hold them; their rings show the progress)
##   top-left    : pause

const COL := Color(0.86, 0.88, 0.84)
const RED := Color(0.86, 0.12, 0.08)
const FLESH := Color(0.62, 0.12, 0.1)
const DEADZONE := 0.14
const POSSESS_TIME := 1.5          ## mirrors Player.POSSESS_TIME, for the take ring

@export var look_scale := 1.25     ## touch drag is a little quicker than the mouse
@export var mouse_drive := false   ## desktop: the mouse acts as one finger

var main: Node                     ## Main, for the pause key

var _t := 0.0
var _a := 0.0
var _stick_c := Vector2.ZERO       ## where the thumb landed (only used while held)
var _stick_r := 80.0
var _stick_a := 0.0
var _btn_c := Vector2.ZERO
var _btn_r := 70.0
var _sprint_c := Vector2.ZERO
var _dash_c := Vector2.ZERO
var _charge_c := Vector2.ZERO
var _detach_c := Vector2.ZERO
var _small_r := 40.0
var _dash_a := 0.0
var _charge_a := 0.0
var _detach_a := 0.0
var _pause_c := Vector2.ZERO
var _pause_r := 20.0
var _knob := Vector2.ZERO
var _stick_id := -1
var _btn_id := -1
var _sprint_id := -1
var _dash_id := -1
var _charge_id := -1
var _detach_id := -1
var _look_id := -1
var _btn_action: StringName = &""
var _sprint_on := false
var _restarting := false


func _ready() -> void:
	add_to_group(&"touch_controls")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mouse_drive:
		# desktop preview: the mouse is the finger, so don't let each synthetic touch also
		# arrive as an emulated mouse (menus still get the real one)
		Input.emulate_mouse_from_touch = false
	_sync_size()


## New gameplay fields arrive piecemeal; never assume one exists yet.
func _pv(o: Object, n: StringName, def: Variant) -> Variant:
	if o == null or not is_instance_valid(o):
		return def
	var v: Variant = o.get(n)
	return def if v == null else v


## A Control under a CanvasLayer is not resized for us when the layer is built in code, so take
## the viewport rect (the same space touch positions arrive in) and fill it.
func _sync_size() -> void:
	var vp := get_parent_area_size()
	if vp.x < 2.0 or vp.y < 2.0 or vp == size:
		return
	position = Vector2.ZERO
	size = vp
	_layout()


# ------------------------------------------------------------------ layout

func _layout() -> void:
	var sz := size
	if sz.x < 2.0 or sz.y < 2.0:
		return
	var s := minf(sz.x, sz.y)
	_stick_r = clampf(s * 0.125, 52.0, 104.0)
	_small_r = clampf(s * 0.055, 30.0, 52.0)
	_btn_r = clampf(s * 0.11, 48.0, 92.0)
	var m := s * 0.085
	var gap := s * 0.045
	_btn_c = Vector2(sz.x - _btn_r - m, sz.y - _btn_r - m)
	_sprint_c = _btn_c + Vector2(-(_btn_r + _small_r + gap), -_small_r * 0.25)
	_dash_c = _btn_c + Vector2(-_small_r * 0.45, -(_btn_r + _small_r + gap))
	# host-only holds: charge on the upper-left diagonal, detach straight above the dash
	var ring := _btn_r + _small_r + gap
	_charge_c = _btn_c + Vector2(-ring * 0.7071, -ring * 0.7071)
	_detach_c = _dash_c + Vector2(0, -(_small_r * 2.0 + gap * 0.6))
	_pause_r = clampf(s * 0.030, 15.0, 24.0)
	_pause_c = Vector2(_pause_r * 2.4, _pause_r * 2.4)


## Where the test (or a player who forgot) puts the thumb: any point in the left half will do.
func stick_home() -> Vector2:
	return Vector2(size.x * 0.22, size.y * 0.76)


func button_pos() -> Vector2:
	return _btn_c


func sprint_pos() -> Vector2:
	return _sprint_c


func dash_pos() -> Vector2:
	return _dash_c


func charge_pos() -> Vector2:
	return _charge_c


func detach_pos() -> Vector2:
	return _detach_c


func pause_pos() -> Vector2:
	return _pause_c


func stick_radius() -> float:
	return _stick_r


func button_radius() -> float:
	return _btn_r


func small_radius() -> float:
	return _small_r


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if not _active():
		return
	# dead: the whole screen is the restart key
	if Game.director and String(Game.director.get(&"state")) == "fail":
		if _is_press(event) and not _restarting and float(Game.director.get(&"_fail_t")) > 1.0:
			_restarting = true
			Game.director.call(&"restart_checkpoint")
		return
	if event is InputEventScreenTouch:
		_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)
	elif mouse_drive and event.device != InputEvent.DEVICE_ID_EMULATION:
		# the mouse can drive the controls on desktop; the mouse events a real touch produces
		# are ignored, or every finger would be counted twice
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_touch(0, event.position, event.pressed)
		elif event is InputEventMouseMotion:
			_drag(0, event.position, event.relative)


func _is_press(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return false


## On screen (Main hides the layer for the title and the pause menu), playing and not paused:
## the controls are live.
func _active() -> bool:
	if not is_visible_in_tree() or Game.player == null or get_tree().paused:
		return false
	if Game.director and String(Game.director.get(&"state")) == "loading":
		return false
	return true


func _touch(id: int, pos: Vector2, down: bool) -> void:
	if down:
		if _in(pos, _pause_c, _pause_r * 2.2):
			_do_pause()
			return
		# the small keys first: they sit close to the big one and are the more precise aim
		if _dash_a > 0.5 and _dash_id < 0 and _in(pos, _dash_c, _small_r * 1.35):
			_dash_id = id
			Game.player.call(&"touch_press", &"dash")
			return
		if _charge_a > 0.5 and _charge_id < 0 and _in(pos, _charge_c, _small_r * 1.35):
			_charge_id = id
			Game.player.call(&"touch_press", &"charge")
			return
		if _detach_a > 0.5 and _detach_id < 0 and _in(pos, _detach_c, _small_r * 1.35):
			_detach_id = id
			Game.player.call(&"touch_press", &"detach")
			return
		if _sprint_id < 0 and _in(pos, _sprint_c, _small_r * 1.35):
			_sprint_id = id
			_toggle_sprint()
			return
		if _btn_id < 0 and _in(pos, _btn_c, _btn_r * 1.15):
			_btn_id = id
			_btn_action = _context_action()
			if _btn_action != &"":
				Game.player.call(&"touch_press", _btn_action)
			return
		# the left half is the stick: it appears wherever the thumb lands
		if _stick_id < 0 and pos.x < size.x * 0.5 and pos.y > size.y * 0.12:
			_stick_id = id
			_stick_c = pos
			_knob = Vector2.ZERO
			_stick_to(pos)
			return
		if _look_id < 0:
			_look_id = id
		return
	if id == _stick_id:
		_stick_id = -1
		_knob = Vector2.ZERO
		Game.player.call(&"touch_stick", Vector2.ZERO)
	elif id == _btn_id:
		_btn_id = -1
		if _btn_action != &"":
			Game.player.call(&"touch_release", _btn_action)
		_btn_action = &""
	elif id == _sprint_id:
		_sprint_id = -1          # the run key is a toggle: lifting the finger changes nothing
	elif id == _dash_id:
		_dash_id = -1
		Game.player.call(&"touch_release", &"dash")
	elif id == _charge_id:
		_charge_id = -1
		Game.player.call(&"touch_release", &"charge")
	elif id == _detach_id:
		_detach_id = -1
		Game.player.call(&"touch_release", &"detach")
	elif id == _look_id:
		_look_id = -1


func _drag(id: int, pos: Vector2, rel: Vector2) -> void:
	if id == _stick_id:
		_stick_to(pos)
	elif id == _look_id:
		Game.player.call(&"look", rel * look_scale)


func _stick_to(pos: Vector2) -> void:
	var d := pos - _stick_c
	var v := d.limit_length(_stick_r) / _stick_r
	if v.length() < DEADZONE:
		v = Vector2.ZERO
	_knob = v * _stick_r
	Game.player.call(&"touch_stick", v)


## Drop every finger we own (pausing, hiding the layer, dying).
func release_all() -> void:
	_stick_id = -1
	_look_id = -1
	_knob = Vector2.ZERO
	if is_instance_valid(Game.player):
		if _btn_id >= 0 and _btn_action != &"":
			Game.player.call(&"touch_release", _btn_action)
		if _sprint_on:
			_sprint_on = false
			Game.player.call(&"touch_release", &"sprint")
		if _dash_id >= 0:
			Game.player.call(&"touch_release", &"dash")
		if _charge_id >= 0:
			Game.player.call(&"touch_release", &"charge")
		if _detach_id >= 0:
			Game.player.call(&"touch_release", &"detach")
		Game.player.call(&"touch_stick", Vector2.ZERO)
	_btn_id = -1
	_sprint_id = -1
	_dash_id = -1
	_charge_id = -1
	_detach_id = -1
	_btn_action = &""


## Run is a toggle, not a hold: the right thumb has to stay free to turn the head while the
## left one steers.
func _toggle_sprint() -> void:
	_sprint_on = not _sprint_on
	if _sprint_on:
		Game.player.call(&"touch_press", &"sprint")
	else:
		Game.player.call(&"touch_release", &"sprint")


func _do_pause() -> void:
	release_all()
	if main and main.has_method(&"toggle_pause"):
		main.call(&"toggle_pause")


## What the one button means right now. Doors, ducts, consoles, ladders and pickups come first:
## standing at one and pressing should work it, not swing at it.
func _context_action() -> StringName:
	var p := Game.player
	if p == null:
		return &""
	var hint := String(p.get(&"hint"))
	if String(p.get(&"form")) == "host":
		return &"interact" if hint in ["door", "console", "vent", "under_fire",
			"climb", "climb_down", "pickup", "push"] else &"primary"
	# the parasite only works plain doors and ducts; a watertight hatch needs hands
	return &"interact" if hint in ["door", "vent", "climb", "climb_down"] else &"primary"


func _in(pos: Vector2, c: Vector2, r: float) -> bool:
	return pos.distance_to(c) <= r


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	_t += delta
	_sync_size()
	if Game.director and String(Game.director.get(&"state")) != "fail":
		_restarting = false
	if not is_visible_in_tree() and (_stick_id >= 0 or _btn_id >= 0 or _sprint_id >= 0 or _dash_id >= 0 \
			or _charge_id >= 0 or _detach_id >= 0 or _look_id >= 0):
		release_all()
	var want := 1.0 if _shown() else 0.0
	_a = move_toward(_a, want, delta * 6.0)
	_stick_a = move_toward(_stick_a, 1.0 if _stick_id >= 0 else 0.0, delta * (16.0 if _stick_id >= 0 else 7.0))
	var host := _shown() and Game.player != null and String(Game.player.get(&"form")) == "host"
	# the dash key belongs to both bodies: the host lunges, the parasite leaps
	_dash_a = move_toward(_dash_a, 1.0 if _shown() else 0.0, delta * 8.0)
	_charge_a = move_toward(_charge_a, 1.0 if host else 0.0, delta * 8.0)
	_detach_a = move_toward(_detach_a, 1.0 if host else 0.0, delta * 8.0)
	if _sprint_on and not _shown():
		_sprint_on = false        # dying or pausing drops the run; the body was cleared anyway
	queue_redraw()


func _shown() -> bool:
	var p := Game.player
	return is_visible_in_tree() and p != null and bool(p.get(&"alive")) and not get_tree().paused


# ------------------------------------------------------------------ draw

func _draw() -> void:
	if _a <= 0.02:
		return
	_draw_stick(_a)
	_draw_small(_sprint_c, _a, _sprint_on or _sprint_id >= 0, &"sprint")
	if _dash_a > 0.02:
		_draw_small(_dash_c, _a * _dash_a, _dash_id >= 0, &"dash")
	if _charge_a > 0.02:
		_draw_small(_charge_c, _a * _charge_a, _charge_id >= 0, &"charge")
	if _detach_a > 0.02:
		_draw_small(_detach_c, _a * _detach_a, _detach_id >= 0, &"detach")
	_draw_button(_a)
	_draw_pause(_a)


func _ring(c: Vector2, r: float, w: float, col: Color, from := 0.0, to := TAU, seg := 40) -> void:
	if to - from < 0.001:
		return
	draw_arc(c, r, from, to, seg, col, w, true)


## Only while a thumb is down: the base fades in under the finger and out when it lifts.
func _draw_stick(a: float) -> void:
	if _stick_a <= 0.01:
		return
	var k := _stick_a * a
	var c := _stick_c
	draw_circle(c, _stick_r + 2.0, Color(0, 0, 0, 0.14 * k))
	_ring(c, _stick_r, 1.6, Color(COL, 0.34 * k))
	_ring(c, _stick_r * 0.60, 1.0, Color(COL, 0.10 * k))
	for i in 4:
		var ang := TAU * i / 4.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(c + d * (_stick_r - 10.0), c + d * (_stick_r - 2.0), Color(COL, 0.26 * k), 1.4, true)
	var kn := c + _knob
	draw_circle(kn, _stick_r * 0.40, Color(COL, 0.13 * k))
	_ring(kn, _stick_r * 0.40, 1.6, Color(COL, 0.75 * k), 0, TAU, 32)
	draw_circle(kn, 1.8, Color(COL, 0.7 * k))


func _draw_small(c: Vector2, a: float, held: bool, kind: StringName) -> void:
	var r := _small_r * (0.94 if held else 1.0)
	var ready := true
	var p := Game.player
	var host := p != null and String(p.get(&"form")) == "host"
	if p:
		if kind == &"dash":
			var cost: float = float(_pv(p, &"DASH_COST" if host else &"LEAP_COST",
				_pv(p, &"DASH_COST", 0.45)))
			ready = float(p.get(&"stamina")) >= cost
		elif kind == &"sprint":
			ready = not bool(p.get(&"exhausted"))
	var col := Color(COL, (0.90 if ready else 0.26) * a)
	draw_circle(c, r + 2.0, Color(0, 0, 0, 0.16 * a))
	draw_circle(c, r, Color(COL, (0.11 if held else 0.05) * a))
	_ring(c, r, 1.6, Color(COL, (0.58 if held else 0.28) * a))
	match kind:
		&"dash":
			# two chevrons: the leap
			for i in 2:
				var x0 := c.x - r * 0.20 + i * r * 0.36
				draw_polyline(PackedVector2Array([
					Vector2(x0 - r * 0.13, c.y - r * 0.32), Vector2(x0 + r * 0.16, c.y), Vector2(x0 - r * 0.13, c.y + r * 0.32),
				]), col, 2.0, true)
		&"charge":
			# a dot with rays: hold to wind something up
			_ring(c, r * 0.30, 1.8, col, 0, TAU, 16)
			for i in 4:
				var ang := -PI * 0.5 + TAU * i / 4.0
				var d := Vector2(cos(ang), sin(ang))
				draw_line(c + d * r * 0.45, c + d * r * 0.68, col, 2.0, true)
		&"detach":
			var s := r * 0.34
			draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 2.4, true)
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 2.4, true)
		_:
			# a runner leaning into it: head, torso, both legs, the far arm
			draw_circle(c + Vector2(r * 0.20, -r * 0.44), r * 0.17, col)
			draw_line(c + Vector2(r * 0.14, -r * 0.24), c + Vector2(-r * 0.06, r * 0.12), col, 2.2, true)
			draw_line(c + Vector2(-r * 0.06, r * 0.12), c + Vector2(-r * 0.32, r * 0.34), col, 2.2, true)
			draw_line(c + Vector2(-r * 0.06, r * 0.12), c + Vector2(r * 0.26, r * 0.34), col, 2.2, true)
			draw_line(c + Vector2(r * 0.08, -r * 0.14), c + Vector2(-r * 0.30, -r * 0.26), col, 2.0, true)
	# hold keys show how far the hold has got
	if p:
		var k := -1.0
		if kind == &"charge":
			k = float(_pv(p, &"charge_k", -1.0))
		elif kind == &"detach":
			k = float(_pv(p, &"detach_k", -1.0))
		if k >= 0.0:
			var full := k >= 0.999
			var pulse := 0.5 + 0.5 * sin(_t * 10.0)
			var ring_col: Color = RED if full else FLESH.lerp(COL, 0.35)
			_ring(c, r - 2.0, 2.6, Color(ring_col, ((0.55 + 0.45 * pulse) if full else 0.9) * a),
				-PI * 0.5, -PI * 0.5 + TAU * clampf(k, 0.0, 1.0), 32)


func _draw_button(a: float) -> void:
	var c := _btn_c
	var held := _btn_id >= 0
	var act: StringName = _btn_action if held else _context_action()
	var r := _btn_r * (0.96 if held else 1.0)
	var pulse := 1.0 + sin(_t * 2.4) * 0.015
	draw_circle(c, r * pulse + 2.0, Color(0, 0, 0, 0.18 * a))
	draw_circle(c, r * pulse, Color(COL, (0.11 if held else 0.055) * a))
	_ring(c, r * pulse, 2.0, Color(COL, (0.60 if held else 0.30) * a))
	_ring(c, r * 0.80, 1.0, Color(COL, 0.10 * a))
	if act != &"":
		_glyph(c, r * 0.42, a)
	# how far the hold has got: working a console, or tearing a body open
	var prog := 0.0
	if held and act == &"interact":
		prog = float(Game.player.call(&"console_progress"))
	elif held and act == &"primary" and String(Game.player.get(&"form")) == "monster":
		prog = maxf(float(Game.player.get(&"possess_t")) / POSSESS_TIME, 0.0)
	if prog > 0.0:
		_ring(c, r * pulse, 3.0, Color(FLESH.lerp(COL, 0.45), 0.95 * a), -PI * 0.5, -PI * 0.5 + TAU * prog, 48)


func _glyph(c: Vector2, s: float, a: float) -> void:
	var col := Color(COL, 0.88 * a)
	var p := Game.player
	var act: StringName = _btn_action if _btn_id >= 0 else _context_action()
	if act == &"interact":
		if String(p.get(&"hint")) == "console":
			_glyph_console(c, s, col)
		else:
			_glyph_door(c, s, col)
	elif String(p.get(&"form")) == "host":
		_glyph_sweep(c, s, col)
	else:
		_glyph_take(c, s, col)


## Three claw arcs: a sweep is loaded.
func _glyph_sweep(c: Vector2, s: float, col: Color) -> void:
	for i in 3:
		var r := s * (1.15 - i * 0.26)
		draw_arc(c + Vector2(0, s * 0.35), r, -PI * 0.80, -PI * 0.20, 18, col, 2.0, true)


## A tendril curling in: hold to take the body.
func _glyph_take(c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var u := i / 15.0
		var ang := -PI * 0.62 + u * PI * 1.55
		pts.append(c + Vector2(cos(ang), sin(ang)) * s * (1.0 - u * 0.22))
	draw_polyline(pts, col, 2.2, true)
	draw_circle(pts[pts.size() - 1], 2.4, col)


## A watertight door with its handle: press to work it.
func _glyph_door(c: Vector2, s: float, col: Color) -> void:
	var w := s * 1.05
	var h := s * 1.55
	var r := Rect2(c - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	draw_rect(r, col, false, 1.8)
	draw_circle(r.position + Vector2(w * 0.74, h * 0.5), 2.0, col)


## A console screen with its lines: hold to work it.
func _glyph_console(c: Vector2, s: float, col: Color) -> void:
	var r := Rect2(c - Vector2(s * 0.9, s * 0.6), Vector2(s * 1.8, s * 1.2))
	draw_rect(r, col, false, 1.8)
	for i in 3:
		draw_line(r.position + Vector2(5, 7 + i * 5), r.position + Vector2(5 + s * 0.9 - i * 4, 7 + i * 5), Color(col, 0.65 * col.a), 1.4, true)


func _draw_pause(a: float) -> void:
	var c := _pause_c
	var s := _pause_r
	draw_circle(c, s * 1.45, Color(COL, 0.05 * a))
	_ring(c, s * 1.45, 1.0, Color(COL, 0.20 * a))
	for x: float in [-s * 0.32, s * 0.32]:
		draw_line(c + Vector2(x, -s * 0.5), c + Vector2(x, s * 0.5), Color(COL, 0.60 * a), maxf(2.0, s * 0.16), true)
