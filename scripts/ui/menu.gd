extends Control
## Title screen, doubling as the cover art. A live shot from the parasite's eye at the mouth of its
## broken container in the hold: a sailor's back in the light ahead, two more sensed as white
## outlines through the steel. Title 深舱 / BELOW DECK, three items (keyboard or mouse).
## Cover mode (--cover=path) hides the items, saves the frame and quits.

signal chosen(skip_tutorial: bool)

const COL := Color(0.9, 0.91, 0.88)
const FLESH := Color(0.62, 0.12, 0.1)
const ITEMS := ["开始", "跳过教程", "退出"]
const POSE := Vector3(-6.0, -9.0, -91.1)          ## camera (parasite) on the hold floor
const POSE_YAW := 180.0
const POSE_PITCH := 7.0

var cover := false
var sel := 0
var _t := 0.0
var _a := 0.0
var _out := -1.0
var _title: FontVariation
var _cjk: SystemFont
var _cjk_bold: FontVariation
var _rects: Array[Rect2] = []
var _decor: Array[Node3D] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title = FontVariation.new()
	_title.base_font = load("res://assets/fonts/ShareTechMono-Regular.ttf")
	_title.variation_embolden = 0.35
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "SimHei", "sans-serif"])
	bold.fallbacks = [CjkFont.simplified()]
	bold.font_weight = 700
	bold.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_cjk_bold = FontVariation.new()
	_cjk_bold.base_font = bold
	_cjk_bold.variation_embolden = 0.55
	_cjk = SystemFont.new()
	_cjk.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "SimHei", "sans-serif"])
	_cjk.fallbacks = [CjkFont.simplified()]
	_cjk.antialiasing = TextServer.FONT_ANTIALIASING_GRAY


## Pose the scene behind the title (the hold is already built).
func stage(player: Node3D, parent: Node3D) -> void:
	player.call(&"teleport", POSE, POSE_YAW, POSE_PITCH)
	# in the light, back turned; two more behind the container ahead, sensed through it
	for d: Array in [[Vector3(-6.5, -9.0, -86.2), 180.0, "engineer", "Idle_Loop", 0.0],
			[Vector3(-6.6, -9.0, -74.6), 150.0, "deckhand", "Idle_TalkingPhone_Loop", 1.0],
			[Vector3(-5.2, -9.0, -73.8), -40.0, "bosun", "Idle_FoldArms_Loop", 1.0]]:
		var holder := Node3D.new()
		parent.add_child(holder)
		holder.global_position = d[0]
		holder.rotation.y = deg_to_rad(d[1])
		var body := CrewBody.new()
		holder.add_child(body)
		body.setup(d[2], hash(d[2]) + 5, 1.8)
		body.set_work_anim(d[3])
		body.set_base("work")
		if float(d[4]) > 0.0:
			body.set_xray(1.0)
		_decor.append(holder)


func clear_stage() -> void:
	for n in _decor:
		if is_instance_valid(n):
			n.queue_free()
	_decor.clear()


func _process(delta: float) -> void:
	_t += delta
	_a = move_toward(_a, 1.0, delta * 0.6)
	if _out >= 0.0:
		_out += delta
		if _out > 0.5:
			return
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if cover or _out >= 0.0:
		return
	if event is InputEventMouseMotion:
		for i in _rects.size():
			if _rects[i].has_point(event.position):
				sel = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _rects.size():
			if _rects[i].has_point(event.position):
				sel = i
				_pick()
	accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if cover or _out >= 0.0 or not visible:
		return
	if event.is_action_pressed(&"move_forward"):
		sel = (sel + ITEMS.size() - 1) % ITEMS.size()
		Sfx.play_2d("ui_tick", -12.0)
	elif event.is_action_pressed(&"move_back"):
		sel = (sel + 1) % ITEMS.size()
		Sfx.play_2d("ui_tick", -12.0)
	elif event is InputEventKey and event.pressed and (event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		_pick()
	else:
		return
	get_viewport().set_input_as_handled()


func _pick() -> void:
	Sfx.play_2d("flesh_squelch", -8.0)
	if sel == 2:
		get_tree().quit()
		return
	_out = 0.0
	chosen.emit(sel == 1)


func _draw() -> void:
	var sz := get_viewport_rect().size
	var a := _a * (1.0 - clampf(_out / 0.5, 0.0, 1.0) if _out >= 0.0 else 1.0)
	if a <= 0.0:
		return
	# soft darkening top and bottom so the type reads over the scene
	var top := Color(0, 0, 0, 0.62 * a)
	var bot := Color(0, 0, 0, 0.5 * a)
	var clear := Color(0, 0, 0, 0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), Vector2(sz.x, sz.y * 0.42), Vector2(0, sz.y * 0.42)]), PackedColorArray([top, top, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(0, sz.y * 0.68), Vector2(sz.x, sz.y * 0.68), Vector2(sz.x, sz.y), Vector2(0, sz.y)]), PackedColorArray([clear, clear, bot, bot]))
	# title: 深舱 large, BELOW DECK under it, a thin breathing wound between them
	var cs := int(sz.y * 0.105)
	var cn := "深舱"
	var cw := _cjk_bold.get_string_size(cn, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x - _cjk_bold.spacing_glyph
	var cp := Vector2((sz.x - cw) * 0.5, sz.y * 0.12 + cs * 0.82)
	_cjk_bold.spacing_glyph = int(cs * 0.28)
	cw = _cjk_bold.get_string_size(cn, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x - _cjk_bold.spacing_glyph
	cp.x = (sz.x - cw) * 0.5
	draw_string(_cjk_bold, cp + Vector2(0, 3), cn, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, Color(0, 0, 0, 0.5 * a))
	draw_string(_cjk_bold, cp, cn, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, Color(COL, 0.96 * a))
	var ly := cp.y + cs * 0.36
	var lw := cw * (0.3 + 0.03 * sin(_t * 1.7))
	draw_line(Vector2(sz.x * 0.5 - lw, ly), Vector2(sz.x * 0.5 + lw, ly), Color(FLESH.lightened(0.15), 0.85 * a), 2.0, true)
	draw_circle(Vector2(sz.x * 0.5, ly), 2.6 + sin(_t * 3.4) * 0.6, Color(FLESH.lightened(0.25), 0.9 * a))
	var fs := int(sz.y * 0.032)
	_title.spacing_glyph = int(fs * 0.62)
	var title := "BELOW DECK"
	var tw := _title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - _title.spacing_glyph
	draw_string(_title, Vector2((sz.x - tw) * 0.5, ly + fs * 1.6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(COL, 0.78 * a))
	if cover:
		return
	# items
	_rects.clear()
	var is_ := int(clampf(sz.y * 0.026, 16.0, 34.0))
	var y := sz.y * 0.79
	for i in ITEMS.size():
		var label: String = ITEMS[i]
		var w := _cjk.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, is_).x
		var p := Vector2((sz.x - w) * 0.5, y + i * is_ * 2.0)
		var on := i == sel
		_rects.append(Rect2(p - Vector2(40, is_ * 1.1), Vector2(w + 80, is_ * 1.7)))
		draw_string(_cjk, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, is_, Color(COL, (0.95 if on else 0.42) * a))
		if on:
			var pulse := 0.5 + 0.5 * sin(_t * 4.0)
			draw_line(p + Vector2(-26, -is_ * 0.35), p + Vector2(-12, -is_ * 0.35), Color(FLESH.lightened(0.2), (0.6 + 0.4 * pulse) * a), 2.0)
			draw_line(p + Vector2(w + 12, -is_ * 0.35), p + Vector2(w + 26, -is_ * 0.35), Color(FLESH.lightened(0.2), (0.6 + 0.4 * pulse) * a), 2.0)
