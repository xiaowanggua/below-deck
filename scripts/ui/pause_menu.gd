extends Control
## Esc menu: pauses the game. Continue / quality / restart from the last checkpoint / back to the
## title / quit. Keyboard (W/S, Enter, Esc), mouse or touch.

signal resume
signal restart
signal to_title

const COL := Color(0.9, 0.91, 0.88)
const FLESH := Color(0.62, 0.12, 0.1)
const QUALITY_NAMES := ["低", "中", "高"]

var sel := 0
var _t := 0.0
var _a := 0.0
var _cjk: SystemFont
var _rects: Array[Rect2] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cjk = SystemFont.new()
	_cjk.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Source Han Sans SC", "SimHei", "sans-serif"])
	_cjk.fallbacks = [CjkFont.simplified()]
	_cjk.antialiasing = TextServer.FONT_ANTIALIASING_GRAY


func _process(delta: float) -> void:
	_t += delta
	_a = move_toward(_a, 1.0, delta * 6.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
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


## Labels are rebuilt each frame: the quality row shows the preset in use.
func _items() -> Array:
	return ["继续", "画质：%s" % QUALITY_NAMES[clampi(Game.quality, 0, 2)], "重开到存档点", "回到标题", "退出游戏"]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		resume.emit()
	elif event.is_action_pressed(&"move_forward"):
		sel = (sel + _items().size() - 1) % _items().size()
	elif event.is_action_pressed(&"move_back"):
		sel = (sel + 1) % _items().size()
	elif event is InputEventKey and event.pressed and (event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		_pick()
	else:
		return
	get_viewport().set_input_as_handled()


func _pick() -> void:
	match sel:
		0: resume.emit()
		1: Game.set_quality((Game.quality + 1) % 3)
		2: restart.emit()
		3: to_title.emit()
		4: get_tree().quit()


func _draw() -> void:
	var sz := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.0, 0.0, 0.0, 0.62 * _a))
	var hs := int(clampf(sz.y * 0.03, 18.0, 40.0))
	var head := "暂停"
	var hw := _cjk.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	draw_string(_cjk, Vector2((sz.x - hw) * 0.5, sz.y * 0.36), head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(COL, 0.55 * _a))
	draw_line(Vector2(sz.x * 0.5 - 30, sz.y * 0.36 + hs * 0.5), Vector2(sz.x * 0.5 + 30, sz.y * 0.36 + hs * 0.5), Color(FLESH.lightened(0.15), 0.8 * _a), 2.0)
	_rects.clear()
	var is_ := int(clampf(sz.y * 0.026, 16.0, 34.0))
	var items := _items()
	for i in items.size():
		var label: String = items[i]
		var w := _cjk.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, is_).x
		var p := Vector2((sz.x - w) * 0.5, sz.y * 0.46 + i * is_ * 2.1)
		var on := i == sel
		_rects.append(Rect2(p - Vector2(40, is_ * 1.1), Vector2(w + 80, is_ * 1.7)))
		draw_string(_cjk, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, is_, Color(COL, (0.95 if on else 0.45) * _a))
		if on:
			var pulse := 0.5 + 0.5 * sin(_t * 4.0)
			draw_line(p + Vector2(-26, -is_ * 0.35), p + Vector2(-12, -is_ * 0.35), Color(FLESH.lightened(0.2), (0.6 + 0.4 * pulse) * _a), 2.0)
			draw_line(p + Vector2(w + 12, -is_ * 0.35), p + Vector2(w + 26, -is_ * 0.35), Color(FLESH.lightened(0.2), (0.6 + 0.4 * pulse) * _a), 2.0)
