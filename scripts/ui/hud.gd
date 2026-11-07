extends Control
## Parasite HUD — icons and digits only, everything animated, nothing shown that isn't in play.
##  centre       : organic reticle; possession ring (hold progress, latch tick); charge ring
##                 (closing, red when full) with a bracket on the charge target; detach ring;
##                 block reason icon (far / wall / gun-on-guard / alert eye / companions /
##                 watched eye); action icons
##  around centre: awareness arcs pointing at every crew member noticing you (white -> red),
##                 pulsing triangle when one is aiming at you; identification rings over the
##                 heads of crew who are learning what you are; noise ripples; stamina arc
##  host         : two arm glyphs (spent = stump, red flash when one is torn off), holster,
##                 disguise mask (cracks once someone has seen through it) with a health ring,
##                 sweep arc while aiming (red when someone is inside it), space glyph for the
##                 pounce, right-mouse glyph for the charge, X glyph for detach, and a mouse
##                 glyph when a strike would land
##  pounce       : pulsing flesh bracket on the target's neck, dotted arc of the leap
##  exposure     : "身份暴露" flashes once per stolen body
##  parasite     : five flesh sacs = bullets left, shown once wounded
##  training deck: guide lines, one after another, 5 s each (the only text in the game)
##  top-right    : crew left (figure + digits) and the four sections
##  ducts        : edge arrows to the other mouths of this duct with distances
##  fail / win   : full-screen states with a key glyph

const COL := Color(0.86, 0.88, 0.84)
const DIM := Color(0.86, 0.88, 0.84, 0.35)
const RED := Color(0.86, 0.12, 0.08)
const FLESH := Color(0.62, 0.12, 0.1)
const EXPOSE_IN := 0.2            ## exposure banner: fade in, hold, fade out (s)
const EXPOSE_HOLD := 1.6
const EXPOSE_OUT := 0.5
const ID_DIST := 20.0             ## identification rings only inside this many metres

var font: Font
var _t := 0.0
var _vis := true
var _possess_seen := 0
var _hit_dir := Vector3.ZERO
var _hit_t := 0.0
var _hint_a := 0.0
var _reason_a := 0.0
var _last_reason := ""
var _last_hint := ""
var _host_a := 0.0
var _duct_a := 0.0
var _fail_a := 0.0
var _win_a := 0.0
var _flash_zone := 0.0
var _arc_a := 0.0
var _sac_a := 0.0
var _tips: Array = []
var _tip_t := 0.0
var _tip_line := ""
var _cjk: Font
var _arms_prev: Array = [true, true]   ## arm state last frame, for the torn-off flash
var _arm_flash: Array = [0.0, 0.0]     ## seconds left on each arm's red burst
var _arms_host: Crew = null            ## the body whose arms we are tracking (reset on swap)
var _expose_t := -1.0                  ## exposure banner timer, < 0 when hidden
var _expose_shown := false             ## once per stolen body


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	font = load("res://assets/fonts/ShareTechMono-Regular.ttf")
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "SimHei", "sans-serif"])
	sf.fallbacks = [CjkFont.simplified()]
	sf.font_weight = 500
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_cjk = sf
	await get_tree().process_frame
	if Game.player:
		Game.player.connect(&"damaged", func(d: Vector3, _a: float) -> void:
			_hit_dir = d
			_hit_t = 1.0)
	if Game.director:
		Game.director.connect(&"zone_entered", func(_z: int) -> void: _flash_zone = 1.0)
		Game.director.connect(&"tip", func(lines: Array) -> void:
			_tips = lines.duplicate()
			_tip_t = 0.0
			_tip_line = "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_hud"):
		_vis = not _vis


func _process(delta: float) -> void:
	_t += delta
	var p := Game.player
	if p == null:
		return
	var host: bool = p.get(&"form") == "host"
	_host_a = move_toward(_host_a, 1.0 if host else 0.0, delta * 3.0)
	_duct_a = move_toward(_duct_a, 1.0 if p.get(&"in_duct") else 0.0, delta * 3.0)
	var hint: String = p.get(&"hint")
	if hint != "":
		_last_hint = hint
	_hint_a = move_toward(_hint_a, 1.0 if hint != "" else 0.0, delta * 6.0)
	var reason: String = p.get(&"block_reason")
	if reason != "":
		_last_reason = reason
	_reason_a = move_toward(_reason_a, 1.0 if reason != "" and hint == "possess" else 0.0, delta * 6.0)
	_hit_t = move_toward(_hit_t, 0.0, delta * 0.9)
	_flash_zone = move_toward(_flash_zone, 0.0, delta * 0.4)
	_arc_a = move_toward(_arc_a, 1.0 if p.get(&"attack_phase") == "aim" else 0.0, delta * 8.0)
	var st: String = Game.director.get(&"state") if Game.director else "play"
	_fail_a = move_toward(_fail_a, 1.0 if st == "fail" else 0.0, delta * 1.2)
	_win_a = move_toward(_win_a, 1.0 if st == "win" else 0.0, delta * 0.5)
	if st == "loading" and Game.director and Game.director.call(&"in_tutorial"):
		_tips.clear()
	if _tip_line == "" and not _tips.is_empty():
		_tip_line = _tips.pop_front()
		_tip_t = 0.0
	if _tip_line != "":
		_tip_t += delta
		if _tip_t >= 5.0:
			_tip_line = ""
	_track_host_state(p, host, delta)
	queue_redraw()


## Arms and the exposure banner are edge-driven: watch the body this frame for a change.
func _track_host_state(p: Node, host: bool, delta: float) -> void:
	var host_node: Crew = _pv(p, &"host", null)
	if host_node != _arms_host:
		# a new stolen body (or none): take its arms as the baseline, no flash for the swap
		_arms_host = host_node
		var fresh: Array = _pv(p, &"arms", [true, true])
		_arms_prev = [bool(fresh[0]) if fresh.size() > 0 else true,
			bool(fresh[1]) if fresh.size() > 1 else true]
		_arm_flash = [0.0, 0.0]
		_expose_shown = false
		_expose_t = -1.0
	if host_node != null:
		var arms_now: Array = _pv(p, &"arms", [true, true])
		for i in 2:
			var on: bool = bool(arms_now[i]) if i < arms_now.size() else true
			if bool(_arms_prev[i]) and not on:
				_arm_flash[i] = 0.8
			_arms_prev[i] = on
	for i in 2:
		_arm_flash[i] = maxf(float(_arm_flash[i]) - delta, 0.0)
	if host and not _expose_shown and _is_exposed(p):
		_expose_shown = true
		_expose_t = 0.0
	if _expose_t >= 0.0:
		_expose_t += delta
		if _expose_t >= EXPOSE_IN + EXPOSE_HOLD + EXPOSE_OUT:
			_expose_t = -1.0


# ------------------------------------------------------------------ drawing helpers

func _ring(c: Vector2, r: float, w: float, col: Color, from := 0.0, to := TAU, seg := 48) -> void:
	if to - from < 0.001:
		return
	draw_arc(c, r, from, to, seg, col, w, true)


## The gameplay side is being written alongside this HUD, so read every new field as a maybe.
func _pv(o: Object, n: StringName, def: Variant) -> Variant:
	if o == null or not is_instance_valid(o):
		return def
	var v: Variant = o.get(n)
	return def if v == null else v


func _call(o: Object, n: StringName, def: Variant) -> Variant:
	if o == null or not is_instance_valid(o) or not o.has_method(n):
		return def
	return o.call(n)


## `exposed` (a flag on the player) or the old `host_exposed()` query, whichever this build has.
func _is_exposed(p: Object) -> bool:
	var v: Variant = _pv(p, &"exposed", null)
	if v == null and p != null and is_instance_valid(p) and p.has_method(&"exposed"):
		v = p.call(&"exposed")
	if v != null and bool(v):
		return true
	return bool(_call(p, &"host_exposed", false))


## How sure a crew member is that this body is not what it pretends to be (0..1).
func _identify(c: Object) -> float:
	var v: Variant = _pv(c, &"identify", null)
	if v == null:
		v = _call(c, &"identify", 0.0)
	return clampf(float(v) if v != null else 0.0, 0.0, 1.0)


func _bracket(pos: Vector2, half: float, col: Color, tick := 5.0) -> void:
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := pos + Vector2(sx * half, sy * half)
			draw_line(corner, corner - Vector2(sx * tick, 0), col, 1.6, true)
			draw_line(corner, corner - Vector2(0, sy * tick), col, 1.6, true)


## A space bar from above: a wide, shallow bracket, never the word.
func _space_glyph(pos: Vector2, a: float, s := 1.0) -> void:
	var w := 11.0 * s
	var h := 3.0 * s
	var pts := PackedVector2Array([pos + Vector2(-w, -h), pos + Vector2(-w, h),
		pos + Vector2(w, h), pos + Vector2(w, -h)])
	draw_polyline(pts, Color(COL, 0.8 * a), 1.6 * s, true)
	draw_line(pos + Vector2(-w * 0.5, 0), pos + Vector2(w * 0.5, 0), Color(COL, 0.4 * a), 1.2 * s, true)


func _key(pos: Vector2, label: String, a: float, s := 1.0) -> void:
	var h := 11.0 * s
	var r := Rect2(pos - Vector2(h, h), Vector2(h * 2.0, h * 2.0))
	draw_rect(r, Color(COL, 0.12 * a), true)
	draw_rect(r, Color(COL, 0.6 * a), false, 1.2 * s)
	draw_string(font, pos + Vector2(-5.0 * s, 6.0 * s), label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * s), Color(COL, 0.9 * a))


## A finger tapping: what a key glyph means on a phone.
func _tap_glyph(pos: Vector2, a: float) -> void:
	_ring(pos, 11.0, 1.6, Color(COL, 0.75 * a))
	draw_circle(pos, 3.2, Color(COL, 0.85 * a))
	_ring(pos, 18.0, 1.2, Color(COL, 0.28 * a), -PI * 0.5, PI * 0.5, 16)


func _digits(pos: Vector2, s: String, size: int, col: Color) -> void:
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _eye(c: Vector2, s: float, col: Color, open := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		pts.append(c + Vector2(lerpf(-1, 1, u) * s, -sin(u * PI) * s * 0.55 * open))
	for i in range(16, -1, -1):
		var u := i / 16.0
		pts.append(c + Vector2(lerpf(-1, 1, u) * s, sin(u * PI) * s * 0.55 * open))
	draw_polyline(pts, col, 1.6, true)
	draw_circle(c, s * 0.28 * open, col)


func _figure(c: Vector2, s: float, col: Color) -> void:
	draw_circle(c + Vector2(0, -s * 0.55), s * 0.28, col)
	draw_arc(c + Vector2(0, s * 0.55), s * 0.62, PI, TAU, 16, col, s * 0.18, true)


func _pistol(c: Vector2, s: float, col: Color, filled := true) -> void:
	var body := PackedVector2Array([c + Vector2(-s, -s * 0.35), c + Vector2(s, -s * 0.35), c + Vector2(s, 0.05 * s), c + Vector2(-0.2 * s, 0.05 * s),
		c + Vector2(-0.35 * s, s * 0.8), c + Vector2(-0.85 * s, s * 0.8), c + Vector2(-0.7 * s, 0.05 * s), c + Vector2(-s, 0.05 * s)])
	if filled:
		draw_colored_polygon(body, col)
	else:
		body.append(body[0])
		draw_polyline(body, col, 1.2, true)


func _tentacle_glyph(c: Vector2, s: float, col: Color, side: float, phase: float) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var u := i / 13.0
		var curl := u * u * 2.6 + sin(phase + u * 4.0) * 0.15
		pts.append(c + Vector2(sin(curl) * side, -cos(curl)) * s * (0.25 + u * 0.9) + Vector2(0, s * 0.6))
	draw_polyline(pts, col, maxf(1.0, s * 0.16), true)
	draw_circle(c + Vector2(0, s * 0.6), s * 0.2, col)


# ------------------------------------------------------------------ action glyphs

func _ladder(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.8 * a)
	draw_line(pos + Vector2(-4, -13), pos + Vector2(-4, 13), col, 1.4, true)
	draw_line(pos + Vector2(4, -13), pos + Vector2(4, 13), col, 1.4, true)
	for i in 5:
		var y := -11.0 + i * 5.5
		draw_line(pos + Vector2(-4, y), pos + Vector2(4, y), Color(COL, 0.55 * a), 1.0, true)


func _arrow_up(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.85 * a)
	draw_line(pos + Vector2(0, 6), pos + Vector2(0, -6), col, 1.6, true)
	draw_line(pos + Vector2(0, -6), pos + Vector2(-4, -1), col, 1.6, true)
	draw_line(pos + Vector2(0, -6), pos + Vector2(4, -1), col, 1.6, true)


func _arrow_down(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.85 * a)
	draw_line(pos + Vector2(0, -6), pos + Vector2(0, 6), col, 1.6, true)
	draw_line(pos + Vector2(0, 6), pos + Vector2(-4, 1), col, 1.6, true)
	draw_line(pos + Vector2(0, 6), pos + Vector2(4, 1), col, 1.6, true)


## A jerrycan: squat body, screw cap, top handle, pressed X.
## A steel drum seen from the side: body, rim ellipse on top, two rolling hoops.
func _jerrycan(pos: Vector2, s: float, col: Color) -> void:
	var w := s * 0.62
	var h := s * 0.85
	draw_line(pos + Vector2(-w, -h), pos + Vector2(-w, h), col, 1.4, true)
	draw_line(pos + Vector2(w, -h), pos + Vector2(w, h), col, 1.4, true)
	draw_arc(pos + Vector2(0, -h), w, 0, TAU, 18, col, 1.2, true)
	draw_arc(pos + Vector2(0, h), w, 0, PI, 12, col, 1.4, true)
	for yy: float in [-0.3, 0.3]:
		draw_arc(pos + Vector2(0, h * yy), w, 0, PI, 12, Color(col, col.a * 0.7), 1.0, true)


## A thrown arc over the can, ending in a small arrowhead.
func _arc_arrow(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.85 * a)
	var pts := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		pts.append(pos + Vector2(lerpf(-7, 9, u), -sin(u * PI) * 8.0))
	draw_polyline(pts, col, 1.4, true)
	var tip := pts[pts.size() - 1]
	draw_line(tip, tip + Vector2(-4, -3), col, 1.4, true)
	draw_line(tip, tip + Vector2(2, -4), col, 1.4, true)


## A box tipping over, with a curved shove arrow above it.
func _push_box(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.85 * a)
	var pts := PackedVector2Array([pos + Vector2(-9, -5), pos + Vector2(5, -9),
		pos + Vector2(9, 7), pos + Vector2(-6, 9)])
	pts.append(pts[0])
	draw_polyline(pts, col, 1.4, true)
	draw_line(pos + Vector2(-6, 9), pos + Vector2(-6, -5), Color(COL, 0.45 * a), 1.0, true)
	draw_arc(pos + Vector2(0, -14), 9.0, PI * 0.95, PI * 1.88, 14, Color(COL, 0.8 * a), 1.4, true)
	var tip := pos + Vector2(0, -14) + Vector2(cos(PI * 1.88), sin(PI * 1.88)) * 9.0
	draw_line(tip, tip + Vector2(-2, -4), col, 1.4, true)
	draw_line(tip, tip + Vector2(4, -2), col, 1.4, true)


## Three boards, one crack through them.
func _plank(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.8 * a)
	for i in 3:
		var y := -7.0 + i * 7.0
		draw_line(pos + Vector2(-11, y), pos + Vector2(11, y), col, 2.0, true)
	draw_polyline(PackedVector2Array([pos + Vector2(-1, -11), pos + Vector2(2, -5),
		pos + Vector2(-2, 0), pos + Vector2(2, 5), pos + Vector2(-1, 11)]),
		Color(RED.lightened(0.25), 0.9 * a), 1.2, true)


## A dagger driving down into a back.
func _dagger(pos: Vector2, a: float) -> void:
	var col := Color(FLESH.lightened(0.35), 0.95 * a)
	draw_line(pos + Vector2(-7, -11), pos + Vector2(7, 8), col, 2.2, true)
	draw_line(pos + Vector2(7, 8), pos + Vector2(2, 3), col, 1.6, true)
	draw_line(pos + Vector2(0, -7), pos + Vector2(10, -1), col, 1.8, true)
	draw_line(pos + Vector2(-11, -14), pos + Vector2(-5, -8), Color(COL, 0.8 * a), 2.2, true)


## The pounce: an arc that climbs and comes down, arrowhead at the landing.
func _pounce_arc_glyph(pos: Vector2, a: float) -> void:
	var col := Color(COL, 0.85 * a)
	var pts := PackedVector2Array()
	for i in 11:
		var u := i / 10.0
		pts.append(pos + Vector2(lerpf(-12, 12, u), -sin(u * PI) * 9.0))
	draw_polyline(pts, col, 1.5, true)
	var tip := pts[pts.size() - 1]
	draw_line(tip, tip + Vector2(-5, -3), col, 1.4, true)
	draw_line(tip, tip + Vector2(-2, -5), col, 1.4, true)


func _polyline_at(pts: PackedVector2Array, d: float) -> Vector2:
	var left := d
	for i in range(pts.size() - 1):
		var seg := pts[i].distance_to(pts[i + 1])
		if left <= seg or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], left / maxf(seg, 0.001))
		left -= seg
	return pts[pts.size() - 1]


# ------------------------------------------------------------------ draw

func _draw() -> void:
	var p := Game.player
	if p == null:
		return
	var sz := size
	var c := sz * 0.5
	if _vis and _fail_a < 0.99 and _win_a < 0.99:
		_draw_damage(sz)
		_draw_awareness(p, c)
		_draw_identify()
		_draw_reticle(p, c)
		_draw_pounce(p)
		if _host_a > 0.0:
			_draw_host(p, sz)
		if _host_a < 1.0:
			_draw_parasite(p, sz)
		_draw_status(sz)
		_draw_expose(sz)
		if _duct_a > 0.0:
			_draw_ducts(p, c, sz)
	if _tip_line != "" and _fail_a < 0.5:
		_draw_tip(sz)
	if _vis and _fail_a < 0.5 and Game.director and bool(Game.director.get(&"objective_on")):
		_draw_objective(sz)
	if _fail_a > 0.0:
		_draw_fail(sz)
	if _win_a > 0.0:
		_draw_win(sz)
	if Game.show_fps:
		_digits(Vector2(sz.x * 0.5 - 14.0, 30.0), "%d" % Engine.get_frames_per_second(), 20, Color(COL, 0.65))


func _draw_damage(sz: Vector2) -> void:
	if _hit_t <= 0.0:
		return
	var p := Game.player
	var rel := (p.global_basis.inverse() * _hit_dir)
	var ang := atan2(rel.x, -rel.z)
	var c := sz * 0.5
	var r := minf(sz.x, sz.y) * 0.42
	for i in 3:
		_ring(c, r + i * 6.0, 5.0 - i, Color(RED, _hit_t * (0.7 - i * 0.2)), ang - PI * 0.5 - 0.28, ang - PI * 0.5 + 0.28, 16)


func _draw_reticle(p: Node, c: Vector2) -> void:
	var host: bool = p.get(&"form") == "host"
	var breathe := 1.0 + sin(_t * 2.2) * 0.12
	if not host:
		for i in 3:
			var a := _t * 0.4 + TAU * i / 3.0
			draw_circle(c + Vector2(cos(a), sin(a)) * 3.2 * breathe, 1.4, Color(COL, 0.8))
	else:
		draw_circle(c, 1.8, Color(COL, 0.85))
	var pt: float = p.get(&"possess_t")
	if pt >= 0.0:
		var k := clampf(pt / 1.5, 0.0, 1.0)
		_ring(c, 22.0, 2.0, Color(COL, 0.25))
		_ring(c, 22.0, 3.0, Color(FLESH.lerp(RED, k), 0.95), -PI * 0.5, -PI * 0.5 + TAU * k)
		var latch := -PI * 0.5 + TAU * 0.4 / 1.5
		draw_line(c + Vector2(cos(latch), sin(latch)) * 17.0, c + Vector2(cos(latch), sin(latch)) * 27.0, Color(COL, 0.7), 1.5)
		for i in 6:
			var a := TAU * i / 6.0 + _t * 3.0
			var r := lerpf(34.0, 18.0, k)
			draw_line(c + Vector2(cos(a), sin(a)) * r, c + Vector2(cos(a + 0.35), sin(a + 0.35)) * (r - 6.0), Color(FLESH, 0.9), 2.0, true)
		return
	var cp: float = float(_call(p, &"console_progress", 0.0)) if host else 0.0
	if cp > 0.0:
		_ring(c, 22.0, 2.0, Color(COL, 0.25))
		_ring(c, 22.0, 3.0, COL, -PI * 0.5, -PI * 0.5 + TAU * cp)
	var charge_k: float = float(_pv(p, &"charge_k", -1.0))
	if charge_k >= 0.0:
		_draw_charge(p, c, charge_k)
	if _hint_a > 0.0:
		var a := _hint_a
		match _last_hint:
			"possess":
				if _reason_a < 0.5:
					for i in 6:
						var ang := TAU * i / 6.0 + _t * 0.8
						var r := 20.0 + sin(_t * 4.0) * 2.0
						draw_line(c + Vector2(cos(ang), sin(ang)) * r, c + Vector2(cos(ang + 0.3), sin(ang + 0.3)) * (r - 5.0), Color(FLESH.lightened(0.3), a), 2.0, true)
					if _possess_seen < 400:
						_possess_seen += 1
						if not Game.touch:
							_mouse_glyph(c + Vector2(40, 0), a)
			"vent":
				var r2 := Rect2(c + Vector2(26, -9), Vector2(24, 18))
				draw_rect(r2, Color(COL, 0.8 * a), false, 1.4)
				for i in 4:
					draw_line(r2.position + Vector2(3, 4 + i * 3.5), r2.position + Vector2(21, 4 + i * 3.5), Color(COL, 0.7 * a), 1.0)
				if not Game.touch:
					_key(c + Vector2(64, 0), "E", a)
			"door":
				var r3 := Rect2(c + Vector2(28, -12), Vector2(15, 24))
				draw_rect(r3, Color(COL, 0.8 * a), false, 1.4)
				draw_circle(r3.position + Vector2(11, 13), 1.6, Color(COL, a))
				if not Game.touch:
					_key(c + Vector2(60, 0), "E", a)
			"console":
				var r4 := Rect2(c + Vector2(26, -11), Vector2(24, 16))
				draw_rect(r4, Color(COL, 0.8 * a), false, 1.4)
				for i in 3:
					draw_line(r4.position + Vector2(4, 4 + i * 4), r4.position + Vector2(4 + 6 + i * 4, 4 + i * 4), Color(COL, 0.7 * a), 1.2)
				draw_line(c + Vector2(30, 9), c + Vector2(46, 9), Color(COL, 0.8 * a), 2.0)
				if not Game.touch:
					_key(c + Vector2(64, 0), "E", a)
			"climb":
				_ladder(c + Vector2(36, 0), a)
				_arrow_up(c + Vector2(36, -21), a)
				if not Game.touch:
					_key(c + Vector2(64, 0), "E", a)
			"climb_down":
				_ladder(c + Vector2(36, 0), a)
				_arrow_down(c + Vector2(36, 21), a)
				if not Game.touch:
					_key(c + Vector2(64, 0), "E", a)
			"pickup":
				_jerrycan(c + Vector2(34, 0), 9.0, Color(COL, 0.85 * a))
				if not Game.touch:
					# the mouse glyph carries a spinning ring 16 px to its right: keep clear of it
					_mouse_glyph(c + Vector2(56, 0), a)
					_key(c + Vector2(98, 0), "E", a)
			"throw":
				_jerrycan(c + Vector2(29, 2), 7.5, Color(COL, 0.85 * a))
				_arc_arrow(c + Vector2(44, -3), a)
				if not Game.touch:
					_mouse_glyph(c + Vector2(66, 0), a)
			"push":
				_push_box(c + Vector2(32, 1), a)
				if not Game.touch:
					_mouse_glyph(c + Vector2(56, 0), a)
					_key(c + Vector2(98, 0), "E", a)
			"plank":
				_plank(c + Vector2(36, 0), a)
				if not Game.touch:
					_mouse_glyph(c + Vector2(66, 0), a)
			"backstab":
				_dagger(c + Vector2(36, 0), a)
				if not Game.touch:
					_mouse_glyph(c + Vector2(66, 0), a)
			"pounce":
				_pounce_arc_glyph(c + Vector2(36, 0), a)
				if not Game.touch:
					_space_glyph(c + Vector2(58, 6), a)
			"under_fire":
				# a door crossed out by a bullet: not while they're shooting at you
				var r5 := Rect2(c + Vector2(28, -12), Vector2(15, 24))
				draw_rect(r5, Color(RED, 0.8 * a), false, 1.4)
				draw_line(c + Vector2(24, 12), c + Vector2(48, -12), Color(RED, 0.9 * a), 1.8)
				_pistol(c + Vector2(62, 0), 7.0, Color(RED.lightened(0.2), 0.9 * a))
			"no_hands":
				draw_arc(c + Vector2(36, 0), 9.0, 0, TAU, 20, Color(RED, 0.8 * a), 1.5, true)
				draw_line(c + Vector2(30, 6), c + Vector2(42, -6), Color(RED, 0.8 * a), 1.5)
				_figure(c + Vector2(36, 1), 5.0, Color(COL, 0.6 * a))
	if _reason_a > 0.0:
		_draw_reason(c + Vector2(40, 0), _last_reason, _reason_a)


## Small mouse with the right button lit.
func _mouse_glyph_r(pos: Vector2, a: float) -> void:
	var r := Rect2(pos - Vector2(5, 7), Vector2(10, 14))
	draw_rect(r, Color(COL, 0.6 * a), false, 1.0)
	draw_rect(Rect2(r.position + Vector2(5, 0), Vector2(5, 6)), Color(COL, 0.8 * a), true)


func _mouse_glyph(pos: Vector2, a: float) -> void:
	var r := Rect2(pos - Vector2(7, 10), Vector2(14, 20))
	draw_rect(r, Color(COL, 0.6 * a), false, 1.2)
	draw_rect(Rect2(r.position, Vector2(7, 8)), Color(COL, (0.5 + 0.4 * sin(_t * 6.0)) * a), true)
	_ring(pos + Vector2(16, 0), 6.0, 1.4, Color(COL, 0.6 * a), -PI * 0.5, -PI * 0.5 + TAU * fmod(_t * 0.66, 1.0), 16)


## The charge: a reticle that closes as it fills, breathes red at full, and brackets the target.
func _draw_charge(p: Node, c: Vector2, k: float) -> void:
	var full := k >= 0.999
	var pulse := 0.5 + 0.5 * sin(_t * 11.0)
	var rr := lerpf(31.0, 17.0, clampf(k, 0.0, 1.0))
	if full:
		rr += sin(_t * 11.0) * 1.6
	var col := RED if full else COL
	_ring(c, rr, 2.0, Color(col, (0.35 + 0.45 * pulse) if full else 0.26))
	_ring(c, rr, 3.0, Color(col, (0.72 + 0.28 * pulse) if full else 0.92),
		-PI * 0.5, -PI * 0.5 + TAU * clampf(k, 0.0, 1.0), 40)
	for i in 4:
		var ang := TAU * i / 4.0
		draw_line(c + Vector2(cos(ang), sin(ang)) * (rr + 3.0),
			c + Vector2(cos(ang), sin(ang)) * (rr + 8.0), Color(col, 0.55), 1.2, true)
	var shot: Variant = _pv(p, &"shot_target", null)
	if is_instance_valid(shot) and shot is Crew and (shot as Crew).alive:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var wp: Vector3 = (shot as Crew).global_position + Vector3(0, 1.25, 0)
			if not cam.is_position_behind(wp):
				var sp := cam.unproject_position(wp)
				_bracket(sp, 12.0 + (2.5 * pulse if full else 0.0), Color(col, 0.9))


## Who the leap is aimed at, and the arc it will travel along.
func _draw_pounce(p: Node) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or String(p.get(&"form")) != "monster":
		return
	var tgt: Variant = _pv(p, &"pounce_target", null)
	if is_instance_valid(tgt) and tgt is Crew and (tgt as Crew).alive:
		var wp: Vector3 = (tgt as Crew).global_position + Vector3(0, 1.5, 0)
		if not cam.is_position_behind(wp):
			var sp := cam.unproject_position(wp)
			var pulse := 1.0 + sin(_t * 7.0) * 0.18
			var flesh := Color(FLESH.lightened(0.3), 0.9)
			_ring(sp, 9.0 * pulse, 2.2, flesh, 0, TAU, 24)
			_bracket(sp, 15.0 * pulse, Color(FLESH.lightened(0.3), 0.65), 5.0)
			if not Game.touch:
				_space_glyph(sp + Vector2(24, 0), 0.9)
	var arc_v: Variant = _pv(p, &"pounce_arc", null)
	if arc_v == null or not (arc_v is PackedVector3Array or arc_v is Array):
		return
	var n: int = int(arc_v.size())
	if n < 2:
		return
	var scr := PackedVector2Array()
	for wp in arc_v:
		if not (wp is Vector3) or cam.is_position_behind(wp):
			return
		scr.append(cam.unproject_position(wp))
	var total := 0.0
	for i in range(scr.size() - 1):
		total += scr[i].distance_to(scr[i + 1])
	if total < 1.0:
		return
	var flesh2 := FLESH.lightened(0.2)
	var d := 0.0
	while d <= total:
		var u := d / total
		draw_circle(_polyline_at(scr, d), 1.3, Color(flesh2, lerpf(0.12, 0.75, u)))
		d += 7.0
	var land := scr[scr.size() - 1]
	_ring(land, 8.0, 1.6, Color(flesh2, 0.85), 0, TAU, 20)
	draw_circle(land, 1.8, Color(flesh2, 0.9))


## A small meter over the head of every crew member working out that this body is wrong.
func _draw_identify() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var me := Game.player as Node3D
	for c in get_tree().get_nodes_in_group(&"crew"):
		var cr := c as Crew
		if cr == null or not cr.alive or cr.state == Crew.S.HOST:
			continue
		var k := _identify(cr)
		if k <= 0.01:
			continue
		if me and me.global_position.distance_to(cr.global_position) > ID_DIST:
			continue
		var wp := cr.global_position + Vector3(0, 2.05, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var col := COL.lerp(RED, k)
		_ring(sp, 10.0, 1.4, Color(COL, 0.18), 0, TAU, 20)
		_ring(sp, 10.0, 2.0, Color(col, 0.9), -PI * 0.5, -PI * 0.5 + TAU * k, 20)
		draw_circle(sp, 1.6, Color(col, 0.8))


## Once per stolen body: the moment they stop believing the face.
func _draw_expose(sz: Vector2) -> void:
	if _expose_t < 0.0:
		return
	var t := _expose_t
	var a := clampf(t / EXPOSE_IN, 0.0, 1.0)
	var hold_end := EXPOSE_IN + EXPOSE_HOLD
	if t > hold_end:
		a *= clampf((hold_end + EXPOSE_OUT - t) / EXPOSE_OUT, 0.0, 1.0)
	if a <= 0.0:
		return
	var fs := 26
	var text := "身份暴露"
	var w := _cjk.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(sz.x * 0.5 - w * 0.5, sz.y * 0.17)
	draw_string(_cjk, pos + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * a))
	draw_string(_cjk, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(RED, 0.95 * a))
	draw_line(pos + Vector2(-22, fs * 0.38), pos + Vector2(w + 22, fs * 0.38), Color(RED, 0.45 * a), 1.2, true)


func _draw_reason(pos: Vector2, reason: String, a: float) -> void:
	var col := Color(RED.lightened(0.25), a)
	match reason:
		"far":
			draw_circle(pos + Vector2(14, 0), 2.5, col)
			for s: float in [-1.0, 1.0]:
				var tip := pos + Vector2(14 + s * 7.0, 0)
				var tail := pos + Vector2(14 + s * 18.0, 0)
				draw_line(tail, tip, col, 1.6)
				draw_line(tip, tip + Vector2(s * 4, -4), col, 1.6)
				draw_line(tip, tip + Vector2(s * 4, 4), col, 1.6)
		"blocked":
			draw_rect(Rect2(pos + Vector2(10, -11), Vector2(6, 22)), col, true)
			draw_circle(pos + Vector2(2, 0), 2.5, col)
			_figure(pos + Vector2(26, 2), 6.0, col)
		"guarded":
			_pistol(pos + Vector2(14, 0), 9.0, col)
			draw_line(pos + Vector2(26, -4), pos + Vector2(34, -4), col, 1.2)
		"alert":
			_eye(pos + Vector2(14, 0), 11.0, col, 1.0)
			draw_line(pos + Vector2(14, -16), pos + Vector2(14, -11), col, 2.0)
		"companion":
			_figure(pos + Vector2(8, 2), 6.5, col)
			_figure(pos + Vector2(21, 2), 6.5, col)
		"watched":
			_eye(pos + Vector2(14, 0), 10.0, col, 0.6 + 0.4 * absf(sin(_t * 3.0)))
			for i in 3:
				var y := -6.0 + i * 6.0
				draw_line(pos + Vector2(26, y * 0.5), pos + Vector2(34, y), Color(col, a * 0.6), 1.0)


func _draw_awareness(p: Node3D, c: Vector2) -> void:
	var inv := p.global_basis.inverse()
	var form: String = p.get(&"form")
	for cr in get_tree().get_nodes_in_group(&"crew"):
		var crew := cr as Crew
		if not crew.alive or crew.state == Crew.S.HOST:
			continue
		var v := 0.0
		var combat: bool = crew.state == Crew.S.COMBAT and (crew.target == p or (form == "host" and crew.target == p.get(&"host")))
		if form == "monster":
			v = maxf(float(_pv(crew, &"confirm", 0.0)), float(_pv(crew, &"suspicion", 0.0)) * 0.6)
		else:
			v = _identify(crew)
		if crew.state == Crew.S.WARY or (bool(_call(crew, &"is_guarded", false)) and crew.state != Crew.S.COMBAT):
			v = maxf(v, 0.45)
		if combat:
			v = 1.0
		if v < 0.03:
			continue
		var rel := inv * (crew.global_position - p.global_position)
		var ang := atan2(rel.x, -rel.z) - PI * 0.5
		var col := COL.lerp(RED, clampf(v, 0.0, 1.0))
		var r := 64.0
		var spread := 0.12 + v * 0.16
		_ring(c, r, 2.0 + v * 2.5, Color(col, 0.35 + v * 0.6), ang - spread, ang + spread, 12)
		if combat:
			var pulse := 0.5 + 0.5 * sin(_t * 12.0)
			var tip := c + Vector2(cos(ang), sin(ang)) * (r + 16.0)
			var side := Vector2(-sin(ang), cos(ang)) * 6.0
			var back := c + Vector2(cos(ang), sin(ang)) * (r + 6.0)
			draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(RED, 0.6 + 0.4 * pulse))
	# noise ripples while crawling fast; stamina arc
	var noise: float = p.get(&"noise")
	if noise > 0.4 and form == "monster":
		for i in 2:
			var ph := fmod(_t * 1.6 + i * 0.5, 1.0)
			_ring(c + Vector2(0, 40), 8.0 + ph * 22.0, 1.2, Color(COL, (1.0 - ph) * 0.5 * noise), PI * 0.15, PI * 0.85, 16)
	var st: float = p.get(&"stamina")
	if st < 0.995:
		var col2 := Color(COL, 0.6) if not p.get(&"exhausted") else Color(RED, 0.7)
		_ring(c, 44.0, 2.0, Color(COL, 0.12), PI * 0.65, PI * 0.35 + PI, 24)
		_ring(c, 44.0, 2.0, col2, PI * 0.65, PI * 0.65 + (PI * 0.7) * st, 24)
		# the tick shows what one leap (parasite) or dash (host) will cost
		var cost: float = float(_pv(p, &"DASH_COST" if form == "host" else &"LEAP_COST",
			_pv(p, &"DASH_COST", 0.45)))
		if cost > 0.001 and cost < 1.0:
			var ta := PI * 0.65 + PI * 0.7 * cost
			draw_line(c + Vector2(cos(ta), sin(ta)) * 40.0, c + Vector2(cos(ta), sin(ta)) * 48.0, Color(COL, 0.6), 1.5)


func _draw_parasite(p: Node, sz: Vector2) -> void:
	var hp: float = p.get(&"monster_hp")
	var per: float = p.get(&"MONSTER_BULLET")
	var n := int(round(float(p.get(&"MONSTER_HP")) / per))
	# the parasite's own sacs (one per bullet it can still take) only show once it's been wounded
	_sac_a = move_toward(_sac_a, 1.0 if hp < float(p.get(&"MONSTER_HP")) - 0.5 or float(p.get(&"hurt")) > 0.05 else 0.0, get_process_delta_time() * 2.0)
	var a := (1.0 - _host_a) * _sac_a
	if a <= 0.0:
		return
	var base := Vector2(40, sz.y - 44)
	for i in n:
		var fill := clampf((hp - i * per) / per, 0.0, 1.0)
		var pc := base + Vector2(i * 22, 0)
		var throb := 1.0 + sin(_t * 5.0 + i) * 0.08 * fill
		var pts := PackedVector2Array()
		for k in 18:
			var ang := TAU * k / 18.0
			var wob := 1.0 + sin(ang * 3.0 + _t * 2.0 + i) * 0.1
			pts.append(pc + Vector2(cos(ang) * 7.5, sin(ang) * 9.0) * wob * throb)
		if fill > 0.0:
			var inner := PackedVector2Array()
			for q in pts:
				inner.append(pc + (q - pc) * lerpf(0.35, 1.0, fill))
			draw_colored_polygon(inner, Color(FLESH, 0.85 * a))
		pts.append(pts[0])
		draw_polyline(pts, Color(COL, (0.6 if fill > 0.0 else 0.22) * a), 1.2, true)


func _draw_host(p: Node, sz: Vector2) -> void:
	var a := _host_a
	var arms: Array = _pv(p, &"arms", [true, true])
	var base := Vector2(sz.x * 0.5, sz.y - 54)
	for side in 2:
		var x := 44.0 if side == 0 else -44.0
		var on: bool = bool(arms[side]) if side < arms.size() else true
		var flash := float(_arm_flash[side]) if side < _arm_flash.size() else 0.0
		if flash > 0.0:
			# a torn-off arm: the stump shakes and a red ring bursts out of it
			var f := flash / 0.8
			x += sin(_t * 85.0 + side * 2.1) * 4.0 * f
			_ring(base + Vector2(x, 0), 18.0 + (1.0 - f) * 14.0, 2.0, Color(RED, 0.75 * f * a), 0, TAU, 24)
			draw_circle(base + Vector2(x, 0), 5.0, Color(RED, 0.35 * f * a))
		var col := Color(FLESH.lightened(0.25), 0.9 * a) if on else Color(COL, 0.25 * a)
		if on:
			_tentacle_glyph(base + Vector2(x, 0), 18.0, col, 1.0 if side == 0 else -1.0, _t * 2.0 + side)
		else:
			draw_line(base + Vector2(x, 10), base + Vector2(x, 2), col, 3.0)
			draw_circle(base + Vector2(x, 0), 4.0, col)
	# disguise mask (cracked once someone has seen through it) with a health ring
	var flawed: bool = _is_exposed(p)
	var mc := base + Vector2(0, -2)
	var mask := PackedVector2Array([mc + Vector2(-11, -12), mc + Vector2(11, -12), mc + Vector2(12, 0), mc + Vector2(6, 12), mc + Vector2(-6, 12), mc + Vector2(-12, 0)])
	draw_colored_polygon(mask, Color(COL, (0.25 if flawed else 0.75) * a))
	draw_circle(mc + Vector2(-5, -3), 2.6, Color(0, 0, 0, 0.8 * a))
	draw_circle(mc + Vector2(5, -3), 2.6, Color(0, 0, 0, 0.8 * a))
	if flawed:
		draw_polyline(PackedVector2Array([mc + Vector2(-2, -12), mc + Vector2(2, -4), mc + Vector2(-1, 2), mc + Vector2(3, 12)]), Color(RED, a), 1.6)
	var frac := clampf(float(_call(p, &"hp_frac", 0.0)), 0.0, 1.0)
	var low := frac < 0.5
	_ring(mc, 22.0, 3.0, Color(RED, 0.2 * a), -PI * 0.5, PI * 1.5, 40)
	_ring(mc, 22.0, 3.0, Color(RED.lerp(COL, 0.25) if low else COL, (0.6 + 0.3 * absf(sin(_t * 6.0)) if low else 0.75) * a), -PI * 0.5, -PI * 0.5 + TAU * frac, 40)
	var cap := -PI * 0.5 + TAU * 0.5
	draw_line(mc + Vector2(cos(cap), sin(cap)) * 18.0, mc + Vector2(cos(cap), sin(cap)) * 26.0, Color(COL, 0.35 * a), 1.0)
	# detach: a dim X by the mask, so the hold key is learned before it is needed
	_key(mc + Vector2(31, 17), "X", 0.45 * a, 0.62)
	# dash / pounce (space): chevrons that fill with stamina and glow when the leap is ready
	var st: float = _pv(p, &"stamina", 1.0)
	var cost: float = float(_pv(p, &"DASH_COST", 0.45))
	var ready := st >= cost
	var dc := base + Vector2(-92, 0)
	var fillk := clampf(st / maxf(cost, 0.001), 0.0, 1.0)
	_ring(dc, 13.0, 2.0, Color(COL, 0.15 * a))
	_ring(dc, 13.0, 2.0, Color(COL if ready else RED.lightened(0.2), (0.8 if ready else 0.5) * a), -PI * 0.5, -PI * 0.5 + TAU * fillk, 24)
	var push := (sin(_t * 6.0) * 1.5 if ready else 0.0)
	for i in 2:
		var x0 := dc.x - 5.0 + i * 5.0 + push
		var cc := Color(COL, (0.9 if ready else 0.3) * a)
		draw_polyline(PackedVector2Array([Vector2(x0 - 2.0, dc.y - 5.0), Vector2(x0 + 2.5, dc.y), Vector2(x0 - 2.0, dc.y + 5.0)]), cc, 1.8, true)
	if not Game.touch:
		_space_glyph(dc + Vector2(0, 24), 0.75 * a * (1.0 if ready else 0.4))
		# charge (right mouse) sits under the arm it grows out of
		_mouse_glyph_r(base + Vector2(-44, 26), 0.7 * a)
	# holster
	var holster_empty: bool = (p.get(&"host") as Crew).body.holster_empty if p.get(&"host") else false
	_pistol(base + Vector2(92, 2), 8.0, Color(COL, (0.25 if holster_empty else 0.7) * a), not holster_empty)
	if holster_empty:
		draw_line(base + Vector2(82, 10), base + Vector2(102, -6), Color(RED, 0.8 * a), 1.5)
	# a strike would land: hold-and-release glyph by the reticle (the hint owns the key on
	# backstab / plank / throw, where the left button means something else)
	if p.get(&"attack_phase") == "" and _in_reach(p) and not Game.touch and not _hint_blocks_strike():
		_mouse_glyph(sz * 0.5 + Vector2(40, 0), a)
	# swipe arc
	if _arc_a > 0.0:
		var hot := false
		var fwd := Vector3(-sin(float(_call(p, &"yaw", 0.0))), 0, -cos(float(_call(p, &"yaw", 0.0))))
		for cr in get_tree().get_nodes_in_group(&"crew"):
			var crew := cr as Crew
			if not crew.alive or crew.state == Crew.S.HOST:
				continue
			var to := crew.global_position - (p as Node3D).global_position
			to.y = 0.0
			if to.length() < float(p.get(&"SWIPE_RANGE")) and rad_to_deg(fwd.angle_to(to.normalized())) < float(p.get(&"SWIPE_HALF")):
				hot = true
		var c := sz * 0.5
		var half := deg_to_rad(float(p.get(&"SWIPE_HALF")))
		var col2 := Color(RED if hot else COL, (0.85 if hot else 0.45) * _arc_a)
		_ring(c + Vector2(0, 90), 150.0, 2.0, col2, -PI * 0.5 - half, -PI * 0.5 + half, 32)
		for s: float in [-1.0, 1.0]:
			var ang := -PI * 0.5 + half * s
			draw_line(c + Vector2(0, 90) + Vector2(cos(ang), sin(ang)) * 130.0, c + Vector2(0, 90) + Vector2(cos(ang), sin(ang)) * 160.0, col2, 2.0)


func _draw_status(sz: Vector2) -> void:
	if Game.director == null or Game.director.call(&"in_tutorial"):
		return
	var left: int = Game.director.call(&"crew_left")
	var pos := Vector2(sz.x - 120, 44)
	_figure(pos, 9.0, Color(COL, 0.75))
	_digits(pos + Vector2(18, 8), str(left), 24, Color(COL, 0.85))
	var cur := ZoneDefs.campaign.find(int(Game.director.get(&"cur")))
	for i in ZoneDefs.campaign.size():
		var r := Rect2(Vector2(sz.x - 120 + i * 18, 66), Vector2(12, 4))
		var col := COL if i == cur else Color(COL, 0.25 if i > cur else 0.55)
		if i == cur and _flash_zone > 0.0:
			col = COL.lerp(RED, _flash_zone)
		draw_rect(r, col, true)


func _draw_ducts(p: Node3D, c: Vector2, sz: Vector2) -> void:
	var here := ""
	for a in (p.get(&"probe") as Area3D).get_overlapping_areas():
		if a.is_in_group(&"duct"):
			here = a.get_meta(&"net", "")
	if here == "":
		return
	var inv := p.global_basis.inverse()
	for v in get_tree().get_nodes_in_group(&"vent"):
		if v.get_meta(&"net", "") != here:
			continue
		var vn := v as Node3D
		var rel := inv * (vn.global_position - p.global_position)
		var d := rel.length()
		var ang := atan2(rel.x, -rel.z) - PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var r := minf(sz.x, sz.y) * 0.32
		var tip := c + dir * (r + 12.0)
		var side := Vector2(-dir.y, dir.x) * 7.0
		var col := Color(COL, 0.75 * _duct_a)
		draw_colored_polygon(PackedVector2Array([tip, c + dir * r + side, c + dir * r - side]), col)
		_digits(c + dir * (r - 22.0) - Vector2(10, -5), "%d" % int(round(d)), 14, Color(COL, 0.6 * _duct_a))


func _draw_fail(sz: Vector2) -> void:
	var a := _fail_a
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.0, 0.0, 0.75 * a), true)
	var c := sz * 0.5
	# a burst sac
	var pts := PackedVector2Array()
	for k in 24:
		var ang := TAU * k / 24.0
		var rr := 30.0 * (1.0 + (0.35 if k % 3 == 0 else 0.0) * sin(_t * 2.0 + k))
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr + Vector2(0, -20))
	pts.append(pts[0])
	draw_polyline(pts, Color(RED, a), 2.0, true)
	draw_line(c + Vector2(-12, -32), c + Vector2(12, -8), Color(RED, a), 2.0)
	draw_line(c + Vector2(12, -32), c + Vector2(-12, -8), Color(RED, a), 2.0)
	if Game.director and float(Game.director.get(&"_fail_t")) > 1.0:
		_ring(c + Vector2(-20, 50), 10.0, 2.0, Color(COL, a), 0.4, TAU - 0.4, 20)
		draw_line(c + Vector2(-20 + 10 * cos(0.4), 50 + 10 * sin(0.4)), c + Vector2(-20 + 10 * cos(0.4) + 4, 50 + 10 * sin(0.4) - 6), Color(COL, a), 2.0)
		if Game.touch:
			_tap_glyph(c + Vector2(14, 50), a)
		else:
			_key(c + Vector2(14, 50), "R", a)


func _draw_win(sz: Vector2) -> void:
	var a := _win_a
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.0, 0.0, 0.6 * a), true)
	var c := sz * 0.5
	# the ship, now ours: hull silhouette with tendrils over it
	var hull := PackedVector2Array([c + Vector2(-120, -6), c + Vector2(110, -6), c + Vector2(140, -20), c + Vector2(118, 18), c + Vector2(-112, 18), c + Vector2(-124, 6)])
	draw_colored_polygon(hull, Color(COL, 0.8 * a))
	draw_rect(Rect2(c + Vector2(-110, -34), Vector2(26, 28)), Color(COL, 0.8 * a), true)
	for i in 5:
		_tentacle_glyph(c + Vector2(-80 + i * 40, -20), 16.0, Color(FLESH.lightened(0.2), a), 1.0 if i % 2 == 0 else -1.0, _t * 2.0 + i)
	_figure(c + Vector2(-14, 64), 10.0, Color(COL, a))
	_digits(c + Vector2(4, 74), "0", 30, Color(RED, a))


func _draw_tip(sz: Vector2) -> void:
	var a := clampf(_tip_t / 0.45, 0.0, 1.0) * clampf((5.0 - _tip_t) / 0.6, 0.0, 1.0)
	var fs := int(clampf(sz.y * 0.03, 20.0, 34.0))
	var w := _cjk.get_string_size(_tip_line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(sz.x * 0.5 - w * 0.5, sz.y * 0.74)
	var bar := Rect2(Vector2(sz.x * 0.5 - w * 0.5 - 28.0, pos.y - fs * 1.05), Vector2(w + 56.0, fs * 1.6))
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.32 * a), true)
	draw_line(bar.position + Vector2(0, bar.size.y), bar.position + bar.size, Color(FLESH.lightened(0.2), 0.7 * a), 1.5)
	draw_string(_cjk, pos + Vector2(1.5, 1.5), _tip_line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * a))
	draw_string(_cjk, pos, _tip_line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(COL, 0.95 * a))


func _in_reach(p: Node) -> bool:
	var fwd := Vector3(-sin(float(_call(p, &"yaw", 0.0))), 0, -cos(float(_call(p, &"yaw", 0.0))))
	for cr in get_tree().get_nodes_in_group(&"crew"):
		var crew := cr as Crew
		if not crew.alive or crew.state == Crew.S.HOST:
			continue
		var to := crew.global_position - (p as Node3D).global_position
		to.y = 0.0
		if to.length() < float(p.get(&"SWIPE_RANGE")) and rad_to_deg(fwd.angle_to(to.normalized())) < float(p.get(&"SWIPE_HALF")):
			return true
	return false


## Those hints draw their own left-mouse glyph; the generic strike glyph would sit on top of it.
func _hint_blocks_strike() -> bool:
	return _hint_a > 0.5 and _last_hint in ["backstab", "plank", "throw"]


## Where to go: a pulsing diamond on the target (pinned to the screen edge when it's out of view)
## with the distance in metres.
func _draw_objective(sz: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var wp: Vector3 = Game.director.get(&"objective")
	var behind := cam.is_position_behind(wp)
	var sp := cam.unproject_position(wp)
	var margin := 48.0
	var inside := not behind and Rect2(Vector2(margin, margin), sz - Vector2(margin, margin) * 2.0).has_point(sp)
	if not inside:
		var c := sz * 0.5
		var d := sp - c
		if behind:
			d = -d
		if d.length() < 1.0:
			d = Vector2(0, 1)
		var k := minf((c.x - margin) / maxf(absf(d.x), 0.001), (c.y - margin) / maxf(absf(d.y), 0.001))
		sp = c + d * k
	var pulse := 1.0 + sin(_t * 5.0) * 0.15
	var r := 9.0 * pulse
	var pts := PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(r, 0), sp + Vector2(0, r), sp + Vector2(-r, 0), sp + Vector2(0, -r)])
	draw_polyline(pts, Color(COL, 0.9), 1.8, true)
	draw_circle(sp, 2.2, Color(COL, 0.9))
	if not inside:
		var dir := (sp - sz * 0.5).normalized()
		var tip := sp + dir * 16.0
		var side := Vector2(-dir.y, dir.x) * 5.0
		draw_colored_polygon(PackedVector2Array([tip, sp + dir * 9.0 + side, sp + dir * 9.0 - side]), Color(COL, 0.85))
	var dist := (Game.player as Node3D).global_position.distance_to(wp)
	_digits(sp + Vector2(-8, 26), "%d" % int(round(dist)), 14, Color(COL, 0.7))
